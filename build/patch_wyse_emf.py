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
        Verbose = true,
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
        -- passou do plano do alvo (ja dentro/atras da linha) ou chegou colado nele
        if g.goal.dir * (pos.Z - target.Z) >= 0 or dist <= 1.3 then
            stopGuide(g, "chegou no alvo")
            return
        end
        if os.clock() - g.started > MAX_FLIGHT then
            stopGuide(g, "timeout")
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
            started = os.clock(),
            done = false,
        }
        guides[ball] = g

        -- primeiro empurrao ja na direcao do ponto a frente na curva
        local lead = math.clamp((cruise * 0.05) / D, 0.02, 0.15)
        local aim = pathPoint(g, lead)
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
            "chute teleguiado -> gol %s cantoX=%.1f speed=%.0f curva=%.1f D=%.0f alvo=(%.1f, %.1f, %.1f)",
            goal.label, cornerX, cruise, bend, D, target.X, target.Y, target.Z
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

    local function stopEMF()
        stopAllGuides("unload")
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
        'ReachGroup:AddToggle("ReachMasterToggle", { Text = "Master Toggle", Default = true, Callback = function(p10_v1)',
        "-- EMF: no [EMF] Futsal o getBalls() tambem enxerga a bola EMF, entao o Reach\n"
        "-- (firetouchinterest) nasce desligado para nao forcar toque na bola sem pedir;\n"
        "-- no CBM e nos outros jogos o default continua true (not IS_EMF == true).\n"
        'ReachGroup:AddToggle("ReachMasterToggle", { Text = "Master Toggle", Default = not IS_EMF, Callback = function(p10_v1)',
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
