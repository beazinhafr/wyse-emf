-- emf_pitch_assist.lua
-- EMF Futsal ([EMF] Futsal) standalone guided shot assist (the Wyse menu has the
-- same logic in its "EMF Futsal" tab). Hooks ToolManagment.React and, after the
-- game's own claim succeeds, replaces React's 0.3 s BodyVelocity and the game's
-- BodyForce curve with a guided BodyVelocity ("EMF_AssistGuide") re-steered every
-- Heartbeat along a sine-bent path that ends on the chosen goal.
--
-- Load (executor): loadstring(readfile("emf_pitch_assist.lua"), "=emf_pitch_assist")()
-- Hotkeys: F4 trajectory (normal/slingshot/boomerang/helice/zigzag/pulos),
-- F5 aim on/off, F6 corner (side X), F7 power, F8 curve, F9 curve side,
-- F10 goal, F11 arc (mid-flight lift).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UserInputService = game:GetService("UserInputService")

local LocalPlayer = Players.LocalPlayer

local CONFIG = {
    silentAim = true,     -- redirect every qualifying shot into the selected goal
    onlyShootTool = true, -- only when the equipped tool is "Shoot" (Shoot/Volley/Header/...)
    goal = "auto",        -- "auto" | "away" | "home"  (away = mouth at +Z, home = mouth at -Z)
    corner = "auto",      -- "auto" | "x13.8" | "x34.0" | "center" (goal side on X)
    aimY = 5.0,           -- ball-centre height in the goal plane (2.2 = grounder, 9-11 = high)
    arc = 0,              -- extra height at mid-flight (studs): rises then dips onto target
    power = 1.0,          -- multiplies the base cruise speed (120 studs/s)
    maxSpeed = 200,       -- cruise speed ceiling (studs/s)
    curve = 0,            -- max lateral offset at mid-flight (studs)
    curveRight = true,
    trajectory = "normal", -- "normal" | "slingshot" | "boomerang" | "helice" | "zigue-zague" | "pulos"
    verbose = true,
}
_G.EMFPitchAssist = { config = CONFIG }

-- Goal geometry measured live on the pitch (probe_emf6).
-- Posts: x 10.8 / 37.0, crossbar centre y 13.6 (0.8 thick), mouth planes z 167.0 / -178.9.
local GOALS = {
    away = { label = "away", x = 23.9, z = 167.0, dir = 1 },
    home = { label = "home", x = 23.9, z = -178.9, dir = -1 },
}
local CORNER_LOW, CORNER_HIGH, CENTER_X = 13.8, 34.0, 23.9
local PITCH_MID_Z = (GOALS.away.z + GOALS.home.z) * 0.5
local BASE_SPEED = 120
local GOAL_INSET = 1.2
local MAX_FLIGHT = 6
local MOVER_NAME = "EMF_AssistGuide"
local TRAJ_LIST = { "normal", "slingshot", "boomerang", "helice", "zigue-zague", "pulos" }
local TRAJ_LABEL = {
    normal = "Normal",
    slingshot = "Slingshot",
    boomerang = "Boomerang",
    helice = "Helice",
    ["zigue-zague"] = "Zigue-zague",
    pulos = "Pulos",
}

local function log(...)
    if CONFIG.verbose then
        print("[EMF-ASSIST]", ...)
    end
end

local function pickGoal(pos)
    local mode = tostring(CONFIG.goal or "auto")
    if mode == "away" then
        return GOALS.away
    elseif mode == "home" then
        return GOALS.home
    end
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
    if mode == "x13.8" or mode == "low" then
        return CORNER_LOW
    elseif mode == "x34.0" or mode == "high" then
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

local function cruiseSpeed(D)
    local speed = BASE_SPEED * CONFIG.power
    if speed ~= speed then
        speed = BASE_SPEED
    end
    speed = math.clamp(speed, 35, CONFIG.maxSpeed)
    if D < 30 then
        speed = math.min(speed, math.max(40, D / 0.22))
    end
    return speed
end

local function signedBend()
    local bend = CONFIG.curve
    if not CONFIG.curveRight then
        bend = -bend
    end
    return bend
end

-- Point on the path at progress s (0 = start, 1 = target): straight line plus a
-- sine arc whose lateral offset is 0 at both ends and `bend` at mid-flight.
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

-- Catmull-Rom through the control points (duplicated ends).
local function catmull(pts, u)
    local n = #pts
    if n < 2 then
        return pts[1] or Vector3.new(0, 0, 0)
    end
    local f = math.clamp(u, 0, 1) * (n - 1)
    local i = math.min(math.floor(f) + 1, n - 1)
    -- t is relative to segment i after the clamp (at u = 1, i = n - 1 and t = 1)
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

-- Field point: absolute X, given Y, Z `backDist` studs back from the target
-- (field side), clamped so it stays on the pitch and out of the goal.
local function fieldPoint(target, axis, backDist, x, y)
    local z = target.Z - axis.Z * backDist
    return Vector3.new(math.clamp(x, -78, 128), y, math.clamp(z, -170, 158))
end

-- Trick modes: P(u), u in [0,1], from start to target.
local function buildTrickPath(mode, start, target, right, axis, D, bend, arc, speed)
    local sY, tY = start.Y, target.Y
    local function lift(u)
        return if arc ~= 0 then arc * math.sin(math.pi * u) else 0
    end
    if mode == "slingshot" then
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
    elseif mode == "boomerang" then
        -- kicks backwards while climbing almost to the roof (measured live:
        -- trusses at y ~68, beams at y ~75, roof at y ~82) and then comes
        -- back full speed into the chosen goal; apex 66 keeps the ball top
        -- about 1 stud under the trusses without touching them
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
    elseif mode == "helice" then
        -- radius follows speed: at 600 studs/s the ball moves ~10 studs per
        -- frame and a radius-6 helix would turn into a polygon
        local radius = math.max(6, (speed / 60) * 2.2)
        local rise = math.min(radius, 12)
        return function(u)
            local base = start:Lerp(target, u)
            local ang = 2 * math.pi * 3 * u
            local p = base + right * (radius * math.sin(ang))
            return p + Vector3.new(0, rise * (1 - math.cos(ang)) + lift(u), 0)
        end
    elseif mode == "zigue-zague" then
        return function(u)
            local base = start:Lerp(target, u)
            local p = base + right * (14 * math.sin(4 * math.pi * u))
            return p + Vector3.new(0, lift(u), 0)
        end
    elseif mode == "pulos" then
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

-- Index of the sampled path point nearest the ball (full scan: 193 points per
-- Heartbeat is cheap and does not desync when the ball cuts a corner).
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
    log("guide end (" .. tostring(why) .. ")")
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
    if not CONFIG.silentAim then
        stopGuide(g, "silent off")
        return
    end
    local ball = g.ball
    if ball.Parent ~= g.balls or ball.Anchored or ball:FindFirstChild("wrld") then
        stopGuide(g, "ball control lost")
        return
    end
    local pos = ball.Position
    local target = g.target
    local dist = (target - pos).Magnitude
    local elapsed = os.clock() - g.started
    local idx
    local progress = 0
    if g.trick then
        idx = closestOnPath(g.pts, pos)
        progress = g.lens[idx] / g.total
    end
    -- trick modes only count the goal plane after 85% of the curve
    if dist <= 1.3 or (g.goal.dir * (pos.Z - target.Z) >= 0 and (not g.trick or progress >= 0.85)) then
        stopGuide(g, "reached target")
        return
    end
    if elapsed > (g.maxFlight or MAX_FLIGHT) then
        stopGuide(g, "timeout")
        return
    end

    if g.trick then
        -- chase the point on the curve ~1 frame ahead (lookahead proportional
        -- to the per-frame travel at 60 Hz)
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
    -- constant cruise all the way: no braking on the final stretch, the ball
    -- enters at full speed (sniper-bullet); the guide stops on the goal plane,
    -- on Post/Net/Wall touch, on lost ball control, or after MAX_FLIGHT
    g.mover.Velocity = dir * g.speed
end

local function startGuide(ball, bodyVelocity, goal, cornerX)
    local old = guides[ball]
    if old then
        stopGuide(old, "new shot")
    end
    local p = ball.Position
    local target = Vector3.new(cornerX, CONFIG.aimY, goal.z + goal.dir * GOAL_INSET)
    local delta = target - p
    local D = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
    if D < 0.75 then
        return false
    end
    local axis = Vector3.new(delta.X / D, 0, delta.Z / D)
    local right = Vector3.new(-axis.Z, 0, axis.X)
    local bend = signedBend()
    local arc = CONFIG.arc or 0
    local cruise = cruiseSpeed(D)
    local traj = tostring(CONFIG.trajectory or "normal"):lower()
    if traj == "normal" then
        traj = "normal"
    end
    local trick = traj ~= "normal"
    local pts, lens, total
    if trick then
        local okPath, fn = pcall(buildTrickPath, traj, p, target, right, axis, D, bend, arc, cruise)
        if okPath and type(fn) == "function" then
            pts, lens = samplePath(fn, 193)
            total = lens[#lens]
        end
        if not total or total < 1 then
            trick = false
            traj = "normal"
        end
    end

    -- Drop React's 0.3 s BodyVelocity and the game's curve BodyForce.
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
        kicker = LocalPlayer.Character,
        trick = trick,
        pts = pts,
        lens = lens,
        total = total,
        maxFlight = if trick then math.clamp((total / cruise) * 2 + 1.0, 6, 14) else MAX_FLIGHT,
        started = os.clock(),
        done = false,
    }
    guides[ball] = g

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

    g.conn = RunService.Heartbeat:Connect(function()
        local ok, err = pcall(stepGuide, g)
        if not ok then
            log("guide error: " .. tostring(err))
            stopGuide(g, "error")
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
        if model == g.kicker or model == LocalPlayer.Character then
            return
        end
        if os.clock() - g.started < 0.12 then
            return
        end
        stopGuide(g, "player")
    end)

    log(string.format(
        "shot [%s] -> %s goal cornerX=%.1f speed=%.0f bend=%.1f D=%.0f target=(%.1f, %.1f, %.1f)",
        tostring(TRAJ_LABEL[traj] or traj), goal.label, cornerX, cruise, bend, D, target.X, target.Y, target.Z
    ))
    return true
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
    -- already at/behind the selected goal line: never pull the ball backwards
    if goal.dir == 1 and p.Z > goal.z - 1.0 then
        return
    end
    if goal.dir == -1 and p.Z < goal.z + 1.0 then
        return
    end
    local cornerX = pickCornerX(goal, p)
    local ok, res = pcall(startGuide, ball, bodyVelocity, goal, cornerX)
    if not ok then
        log("shot error: " .. tostring(res))
    end
end

-- Diagnostic: compute the guided path a ball at `fromPos` would get (no side effects).
function _G.EMFPitchAssist.preview(fromPos)
    local goal = pickGoal(fromPos)
    local cornerX = pickCornerX(goal, fromPos)
    local target = Vector3.new(cornerX, CONFIG.aimY, goal.z + goal.dir * GOAL_INSET)
    local delta = target - fromPos
    local D = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
    if D < 0.75 then
        return nil
    end
    local axis = Vector3.new(delta.X / D, 0, delta.Z / D)
    local right = Vector3.new(-axis.Z, 0, axis.X)
    local bend = signedBend()
    local arc = CONFIG.arc or 0
    local g = { start = fromPos, target = target, right = right, bend = bend, arc = arc }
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

-- Hook the ToolManagment module table used by the Shoot tool scripts.
-- The Backpack (and therefore its ToolManagment ModuleScript) is recreated on every
-- respawn, so the installer polls for the current module table and wraps it once.
local hooked = setmetatable({}, { __mode = "k" })
local active = true

local function installHook(tm)
    if hooked[tm] then
        return
    end
    local real = tm.__emf_real_react or tm.React
    if type(real) ~= "function" then
        return
    end
    hooked[tm] = true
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
    while active do
        local ok, res = pcall(tryHook)
        if not ok then
            log("hook poll error: " .. tostring(res))
        end
        task.wait(1)
    end
end)

local function stop()
    active = false
    stopAllGuides("stop")
end

_G.EMFPitchAssist.stopGuides = stopAllGuides
_G.EMFPitchAssist.stop = stop

-- Hotkeys
local POWER_STEPS = { 1.0, 1.25, 1.5, 1.75, 2.0, 2.5, 3.0, 4.0, 5.0 }
local CURVE_STEPS = { 0, 5, 10, 15, 20 }
local CORNER_STEPS = { "auto", "x13.8", "x34.0", "center" }
local GOAL_STEPS = { "auto", "away", "home" }
local ARC_STEPS = { 0, 2, 4, 6, 8 }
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
    if code == Enum.KeyCode.F4 then
        CONFIG.trajectory = nextIn(TRAJ_LIST, tostring(CONFIG.trajectory or "normal"):lower())
        log("trajectory = " .. tostring(TRAJ_LABEL[CONFIG.trajectory] or CONFIG.trajectory))
    elseif code == Enum.KeyCode.F5 then
        CONFIG.silentAim = not CONFIG.silentAim
        if not CONFIG.silentAim then
            stopAllGuides("silent off")
        end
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
    elseif code == Enum.KeyCode.F10 then
        CONFIG.goal = nextIn(GOAL_STEPS, CONFIG.goal)
        log("goal = " .. CONFIG.goal)
    elseif code == Enum.KeyCode.F11 then
        CONFIG.arc = nextIn(ARC_STEPS, CONFIG.arc)
        log("arc = " .. tostring(CONFIG.arc))
    end
end)

log("loaded guided (F4 trajectory, F5 aim, F6 corner, F7 power, F8 curve, F9 curve side, F10 goal, F11 arc)")
