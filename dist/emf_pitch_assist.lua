-- emf_pitch_assist.lua
-- EMF Futsal ([EMF] Futsal) client-side shot assist.
-- Hooks ToolManagment.React, the single entry every Shoot-tool kick (Shoot, Volley,
-- Header, Bicycle, ...) calls right after it computed the kick. After the game's own
-- claim succeeds we rewrite the BodyVelocity it parented onto the ball so the shot
-- always heads into the opponent goal, optionally with extra power and curve.
--
-- Load (executor): loadstring(readfile("emf_pitch_assist.lua"), "=emf_pitch_assist")()

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local CONFIG = {
    silentAim = true,       -- redirect every qualifying shot into the opponent goal
    onlyShootTool = true,   -- only when the equipped tool is "Shoot" (Shoot/Volley/Header/...)
    launchAngleDeg = 14,    -- base arc; lower = flatter/faster, higher = lofted
    power = 1.0,            -- extra power multiplier (shortens flight time after the 0.3 s hold)
    maxSpeed = 240,         -- hard ceiling for launch speed (studs/s)
    corner = "auto",        -- "auto" | "low" | "high" | "center"
    aimY = 2.2,             -- ball-centre height at the goal line (goal opening is y 0..13.2)
    curve = 0,              -- lateral bend in studs at the goal line (banana shot that still hits)
    curveRight = true,
    verbose = true,
}
_G.EMFPitchAssist = { config = CONFIG }

-- Goal geometry measured live on the pitch (probe_emf6).
-- Posts: x 10.8 / 37.0, crossbar centre y 13.6 (0.8 thick), mouth planes z 167.0 / -178.9.
local GOALS = {
    away = { label = "away", x = 23.9, z = 167.0, zDir = 1 },
    home = { label = "home", x = 23.9, z = -178.9, zDir = -1 },
}
local CORNER_LOW, CORNER_HIGH, CENTER_X = 13.8, 34.0, 23.9
local HOLD = 0.3 -- game's React parents the shot BodyVelocity with Debris 0.3
local PITCH_MID_Z = (GOALS.away.z + GOALS.home.z) * 0.5

local function log(...)
    if CONFIG.verbose then
        print("[EMF-ASSIST]", ...)
    end
end

local function pickGoal(pos)
    local teamName = LocalPlayer.Team and LocalPlayer.Team.Name or ""
    if teamName:find("Home") then
        return GOALS.away
    end
    if teamName:find("Away") then
        return GOALS.home
    end
    local char = LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local z = hrp and hrp.Position.Z or pos.Z
    return if z > PITCH_MID_Z then GOALS.away else GOALS.home
end

local function pickCornerX(goal, ballPos)
    local mode = CONFIG.corner
    if mode == "low" then
        return CORNER_LOW
    elseif mode == "high" then
        return CORNER_HIGH
    elseif mode == "center" then
        return CENTER_X
    end
    -- auto: aim away from the nearest character sitting in the goal mouth; else far post
    local nearestX, nearestDist = nil, math.huge
    for _, pl in ipairs(Players:GetPlayers()) do
        if pl ~= LocalPlayer then
            local ch = pl.Character
            local hrp = ch and ch:FindFirstChild("HumanoidRootPart")
            if hrp then
                local pos = hrp.Position
                if math.abs(pos.Z - goal.z) <= 16 and pos.X > 2 and pos.X < 46 then
                    local d = math.abs(pos.X - goal.x)
                    if d < nearestDist then
                        nearestDist = d
                        nearestX = pos.X
                    end
                end
            end
        end
    end
    if nearestX then
        return if nearestX > goal.x then CORNER_LOW else CORNER_HIGH
    end
    return if ballPos.X < goal.x then CORNER_HIGH else CORNER_LOW
end

-- Trajectory model: 0.3 s held straight by the BodyVelocity (no gravity), then free
-- ballistic flight for `tau` under Workspace.Gravity, ending on `target`.
local function computeShot(p, target)
    local delta = target - p
    local dy = delta.Y
    local D = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
    if D < 0.75 then
        return nil
    end
    local u = Vector3.new(delta.X / D, 0, delta.Z / D)
    local right = Vector3.new(-u.Z, 0, u.X)
    local g = Workspace.Gravity

    local theta = math.rad(CONFIG.launchAngleDeg)
    if D * math.tan(theta) <= dy then
        -- target above the straight ray at that angle (close/lofted aim): lift the angle
        theta = math.atan(dy / D) + 0.08
    end
    local baseTau = math.sqrt(2 * (D * math.tan(theta) - dy) / g)
    local tau = baseTau / math.max(CONFIG.power, 0.05)
    if tau < 0.05 then
        tau = 0.05
    end
    local T = HOLD + tau

    local vh = D / T
    local vy = (dy + 0.5 * g * tau * tau) / T

    -- Curve: constant lateral acceleration over the free-flight phase only.
    -- The initial lateral component is offset so the banana still lands on target.
    local bend = CONFIG.curve
    if not CONFIG.curveRight then
        bend = -bend
    end
    local vlat = 0
    if bend ~= 0 and tau > 0.06 then
        vlat = -bend / T
    end

    local velocity = u * vh + right * vlat + Vector3.new(0, vy, 0)
    local speed = velocity.Magnitude
    if speed > CONFIG.maxSpeed then
        velocity = velocity * (CONFIG.maxSpeed / speed)
    end

    return {
        target = target,
        u = u,
        right = right,
        tau = tau,
        T = T,
        bend = bend,
        velocity = velocity,
    }
end

-- Rewrites the shot right after the game parented its BodyVelocity to the ball.
local function applyRedirect(ball, bodyVelocity)
    if not CONFIG.silentAim then
        return
    end

    if CONFIG.onlyShootTool then
        local ch = LocalPlayer.Character
        local tool = ch and ch:FindFirstChildOfClass("Tool")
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

    local balls = Workspace:FindFirstChild("Balls")
    if not balls or ball.Parent ~= balls then
        return
    end

    local p = ball.Position
    local goal = pickGoal(p)

    -- already at/behind the goal line (net or out of play): never redirect backwards
    if goal.zDir == 1 and p.Z > goal.z - 1.0 then
        return
    end
    if goal.zDir == -1 and p.Z < goal.z + 1.0 then
        return
    end

    local cornerX = pickCornerX(goal, p)
    local target = Vector3.new(cornerX, CONFIG.aimY, goal.z + goal.zDir * 1.2)
    local shot = computeShot(p, target)
    if not shot then
        return
    end

    -- Drop the game's own curve force so it cannot pull the shot off the goal.
    for _, child in ipairs(ball:GetChildren()) do
        if child:IsA("BodyForce") and child.Name == "BodyForce" then
            child:Destroy()
        end
    end

    -- React may have zeroed MaxForce.Y (grounded low shot); restore full authority.
    bodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
    bodyVelocity.Velocity = shot.velocity

    if shot.bend ~= 0 and shot.tau > 0.06 then
        local mass = ball.AssemblyMass
        if mass <= 0 then
            mass = ball:GetMass()
        end
        local accel = 2 * shot.bend / (shot.tau * shot.tau)
        local force = Instance.new("BodyForce")
        force.Name = "EMF_AssistCurve"
        force.Force = shot.right * (mass * accel)
        force.Parent = ball

        local conn
        conn = ball.Touched:Connect(function(hit)
            if
                hit.Name == "Post"
                or hit.Name == "Net"
                or hit.Name == "NetGuard"
                or hit.Name == "Wall"
                or hit.Name == "EMF_Piso"
            then
                if conn then
                    conn:Disconnect()
                    conn = nil
                end
                if force.Parent then
                    force:Destroy()
                end
            end
        end)
        task.delay(shot.T + 0.25, function()
            if conn then
                conn:Disconnect()
                conn = nil
            end
            if force.Parent then
                force:Destroy()
            end
        end)
    end

    log(
        string.format(
            "shot -> %s goal cornerX=%.1f speed=%.0f tau=%.2f bend=%.1f",
            goal.label,
            cornerX,
            shot.velocity.Magnitude,
            shot.tau,
            shot.bend
        )
    )
end

-- Diagnostic: compute the shot a given ball position would receive (no side effects).
-- Returns goal, cornerX, target, velocity, speed, tau, T.
function _G.EMFPitchAssist.preview(fromPos, cornerMode)
    local savedCorner = CONFIG.corner
    if cornerMode then
        CONFIG.corner = cornerMode
    end
    local goal = pickGoal(fromPos)
    local cornerX = pickCornerX(goal, fromPos)
    local target = Vector3.new(cornerX, CONFIG.aimY, goal.z + goal.zDir * 1.2)
    local shot = computeShot(fromPos, target)
    CONFIG.corner = savedCorner
    if not shot then
        return nil
    end
    return {
        goal = goal.label,
        cornerX = cornerX,
        target = target,
        velocity = shot.velocity,
        speed = shot.velocity.Magnitude,
        tau = shot.tau,
        T = shot.T,
        right = shot.right,
        bend = shot.bend,
    }
end

-- Hook the ToolManagment module table used by the Shoot tool scripts.
-- The Backpack (and therefore its ToolManagment ModuleScript) is recreated on every
-- respawn, so the installer polls for the current module table and wraps it once.
local function installHook(tm)
    local real = tm.__emf_real_react or tm.React
    if type(real) ~= "function" then
        return
    end
    tm.__emf_real_react = real
    tm.__emf_pitch_assist = true
    tm.React = function(ball, legName, bodyVelocity, ...)
        local res = real(ball, legName, bodyVelocity, ...)
        if
            res
            and typeof(ball) == "Instance"
            and ball:IsA("BasePart")
            and typeof(bodyVelocity) == "Instance"
            and bodyVelocity:IsA("BodyVelocity")
            and bodyVelocity.Parent == ball
        then
            local ok, err = pcall(applyRedirect, ball, bodyVelocity)
            if not ok then
                log("redirect error: " .. tostring(err))
            end
        end
        return res
    end
    log("hooked ToolManagment.React")
end

local function tryHook()
    local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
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

task.spawn(function()
    while true do
        local ok, res = pcall(tryHook)
        if not ok then
            log("hook poll error: " .. tostring(res))
        end
        task.wait(1)
    end
end)

-- Hotkeys
local POWER_STEPS = { 1.0, 1.25, 1.5, 1.75, 2.0 }
local CURVE_STEPS = { 0, 5, 10, 15, 20 }
local CORNER_STEPS = { "auto", "low", "high", "center" }
local function nextIn(list, cur)
    for i, v in ipairs(list) do
        if v == cur then
            return list[(i % #list) + 1]
        end
    end
    return list[1]
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if gameProcessed then
        return
    end
    local code = input.KeyCode
    if code == Enum.KeyCode.F5 then
        CONFIG.silentAim = not CONFIG.silentAim
        log("silentAim = " .. tostring(CONFIG.silentAim))
    elseif code == Enum.KeyCode.F6 then
        CONFIG.corner = nextIn(CORNER_STEPS, CONFIG.corner)
        log("corner = " .. CONFIG.corner)
    elseif code == Enum.KeyCode.F7 then
        CONFIG.power = nextIn(POWER_STEPS, CONFIG.power)
        log("power = " .. tostring(CONFIG.power))
    elseif code == Enum.KeyCode.F8 then
        CONFIG.curve = nextIn(CURVE_STEPS, CONFIG.curve)
        log("curve = " .. tostring(CONFIG.curve))
    elseif code == Enum.KeyCode.F9 then
        CONFIG.curveRight = not CONFIG.curveRight
        log("curveRight = " .. tostring(CONFIG.curveRight))
    end
end)

log("loaded (F5 aim, F6 corner, F7 power, F8 curve, F9 curve side)")
