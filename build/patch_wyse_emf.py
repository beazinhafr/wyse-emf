#!/usr/bin/env python3
"""Gera wyse_emf.lua a partir de wyse_cbm.lua adicionando a aba "EMF Futsal".

O wyse_cbm.lua ja tem os ajustes do [CBM] HUB (gate IS_CBM). Este patch nao mexe
em nada do CBM: acrescenta, so quando IS_EMF (GameId 10774027564 / PlaceId
121477099199072), uma aba propria no Wyse com o assist de chute do [EMF] Futsal
(silent aim + power + curve), gated por IS_EMF. Fora do EMF a aba nao e criada e
nenhum hook e instalado.

Cada substituicao exige exatamente 1 ocorrencia no arquivo base; se algo nao
casar, aborta sem escrever nada.
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / "wyse_cbm.lua"
DST = ROOT / "wyse_emf.lua"


EMF_MODULE = r'''-- === [EMF Futsal] ============================================================
-- Aba propria do menu Wyse, separada do gate do CBM (IS_CBM acima continua so
-- no HUB). So roda quando IS_EMF: hooka ToolManagment.React (o modulo do
-- Backpack que Shoot/Volley/Header chamam para registrar o chute) e, depois do
-- claim do jogo, assume a bola com um BodyVelocity proprio (EMF_AssistGuide)
-- reescrito a cada Heartbeat. A bola persegue um ponto que anda sobre uma curva
-- quadrática até o alvo dentro do gol escolhido: teleguiada igual míssil.
-- O mover deixa kickActive(ball) verdadeiro no FutsalRoll do jogo, que então
-- não aplica arrasto longo, curva de chão nem o teto de Y do React.
local EMFModule = (function()
    if not IS_EMF then
        return { active = false, stop = function() end }
    end

    local emfConfig = {
        Enabled = true,
        OnlyShoot = true,
        Goal = "Auto", -- "Auto" | "Away (+Z)" | "Home (-Z)"
        Corner = "Auto", -- "Auto" | "Poste 13.8" | "Poste 34.0" | "Centro" (lado X do gol)
        AimY = 5.0, -- altura do centro da bola no plano do gol (2.2 = rasteiro, 9-11 = alto)
        Arc = 0, -- altura extra no meio do voo (studs): sobe e desce ate o alvo
        Power = 1.0, -- multiplica a velocidade de cruzeiro base (120 studs/s)
        MaxSpeed = 200, -- teto de velocidade (studs/s)
        Curve = 0, -- desvio lateral maximo no meio do voo (studs)
        CurveRight = true,
        Trajectory = "Normal", -- "Normal" | "Slingshot" | "Boomerang" | "Helice" | "Zigue-zague" | "Pulos"
        Verbose = true,
        -- Anti-Tackle (G): efeitos que o servidor manda no cliente quando o
        -- adversario acerta o Tackle (EMF_GameplayClient.txt:105-145):
        --   "Pushed" -> BodyVelocity EMF_Pushed 14 studs/s no HRP por 0.22 s
        --   "Slow"   -> WalkSpeed cai para 19*fator por 0.1-4 s
        --   "Ankle"  -> AnkleModule:Humillate() (o boneco cai)
        AntiPush = true,
        AntiSlow = true,
        AntiAnkle = true,
    }

    local emfPlayers = game:GetService("Players")
    local emfRun = game:GetService("RunService")
    local emfWorkspace = game:GetService("Workspace")
    local emfLP = emfPlayers.LocalPlayer

    -- Geometria medida no vivo: postes x 10.8 / 37.0, boca em z 167.0 / -178.9,
    -- travessao y 13.6. Alvo fica 1.2 studs dentro da boca do gol.
    local GOAL_AWAY = { label = "away", x = 23.9, z = 167.0, dir = 1 }
    local GOAL_HOME = { label = "home", x = 23.9, z = -178.9, dir = -1 }
    local CORNER_LOWX, CORNER_HIGHX, CORNER_MIDX = 13.8, 34.0, 23.9
    local MID_Z = (GOAL_AWAY.z + GOAL_HOME.z) * 0.5
    local BASE_SPEED = 120
    local GOAL_INSET = 1.2
    local MAX_FLIGHT = 6
    local MOVER_NAME = "EMF_AssistGuide"
    local TRICK_LIST = { "Normal", "Slingshot", "Boomerang", "Helice", "Zigue-zague", "Pulos" }

    local function emfLog(...)
        if emfConfig.Verbose then
            print("[Wyse/EMF]", ...)
        end
    end

    local function pickGoal(fromPos)
        local mode = tostring(emfConfig.Goal or "Auto")
        if mode:find("Away") then
            return GOAL_AWAY
        elseif mode:find("Home") then
            return GOAL_HOME
        end
        local team = emfLP.Team
        local tname = team and team.Name or ""
        if tname:find("Home") then
            return GOAL_AWAY
        end
        if tname:find("Away") then
            return GOAL_HOME
        end
        local chr = emfLP.Character
        local hrp = chr and chr:FindFirstChild("HumanoidRootPart")
        local z = hrp and hrp.Position.Z or fromPos.Z
        return if z > MID_Z then GOAL_AWAY else GOAL_HOME
    end

    local function pickCornerX(goal, ballPos)
        local mode = emfConfig.Corner
        if mode == "Poste 13.8" or mode == "Baixo" then
            return CORNER_LOWX
        elseif mode == "Poste 34.0" or mode == "Alto" then
            return CORNER_HIGHX
        elseif mode == "Centro" then
            return CORNER_MIDX
        end
        -- auto: mira longe do jogador mais proximo da boca do gol; senao, poste longe da bola
        local nearX, nearD = nil, math.huge
        for _, pl in ipairs(emfPlayers:GetPlayers()) do
            if pl ~= emfLP then
                local chr = pl.Character
                local hrp = chr and chr:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local pos = hrp.Position
                    if math.abs(pos.Z - goal.z) <= 16 and pos.X > 2 and pos.X < 46 then
                        local d = math.abs(pos.X - goal.x)
                        if d < nearD then
                            nearD = d
                            nearX = pos.X
                        end
                    end
                end
            end
        end
        if nearX then
            return if nearX > goal.x then CORNER_LOWX else CORNER_HIGHX
        end
        return if ballPos.X < goal.x then CORNER_HIGHX else CORNER_LOWX
    end

    local function cruiseSpeed(D)
        local speed = BASE_SPEED * emfConfig.Power
        if speed ~= speed then
            speed = BASE_SPEED
        end
        speed = math.clamp(speed, 35, emfConfig.MaxSpeed)
        if D < 30 then
            speed = math.min(speed, math.max(40, D / 0.22))
        end
        return speed
    end

    local function signedBend()
        local bend = emfConfig.Curve
        if not emfConfig.CurveRight then
            bend = -bend
        end
        return bend
    end

    -- Ponto da trajetoria no progresso s (0 = origem, 1 = alvo). A curva e um
    -- arco senoidal lateral: desvio 0 nas pontas, bend studs no meio do voo.
    local function pathPoint(g, s)
        local pt = g.start:Lerp(g.target, s)
        if g.bend ~= 0 then
            pt = pt + g.right * (g.bend * math.sin(math.pi * s))
        end
        if g.arc ~= 0 then
            pt = pt + Vector3.new(0, g.arc * math.sin(math.pi * s), 0)
        end
        return pt
    end

    -- Catmull-Rom pelos pontos de controle (pontas duplicadas).
    local function catmull(pts, u)
        local n = #pts
        if n < 2 then
            return pts[1] or Vector3.new(0, 0, 0)
        end
        local f = math.clamp(u, 0, 1) * (n - 1)
        local i = math.min(math.floor(f) + 1, n - 1)
        -- t e relativo ao segmento i depois do clamp (em u = 1, i = n - 1 e t = 1)
        local t = f - (i - 1)
        local p0 = pts[math.max(i - 1, 1)]
        local p1 = pts[i]
        local p2 = pts[i + 1]
        local p3 = pts[math.min(i + 2, n)]
        local t2 = t * t
        local t3 = t2 * t
        return (
            p1 * 2
            + (p2 - p0) * t
            + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2
            + (p1 * 3 - p0 - p2 * 3 + p3) * t3
        ) * 0.5
    end

    -- Ponto no campo: X absoluto, Y dado, Z recuado backDist a partir do alvo
    -- (lado do campo), clampado pra nao sair da quadra nem entrar no gol.
    local function fieldPoint(target, axis, backDist, x, y)
        local z = target.Z - axis.Z * backDist
        return Vector3.new(math.clamp(x, -78, 128), y, math.clamp(z, -170, 158))
    end

    -- Modos trick: P(u), u em [0,1], do inicio ao alvo. `speed` e a velocidade
    -- de cruzeiro: curva fechada (helice) abre o raio conforme a velocidade.
    local function buildTrickPath(mode, start, target, right, axis, D, goal, bend, arc, speed)
        local sY, tY = start.Y, target.Y
        local function lift(u)
            return if arc ~= 0 then arc * math.sin(math.pi * u) else 0
        end
        if mode == "Slingshot" then
            local outX = if target.X >= 23.9 then 1 else -1
            local pts = {
                start,
                fieldPoint(target, axis, 10, target.X + outX * 30, sY + (tY - sY) * 0.35),
                fieldPoint(target, axis, 75, target.X + outX * 46, sY + (tY - sY) * 0.55),
                fieldPoint(target, axis, 38, target.X - outX * 18, tY + 4),
                target,
            }
            return function(u)
                local p = catmull(pts, u)
                if bend ~= 0 then
                    p = p + right * (bend * math.sin(math.pi * u) * 0.5)
                end
                return p + Vector3.new(0, lift(u), 0)
            end
        elseif mode == "Boomerang" then
            -- chuta pra tras subindo quase ate o teto (medido no vivo:
            -- trelicas em y ~68, vigas em y ~75, telhado em y ~82) e volta
            -- com tudo pro gol alvo; apex 66 deixa o topo da bola a ~1 stud
            -- das trelicas sem encostar
            local outX = if start.X >= target.X then 1 else -1
            local back = math.min(52, math.max(24, D * 0.24))
            local apex = 66
            local pts = {
                start,
                fieldPoint(target, axis, D + back, start.X + outX * 8, apex),
                fieldPoint(target, axis, D - math.min(40, D * 0.2), start.X - outX * 10, apex - 2),
                fieldPoint(target, axis, D * 0.30, target.X + outX * 4, 26),
                target,
            }
            return function(u)
                local p = catmull(pts, u)
                if bend ~= 0 then
                    p = p + right * (bend * math.sin(math.pi * u) * 0.5)
                end
                return p + Vector3.new(0, lift(u), 0)
            end
        elseif mode == "Helice" then
            -- raio acompanha a velocidade: a 600 studs/s a bola anda ~10
            -- studs por frame e uma helice de raio 6 viraria um poligono
            local radius = math.max(6, (speed / 60) * 2.2)
            local rise = math.min(radius, 12)
            return function(u)
                local base = start:Lerp(target, u)
                local ang = 2 * math.pi * 3 * u
                local p = base + right * (radius * math.sin(ang))
                return p + Vector3.new(0, rise * (1 - math.cos(ang)) + lift(u), 0)
            end
        elseif mode == "Zigue-zague" then
            return function(u)
                local base = start:Lerp(target, u)
                local p = base + right * (14 * math.sin(4 * math.pi * u))
                return p + Vector3.new(0, lift(u), 0)
            end
        elseif mode == "Pulos" then
            return function(u)
                local base = start:Lerp(target, u)
                local bump = math.abs(math.sin(3 * math.pi * u)) * 7
                local p = base + right * (bend * math.sin(math.pi * u))
                return p + Vector3.new(0, bump + lift(u), 0)
            end
        end
        return function(u)
            return start:Lerp(target, u)
        end
    end

    local function samplePath(fn, n)
        local pts, lens = {}, { 0 }
        local prev
        for i = 1, n do
            local p = fn((i - 1) / (n - 1))
            pts[i] = p
            if prev then
                lens[i] = lens[i - 1] + (p - prev).Magnitude
            end
            prev = p
        end
        return pts, lens
    end

    local function pointAt(pts, lens, d)
        local n = #pts
        if n == 0 then
            return Vector3.new(0, 0, 0)
        end
        if d <= 0 then
            return pts[1]
        end
        if d >= lens[n] then
            return pts[n]
        end
        local lo, hi = 1, n
        while lo < hi do
            local mid = math.floor((lo + hi) * 0.5)
            if lens[mid] < d then
                lo = mid + 1
            else
                hi = mid
            end
        end
        local i = lo
        local d0, d1 = lens[i - 1], lens[i]
        local t = if d1 > d0 then (d - d0) / (d1 - d0) else 0
        return pts[i - 1]:Lerp(pts[i], t)
    end

    -- Indice do ponto amostrado mais proximo da bola (varredura completa: 193
    -- pontos por Heartbeat e barato e imune a bola cortar caminho).
    local function closestOnPath(pts, pos)
        local best, bestD = 1, math.huge
        for i = 1, #pts do
            local q = pts[i]
            local dx, dy, dz = q.X - pos.X, q.Y - pos.Y, q.Z - pos.Z
            local d = dx * dx + dy * dy + dz * dz
            if d < bestD then
                bestD = d
                best = i
            end
        end
        return best
    end

    local guides = {}

    local function stopGuide(g, why)
        if g.done then
            return
        end
        g.done = true
        if g.conn then
            g.conn:Disconnect()
            g.conn = nil
        end
        if g.touch then
            g.touch:Disconnect()
            g.touch = nil
        end
        if g.mover and g.mover.Parent then
            g.mover:Destroy()
        end
        if guides[g.ball] == g then
            guides[g.ball] = nil
        end
        emfLog("guia fim (" .. tostring(why) .. ")")
    end

    local function stopAllGuides(why)
        for _, g in pairs(guides) do
            stopGuide(g, why)
        end
    end

    local function stepGuide(g)
        if g.done then
            return
        end
        if not emfConfig.Enabled then
            stopGuide(g, "silent off")
            return
        end
        local ball = g.ball
        if ball.Parent ~= g.balls or ball.Anchored or ball:FindFirstChild("wrld") then
            stopGuide(g, "bola sem controle")
            return
        end
        local pos = ball.Position
        local target = g.target
        local dist = (target - pos).Magnitude
        local elapsed = os.clock() - g.started
        local idx
        local progress = 0
        if g.trick then
            -- progresso = ponto mais proximo da bola na curva amostrada (corte
            -- de curva nao desincroniza como um relogio de voo)
            idx = closestOnPath(g.pts, pos)
            progress = g.lens[idx] / g.total
        end
        -- passou do plano do alvo (ja dentro/atras da linha) ou chegou colado nele;
        -- nos modos trick o plano so conta depois de 85% da curva
        if dist <= 1.3 or (g.goal.dir * (pos.Z - target.Z) >= 0 and (not g.trick or progress >= 0.85)) then
            stopGuide(g, "chegou no alvo")
            return
        end
        if elapsed > (g.maxFlight or MAX_FLIGHT) then
            stopGuide(g, "timeout")
            return
        end

        if g.trick then
            -- trick: persegue o ponto da curva ~1 frame a frente (lookahead
            -- proporcional ao deslocamento por frame em 60 Hz)
            local look = math.clamp((g.speed / 60) * 1.15, 2.5, 14)
            local aim = pointAt(g.pts, g.lens, math.min(g.lens[idx] + look, g.total))
            local dir = aim - pos
            if dir.Magnitude < 1e-3 then
                dir = g.axis
            else
                dir = dir.Unit
            end
            g.mover.Velocity = dir * g.speed
            return
        end

        -- progresso = projecao horizontal da bola no eixo origem -> alvo
        local along = (pos - g.start):Dot(g.axis)
        local s = math.clamp(along / g.D, 0, 1)
        local lead = math.clamp((g.speed * 0.07) / g.D, 0.02, 0.12)
        local aim = pathPoint(g, math.min(s + lead, 1))
        local dir = aim - pos
        if dir.Magnitude < 1e-3 then
            dir = g.axis
        else
            dir = dir.Unit
        end
        -- cruzeiro constante ate o alvo: sem freio na reta final, a bola entra
        -- na velocidade cheia (tipo bala de sniper); o guia so para ao cruzar
        -- o plano do gol, tocar rede/trave, perder controle ou em 6 s
        g.mover.Velocity = dir * g.speed
    end

    local function startGuide(ball, bodyVelocity, goal, cornerX)
        local old = guides[ball]
        if old then
            stopGuide(old, "novo chute")
        end
        local p = ball.Position
        local target = Vector3.new(cornerX, emfConfig.AimY, goal.z + goal.dir * GOAL_INSET)
        local delta = target - p
        local D = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
        if D < 0.75 then
            return false
        end
        local axis = Vector3.new(delta.X / D, 0, delta.Z / D)
        local right = Vector3.new(-axis.Z, 0, axis.X)
        local bend = signedBend()
        local arc = emfConfig.Arc or 0
        local cruise = cruiseSpeed(D)
        local traj = tostring(emfConfig.Trajectory or "Normal")
        local trick = traj ~= "Normal"
        local pts, lens, total
        if trick then
            local okPath, fn = pcall(buildTrickPath, traj, p, target, right, axis, D, goal, bend, arc, cruise)
            if okPath and type(fn) == "function" then
                pts, lens = samplePath(fn, 193)
                total = lens[#lens]
            end
            if not total or total < 1 then
                trick = false
                traj = "Normal"
            end
        end

        -- remove a BodyVelocity do React (Debris 0.3) e a BodyForce de curva do jogo
        if bodyVelocity and bodyVelocity.Parent then
            bodyVelocity:Destroy()
        end
        for _, child in ipairs(ball:GetChildren()) do
            if child:IsA("BodyForce") and child.Name == "BodyForce" then
                child:Destroy()
            end
            if child.Name == MOVER_NAME and child:IsA("BodyVelocity") then
                child:Destroy()
            end
        end

        local mover = Instance.new("BodyVelocity")
        mover.Name = MOVER_NAME
        mover.MaxForce = Vector3.new(1e6, 1e6, 1e6)
        mover.P = 4000
        mover.Parent = ball

        local g = {
            ball = ball,
            balls = ball.Parent,
            goal = goal,
            target = target,
            cornerX = cornerX,
            start = p,
            axis = axis,
            right = right,
            D = D,
            bend = bend,
            arc = arc,
            speed = cruise,
            mover = mover,
            kicker = emfLP.Character,
            trick = trick,
            pts = pts,
            lens = lens,
            total = total,
            maxFlight = if trick then math.clamp((total / cruise) * 2 + 1.0, 6, 14) else MAX_FLIGHT,
            started = os.clock(),
            done = false,
        }
        guides[ball] = g

        -- primeiro empurrao ja na direcao do ponto a frente na curva
        local aim
        if trick then
            aim = pointAt(pts, lens, math.min(total, math.max(2, cruise * 0.04)))
        else
            local lead = math.clamp((cruise * 0.05) / D, 0.02, 0.15)
            aim = pathPoint(g, lead)
        end
        local dir = aim - p
        if dir.Magnitude < 1e-3 then
            dir = axis
        else
            dir = dir.Unit
        end
        mover.Velocity = dir * cruise

        g.conn = emfRun.Heartbeat:Connect(function()
            local ok, err = pcall(stepGuide, g)
            if not ok then
                emfLog("erro no guia: " .. tostring(err))
                stopGuide(g, "erro")
            end
        end)

        g.touch = ball.Touched:Connect(function(hit)
            if hit.Name == "Post" or hit.Name == "Net" or hit.Name == "NetGuard" or hit.Name == "Wall" then
                stopGuide(g, hit.Name)
                return
            end
            local model = hit:FindFirstAncestorOfClass("Model")
            if not (model and model:FindFirstChildOfClass("Humanoid")) then
                return
            end
            -- Shoot chama React de dentro do Touched da perna (RL/LL.Touched): no
            -- inicio do guia a bola esta encostada no proprio chutador. Ignora o
            -- chutador e o personagem local; nos primeiros 0.12 s ignora qualquer
            -- pessoa (contato residual do chute), depois so outro jogador para o guia.
            if model == g.kicker or model == emfLP.Character then
                return
            end
            if os.clock() - g.started < 0.12 then
                return
            end
            stopGuide(g, "jogador")
        end)

        emfLog(string.format(
            "chute teleguiado [%s] -> gol %s cantoX=%.1f speed=%.0f curva=%.1f D=%.0f alvo=(%.1f, %.1f, %.1f)",
            traj, goal.label, cornerX, cruise, bend, D, target.X, target.Y, target.Z
        ))
        return true
    end

    local function applyRedirect(ball, bodyVelocity)
        if not emfConfig.Enabled then
            return
        end
        if emfConfig.OnlyShoot then
            local chr = emfLP.Character
            local tool = chr and chr:FindFirstChildOfClass("Tool")
            if not tool then
                return
            end
            local toolName = tool.Name
            if toolName == "Pivot" then
                toolName = tool:GetAttribute("PowerAs") or toolName
            end
            if toolName ~= "Shoot" then
                return
            end
        end
        local balls = emfWorkspace:FindFirstChild("Balls")
        if not balls or ball.Parent ~= balls then
            return
        end

        local p = ball.Position
        local goal = pickGoal(p)
        -- ja passou da linha do gol escolhido: nao puxa a bola pra tras
        if goal.dir == 1 and p.Z > goal.z - 1.0 then
            return
        end
        if goal.dir == -1 and p.Z < goal.z + 1.0 then
            return
        end

        local cornerX = pickCornerX(goal, p)
        local ok, res = pcall(startGuide, ball, bodyVelocity, goal, cornerX)
        if not ok then
            emfLog("erro no chute: " .. tostring(res))
        end
    end

    local hooked = setmetatable({}, { __mode = "k" })
    local lastTM

    local function installHook(tm)
        if hooked[tm] then
            return
        end
        local real = tm.__emf_real_react or tm.React
        if type(real) ~= "function" then
            return
        end
        hooked[tm] = true
        lastTM = tm
        tm.__emf_real_react = real
        tm.__emf_pitch_assist = true
        tm.React = function(ball, legName, bodyVelocity, ...)
            local res = real(ball, legName, bodyVelocity, ...)
            if res
                and typeof(ball) == "Instance"
                and ball:IsA("BasePart")
                and typeof(bodyVelocity) == "Instance"
                and bodyVelocity:IsA("BodyVelocity")
                and bodyVelocity.Parent == ball then
                local ok, err = pcall(applyRedirect, ball, bodyVelocity)
                if not ok then
                    emfLog("erro no redirect: " .. tostring(err))
                end
            end
            return res
        end
        emfLog("hook em ToolManagment.React instalado")
    end

    local function tryHook()
        local bp = emfLP:FindFirstChildOfClass("Backpack")
        local scriptInstance = bp and bp:FindFirstChild("ToolManagment")
        if not scriptInstance then
            return false
        end
        local ok, tm = pcall(require, scriptInstance)
        if not ok or type(tm) ~= "table" then
            return false
        end
        installHook(tm)
        return true
    end

    -- ---------- [EMF Anti-Tackle (G)] ----------------------------------------
    -- O tackle do adversario nao cria mover no seu boneco: o servidor manda
    -- EMF_Gameplay:FireClient(vitima, "Pushed"|"Slow"|"Ankle") e o script do jogo
    -- (decomp2/EMF_GameplayClient.txt:105-145) aplica no cliente:
    --   "Pushed" = BodyVelocity "EMF_Pushed" (14 studs/s, 0.22 s) no HRP;
    --   "Slow"   = WalkSpeed caindo para 19*fator por ate 4 s;
    --   "Ankle"  = AnkleModule:Humillate() (o jogador cai).
    -- Tudo isso e client-side, entao da para cortar aqui sem mandar nada ao
    -- servidor e sem criar mover no personagem (o EMF_CharacterIntegrity e o
    -- EMF_AuditChecks vigiam mover novo no corpo e reportam "Inside").
    local emfRS = game:GetService("ReplicatedStorage")
    local antState = {
        signal = nil,
        ours = setmetatable({}, { __mode = "k" }),
        wrapped = {},
        noGetConns = false,
        hrpChar = nil,
        hrpConn = nil,
    }
    -- [tabela do AnkleModule] = { should, humillate, on }
    local ankleHooks = setmetatable({}, { __mode = "k" })

    local function antiBlocked(name)
        if name == "Pushed" then
            return emfConfig.AntiPush == true
        elseif name == "Slow" then
            return emfConfig.AntiSlow == true
        elseif name == "Ankle" then
            return emfConfig.AntiAnkle == true
        end
        return false
    end

    -- troca a conexao do jogo por uma guarda que so repassa o evento quando o
    -- efeito nao esta bloqueado (o handler original continua sendo chamado)
    local function wrapConn(signal, conn, orig)
        local guard = function(...)
            local first = ...
            if antiBlocked(first) then
                return
            end
            return orig(...)
        end
        antState.ours[guard] = true
        local okDisc = pcall(function()
            conn:Disconnect()
        end)
        if not okDisc then
            return false
        end
        local okConn, guardConn = pcall(function()
            return signal:Connect(guard)
        end)
        if not okConn then
            return false
        end
        table.insert(antState.wrapped, { signal = signal, orig = orig, guard = guardConn })
        return true
    end

    local function ensureEventFilter()
        local gc = getconnections
        if type(gc) ~= "function" then
            if not antState.noGetConns then
                antState.noGetConns = true
                emfLog("anti-tackle: getconnections ausente (anti-slow so no fallback)")
            end
            return false
        end
        local signal = antState.signal
        if not signal then
            local ev = emfRS:FindFirstChild("EMF_Gameplay")
            if not ev then
                return false
            end
            signal = ev.OnClientEvent
            antState.signal = signal
        end
        local ok, list = pcall(gc, signal)
        if not ok or type(list) ~= "table" then
            return false
        end
        local changed = false
        for _, conn in ipairs(list) do
            local okFn, fn = pcall(function()
                return conn.Function
            end)
            local okAlive, aliveC = pcall(function()
                return conn.Connected
            end)
            if
                okFn
                and type(fn) == "function"
                and okAlive
                and aliveC ~= false
                and not antState.ours[fn]
            then
                if wrapConn(signal, conn, fn) then
                    changed = true
                end
            end
        end
        if changed then
            emfLog("anti-tackle: EMF_Gameplay.OnClientEvent filtrado")
        end
        return true
    end

    local function unwrapAll()
        for _, w in ipairs(antState.wrapped) do
            pcall(function()
                w.guard:Disconnect()
            end)
            pcall(function()
                w.signal:Connect(w.orig)
            end)
        end
        antState.wrapped = {}
        antState.ours = setmetatable({}, { __mode = "k" })
    end

    -- fallback que nao depende de getconnections: mata o EMF_Pushed no
    -- ChildAdded do HRP, que dispara antes do proximo passo de fisica
    local function installHrpGuard()
        local chr = emfLP.Character
        if not chr then
            return
        end
        local hrp = chr:FindFirstChild("HumanoidRootPart")
        if not hrp then
            return
        end
        if chr == antState.hrpChar then
            local left = hrp:FindFirstChild("EMF_Pushed")
            if left and emfConfig.AntiPush then
                left:Destroy()
            end
            return
        end
        if antState.hrpConn then
            antState.hrpConn:Disconnect()
            antState.hrpConn = nil
        end
        antState.hrpChar = chr
        antState.hrpConn = hrp.ChildAdded:Connect(function(child)
            if emfConfig.AntiPush and child.Name == "EMF_Pushed" and child:IsA("BodyVelocity") then
                child:Destroy()
                emfLog("anti-tackle: EMF_Pushed removido")
            end
        end)
        emfLog("anti-tackle: guarda do EMF_Pushed instalada")
    end

    -- AnkleModule (Backpack): o Shoot chama v2:Should(n) durante o chute e, se
    -- true, v3=false + Kick=false + Humillate() (Shoot_Shoot.txt:285-291); o
    -- evento "Ankle" chama Humillate() direto (EMF_GameplayClient.txt:80-103).
    -- Should=false mantem o chute vivo; Humillate=noop evita o tombo.
    local function setAnkleHook(on)
        local bp = emfLP:FindFirstChildOfClass("Backpack")
        local mod = bp and bp:FindFirstChild("AnkleModule")
        if not mod then
            return false
        end
        local ok, m = pcall(require, mod)
        if not ok or type(m) ~= "table" then
            return false
        end
        local rec = ankleHooks[m]
        if not rec then
            if not on then
                return false
            end
            rec = {
                should = rawget(m, "Should"),
                humillate = rawget(m, "Humillate"),
                on = false,
            }
            ankleHooks[m] = rec
        end
        if rec.on == on then
            return true
        end
        rec.on = on
        if on then
            m.Should = function(...)
                return false
            end
            m.Humillate = function(...)
                emfLog("anti-tackle: Humillate bloqueado")
            end
        else
            m.Should = rec.should
            m.Humillate = rec.humillate
        end
        emfLog("anti-tackle: AnkleModule " .. (if on then "travado (Should=false, Humillate=noop)" else "liberado"))
        return true
    end

    -- loop curto: reinstala o filtro se o script do jogo reconectar (respawn),
    -- troca o gancho quando a personagem nasce de novo e pega o AnkleModule da vez.
    task.spawn(function()
        while alive do
            local ok, err = pcall(function()
                installHrpGuard()
                if emfConfig.AntiPush or emfConfig.AntiSlow or emfConfig.AntiAnkle then
                    ensureEventFilter()
                end
                if emfConfig.AntiAnkle then
                    setAnkleHook(true)
                else
                    setAnkleHook(false)
                end
            end)
            if not ok then
                emfLog("erro no anti-tackle: " .. tostring(err))
            end
            task.wait(0.25)
        end
    end)

    local function stopEMF()
        stopAllGuides("unload")
        -- anti-tackle: solta os ganchos e devolve as conexoes originais do jogo
        if antState.hrpConn then
            antState.hrpConn:Disconnect()
            antState.hrpConn = nil
        end
        antState.hrpChar = nil
        unwrapAll()
        for m, rec in pairs(ankleHooks) do
            if rec.on then
                m.Should = rec.should
                m.Humillate = rec.humillate
                rec.on = false
            end
        end
        local tm = lastTM
        if tm and tm.__emf_pitch_assist and type(tm.__emf_real_react) == "function" then
            tm.React = tm.__emf_real_react
            tm.__emf_pitch_assist = nil
            tm.__emf_real_react = nil
        end
        local balls = emfWorkspace:FindFirstChild("Balls")
        if balls then
            for _, b in ipairs(balls:GetChildren()) do
                for _, child in ipairs(b:GetChildren()) do
                    if child.Name == MOVER_NAME or child.Name == "EMF_AssistCurve" then
                        child:Destroy()
                    end
                end
            end
        end
        emfLog("desligado")
    end

    -- Backpack (e o ModuleScript ToolManagment) e recriado a cada respawn: o loop
    -- reinstala o hook quando o script atual aparece.
    task.spawn(function()
        while alive do
            if emfConfig.Enabled then
                local ok, err = pcall(tryHook)
                if not ok then
                    emfLog("erro no poll do hook: " .. tostring(err))
                end
            end
            task.wait(1)
        end
    end)

    local aimGroup = Tabs.EMF:AddLeftGroupbox("EMF Silent Aim")
    aimGroup:AddToggle("EMFEnabledToggle", {
        Text = "Silent Aim (chute vai no gol)",
        Default = true,
        Tooltip = "Todo chute do Shoot/Volley/Header e teleguiado ate o gol escolhido",
        Callback = function(on)
            emfConfig.Enabled = on
            if not on then
                stopAllGuides("silent off")
            end
            do return end
        end,
    }):AddKeyPicker("EMFEnabledKeybind", {
        Default = "None",
        Text = "Toggle Key",
        SyncToggleState = true,
        Mode = "Toggle",
    })
    aimGroup:AddToggle("EMFOnlyShootToggle", {
        Text = "So no Shoot",
        Default = true,
        Tooltip = "Desligado: tambem teleguia Long/Pass/Pivot",
        Callback = function(on)
            emfConfig.OnlyShoot = on
            do return end
        end,
    })
    aimGroup:AddDropdown("EMFGoalDropdown", {
        Values = { "Auto", "Away (+Z)", "Home (-Z)" },
        Default = "Auto",
        Text = "Gol (destino)",
        Tooltip = "Auto = gol adversario pelo seu time; Away = boca em +Z; Home = boca em -Z",
        Callback = function(v)
            emfConfig.Goal = v
            do return end
        end,
    })
    aimGroup:AddDropdown("EMFCornerDropdown", {
        Values = { "Auto", "Poste 13.8", "Poste 34.0", "Centro" },
        Default = "Auto",
        Text = "Canto do gol (lado X)",
        Tooltip = "Lado do gol em X (postes em 10.8 e 37.0); nao muda a altura",
        Callback = function(v)
            emfConfig.Corner = v
            do return end
        end,
    })
    aimGroup:AddSlider("EMFAimYSlider", {
        Text = "Altura no gol (2=rasteiro, 11=alto)",
        Default = 5.0,
        Min = 1.5,
        Max = 11,
        Rounding = 1,
        Tooltip = "Altura do centro da bola no plano do gol; 2.2 = rasteiro, 9-11 = alto",
        Callback = function(v)
            emfConfig.AimY = v
            do return end
        end,
    })

    local antiGroup = Tabs.EMF:AddLeftGroupbox("EMF Anti-Tackle (G)")
    antiGroup:AddToggle("EMFAntiPushToggle", {
        Text = "Anti-push (tackle nao me empurra)",
        Default = true,
        Tooltip = "Corta o evento Pushed do EMF_Gameplay e mata o BodyVelocity EMF_Pushed (14 studs/s, 0.22 s) no HRP antes do passo de fisica",
        Callback = function(on)
            emfConfig.AntiPush = on
            do return end
        end,
    })
    antiGroup:AddToggle("EMFAntiSlowToggle", {
        Text = "Anti-slow (nao perco velocidade)",
        Default = true,
        Tooltip = "Corta o evento Slow do EMF_Gameplay (WalkSpeed cai para 19*fator por ate 4 s); precisa de getconnections no executor",
        Callback = function(on)
            emfConfig.AntiSlow = on
            do return end
        end,
    })
    antiGroup:AddToggle("EMFAntiAnkleToggle", {
        Text = "Anti-ankle (nao caio / chute nao cancela)",
        Default = true,
        Tooltip = "Trava o AnkleModule: Should() = false e Humillate() = nada; corta o evento Ankle do EMF_Gameplay",
        Callback = function(on)
            emfConfig.AntiAnkle = on
            do return end
        end,
    })

    local trickGroup = Tabs.EMF:AddRightGroupbox("EMF Trajetorias")
    trickGroup:AddDropdown("EMFTrajectoryDropdown", {
        Values = TRICK_LIST,
        Default = "Normal",
        Text = "Trajetoria da bola",
        Tooltip = "Normal = missil; Slingshot = vai fundo na area e volta; Boomerang = vai pra tras subindo quase no teto e volta com tudo pro gol; Helice = espiral; Zigue-zague = 2 ondas; Pulos = 3 saltos",
        Callback = function(v)
            emfConfig.Trajectory = v
            do return end
        end,
    })

    local shotGroup = Tabs.EMF:AddRightGroupbox("EMF Power / Curve")
    shotGroup:AddSlider("EMFPowerSlider", {
        Text = "Potencia (x velocidade base 120)",
        Default = 1.0,
        Min = 0.5,
        Max = 5,
        Rounding = 2,
        Tooltip = "Multiplica a velocidade de cruzeiro do missil; limitado por Velocidade max",
        Callback = function(v)
            emfConfig.Power = v
            do return end
        end,
    })
    shotGroup:AddSlider("EMFMaxSpeedSlider", {
        Text = "Velocidade max (studs/s)",
        Default = 200,
        Min = 60,
        Max = 600,
        Rounding = 0,
        Tooltip = "Teto de velocidade do missil; acima de ~600 studs/s a bola pode atravessar a rede",
        Callback = function(v)
            emfConfig.MaxSpeed = v
            do return end
        end,
    })
    shotGroup:AddSlider("EMFCurveSlider", {
        Text = "Curva (studs)",
        Default = 0,
        Min = 0,
        Max = 30,
        Rounding = 0,
        Tooltip = "Desvio lateral maximo no meio do voo; o missil ainda fecha no alvo",
        Callback = function(v)
            emfConfig.Curve = v
            do return end
        end,
    })
    shotGroup:AddSlider("EMFArcSlider", {
        Text = "Arco (sobe e desce no meio)",
        Default = 0,
        Min = 0,
        Max = 8,
        Rounding = 1,
        Tooltip = "Altura extra no meio do voo (0 = reta inclinada ate o alvo)",
        Callback = function(v)
            emfConfig.Arc = v
            do return end
        end,
    })
    shotGroup:AddToggle("EMFCurveRightToggle", {
        Text = "Curva para a direita",
        Default = true,
        Callback = function(on)
            emfConfig.CurveRight = on
            do return end
        end,
    })
    shotGroup:AddToggle("EMFVerboseToggle", {
        Text = "Log no console",
        Default = true,
        Callback = function(on)
            emfConfig.Verbose = on
            do return end
        end,
    })

    local function preview(fromPos)
        local goal = pickGoal(fromPos)
        local cornerX = pickCornerX(goal, fromPos)
        local target = Vector3.new(cornerX, emfConfig.AimY, goal.z + goal.dir * GOAL_INSET)
        local delta = target - fromPos
        local D = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
        if D < 0.75 then
            return nil
        end
        local axis = Vector3.new(delta.X / D, 0, delta.Z / D)
        local right = Vector3.new(-axis.Z, 0, axis.X)
        local bend = signedBend()
        local arc = emfConfig.Arc or 0
        local g = {
            start = fromPos,
            target = target,
            right = right,
            bend = bend,
            arc = arc,
        }
        return {
            goal = goal.label,
            cornerX = cornerX,
            target = target,
            speed = cruiseSpeed(D),
            bend = bend,
            arc = arc,
            D = D,
            axis = axis,
            right = right,
            pathAt = function(s)
                return pathPoint(g, math.clamp(s, 0, 1))
            end,
        }
    end

    emfLog("aba EMF Futsal carregada (silent aim " .. tostring(emfConfig.Enabled) .. ")")

    return {
        active = true,
        config = emfConfig,
        preview = preview,
        stop = stopEMF,
        stopGuides = stopAllGuides,
    }
end)()
'''


PATCHES = [
    (
        "IS_EMF: detecta o universo do [EMF] Futsal (GameId/PlaceId)",
        "local IS_CBM = game.GameId == 5449948450\n",
        "local IS_CBM = game.GameId == 5449948450\n"
        "-- EMF: [EMF] Futsal (GameId 10774027564 / PlaceId 121477099199072) tem aba\n"
        "-- propria no Wyse, sem tocar no gate do CBM acima.\n"
        "local IS_EMF = game.GameId == 10774027564 or game.PlaceId == 121477099199072\n",
    ),
    (
        "EMF: Reach (Bigfoot) nasce desligado no [EMF] Futsal; CBM/outros continuam true",
        'ReachGroup:AddToggle("ReachMasterToggle", { Text = if IS_CBM then "Master Toggle (so visual no CBM)" else "Master Toggle", Default = true, Callback = function(p10_v1)',
        "-- EMF: no [EMF] Futsal o getBalls() tambem enxerga a bola EMF, entao o Reach\n"
        "-- (firetouchinterest) nasce desligado para nao forcar toque na bola sem pedir;\n"
        "-- no CBM e nos outros jogos o default continua true (not IS_EMF == true).\n"
        'ReachGroup:AddToggle("ReachMasterToggle", { Text = if IS_CBM then "Master Toggle (so visual no CBM)" else "Master Toggle", Default = not IS_EMF, Callback = function(p10_v1)',
    ),
    (
        "EMF: reachConfig.MasterToggle (dado real do loop) desligado no [EMF] Futsal",
        "visConfig = { MasterToggle = true }\n",
        "-- EMF: reachConfig.MasterToggle e o dado que o loop le (o Default do toggle so\n"
        "-- muda a caixinha); no [EMF] Futsal nasce false, no CBM/outros segue true.\n"
        "visConfig = { MasterToggle = not IS_EMF }\n",
    ),
    (
        "aba EMF Futsal criada entre Visuals e Settings, so em IS_EMF",
        'Tabs.Visuals = Window:AddTab("Visuals", "eye")\n'
        'Tabs.Config = Window:AddTab("Settings", "settings")\n',
        'Tabs.Visuals = Window:AddTab("Visuals", "eye")\n'
        'if IS_EMF then Tabs.EMF = Window:AddTab("EMF Futsal", "volleyball") end\n'
        'Tabs.Config = Window:AddTab("Settings", "settings")\n',
    ),
    (
        "modulo EMF (hook React + balistica + UI) logo apos a criacao das abas",
        'Tabs.Config = Window:AddTab("Settings", "settings")\n'
        'ReachGroup = Tabs.Reach:AddLeftGroupbox("Bigfoot")\n',
        'Tabs.Config = Window:AddTab("Settings", "settings")\n'
        + EMF_MODULE
        + 'ReachGroup = Tabs.Reach:AddLeftGroupbox("Bigfoot")\n',
    ),
    (
        "unload chama EMFModule.stop()",
        "        p16_v1(function()\n"
        "            stopBallCurve()\n"
        "            do return end\n"
        "        end)\n",
        "        p16_v1(function()\n"
        "            stopBallCurve()\n"
        "            do return end\n"
        "        end)\n"
        "        p16_v1(function()\n"
        "            EMFModule.stop()\n"
        "            do return end\n"
        "        end)\n",
    ),
    (
        "_G.Wyse expoe isEMF/emf",
        "_G.Wyse = { isCBM = IS_CBM, config = moveConfig,",
        "_G.Wyse = { isCBM = IS_CBM, isEMF = IS_EMF, emf = EMFModule, config = moveConfig,",
    ),
]


def main() -> int:
    raw = SRC.read_bytes().decode("utf-8")
    text = raw.replace("\r\n", "\n")
    for label, old, new in PATCHES:
        n = text.count(old)
        if n != 1:
            print(f"ABORT: '{label}' casou {n} vezes (esperado 1)")
            return 1
        text = text.replace(old, new, 1)
    out = text.replace("\n", "\r\n").encode("utf-8")
    DST.write_bytes(out)
    print(f"ok: {DST.name} {len(out)} bytes")
    return 0


if __name__ == "__main__":
    sys.exit(main())
