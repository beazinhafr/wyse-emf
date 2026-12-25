#!/usr/bin/env python3
"""Gera wyse_cbm.lua a partir de "script mps.txt" aplicando os ajustes feitos para o [CBM] HUB.

Todos os ajustes sao gateados por IS_CBM = (game.GameId == 5449948450): o universo do
"[CBM] HUB" (root 15765281593, subplace "Lance Principal" 107964643251232 e os demais
subplaces compartilham o mesmo GameId). Fora desse universo o script roda com o codigo
original: VirtualUser real, getBalls original, JumpPower original, loop original de
updateReachPart (firetouchinterest), predicao original, Auto Leg via ToolManagement, popup R/L visivel, etc.

Cada substituicao exige exatamente 1 ocorrencia no arquivo original; se algo nao casar,
aborta sem escrever nada.
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / "script mps.txt"
DST = ROOT / "wyse_cbm.lua"

# (rotulo, antigo, novo)
PATCHES = [
    (
        "IS_CBM: detecta o universo do [CBM] HUB pelo GameId",
        '-- Wyse + UI Sirocco (Luau)\nlocal __siroccoCache',
        '-- Wyse + UI Sirocco (Luau)\n'
        '-- CBM: os ajustes deste build (watchers do IntegrityController, Reach Ball, predicao,\n'
        '-- Auto Leg, popup R/L) so valem dentro do [CBM] HUB. GameId 5449948450 e o universo do\n'
        '-- HUB (root 15765281593, subplace "Lance Principal" 107964643251232 e os demais).\n'
        '-- Em qualquer outro jogo IS_CBM e false e o script roda exatamente como o original.\n'
        'local IS_CBM = game.GameId == 5449948450\n'
        'local __siroccoCache',
    ),
    (
        "VirtualUser (WatchedServices.VirtualUser = Crash) - stub so no CBM",
        'VirtualUser = game:GetService("VirtualUser")',
        '-- CBM: WatchedServices.VirtualUser = "Crash" no IntegrityController do HUB. GetService("VirtualUser")\n'
        '-- cria o servico; o poll de 2 s do IntegrityController acha, manda "Late" e chama Crash()\n'
        '-- (Clear + loop infinito). Stub inerte so no CBM; nos outros jogos e o VirtualUser real.\n'
        'VirtualUser = if IS_CBM then {\n'
        '        CaptureController = function() end,\n'
        '        ClickButton1 = function() end,\n'
        '        ClickButton2 = function() end,\n'
        '} else game:GetService("VirtualUser")\n',
    ),
    (
        "getBalls: so bolas reais no CBM (tag Ball, fora da zona de decoy)",
        '''getBalls = function()
        local result = {}
        if ballsFolder then
            for _, obj in ipairs(ballsFolder:GetChildren()) do
                if obj:IsA("BasePart") then table.insert(result, obj) end
            end
        else
            for obj in pairs(namedBalls) do table.insert(result, obj) end
        end
        return result
    end''',
        '''-- CBM: IntegrityController poe 16 bolas-decoy (TPS, MPS, ESA, MRS, PRS, AIFA, SAML, TCS,
-- EFL, FRM, VRF, VEF, VF, PCS, Ball, CBM) em 8000..8240, 80, 8000 e vigia Removed/Moved/Resized/
-- Changed/Child/Touched nelas. No CBM, filtra por tag "Ball" (que as decoys nao tem) e por regiao;
-- fora do CBM, getBalls e o original (toda BasePart da pasta / todo namedBall).
local CollectionService = game:GetService("CollectionService")
local function isRealBall(obj)
        if not obj:IsA("BasePart") then return false end
        if not CollectionService:HasTag(obj, "Ball") then return false end
        local pos = obj.Position
        if math.abs(pos.X) > 4000 or math.abs(pos.Z) > 4000 then return false end
        return true
end
getBalls = function()
        local result = {}
        if ballsFolder then
            for _, obj in ipairs(ballsFolder:GetChildren()) do
                if obj:IsA("BasePart") and (not IS_CBM or isRealBall(obj)) then table.insert(result, obj) end
            end
        else
            for obj in pairs(namedBalls) do
                if not IS_CBM or isRealBall(obj) then table.insert(result, obj) end
            end
        end
        return result
    end''',
    ),
    (
        "anti-AFK: sem VirtualUser so no CBM",
        '''        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
            do return end
        end)''',
        '''        -- CBM: anti-AFK sem VirtualUser; o servico e monitorado e nao pode ser criado.
        -- Fora do CBM mantem o anti-AFK original via VirtualUser.
        if not IS_CBM then
            pcall(function()
                VirtualUser:CaptureController()
                VirtualUser:ClickButton2(Vector2.new())
                do return end
            end)
        end''',
    ),
    (
        "RenderStepped: nao escrever JumpPower / UseJumpPower (so no CBM)",
        '''        p41_v3.JumpPower = moveConfig.jumpPower
        if p41_v3.UseJumpPower == false then
            p41_v3.UseJumpPower = true
        end''',
        '''        -- CBM: IntegrityController:CheckSpeed manda "Speed" quando WalkSpeed/JumpPower passa do
        -- baseline (StarterPlayer.CharacterWalkSpeed=19 / CharacterJumpPower=45). O original escrevia
        -- JumpPower=50 todo frame -> report no primeiro frame. No CBM nao escreve nem troca
        -- UseJumpPower; fora do CBM o comportamento original continua.
        if not IS_CBM then
            p41_v3.JumpPower = moveConfig.jumpPower
            if p41_v3.UseJumpPower == false then
                p41_v3.UseJumpPower = true
            end
        end''',
    ),
    (
        "reach: no CBM a hitbox fica so local (sem firetouchinterest); fora do CBM mantem o loop original",
        '''        part.Size = box
        part.CFrame = center
        if _G[busyKey] then
            return
        end
        _G[busyKey] = true
        task.spawn(function()
            pcall(function()
                local params = OverlapParams.new()''',
        '''        part.Size = box
        part.CFrame = center
        if IS_CBM then
                -- CBM: o servidor valida a reacao e bane Ownership fora do alcance real (ban
                -- "Code 505" observado com MechanicsModule:React a ~55 studs; Owner revertido
                -- pelo servidor). No CBM a hitbox e so local: sem firetouchinterest, Reach e
                -- Reach Ball viram visualizador/consulta. Fora do CBM o loop original segue igual.
                return
        end
        if _G[busyKey] then
            return
        end
        _G[busyKey] = true
        task.spawn(function()
            pcall(function()
                local params = OverlapParams.new()''',
    ),
    (
        "reach: gate de ferramenta - CBM le PlayerScripts.Tools; fora do CBM mantem o gate original",
        '''        p41_v5 = false
        for p41_v9, p41_v10 in ipairs({ "Shoot", "Kick", "Pass", "Long", "Tackle", "Dribble", "Save", "Clear", "GK" }) do
            if p41_v2:FindFirstChild(p41_v10) then
                p41_v5 = true
                do break end
            end
        end''',
        '''        p41_v5 = false
        if IS_CBM then
            -- CBM: as ferramentas ficam em PlayerScripts.Tools (Folders Shoot/Pass/Long/Tackle/Dribble),
            -- nunca como filho do Character; o gate antigo dava sempre false e o reach nunca ligava.
            -- No CBM so este gate roda; o loop por Character e o caminho original, fora do CBM.
            local toolsFolder = LocalPlayer:FindFirstChild("PlayerScripts")
            toolsFolder = toolsFolder and toolsFolder:FindFirstChild("Tools")
            p41_v5 = toolsFolder ~= nil and toolsFolder:FindFirstChild("Shoot") ~= nil
        else
            for p41_v9, p41_v10 in ipairs({ "Shoot", "Kick", "Pass", "Long", "Tackle", "Dribble", "Save", "Clear", "GK" }) do
                if p41_v2:FindFirstChild(p41_v10) then
                    p41_v5 = true
                    do break end
                end
            end
        end''',
    ),
    (
        "Ball Predict: nasce desligado em todo lugar (o CBM ligava no load) e o GoalMark do CBM nasce false",
        'ballPredictConfig = { Enabled = false, Color = ColPureWhite, Time = 2.5, Size = 1 }',
        '-- Load limpo: o preditor nao liga sozinho em jogo nenhum. O Goal Indicator (so CBM)\n'
        '-- existe como toggle mas nasce false.\n'
        'ballPredictConfig = if IS_CBM then { Enabled = false, Color = ColPureWhite, Time = 2.5, Size = 1, GoalMark = false } else { Enabled = false, Color = ColPureWhite, Time = 2.5, Size = 1 }',
    ),
    (
        "Ball Predict: gravidade efetiva + arrasto (so no CBM; fora do CBM, funcoes originais)",
        '''    -- gravidade efetiva: BodyForce (menos "Curve") altera a aceleracao da bola
    local function predGrav(b)
        for _, c in ipairs(b:GetChildren()) do
            if c:IsA("BodyForce") and c.Name ~= "Curve" then
                return workspace.Gravity - c.Force.Y / b:GetMass()
            end
        end
        return workspace.Gravity
    end
''',
        '''    -- CBM: gravidade efetiva = soma o Y de todo BodyForce/VectorForce ativo (menos "Curve"/"CurveForce").
    -- A bola do HUB tem um VectorForce "Gravity" (0, 530, 0) com massa 5.73: 196.2 - 530/5.73 = 103.65 u/s2,
    -- que e o BallGravity do perfil de som (103.7) e a queda medida ao vivo (-102.7). O original lia
    -- so o primeiro BodyForce (Stopper, Y=0) e previa com 196.2: a linha caia em metade do caminho.
    -- Fora do CBM executa o codigo original logo abaixo.
    local function predGrav(b)
        if IS_CBM then
            local mass = b:GetMass()
            if not mass or mass <= 1e-3 then return workspace.Gravity end
            local fy = 0
            for _, c in ipairs(b:GetChildren()) do
                if c.Name ~= "Curve" and c.Name ~= "CurveForce" then
                    if c:IsA("BodyForce") then
                        fy += c.Force.Y
                    elseif c:IsA("VectorForce") and c.Enabled and c.RelativeTo == Enum.ActuatorRelativeTo.World then
                        fy += c.Force.Y
                    end
                end
            end
            return workspace.Gravity - fy / mass
        end
        -- gravidade efetiva: BodyForce (menos "Curve") altera a aceleracao da bola
        for _, c in ipairs(b:GetChildren()) do
            if c:IsA("BodyForce") and c.Name ~= "Curve" then
                return workspace.Gravity - c.Force.Y / b:GetMass()
            end
        end
        return workspace.Gravity
    end

    -- CBM: arrasto horizontal do Stopper (BodyForce = -vHorizontal * 0.9): exp(-0.9/massa) por segundo.
    -- Medido ao vivo: 14.91 -> 14.01 u/s em 0.397 s = 0.157/s = 0.9 / 5.727.
    -- Fora do CBM devolve a constante PRED_DRAG original (o preditor nao muda).
    local function predDrag(b)
        if not IS_CBM then return PRED_DRAG end
        local mass = b:GetMass()
        return math.exp(-(0.9 / math.max(mass or 1, 0.05)) / 60)
    end
''',
    ),
    (
        "Ball Predict: guardar o arrasto por bola no tracker",
        '''                kick = v.Magnitude > 15 and now - PRED_DT or -9, spin = 0,
                g = predGrav(b), gat = now,
            }''',
        '''                kick = v.Magnitude > 15 and now - PRED_DT or -9, spin = 0,
                g = predGrav(b), drag = predDrag(b), gat = now,
            }''',
    ),
    (
        "Ball Predict: atualizar arrasto junto com a gravidade",
        '''        if now - s.gat > 0.5 then s.g, s.gat = predGrav(b), now end''',
        '''        if now - s.gat > 0.5 then s.g, s.drag, s.gat = predGrav(b), predDrag(b), now end''',
    ),
    (
        "Ball Predict: hold do LinearVelocity do CBM (fora do CBM mantem BodyVelocity original)",
        '''        local bv = b:FindFirstChildOfClass("BodyVelocity")
        if bv then
            local maxf, hv = bv.MaxForce, bv.Velocity
            local hvMag, vMag = hv.Magnitude, v.Magnitude
            -- so confia no BodyVelocity se ele empurra a bola no mesmo sentido em que ela realmente anda
            -- (BodyVelocity velho/desligado apontando para tras fazia o tracado prever "pra tras")
            local aligned = hvMag < 0.25 or vMag < 1 or hv:Dot(v) > 0
            if maxf.Magnitude > 1e-3 and aligned and not (hvMag < 0.25 and vMag > 3) then
                predBorn[bv] = predBorn[bv] or now
                local hold = math.max(PRED_HOLD - (now - predBorn[bv]), 0)
                if hold > 0 then predFl.hold, predFl.bv = hold, bv end
            end
        elseif age >= 0 and age < PRED_HOLD then''',
        '''        local bv
        if IS_CBM then
            -- CBM: o ApplyForces do HUB usa LinearVelocity (VectorVelocity + atributo Until).
            -- No CBM so existe este caminho; o BodyVelocity original fica no else, fora do CBM.
            bv = b:FindFirstChildOfClass("LinearVelocity")
            if bv then
                local maxf, hv = bv.MaxAxesForce, bv.VectorVelocity
                local hvMag, vMag = hv.Magnitude, v.Magnitude
                -- so confia no LinearVelocity se ele empurra a bola no mesmo sentido em que ela realmente anda
                local aligned = hvMag < 0.25 or vMag < 1 or hv:Dot(v) > 0
                -- ApplyForces prende a bola em VectorVelocity (XZ; Y com MaxAxesForce 0) ate o atributo Until
                local untilT = bv:GetAttribute("Until")
                local hold = untilT and math.min(untilT - now, 1) or 0
                if hold > 0 and aligned then predFl.hold, predFl.bv = hold, bv end
            end
        else
            bv = b:FindFirstChildOfClass("BodyVelocity")
            if bv then
                local maxf, hv = bv.MaxForce, bv.Velocity
                local hvMag, vMag = hv.Magnitude, v.Magnitude
                -- so confia no BodyVelocity se ele empurra a bola no mesmo sentido em que ela realmente anda
                -- (BodyVelocity velho/desligado apontando para tras fazia o tracado prever "pra tras")
                local aligned = hvMag < 0.25 or vMag < 1 or hv:Dot(v) > 0
                if maxf.Magnitude > 1e-3 and aligned and not (hvMag < 0.25 and vMag > 3) then
                    predBorn[bv] = predBorn[bv] or now
                    local hold = math.max(PRED_HOLD - (now - predBorn[bv]), 0)
                    if hold > 0 then predFl.hold, predFl.bv = hold, bv end
                end
            end
        end
        if not bv and age >= 0 and age < PRED_HOLD then''',
    ),
    (
        "Ball Predict: sim usa o arrasto da bola e nao arrasta o Y",
        '''        local dt, gv = PRED_DT, Vector3.new(0, s.g, 0)
        local hold, lat, fade, bv = predFl.hold, predFl.lat, predFl.fade, predFl.bv''',
        '''        local dt, gv, drag = PRED_DT, Vector3.new(0, s.g, 0), s.drag or PRED_DRAG
        local hold, lat, fade, bv = predFl.hold, predFl.lat, predFl.fade, predFl.bv''',
    ),
    (
        "Ball Predict: LinearVelocity usa MaxAxesForce/VectorVelocity na simulacao",
        '''        if bv then
            local f, mass = bv.MaxForce, b:GetMass()
            cap, hv = Vector3.new(math.abs(f.X), math.abs(f.Y), math.abs(f.Z)) / mass, bv.Velocity
        end''',
        '''        if bv then
            if IS_CBM then
                local f, vel0 = bv.MaxAxesForce, bv.VectorVelocity
                cap, hv = Vector3.new(math.abs(f.X), math.abs(f.Y), math.abs(f.Z)) / b:GetMass(), vel0
            else
                local f, mass = bv.MaxForce, b:GetMass()
                cap, hv = Vector3.new(math.abs(f.X), math.abs(f.Y), math.abs(f.Z)) / mass, bv.Velocity
            end
        end''',
    ),
    (
        "Ball Predict: drag so no horizontal",
        '''                    nv = Vector3.new(nv.X * PRED_DRAG, nv.Y, nv.Z * PRED_DRAG)''',
        '''                    nv = Vector3.new(nv.X * drag, nv.Y, nv.Z * drag)''',
    ),
    (
        "Ball Predict: UI - toggle Goal Indicator (so no CBM)",
        '''BallPredictGroup:AddSlider("BallPredictSize", { Text = "Predict Size", Default = 1, Min = 0.5, Max = 2, Rounding = 1, Callback = function(p_v)
        ballPredictConfig.Size = p_v
        do return end
    end })''',
        '''BallPredictGroup:AddSlider("BallPredictSize", { Text = "Predict Size", Default = 1, Min = 0.5, Max = 2, Rounding = 1, Callback = function(p_v)
        ballPredictConfig.Size = p_v
        do return end
    end })
if IS_CBM then
BallPredictGroup:AddToggle("GoalMarkToggle", { Text = "Goal Indicator", Default = false, Tooltip = "Bolinha no ponto onde a bola cruza a linha do gol (verde = entra, vermelho = nao entra)", Callback = function(p_on)
        ballPredictConfig.GoalMark = p_on
        do return end
    end })
end''',
    ),
    (
        "Ball Predict: predHidden tambem apaga o marcador de gol",
        '''    local function predHide()
        local fx = predFx
        if not fx.shown then return end
        fx.shown, fx.spot, fx.sig.n = false, nil, -1
        for _, p in ipairs(fx.tris) do p.Transparency = 1 end
        for _, p in ipairs(fx.hex) do p.Transparency = 1 end
    end''',
        '''    local function predHide()
        local fx = predFx
        if fx.goal then fx.goal.Transparency = 1 end
        if fx.goalTag then fx.goalTag.Visible = false end
        if not fx.shown then return end
        fx.shown, fx.spot, fx.sig.n = false, nil, -1
        for _, p in ipairs(fx.tris) do p.Transparency = 1 end
        for _, p in ipairs(fx.hex) do p.Transparency = 1 end
    end''',
    ),
    (
        "Ball Predict: indicador de gol (bolinha no ponto onde a bola cruza a linha)",
        '''            predPut(p, spin * (fx.rim[q] * r), spin * (fx.rim[q % 6 + 1] * r))
        end
    end

    local function predDraw(first, land, radius)
        local fx = predFx
        local pts = fx.pts
        fx.shown = true''',
        '''            predPut(p, spin * (fx.rim[q] * r), spin * (fx.rim[q % 6 + 1] * r))
        end
    end

    -- CBM: Indicador de gol: marca o ponto onde a linha prevista cruza o plano do gol. Usa as mesmas
    -- regras do GoalMouthCrossing do jogo (BallSoundsProfile): plano em |Z| = Goal.LineZ +
    -- Config.BallRadius, gol quando |X| < Goal.HalfWidth - Goal.PostRadius e Y < Goal.CrossbarY -
    -- Goal.PostRadius. Verde = entra; vermelho = sai (lado ou por cima). Sem cruzamento = some.
    -- So e chamado quando IS_CBM e ballPredictConfig.GoalMark (default false fora do CBM).
    local goalGeom = { ok = false, at = -math.huge, z = 349.7, halfW = 19.8, barY = 18.7, postR = 0.45, ballR = 1.2 }
    local function goalLoad(now)
        if goalGeom.ok or now - goalGeom.at < 3 then return end
        goalGeom.at = now
        local mods = game:GetService("ReplicatedStorage"):FindFirstChild("Modules")
        local prof = mods and mods:FindFirstChild("BallSoundsProfile")
        if not prof then return end
        local ok, t = pcall(require, prof)
        if ok and type(t) == "table" and type(t.Goal) == "table" then
            local g = t.Goal
            goalGeom.z = tonumber(g.LineZ) or goalGeom.z
            goalGeom.halfW = tonumber(g.HalfWidth) or goalGeom.halfW
            goalGeom.barY = tonumber(g.CrossbarY) or goalGeom.barY
            goalGeom.postR = tonumber(g.PostRadius) or goalGeom.postR
            if type(t.Config) == "table" then
                goalGeom.ballR = tonumber(t.Config.BallRadius) or goalGeom.ballR
            end
            goalGeom.ok = true
        end
    end

    local function predGoalPart()
        local fx = predFx
        if fx.goal and fx.goal.Parent then return fx.goal end
        local p = Instance.new("Part")
        p.Name, p.Material, p.Shape = "Wyse_GoalMark", Enum.Material.Neon, Enum.PartType.Ball
        p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
        p.Transparency = 1
        p.Parent = fx.folder
        local bg = Instance.new("BillboardGui")
        bg.Name = "Tag"
        bg.Size = UDim2.new(0, 80, 0, 24)
        bg.StudsOffsetWorldSpace = Vector3.new(0, 2.4, 0)
        bg.AlwaysOnTop = true
        bg.MaxDistance = 600
        local tl = Instance.new("TextLabel")
        tl.Name = "Text"
        tl.Size = UDim2.fromScale(1, 1)
        tl.BackgroundTransparency = 1
        tl.Font = Enum.Font.GothamBold
        tl.TextSize = 16
        tl.TextStrokeTransparency = 0.3
        tl.Text = ""
        tl.Visible = false
        tl.Parent = bg
        bg.Parent = p
        fx.goal, fx.goalTag = p, tl
        return p
    end

    local function predGoalMark(first, land, radius)
        local fx = predFx
        local function hideGoal()
            if fx.goal then fx.goal.Transparency = 1 end
            if fx.goalTag then fx.goalTag.Visible = false end
        end
        if not IS_CBM or not ballPredictConfig.GoalMark then
            hideGoal()
            return
        end
        local g = goalGeom
        goalLoad(os.clock())
        local plane = g.z + g.ballR
        local pts = fx.pts
        local cross = nil
        for i = first + 1, land do
            local a, b = pts[i - 1], pts[i]
            local az, bz = math.abs(a.Z), math.abs(b.Z)
            if az < plane and bz >= plane and a.Z * b.Z > 0 and bz > az then
                cross = a:Lerp(b, (plane - az) / (bz - az))
                break
            end
        end
        if not cross then
            hideGoal()
            return
        end
        local inside = math.abs(cross.X) < g.halfW - g.postR and cross.Y < g.barY - g.postR
        local col = inside and Color3.fromRGB(60, 255, 120) or Color3.fromRGB(255, 70, 70)
        local p = predGoalPart()
        local sz = 2.2 * ballPredictConfig.Size
        p.Size = Vector3.new(sz, sz, sz)
        p.Color = col
        p.Transparency = 0.05
        p.CFrame = CFrame.new(cross)
        local tag = fx.goalTag
        if tag then
            tag.Text = inside and "GOL" or "FORA"
            tag.TextColor3 = col
            tag.Visible = true
        end
    end

    local function predDraw(first, land, radius)
        local fx = predFx
        local pts = fx.pts
        fx.shown = true''',
    ),
    (
        "Ball Predict: chamar predGoalMark no fim do predDraw (so no CBM)",
        '''        predGround(CFrame.new(fx.spot) * CFrame.Angles(0, os.clock() * 0.6, 0), (1.86 + math.sin(os.clock() * 5) * 0.14) * size, col, fresh)
        workspace:BulkMoveTo(fx.bulkp, fx.bulkc, Enum.BulkMoveMode.FireCFrameChanged)''',
        '''        predGround(CFrame.new(fx.spot) * CFrame.Angles(0, os.clock() * 0.6, 0), (1.86 + math.sin(os.clock() * 5) * 0.14) * size, col, fresh)
        workspace:BulkMoveTo(fx.bulkp, fx.bulkc, Enum.BulkMoveMode.FireCFrameChanged)
        if IS_CBM then
            predGoalMark(first, land, radius)
        end''',
    ),
    (
        "Ball Predict: predEnsureFolder reseta o marcador de gol",
        '''        fx.shown, fx.spot, fx.at, fx.last, fx.lv, fx.ball, fx.bpos = false, nil, 0, 1, Vector3.zero, nil, nil''',
        '''        fx.shown, fx.spot, fx.at, fx.last, fx.lv, fx.ball, fx.bpos = false, nil, 0, 1, Vector3.zero, nil, nil
        fx.goal, fx.goalTag = nil, nil''',
    ),
    (
        "Ball Predict: predClearFx destroi o marcador de gol",
        '''    local function predClearFx()
        local fx = predFx
        for _, p in ipairs(fx.tris) do pcall(function() p:Destroy() end) end
        for _, p in ipairs(fx.hex) do pcall(function() p:Destroy() end) end''',
        '''    local function predClearFx()
        local fx = predFx
        for _, p in ipairs(fx.tris) do pcall(function() p:Destroy() end) end
        for _, p in ipairs(fx.hex) do pcall(function() p:Destroy() end) end
        if fx.goal then pcall(function() fx.goal:Destroy() end) end
        fx.goal, fx.goalTag = nil, nil''',
    ),
    (
        "Auto Leg: resolver o modulo do pe do CBM (so no CBM; fora do CBM segue ToolManagement original)",
        '''function AutoLeg.module()
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        local inst = bp and (bp:FindFirstChild("ToolManagement") or bp:FindFirstChild("ToolManagment"))
        if inst ~= AutoLeg.modInst then
            AutoLeg.modInst = inst
            AutoLeg.mod = nil
            if inst then
                local ok, m = pcall(require, inst)
                AutoLeg.mod = ok and m or nil
            end
        end
        return AutoLeg.mod
    end''',
        '''-- CBM: o pe fica no modulo cliente ReplicatedStorage.ClientModules.MechanicsModule (o mesmo
-- que as ferramentas leem em OnPress via GetFoot e que a tecla LegSwitch chama via SwitchFoot).
-- O ToolManagement da Backpack (jogo antigo) segue como fallback e e o unico caminho fora do CBM.
function AutoLeg.cbm()
        if not IS_CBM then return nil end
        local m = AutoLeg.cbmObj
        if m and AutoLeg.cbmInst and AutoLeg.cbmInst.Parent then return m end
        local now = os.clock()
        if now < (AutoLeg.cbmAt or 0) then return nil end
        AutoLeg.cbmAt = now + 2
        local cm = game:GetService("ReplicatedStorage"):FindFirstChild("ClientModules")
        local inst = cm and cm:FindFirstChild("MechanicsModule")
        AutoLeg.cbmInst, AutoLeg.cbmObj = inst, nil
        if inst then
            local ok, mod = pcall(require, inst)
            if ok and type(mod) == "table" and type(mod.SwitchFoot) == "function" then
                AutoLeg.cbmObj = mod
            end
        end
        return AutoLeg.cbmObj
    end
function AutoLeg.module()
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        local inst = bp and (bp:FindFirstChild("ToolManagement") or bp:FindFirstChild("ToolManagment"))
        if inst ~= AutoLeg.modInst then
            AutoLeg.modInst = inst
            AutoLeg.mod = nil
            if inst then
                local ok, m = pcall(require, inst)
                AutoLeg.mod = ok and m or nil
            end
        end
        return AutoLeg.mod
    end''',
    ),
    (
        "Auto Leg: step usa GetFoot/SwitchFoot do CBM so no CBM",
        '''function AutoLeg.step(ball, root)
        local t = AutoLeg.module()
        if not t then
            return "ToolManagement/ToolManagment não encontrado na Backpack"
        end''',
        '''function AutoLeg.step(ball, root)
        if IS_CBM then
            -- CBM: so o MechanicsModule do HUB; se ele faltar nao cai no ToolManagement original.
            local m = AutoLeg.cbm()
            if not m then
                return "MechanicsModule não encontrado"
            end
            if not ball then
                return "nenhuma bola encontrada (getBalls vazio)"
            end
            if type(m.GetDebounce) == "function" and m:GetDebounce() then
                return "movimento em andamento, não troco agora"
            end
            if m.HoldingBall or m.Diving or m.Catching or m.Ragdolling or m.GettingUp or m.Ankling then
                return "ação em andamento, não troco agora"
            end
            local d = (ball.Position - root.Position):Dot(root.CFrame.RightVector)
            if math.abs(d) < 0.25 then
                return "bola alinhada, sem troca"
            end
            local foot = (d > 0 and "R") or "L"
            local current = type(m.GetFoot) == "function" and m:GetFoot() or m.Foot
            if current == foot then
                return "pé já está em " .. foot
            end
            local now = os.clock()
            if now - AutoLeg.lastSwitch < 0.2 then
                return "aguardando o pé atualizar"
            end
            AutoLeg.lastSwitch = now
            m:SwitchFoot()
            local after = type(m.GetFoot) == "function" and m:GetFoot() or m.Foot
            if after ~= foot then
                -- SwitchFoot retorna cedo enquanto ha troca presa no t9 (GetDebounce). Escrevo o
                -- mesmo campo que GetFoot devolve e o atributo que HUD/ShiftLock leem, que e
                -- exatamente o que o SwitchFoot faz depois de alternar.
                m.Foot = foot
                pcall(function() LocalPlayer:SetAttribute("Foot", foot) end)
                after = type(m.GetFoot) == "function" and m:GetFoot() or m.Foot
            end
            if after ~= foot then
                return "não consegui trocar (continua em " .. tostring(after) .. ")"
            end
            return "troquei para " .. foot
        end
        local t = AutoLeg.module()
        if not t then
            return "ToolManagement/ToolManagment não encontrado na Backpack"
        end''',
    ),
    (
        "Auto Leg: confirmacao de troca nao aparece na tela so no CBM",
        '''        AutoLeg.lastMsg, AutoLeg.lastAt = msg, now
        print("[Wyse][AutoLeg] " .. msg)
        pcall(function()
            Library:Notify({ Title = "Auto Leg", Description = msg, Time = 4 })
        end)
    end''',
        '''        AutoLeg.lastMsg, AutoLeg.lastAt = msg, now
        print("[Wyse][AutoLeg] " .. msg)
        -- CBM: a confirmacao de troca nao aparece na tela; so os outros motivos viram aviso.
        -- Fora do CBM o aviso original continua para todo motivo.
        if IS_CBM and msg:sub(1, 12) == "troquei para" then
            return
        end
        pcall(function()
            Library:Notify({ Title = "Auto Leg", Description = msg, Time = 4 })
        end)
    end''',
    ),
    (
        "CBM: esconder o popup R/L do HudModule.ShowSwitch (so no CBM)",
        '''local AutoLegGroup = Tabs.Character:AddRightGroupbox("Auto Leg")''',
        '''-- CBM: cada troca de pe dispara HudModule.ShowSwitch, um "L"/"R" grande na tela
-- (PlayerGui.Main.SwitchFrame). O popup e escondido: ShowSwitch so mexe em TextTransparency e
-- UIScale dos filhos, nunca em Visible, entao nao aparece nem no switch manual.
-- Fora do CBM o popup segue o comportamento original do jogo.
local switchFrameHidden = nil
local function hideSwitchPopup()
        local pg = LocalPlayer:FindFirstChild("PlayerGui")
        local main = pg and pg:FindFirstChild("Main")
        local sf = main and main:FindFirstChild("SwitchFrame")
        if not sf or switchFrameHidden == sf then return end
        switchFrameHidden = sf
        for _, c in ipairs(sf:GetDescendants()) do
            if c:IsA("GuiObject") then c.Visible = false end
        end
        sf.Visible = false
end
if IS_CBM then
        pcall(hideSwitchPopup)
        task.spawn(function()
                while alive do
                        pcall(hideSwitchPopup)
                        task.wait(0.5)
                end
        end)
end
local AutoLegGroup = Tabs.Character:AddRightGroupbox("Auto Leg")''',
    ),
    (
        "Reach Ball: no CBM o alcance segue o Reach do corpo (getReachBox/getReachCenter)",
        '''        local c = ballReachConfig
        if c.MaxDist > 0 and (ball.Position - root.Position).Magnitude > c.MaxDist then
            return nil
        end
        local box = c.CustomSize and Vector3.new(c.SizeX, c.SizeY, c.SizeZ) or Vector3.new(c.Size, c.Size + 1, c.Size)
        return CFrame.new(ball.Position) * CFrame.new(c.OffsetX, c.OffsetY, c.OffsetZ), box''',
        '''        local c = ballReachConfig
        local box = c.CustomSize and Vector3.new(c.SizeX, c.SizeY, c.SizeZ) or Vector3.new(c.Size, c.Size + 1, c.Size)
        if IS_CBM then
                -- CBM: o Reach Ball usa o mesmo alcance do Reach do corpo (getReachBox/getReachCenter:
                -- Size, tamanho personalizado, Comp Reach, Infinite e offsets). Antes a caixa ficava
                -- centrada na bola, entao com MaxDist 0 (padrao) qualquer bola do mapa entrava; com
                -- o Reach pequeno a bola so e pega de perto. MaxDist > 0 continua como limite extra.
                local bodyBox = getReachBox(root.Position)
                local bodyCenter = getReachCenter(root)
                local half = bodyBox * 0.5
                local r = math.max(ball.Size.X, ball.Size.Y, ball.Size.Z) * 0.5
                local rel = bodyCenter:PointToObjectSpace(ball.Position)
                if math.abs(rel.X) > half.X + r or math.abs(rel.Y) > half.Y + r or math.abs(rel.Z) > half.Z + r then
                        return nil
                end
        end
        if c.MaxDist > 0 and (ball.Position - root.Position).Magnitude > c.MaxDist then
                return nil
        end
        return CFrame.new(ball.Position) * CFrame.new(c.OffsetX, c.OffsetY, c.OffsetZ), box''',
    ),
    (
        "Reach Ball: tooltip do MaxDist coerente com o limite do CBM",
        '(0 = sem limite)',
        '(0 = " .. (IS_CBM and "segue o Reach do corpo" or "sem limite") .. ")',
    ),
    (
        "Reach Ball: tooltip do Master Toggle no CBM",
        'BallReachGroup:AddToggle("BallReachToggle", { Text = "Master Toggle", Default = false, Tooltip = "Hitbox em cima da bola mais próxima (independente do Reach do corpo)", Callback = function(p_on)',
        'BallReachGroup:AddToggle("BallReachToggle", { Text = "Master Toggle", Default = false, Tooltip = if IS_CBM then "Hitbox na bola mais próxima; no CBM so ativa com a bola dentro do Reach do corpo (visual, sem toque)" else "Hitbox em cima da bola mais próxima (independente do Reach do corpo)", Callback = function(p_on)',
    ),
    (
        "Reach: rotulo do Master Toggle no CBM (so visual) e default false (nada liga no load)",
        'ReachGroup:AddToggle("ReachMasterToggle", { Text = "Master Toggle", Default = true, Callback = function(p10_v1)',
        '-- Load limpo: nenhum toggle nasce ligado. O Reach (firetouchinterest) comecava agindo\n'
        '-- sozinho porque este Master Toggle nascia true (o dado real, reachConfig.MasterToggle,\n'
        '-- tambem nasce false mais abaixo).\n'
        'ReachGroup:AddToggle("ReachMasterToggle", { Text = if IS_CBM then "Master Toggle (so visual no CBM)" else "Master Toggle", Default = false, Callback = function(p10_v1)',
    ),
    (
        "Reach: reachConfig.MasterToggle nasce false (dado real do loop, nao so a caixinha)",
        "visConfig = { MasterToggle = true }\n",
        "-- Load limpo: reachConfig.MasterToggle e o dado que o loop le (o Default do toggle so\n"
        "-- muda a caixinha); nasce false, igual ao toggle.\n"
        "visConfig = { MasterToggle = false }\n",
    ),
    (
        "Load limpo: Visualizer Pulse nasce false (dado e caixinha)",
        'visConfig = { Enabled = false, Color = ColMidGray, Transparency = 0.6, Style = "Contorno + Vidro", Pulse = true }',
        'visConfig = { Enabled = false, Color = ColMidGray, Transparency = 0.6, Style = "Contorno + Vidro", Pulse = false }',
    ),
    (
        "Load limpo: Ball Visualizer Pulse nasce false (dado e caixinha)",
        'local ballVisConfig = { Enabled = false, Color = ColMidGray, Transparency = 0.6, Style = "Contorno + Vidro", Pulse = true }',
        'local ballVisConfig = { Enabled = false, Color = ColMidGray, Transparency = 0.6, Style = "Contorno + Vidro", Pulse = false }',
    ),
    (
        "Load limpo: Ball Curve badge nasce false (dado e caixinha)",
        'ballCurveConfig = { Enabled = false, Badge = true }',
        'ballCurveConfig = { Enabled = false, Badge = false }',
    ),
    (
        "Load limpo: Auto Leg debug nasce false (dado e caixinha)",
        'local AutoLeg = { enabled = false, debug = true, conn = nil,',
        'local AutoLeg = { enabled = false, debug = false, conn = nil,',
    ),
    (
        "Load limpo: toggles de pulso/badge/avisos/cursor nascem false",
        'VisualizerGroup:AddToggle("VisualizerPulse", { Text = "Pulso suave", Default = true,',
        'VisualizerGroup:AddToggle("VisualizerPulse", { Text = "Pulso suave", Default = false,',
    ),
    (
        "Load limpo: Ball Visualizer Pulse toggle false",
        'BallVisGroup:AddToggle("BallVisualizerPulse", { Text = "Pulso suave", Default = true, Callback = function(p_on)',
        'BallVisGroup:AddToggle("BallVisualizerPulse", { Text = "Pulso suave", Default = false, Callback = function(p_on)',
    ),
    (
        "Load limpo: Ball Curve badge toggle false",
        'BallCurveGroup:AddToggle("BallCurveBadge", { Text = "Legenda na bola", Default = true, Callback = function(p_on)',
        'BallCurveGroup:AddToggle("BallCurveBadge", { Text = "Legenda na bola", Default = false, Callback = function(p_on)',
    ),
    (
        "Load limpo: Auto Leg avisos toggle false",
        'Default = true, Tooltip = "Mostra na tela o motivo de o Auto Leg trocar ou n',
        'Default = false, Tooltip = "Mostra na tela o motivo de o Auto Leg trocar ou n',
    ),
    (
        "Load limpo: Custom Cursor nasce false (Library, CreateWindow e toggle)",
        'ForceCheckbox = false, ShowToggleFrameInKeybinds = true, ShowCustomCursor = true, NotifySide = "Right",',
        'ForceCheckbox = false, ShowToggleFrameInKeybinds = true, ShowCustomCursor = false, NotifySide = "Right",',
    ),
    (
        "Load limpo: Custom Cursor false no CreateWindow",
        'Window = Library:CreateWindow({ Title = "Wyse", Footer = "By: cometzf", Icon = 101944297121165, NotifySide = "Right", ShowCustomCursor = true })',
        'Window = Library:CreateWindow({ Title = "Wyse", Footer = "By: cometzf", Icon = 101944297121165, NotifySide = "Right", ShowCustomCursor = false })',
    ),
    (
        "Load limpo: Custom Cursor toggle false",
        'MenuGroup:AddToggle("ShowCustomCursor", { Text = "Custom Cursor", Default = true, Callback = function(p1_v1)',
        'MenuGroup:AddToggle("ShowCustomCursor", { Text = "Custom Cursor", Default = false, Callback = function(p1_v1)',
    ),
    (
        "Reach: GROUP_DESC das abas Reach / Reach Ball no CBM",
        '    Bigfoot = "Reach settings", ["Reach Ball"] = "Hitbox on the ball",',
        '    Bigfoot = IS_CBM and "Reach settings (CBM: visual only, hits are server-checked)" or "Reach settings", ["Reach Ball"] = IS_CBM and "Ball hitbox inside body Reach (CBM: visual)" or "Hitbox on the ball",',
    ),
    (
        "Autoguard: tira a keybind (o toggle fica so na caixinha do menu)",
        'AutoguardToggle:AddKeyPicker("AutoguardKeybind", { Default = "LeftAlt", Text = "Toggle Key", SyncToggleState = true, Mode = "Toggle" })\n',
        '-- Autoguard: keybind removida (o LeftAlt disparava o toggle sem querer); liga/desliga\n'
        '-- so pela caixinha do menu.\n',
    ),
    (
        "Autoguard: no CBM para o MoveDirection quando a bola encosta no alvo",
        '''            if p7_1_v9.Magnitude < 0.05 then
                do return end
            end''',
        '''            if p7_1_v9.Magnitude < 0.05 then
                -- CBM: Move() nao guarda alvo; zera a direcao antes de retornar para o char nao continuar.
                if IS_CBM then
                    p7_1_v4:Move(Vector3.zero)
                end
                do return end
            end''',
    ),
    (
        "Autoguard: no CBM Move(dir, false) no lugar de MoveTo (animacao de andar)",
        '''            if p7_1_v13.Magnitude > autoguardConfig.deadZone then
                p7_1_v4:MoveTo(p7_1_v3.Position + p7_1_v13)
            else
                p7_1_v4:Move(Vector3.zero)
            end''',
        '''            if p7_1_v13.Magnitude > autoguardConfig.deadZone then
                if IS_CBM then
                    -- CBM: MoveTo grava WalkToPoint (vigiado por IntegrityController.WatchedMoves.Walk) e
                    -- nao preenche Humanoid.MoveDirection; o AnimateModule do HUB so toca walk no
                    -- Humanoid.Running quando MoveDirection.Magnitude > 0.01, entao o char deslizava
                    -- em idle. Move(dir) anda igual e dispara a animacao de andar.
                    p7_1_v4:Move(p7_1_v13.Unit, false)
                else
                    p7_1_v4:MoveTo(p7_1_v3.Position + p7_1_v13)
                end
            else
                p7_1_v4:Move(Vector3.zero)
            end''',
    ),
    (
        "debug: expor reach/ballReach no _G.Wyse",
        '_G.Wyse = { config = moveConfig, smooth = autoguardConfig, boosters = boosterState, setFrameUnlock = setFrameUnlock, unload = function()',
        '_G.Wyse = { isCBM = IS_CBM, config = moveConfig, smooth = autoguardConfig, boosters = boosterState, reach = reachConfig, ballReach = ballReachConfig, setFrameUnlock = setFrameUnlock, unload = function()',
    ),
]


def main() -> int:
    text = SRC.read_bytes().decode("utf-8")
    crlf = "\r\n" in text
    if crlf:
        text = text.replace("\r\n", "\n")

    for label, old, new in PATCHES:
        count = text.count(old)
        if count != 1:
            print(f"ABORT: '{label}' casou {count} vezes (esperado 1)", file=sys.stderr)
            return 1
        text = text.replace(old, new, 1)
        print(f"ok  {label}")

    out = text.replace("\n", "\r\n") if crlf else text
    DST.write_bytes(out.encode("utf-8"))
    print(f"escrito {DST} ({len(out)} bytes, linha {len(text.splitlines())})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
