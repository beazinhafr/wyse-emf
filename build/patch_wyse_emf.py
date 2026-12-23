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
-- claim do jogo, reescreve a BodyVelocity presa na bola para o gol adversario.
-- Balistica: 0.3 s de hold reto (o Debris do React) + voo livre com a gravidade
-- do workspace; a curva e uma BodyForce lateral (EMF_AssistCurve) calculada
-- para a bola ainda terminar dentro do gol.
local EMFModule = (function()
    if not IS_EMF then
        return { active = false, stop = function() end }
    end

    local emfConfig = {
        Enabled = true,
        OnlyShoot = true,
        Corner = "Auto",
        Angle = 14,
        AimY = 2.2,
        Power = 1.0,
        MaxSpeed = 240,
        Curve = 0,
        CurveRight = true,
        Verbose = true,
    }

    local emfPlayers = game:GetService("Players")
    local emfWorkspace = game:GetService("Workspace")
    local emfLP = emfPlayers.LocalPlayer

    -- Geometria medida no vivo: postes x 10.8 / 37.0, boca em z 167.0 / -178.9.
    local GOAL_AWAY = { label = "away", x = 23.9, z = 167.0, dir = 1 }
    local GOAL_HOME = { label = "home", x = 23.9, z = -178.9, dir = -1 }
    local CORNER_LOWX, CORNER_HIGHX, CORNER_MIDX = 13.8, 34.0, 23.9
    local HOLD = 0.3
    local MID_Z = (GOAL_AWAY.z + GOAL_HOME.z) * 0.5

    local function emfLog(...)
        if emfConfig.Verbose then
            print("[Wyse/EMF]", ...)
        end
    end

    local function pickGoal(fromPos)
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
        if z > MID_Z then
            return GOAL_AWAY
        end
        return GOAL_HOME
    end

    local function pickCornerX(goal, ballPos)
        local mode = emfConfig.Corner
        if mode == "Baixo" then
            return CORNER_LOWX
        elseif mode == "Alto" then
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

    local function computeShot(fromPos, target)
        local delta = target - fromPos
        local dy = delta.Y
        local D = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
        if D < 0.75 then
            return nil
        end
        local u = Vector3.new(delta.X / D, 0, delta.Z / D)
        local right = Vector3.new(-u.Z, 0, u.X)
        local g = emfWorkspace.Gravity

        local theta = math.rad(emfConfig.Angle)
        if D * math.tan(theta) <= dy then
            theta = math.atan(dy / D) + 0.08
        end
        local tau = math.sqrt(2 * (D * math.tan(theta) - dy) / g)
        tau = tau / math.max(emfConfig.Power, 0.05)
        if tau < 0.05 then
            tau = 0.05
        end
        local T = HOLD + tau
        local vh = D / T
        local vy = (dy + 0.5 * g * tau * tau) / T

        local bend = emfConfig.Curve
        if not emfConfig.CurveRight then
            bend = -bend
        end
        local vlat = 0
        if bend ~= 0 and tau > 0.06 then
            vlat = -bend / T
        end

        local velocity = u * vh + right * vlat + Vector3.new(0, vy, 0)
        local speed = velocity.Magnitude
        if speed > emfConfig.MaxSpeed then
            velocity = velocity * (emfConfig.MaxSpeed / speed)
        end
        return velocity, right, tau, T, bend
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
        if goal.dir == 1 and p.Z > goal.z - 1.0 then
            return
        end
        if goal.dir == -1 and p.Z < goal.z + 1.0 then
            return
        end

        local cornerX = pickCornerX(goal, p)
        local target = Vector3.new(cornerX, emfConfig.AimY, goal.z + goal.dir * 1.2)
        local velocity, right, tau, T, bend = computeShot(p, target)
        if not velocity then
            return
        end

        -- tira a BodyForce de curva do jogo para ela nao puxar o chute pra fora do gol
        for _, child in ipairs(ball:GetChildren()) do
            if child:IsA("BodyForce") and child.Name == "BodyForce" then
                child:Destroy()
            end
        end

        -- o React zera MaxForce.Y em chute baixo preso no chao; restaura autoridade total
        bodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
        bodyVelocity.Velocity = velocity

        if bend ~= 0 and tau > 0.06 then
            local mass = ball.AssemblyMass
            if mass <= 0 then
                mass = ball:GetMass()
            end
            local accel = 2 * bend / (tau * tau)
            local force = Instance.new("BodyForce")
            force.Name = "EMF_AssistCurve"
            force.Force = right * (mass * accel)
            force.Parent = ball
            local conn
            conn = ball.Touched:Connect(function(hit)
                if hit.Name == "Post" or hit.Name == "Net" or hit.Name == "NetGuard"
                    or hit.Name == "Wall" or hit.Name == "EMF_Piso" then
                    if conn then
                        conn:Disconnect()
                        conn = nil
                    end
                    if force.Parent then
                        force:Destroy()
                    end
                end
            end)
            task.delay(T + 0.25, function()
                if conn then
                    conn:Disconnect()
                    conn = nil
                end
                if force.Parent then
                    force:Destroy()
                end
            end)
        end

        emfLog(string.format(
            "shot -> gol %s cantoX=%.1f speed=%.0f tau=%.2f curva=%.1f",
            goal.label, cornerX, velocity.Magnitude, tau, bend
        ))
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
        local tm = lastTM
        if tm and tm.__emf_pitch_assist and type(tm.__emf_real_react) == "function" then
            tm.React = tm.__emf_real_react
            tm.__emf_pitch_assist = nil
            tm.__emf_real_react = nil
        end
        local balls = emfWorkspace:FindFirstChild("Balls")
        if balls then
            for _, b in ipairs(balls:GetChildren()) do
                local f = b:FindFirstChild("EMF_AssistCurve")
                if f then
                    f:Destroy()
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
        Tooltip = "Todo chute do Shoot/Volley/Header vai para o gol adversario",
        Callback = function(on)
            emfConfig.Enabled = on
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
        Tooltip = "Desligado: tambem redireciona Long/Pass/Pivot",
        Callback = function(on)
            emfConfig.OnlyShoot = on
            do return end
        end,
    })
    aimGroup:AddDropdown("EMFCornerDropdown", {
        Values = { "Auto", "Baixo", "Alto", "Centro" },
        Default = "Auto",
        Text = "Canto do gol",
        Callback = function(v)
            emfConfig.Corner = v
            do return end
        end,
    })
    aimGroup:AddSlider("EMFAngleSlider", {
        Text = "Angulo de lancamento (graus)",
        Default = 14,
        Min = 5,
        Max = 45,
        Rounding = 0,
        Tooltip = "Mais baixo = mais reto e rapido; mais alto = mais alto",
        Callback = function(v)
            emfConfig.Angle = v
            do return end
        end,
    })
    aimGroup:AddSlider("EMFAimYSlider", {
        Text = "Altura no gol (Y)",
        Default = 2.2,
        Min = 1.5,
        Max = 11,
        Rounding = 1,
        Callback = function(v)
            emfConfig.AimY = v
            do return end
        end,
    })

    local shotGroup = Tabs.EMF:AddRightGroupbox("EMF Power / Curve")
    shotGroup:AddSlider("EMFPowerSlider", {
        Text = "Potencia (Power)",
        Default = 1.0,
        Min = 0.5,
        Max = 3,
        Rounding = 2,
        Tooltip = "Acelera o chute (1.0 = normal)",
        Callback = function(v)
            emfConfig.Power = v
            do return end
        end,
    })
    shotGroup:AddSlider("EMFMaxSpeedSlider", {
        Text = "Velocidade max (studs/s)",
        Default = 240,
        Min = 60,
        Max = 400,
        Rounding = 0,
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
        Tooltip = "Desvio lateral no gol; a mira compensa pra bola ainda entrar",
        Callback = function(v)
            emfConfig.Curve = v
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
        local target = Vector3.new(cornerX, emfConfig.AimY, goal.z + goal.dir * 1.2)
        local velocity, right, tau, T, bend = computeShot(fromPos, target)
        if not velocity then
            return nil
        end
        return {
            goal = goal.label,
            cornerX = cornerX,
            target = target,
            velocity = velocity,
            speed = velocity.Magnitude,
            tau = tau,
            T = T,
            right = right,
            bend = bend,
        }
    end

    emfLog("aba EMF Futsal carregada (silent aim " .. tostring(emfConfig.Enabled) .. ")")

    return {
        active = true,
        config = emfConfig,
        preview = preview,
        stop = stopEMF,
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
