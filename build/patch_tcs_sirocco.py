#!/usr/bin/env python3
"""Gera wyse_tcs.lua: script standalone do TCS com UI nativa do Sirocco.

Jogo: GameId 4743794878 / PlaceId 17028263624.
Estrutura do arquivo:
  1. limpeza de instancia anterior (_G.TCS / _G.Wyse.isTCS)
  2. lib Sirocco embutida (linhas 2..3145 de "script mps.txt", wrapper __loadSirocco)
  3. modulo TCS: motor do vea hub tcs (build/tcs_engine.txt, sem o json do vea)
     + UI nativa Sirocco (abas Bola, Auto, GK, Silent Aim, Misc, Configs)
     + Ball ESP / Ball Trail portados do script EMF
  4. retorna o modulo e expoe em _G.TCS / getgenv().TCS

Cada transformacao no motor exige exatamente 1 ocorrencia; se algo nao casar,
aborta sem escrever nada.
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / "script mps.txt"          # linha 1 = header; 2..3145 = lib Sirocco
ENGINE = ROOT / "tcs_engine.txt"
DST = ROOT / "wyse_tcs.lua"
DIST = ROOT.parent / "dist" / "wyse_tcs.lua"

SIROCCO_FIRST = 2
SIROCCO_LAST = 3145

HEADER = """-- TCS standalone - UI nativa Sirocco + motor do vea hub tcs (Luau)
-- Jogo novo: GameId 4743794878 / PlaceId 17028263624 (Servidor Privado / guigoals).
-- Sem Wyse base e sem aba: a janela e so do TCS (abas Bola, Auto, GK, Silent Aim,
-- Misc e Configs). Abas extras portadas do script EMF: Ball ESP e Ball Trail.
-- Lib Sirocco = linhas 2..3145 de build/script mps.txt; motor = build/tcs_engine.txt
-- (linhas 3..2306 de "vea hub tcs.txt", sem WindUI, sem painel de keybinds e sem icone).
-- Reexecutar mata a instancia anterior (TCS.stop e _G.Wyse.isTCS.unload).
do
\tlocal env = (getgenv and getgenv()) or _G
\tfor _, key in ipairs({ "TCS", "Wyse" }) do
\t\tlocal t = env[key] or _G[key]
\t\tif type(t) == "table" then
\t\t\tif key == "TCS" and type(t.stop) == "function" then
\t\t\t\tpcall(t.stop)
\t\t\telseif key == "Wyse" and t.isTCS and type(t.unload) == "function" then
\t\t\t\tpcall(t.unload)
\t\t\tend
\t\tend
\tend
end
"""

UI = r'''
\t-- === UI nativa Sirocco ======================================================
\tdo
\t\tlocal win = Sirocco.new({
\t\t\tname = "tcs",
\t\t\taccentFrom = 4,
\t\t\tmenuKey = Enum.KeyCode.Insert,
\t\t\tinterfaceName = "Settings",
\t\t})
\t\ttcsNotify = function(msg) pcall(function() win:Notify(msg) end) end

\t\t-- defaults que no vea hub vinham da UI WindUI (aqui nascem nos controles)
\t\tmd.r.sz = md.r.sz or 10
\t\tmd.b.sz = md.b.sz or 10
\t\tmd.g.cr = md.g.cr or 7
\t\tmd.r.c = Color3.new(1, 1, 1)
\t\tmd.b.c = Color3.new(1, 1, 1)
\t\tmd.f.joy = false

\t\tlocal refs = {}
\t\tlocal function track(name, ctrl)
\t\t\trefs[name] = ctrl
\t\t\treturn ctrl
\t\tend

\t\t-- ---------- visuais da bola (Ball ESP / Ball Trail, portados do EMF) ----------
\t\t-- o jogo remove Highlight filho direto da bola; por isso o Highlight mora numa pasta da camera com Adornee = bola
\t\tlocal esp = { on = false, fill = Color3.new(1, 1, 1), fa = 0.5, outline = Color3.fromRGB(200, 200, 200), oa = 1, items = {}, folder = nil }
\t\t-- o jogo destroi Attachment filho da bola; o Trail fica num Part-ancora nosso (pasta da camera) que segue a bola
\t\tlocal trl = { on = false, color = Color3.new(1, 1, 1), life = 0.5, items = {}, folder = nil }
\t\tlocal visCon
\t\tlocal function ballList()
\t\t\tlocal out = {}
\t\t\tfor b in bls do
\t\t\t\tif b.Parent and isb(b) then out[#out + 1] = b end
\t\t\tend
\t\t\treturn out
\t\tend
\t\tlocal function trlFolder()
\t\t\tlocal cam = ws.CurrentCamera
\t\t\tif trl.folder and trl.folder.Parent == cam then return trl.folder end
\t\t\tif trl.folder then pcall(function() trl.folder:Destroy() end) end
\t\t\tlocal f = Instance.new("Folder")
\t\t\tf.Name = rnd()
\t\t\tf.Parent = cam
\t\t\ttrl.folder = f
\t\t\treturn f
\t\tend
\t\tlocal function trailRemove(b)
\t\t\tlocal it = trl.items[b]
\t\t\tif not it then return end
\t\t\tpcall(function() it.trail:Destroy() end)
\t\t\tpcall(function() it.a0:Destroy() end)
\t\t\tpcall(function() it.a1:Destroy() end)
\t\t\tpcall(function() it.part:Destroy() end)
\t\t\ttrl.items[b] = nil
\t\tend
\t\tlocal function trailAdd(b)
\t\t\tif trl.items[b] then return end
\t\t\tlocal ap = Instance.new("Part")
\t\t\tap.Name = rnd()
\t\t\tap.Anchored, ap.CanCollide, ap.CanTouch, ap.CanQuery, ap.CastShadow, ap.Massless = true, false, false, false, false, true
\t\t\tap.Transparency = 1
\t\t\tap.Size = Vector3.new(0.01, 0.01, 0.01)
\t\t\tap.CFrame = b.CFrame
\t\t\tap.Parent = trlFolder()
\t\t\tlocal a0 = Instance.new("Attachment")
\t\t\ta0.Name = "TCS_Trail0"
\t\t\ta0.Parent = ap
\t\t\tlocal a1 = Instance.new("Attachment")
\t\t\ta1.Name = "TCS_Trail1"
\t\t\ta1.Position = Vector3.new(0, 0.5, 0)
\t\t\ta1.Parent = ap
\t\t\tlocal t = Instance.new("Trail")
\t\t\tt.Name = "TCS_Trail"
\t\t\tt.Attachment0, t.Attachment1 = a0, a1
\t\t\tt.Lifetime = trl.life
\t\t\tt.MinLength = 0
\t\t\tt.FaceCamera = true
\t\t\tt.LightEmission = 1
\t\t\tt.LightInfluence = 0
\t\t\tt.Color = ColorSequence.new(trl.color)
\t\t\tt.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
\t\t\tt.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0) })
\t\t\tt.Parent = ap
\t\t\ttrl.items[b] = { part = ap, a0 = a0, a1 = a1, trail = t }
\t\tend
\t\tlocal function espFolder()
\t\t\tlocal cam = ws.CurrentCamera
\t\t\tif esp.folder and esp.folder.Parent == cam then return esp.folder end
\t\t\tif esp.folder then pcall(function() esp.folder:Destroy() end) end
\t\t\tlocal f = Instance.new("Folder")
\t\t\tf.Name = rnd()
\t\t\tf.Parent = cam
\t\t\tesp.folder = f
\t\t\treturn f
\t\tend
\t\tlocal function espAdd(b)
\t\t\tlocal h = Instance.new("Highlight")
\t\t\th.Name = "TCS_ESP"
\t\t\th.Adornee = b
\t\t\th.FillColor = esp.fill
\t\t\th.FillTransparency = 1 - esp.fa
\t\t\th.OutlineColor = esp.outline
\t\t\th.OutlineTransparency = 1 - esp.oa
\t\t\th.Parent = espFolder()
\t\t\tesp.items[b] = h
\t\tend
\t\tlocal function espPaint()
\t\t\tfor _, h in pairs(esp.items) do
\t\t\t\tpcall(function()
\t\t\t\t\th.FillColor, h.FillTransparency = esp.fill, 1 - esp.fa
\t\t\t\t\th.OutlineColor, h.OutlineTransparency = esp.outline, 1 - esp.oa
\t\t\t\tend)
\t\t\tend
\t\tend
\t\tlocal function trailPaint()
\t\t\tfor _, it in pairs(trl.items) do
\t\t\t\tpcall(function()
\t\t\t\t\tit.trail.Color = ColorSequence.new(trl.color)
\t\t\t\t\tit.trail.Lifetime = trl.life
\t\t\t\tend)
\t\t\tend
\t\tend
\t\tlocal function visStep()
\t\t\tif esp.on then
\t\t\t\tlocal live = {}
\t\t\t\tfor _, b in ipairs(ballList()) do
\t\t\t\t\tlive[b] = true
\t\t\t\t\tif not esp.items[b] then espAdd(b) end
\t\t\t\tend
\t\t\t\tfor b, h in pairs(esp.items) do
\t\t\t\t\tif not live[b] or not b.Parent then
\t\t\t\t\t\tpcall(function() h:Destroy() end)
\t\t\t\t\t\tesp.items[b] = nil
\t\t\t\t\tend
\t\t\t\tend
\t\t\t\tif not next(esp.items) and esp.folder then
\t\t\t\t\tpcall(function() esp.folder:Destroy() end)
\t\t\t\t\tesp.folder = nil
\t\t\t\tend
\t\t\telseif next(esp.items) then
\t\t\t\tfor b, h in pairs(esp.items) do
\t\t\t\t\tpcall(function() h:Destroy() end)
\t\t\t\t\tesp.items[b] = nil
\t\t\t\tend
\t\t\t\tif esp.folder then
\t\t\t\t\tpcall(function() esp.folder:Destroy() end)
\t\t\t\t\tesp.folder = nil
\t\t\t\tend
\t\t\tend
\t\t\tif trl.on then
\t\t\t\tlocal live = {}
\t\t\t\tfor _, b in ipairs(ballList()) do
\t\t\t\t\tlive[b] = true
\t\t\t\t\ttrailAdd(b)
\t\t\t\t\tlocal it = trl.items[b]
\t\t\t\t\tif it then it.part.CFrame = b.CFrame end
\t\t\t\tend
\t\t\t\tfor b in pairs(trl.items) do
\t\t\t\t\tif not live[b] or not b.Parent then trailRemove(b) end
\t\t\t\tend
\t\t\t\tif not next(trl.items) and trl.folder then
\t\t\t\t\tpcall(function() trl.folder:Destroy() end)
\t\t\t\t\ttrl.folder = nil
\t\t\t\tend
\t\t\telseif next(trl.items) then
\t\t\t\tfor b in pairs(trl.items) do trailRemove(b) end
\t\t\t\tif trl.folder then
\t\t\t\t\tpcall(function() trl.folder:Destroy() end)
\t\t\t\t\ttrl.folder = nil
\t\t\t\tend
\t\t\tend
\t\tend
\t\tlocal function visSync()
\t\t\tif (esp.on or trl.on) and not visCon then
\t\t\t\tvisCon = rs.Heartbeat:Connect(visStep)
\t\t\telseif not (esp.on or trl.on) and visCon then
\t\t\t\tvisCon:Disconnect()
\t\t\t\tvisCon = nil
\t\t\tend
\t\t\tvisStep()
\t\tend

\t\tlocal allOff, stopTCS

\t\t-- ======================== BOLA ========================
\t\tlocal tabBola = win:Tab("Bola", "volleyball")

\t\tlocal reachCtrl, infCtrl, ballReachCtrl
\t\tlocal reachCard = tabBola:Card("Reach", "Alcanca a bola: hook em Position + GetPartBoundsInBox e firetouchinterest nos membros a cada 0.03 s", { side = "left" })
\t\treachCtrl = track("reach", reachCard:Checkbox("Reach", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\tmd.r.on = v
\t\t\t\tif v then
\t\t\t\t\tif md.r.inf then md.r.inf = false if infCtrl then infCtrl:Set(false, true) end end
\t\t\t\t\tif md.b.on then md.b.on = false if ballReachCtrl then ballReachCtrl:Set(false, true) end end
\t\t\t\tend
\t\t\t\tsync()
\t\t\tend,
\t\t}))
\t\treachCard:Keybind("Reach Key", { default = nil, mode = "Toggle", sync = reachCtrl })
\t\tinfCtrl = track("reachInf", reachCard:Checkbox("Infinite Reach", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\tmd.r.inf = v
\t\t\t\tif v then
\t\t\t\t\tif md.r.on then md.r.on = false if reachCtrl then reachCtrl:Set(false, true) end end
\t\t\t\t\tif md.b.on then md.b.on = false if ballReachCtrl then ballReachCtrl:Set(false, true) end end
\t\t\t\tend
\t\t\t\tsync()
\t\t\tend,
\t\t}))
\t\ttrack("reachSz", reachCard:Slider("Reach Size", {
\t\t\tmin = 0.5, max = 100, step = 0.5, default = md.r.sz, format = "%.1f st",
\t\t\tcallback = function(v) md.r.sz = v sync() end,
\t\t}))
\t\ttrack("reachVis", reachCard:Checkbox("Visualizer", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.r.vis = v sync() end,
\t\t}))
\t\ttrack("reachCol", reachCard:Color("Visualizer Color", {
\t\t\tdefault = Color3.new(1, 1, 1), alpha = 0.2,
\t\t\tcallback = function(c, a) md.r.c, md.r.a = c, 1 - a end,
\t\t}))

\t\tlocal ballCard = tabBola:Card("Reach Ball", "Reach com o alcance e o visualizador na bola (tamanho = distancia maxima membro-bola)", { side = "left" })
\t\tballReachCtrl = track("ballReach", ballCard:Checkbox("Ball Reach", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\tmd.b.on = v
\t\t\t\tif v then
\t\t\t\t\tif md.r.on then md.r.on = false if reachCtrl then reachCtrl:Set(false, true) end end
\t\t\t\t\tif md.r.inf then md.r.inf = false if infCtrl then infCtrl:Set(false, true) end end
\t\t\t\tend
\t\t\t\tsync()
\t\t\tend,
\t\t}))
\t\tballCard:Keybind("Ball Reach Key", { default = nil, mode = "Toggle", sync = ballReachCtrl })
\t\ttrack("ballReachSz", ballCard:Slider("Ball Reach Size", {
\t\t\tmin = 0.5, max = 100, step = 0.5, default = md.b.sz, format = "%.1f st",
\t\t\tcallback = function(v) md.b.sz = v sync() end,
\t\t}))
\t\ttrack("ballReachVis", ballCard:Checkbox("Visualizer", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.b.vis = v sync() end,
\t\t}))
\t\ttrack("ballReachCol", ballCard:Color("Visualizer Color", {
\t\t\tdefault = Color3.new(1, 1, 1), alpha = 0.2,
\t\t\tcallback = function(c, a) md.b.c, md.b.a = c, 1 - a end,
\t\t}))

\t\tlocal shieldCard = tabBola:Card("Shield", "Trava a posse: 7x ChangeOwner + ChangeValue por TPS dentro do raio, a cada 0.02 s", { side = "left" })
\t\tlocal shieldCtrl = track("shield", shieldCard:Checkbox("Shield", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.s.on = v sync() end,
\t\t}))
\t\tshieldCard:Keybind("Shield Key", { default = nil, mode = "Toggle", sync = shieldCtrl })
\t\ttrack("shieldRange", shieldCard:Slider("Shield Range", {
\t\t\tmin = 2, max = 12, step = 1, default = md.s.r, format = "%.0f st",
\t\t\tcallback = function(v) md.s.r = v end,
\t\t}))

\t\tlocal espCard = tabBola:Card("Ball ESP", "Highlight na bola (contorno cinza + preenchimento branco translucido)", { side = "left" })
\t\ttrack("esp", espCard:Checkbox("Ball ESP", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) esp.on = v visSync() end,
\t\t}))
\t\ttrack("espFill", espCard:Color("Fill Color", {
\t\t\tdefault = Color3.new(1, 1, 1), alpha = 0.5,
\t\t\tcallback = function(c, a) esp.fill, esp.fa = c, a espPaint() end,
\t\t}))
\t\ttrack("espOutline", espCard:Color("Outline Color", {
\t\t\tdefault = Color3.fromRGB(200, 200, 200), alpha = 1,
\t\t\tcallback = function(c, a) esp.outline, esp.oa = c, a espPaint() end,
\t\t}))

\t\tlocal predCard = tabBola:Card("Ball Predict", "Trajetoria prevista da bola em triangulos + circulo de pouso", { side = "right" })
\t\ttrack("predict", predCard:Checkbox("Trajectory", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.v.on = v sync() end,
\t\t}))
\t\ttrack("predictCol", predCard:Color("Predict Color", {
\t\t\tdefault = Color3.new(1, 1, 1), opacity = false,
\t\t\tcallback = function(c) md.v.c = c end,
\t\t}))

\t\tlocal trailCard = tabBola:Card("Ball Trail", "Rastro na bola: Trail preso em dois Attachment (Wyse_Trail0/1 -> TCS_Trail0/1)", { side = "right" })
\t\ttrack("trail", trailCard:Checkbox("Ball Trail", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) trl.on = v visSync() end,
\t\t}))
\t\ttrack("trailCol", trailCard:Color("Trail Color", {
\t\t\tdefault = Color3.new(1, 1, 1), opacity = false,
\t\t\tcallback = function(c) trl.color = c trailPaint() end,
\t\t}))
\t\ttrack("trailLife", trailCard:Slider("Lifetime", {
\t\t\tmin = 0.1, max = 1, step = 0.05, default = 0.5, format = "%.2f s",
\t\t\tcallback = function(v) trl.life = v trailPaint() end,
\t\t}))

\t\t-- ======================== AUTO ========================
\t\tlocal tabAuto = win:Tab("Auto", "target")

\t\tlocal tackleCard = tabAuto:Card("Auto Tackle", "ChangeOwner(bola, \"Tackle\") quando a bola passa perto de um rival", { side = "left" })
\t\tlocal tackleCtrl = track("tackle", tackleCard:Checkbox("Auto Tackle", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.t.on = v sync() end,
\t\t}))
\t\ttackleCard:Keybind("Auto Tackle Key", { default = nil, mode = "Toggle", sync = tackleCtrl })
\t\ttrack("tackleMs", tackleCard:Slider("Tackle Ms", {
\t\t\tmin = 1, max = 1000, step = 5, default = md.t.ms, format = "%.0f ms",
\t\t\tcallback = function(v) md.t.ms = v end,
\t\t}))
\t\ttrack("tackleReach", tackleCard:Checkbox("Custom Reach", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.t.reach = v end,
\t\t}))
\t\ttrack("tackleRs", tackleCard:Slider("Reach Size", {
\t\t\tmin = 1, max = 45, step = 0.5, default = md.t.rs, format = "%.1f st",
\t\t\tcallback = function(v) md.t.rs = v end,
\t\t}))

\t\tlocal domCard = tabAuto:Card("Auto Domain", "Domina a bola que chega: Chest / Stop Ball / Precision Dribble (firesignal ou KeyF/KeyQ)", { side = "left" })
\t\tlocal domCtrl = track("domain", domCard:Checkbox("Auto Domain", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.d.on = v sync() end,
\t\t}))
\t\tdomCard:Keybind("Auto Domain Key", { default = nil, mode = "Toggle", sync = domCtrl })
\t\ttrack("domainMove", domCard:Dropdown("Move", {
\t\t\titems = { "chest", "stop ball", "precision dribble" }, default = md.d.mv,
\t\t\tcallback = function(_, name) md.d.mv = name end,
\t\t}))
\t\ttrack("domainDist", domCard:Slider("Distance", {
\t\t\tmin = 1, max = 30, step = 1, default = md.d.dist, format = "%.0f st",
\t\t\tcallback = function(v) md.d.dist = v end,
\t\t}))
\t\ttrack("domainCd", domCard:Slider("Cooldown", {
\t\t\tmin = 0, max = 0.5, step = 0.05, default = md.d.cd, format = "%.2f s",
\t\t\tcallback = function(v) md.d.cd = v end,
\t\t}))
\t\ttrack("domainReach", domCard:Checkbox("Custom Reach", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.d.reach = v end,
\t\t}))
\t\ttrack("domainRs", domCard:Slider("Reach Size", {
\t\t\tmin = 1, max = 45, step = 0.5, default = md.d.rs, format = "%.1f st",
\t\t\tcallback = function(v) md.d.rs = v end,
\t\t}))

\t\tlocal legCard = tabAuto:Card("Auto Leg", "Troca o pe (ToolManagement R/L + botao Foot) conforme o lado de onde a bola chega", { side = "left" })
\t\tlocal legCtrl = track("leg", legCard:Checkbox("Auto Leg", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.l.on = v sync() end,
\t\t}))
\t\tlegCard:Keybind("Auto Leg Key", { default = nil, mode = "Toggle", sync = legCtrl })

\t\tlocal skillCard = tabAuto:Card("Auto Skill", "Com a bola e um rival perto: executa a skill (inputs das GuiButton via firesignal)", { side = "left" })
\t\tlocal skillCtrl = track("skill", skillCard:Checkbox("Auto Skill", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.sk.on = v sync() end,
\t\t}))
\t\tskillCard:Keybind("Auto Skill Key", { default = nil, mode = "Toggle", sync = skillCtrl })
\t\ttrack("skillMode", skillCard:Dropdown("Mode", {
\t\t\titems = { "lateral", "drag back", "lambreta", "fake shot", "custom" }, default = md.sk.mode,
\t\t\tcallback = function(_, name) md.sk.mode = name end,
\t\t}))
\t\ttrack("skillDelay", skillCard:Slider("Delay", {
\t\t\tmin = 100, max = 800, step = 10, default = md.sk.delay, format = "%.0f ms",
\t\t\tcallback = function(v) md.sk.delay = v end,
\t\t}))
\t\tskillCard:Divider()
\t\tfor i = 1, 10 do
\t\t\tlocal key = "k" .. i
\t\t\tlocal cur = md.sk[key]
\t\t\ttrack("skillKey" .. i, skillCard:Input("Skill " .. i .. " (custom)", {
\t\t\t\tdefault = (cur == nil or cur == "none") and "" or cur,
\t\t\t\tplaceholder = "q / e / r / t / y / f / g / h / z / x / c / v / b / n / m",
\t\t\t\tcallback = function(v)
\t\t\t\t\tlocal s = string.lower(string.match(tostring(v or ""), "^%s*(.-)%s*$") or "")
\t\t\t\t\tmd.sk[key] = s == "" and "none" or s
\t\t\t\tend,
\t\t\t}))
\t\tend

\t\tlocal followCard = tabAuto:Card("Auto Follow", "Humanoid:Move() na direcao da bola com previsao (para quando voce move o controle)", { side = "right" })
\t\tlocal followCtrl = track("follow", followCard:Checkbox("Follow Ball", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.f.on = v sync() end,
\t\t}))
\t\tfollowCard:Keybind("Follow Ball Key", { default = nil, mode = "Toggle", sync = followCtrl })
\t\ttrack("followCtl", followCard:Checkbox("Joystick (PlayerModule)", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.f.legit = v sync() end,
\t\t}))
\t\ttrack("followJoy", followCard:Checkbox("Show Joystick", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.f.joy = v sync() end,
\t\t}))

\t\tlocal hamCard = tabAuto:Card("Hambolo", "No pulo: levanta a bola (AssemblyLinearVelocity.Y) por ~0.22 s para passar por cima do rival", { side = "right" })
\t\tlocal hamCtrl = track("hambolo", hamCard:Checkbox("Hambolo", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\thcfg.HamboloEnabled = v
\t\t\t\tif not v then hU = 0 end
\t\t\t\tsync()
\t\t\tend,
\t\t}))
\t\thamCard:Keybind("Hambolo Key", { default = nil, mode = "Toggle", sync = hamCtrl })
\t\ttrack("hamboloH", hamCard:Slider("Height", {
\t\t\tmin = 1, max = 5, step = 1, default = hcfg.AlturaHambolo, format = "%.0f",
\t\t\tcallback = function(v) hcfg.AlturaHambolo = v end,
\t\t}))
\t\ttrack("hamboloJump", hamCard:Checkbox("Auto Jump", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) hcfg.AutoJump = v sync() end,
\t\t}))
\t\ttrack("hamboloDom", hamCard:Checkbox("Auto Domain (falling ball)", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) hcfg.AutoDomain = v sync() end,
\t\t}))

\t\t-- ======================== GK ========================
\t\tlocal tabGK = win:Tab("GK", "user")

\t\tlocal catchCard = tabGK:Card("GK Catch", "Goleiro: ToolManagement.CatchTheBall() + firetouchinterest quando a bola vem pro gol", { side = "left" })
\t\tlocal catchCtrl = track("gkCatch", catchCard:Checkbox("Auto Catch", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.g.catch = v sync() end,
\t\t}))
\t\tcatchCard:Keybind("Auto Catch Key", { default = nil, mode = "Toggle", sync = catchCtrl })
\t\ttrack("gkRange", catchCard:Slider("Catch Range", {
\t\t\tmin = 3, max = 45, step = 1, default = md.g.cr, format = "%.0f st",
\t\t\tcallback = function(v) md.g.cr = v end,
\t\t}))

\t\tlocal diveCard = tabGK:Card("GK Dive", "Goleiro: calcula a bola e dispara o mergulho (firesignal nos botoes GK do Start.ImageLabel)", { side = "right" })
\t\tlocal diveCtrl = track("gkDive", diveCard:Checkbox("Auto Dive", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.g.dive = v sync() end,
\t\t}))
\t\tdiveCard:Keybind("Auto Dive Key", { default = nil, mode = "Toggle", sync = diveCtrl })
\t\tlocal legitCtrl = track("gkLegit", diveCard:Checkbox("Auto dive legitclick", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.g.legitdive = v sync() end,
\t\t}))
\t\tdiveCard:Keybind("Legit Dive Key", { default = nil, mode = "Toggle", sync = legitCtrl })

\t\t-- ======================== SILENT AIM ========================
\t\tlocal tabAim = win:Tab("Silent Aim", "eye")
\t\tlocal passCard = tabAim:Card("Silent Aim Pass", "Corrige a direcao do passe (BodyVelocity com nome do player, >= 40 studs/s) para o aliado mais aberto", { side = "left" })
\t\tlocal passCtrl = track("spass", passCard:Checkbox("Silent Aim Pass", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\tmd.sp.on = v
\t\t\t\tif not v then spass.reset() end
\t\t\t\tsync()
\t\t\tend,
\t\t}))
\t\tpassCard:Keybind("Silent Aim Pass Key", { default = nil, mode = "Toggle", sync = passCtrl })
\t\tlocal aimCard = tabAim:Card("Silent Aim", "Curva a bola em voo para o alvo salvo; Set Target marca o ponto no centro da camera", { side = "left" })
\t\tlocal aimCtrl = track("aim", aimCard:Checkbox("Silent Aim", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\txsflg("aim", v)
\t\t\t\tif v then aim.save(true) end
\t\t\tend,
\t\t}))
\t\taimCard:Keybind("Silent Aim Key", { default = nil, mode = "Toggle", sync = aimCtrl })
\t\ttrack("aimMode", aimCard:Segment("Mode", {
\t\t\titems = { "Legit", "Blatant" }, default = (xcfg.aimmode == "Blatant") and 2 or 1,
\t\t\tcallback = function(_, name) xscfg("aimmode", name) end,
\t\t}))
\t\ttrack("aimPower", aimCard:Slider("Curve Strength", {
\t\t\tmin = 1, max = 5, step = 0.1, default = xcfg.aimpower, format = "%.1f",
\t\t\tcallback = function(v) xscfg("aimpower", v) end,
\t\t}))
\t\taimCard:Button("Set Target (camera center)", function() aim.save() end)
\t\ttrack("aimArrows", aimCard:Checkbox("Arrows (move target)", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) xsflg("arrows", v) end,
\t\t}))
\t\ttrack("aimAngler", aimCard:Checkbox("Perfect angler bar", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) xsflg("perfectangler", v) end,
\t\t}))

\t\t-- ======================== MISC ========================
\t\tlocal tabMisc = win:Tab("Misc", "footprints")

\t\tlocal platCard = tabMisc:Card("Platform", "Forca lp.Platform via ReplicatedStorage.Client:FireServer(\"Platform\", 1|2|3) e mantem o atributo", { side = "left" })
\t\ttrack("platform", platCard:Checkbox("Platform Spoofer", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.p.on = v sync() end,
\t\t}))
\t\ttrack("platformPick", platCard:Dropdown("Platform", {
\t\t\titems = { "pc", "mobile", "console" }, default = md.p.v,
\t\t\tcallback = function(_, name) md.p.v = name sync() end,
\t\t}))

\t\tlocal avaCard = tabMisc:Card("Avatar", "Veste no seu personagem os acessorios/corpo de outro jogador", { side = "left" })
\t\ttrack("avatar", avaCard:Checkbox("Avatar Stealer", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) md.a.on = v sync() end,
\t\t}))
\t\ttrack("avatarName", avaCard:Input("Username", {
\t\t\tdefault = "", placeholder = "username roblox",
\t\t\tcallback = function(v)
\t\t\t\tmd.a.n = string.match(tostring(v or ""), "^%s*(.-)%s*$") or ""
\t\t\t\tsync()
\t\t\tend,
\t\t}))

\t\tlocal panicCard = tabMisc:Card("Panic", "Desliga todas as funcoes (o menu continua aberto) ou fecha o menu e descarrega tudo", { side = "right" })
\t\tpanicCard:Button("Desligar tudo (TCS)", function() allOff() end)
\t\tpanicCard:Button("Fechar e descarregar", function() stopTCS() end)

\t\tallOff = function()
\t\t\tfor _, k in ipairs({ "r", "b", "g", "l", "p", "s", "f", "a", "v", "t", "d", "sp", "sk" }) do
\t\t\t\tlocal m = md[k]
\t\t\t\tif m then m.on = false end
\t\t\tend
\t\t\tmd.r.inf = false
\t\t\tmd.g.dive, md.g.catch, md.g.legitdive = false, false, false
\t\t\thcfg.HamboloEnabled, hcfg.AutoJump, hcfg.AutoDomain = false, false, false
\t\t\thU = 0
\t\t\txcfg.aim, xcfg.arrows, xcfg.perfectangler = false, false, false
\t\t\txync()
\t\t\tesp.on, trl.on = false, false
\t\t\tvisSync()
\t\t\tsync()
\t\t\tfor _, c in pairs(refs) do
\t\t\t\tif c.kind == "checkbox" then c:Set(false, true) end
\t\t\tend
\t\tend

\t\tstopTCS = function()
\t\t\tallOff()
\t\t\tshd.stop()
\t\t\tspass.reset()
\t\t\tgk.stop()
\t\t\tif jC then pcall(function() jC:Disconnect() end) jC = nil end
\t\t\tfor _, c in cons do pcall(function() c:Disconnect() end) end
\t\t\tfor _, c in arm do pcall(function() c:Disconnect() end) end
\t\t\ttable.clear(cons)
\t\t\ttable.clear(arm)
\t\t\tfor b, h in pairs(esp.items) do pcall(function() h:Destroy() end) esp.items[b] = nil end
\t\t\tif esp.folder then pcall(function() esp.folder:Destroy() end) esp.folder = nil end
\t\t\tfor b in pairs(trl.items) do trailRemove(b) end
\t\t\tif trl.folder then pcall(function() trl.folder:Destroy() end) trl.folder = nil end
\t\t\tif visCon then visCon:Disconnect() visCon = nil end
\t\t\tpcall(function() win:Unload() end)
\t\t\tpcall(function()
\t\t\t\tif _G.TCS then _G.TCS.active = false end
\t\t\t\tlocal env = getgenv and getgenv() or _G
\t\t\t\tif env.TCS then env.TCS.active = false end
\t\t\tend)
\t\tend

\t\t-- empurra o estado atual dos controles para o motor (usado ao carregar config)
\t\tlocal function pushAll()
\t\t\tmd.r.inf = refs.reachInf:Get()
\t\t\tif md.r.inf and refs.reach:Get() then refs.reach:Set(false, true) end
\t\t\tmd.r.on = refs.reach:Get() and not md.r.inf
\t\t\tmd.r.sz = refs.reachSz:Get()
\t\t\tmd.r.vis = refs.reachVis:Get()
\t\t\tdo local c, a = refs.reachCol:Get() md.r.c, md.r.a = c, 1 - a end
\t\t\tmd.b.on = refs.ballReach:Get() and not md.r.on and not md.r.inf
\t\t\tif refs.ballReach:Get() and not md.b.on then refs.ballReach:Set(false, true) end
\t\t\tmd.b.sz = refs.ballReachSz:Get()
\t\t\tmd.b.vis = refs.ballReachVis:Get()
\t\t\tdo local c, a = refs.ballReachCol:Get() md.b.c, md.b.a = c, 1 - a end
\t\t\tmd.s.on, md.s.r = refs.shield:Get(), refs.shieldRange:Get()
\t\t\tmd.v.on, md.v.c = refs.predict:Get(), refs.predictCol:Get()
\t\t\tesp.on = refs.esp:Get()
\t\t\tdo local c, a = refs.espFill:Get() esp.fill, esp.fa = c, a end
\t\t\tdo local c, a = refs.espOutline:Get() esp.outline, esp.oa = c, a end
\t\t\ttrl.on, trl.color, trl.life = refs.trail:Get(), refs.trailCol:Get(), refs.trailLife:Get()
\t\t\tvisSync()
\t\t\tmd.t.on, md.t.ms, md.t.reach, md.t.rs = refs.tackle:Get(), refs.tackleMs:Get(), refs.tackleReach:Get(), refs.tackleRs:Get()
\t\t\tmd.d.on, md.d.dist, md.d.cd, md.d.reach, md.d.rs = refs.domain:Get(), refs.domainDist:Get(), refs.domainCd:Get(), refs.domainReach:Get(), refs.domainRs:Get()
\t\t\tdo local _, mv = refs.domainMove:Get() if mv then md.d.mv = mv end end
\t\t\tmd.l.on = refs.leg:Get()
\t\t\tmd.sk.on, md.sk.delay = refs.skill:Get(), refs.skillDelay:Get()
\t\t\tdo local _, mode = refs.skillMode:Get() if mode then md.sk.mode = mode end end
\t\t\tfor i = 1, 10 do
\t\t\t\tlocal v = refs["skillKey" .. i]:Get()
\t\t\t\tmd.sk["k" .. i] = v ~= "" and v or "none"
\t\t\tend
\t\t\tmd.f.on, md.f.legit, md.f.joy = refs.follow:Get(), refs.followCtl:Get(), refs.followJoy:Get()
\t\t\thcfg.HamboloEnabled, hcfg.AlturaHambolo, hcfg.AutoJump, hcfg.AutoDomain = refs.hambolo:Get(), refs.hamboloH:Get(), refs.hamboloJump:Get(), refs.hamboloDom:Get()
\t\t\tif not hcfg.HamboloEnabled then hU = 0 end
\t\t\tmd.g.catch, md.g.cr, md.g.dive, md.g.legitdive = refs.gkCatch:Get(), refs.gkRange:Get(), refs.gkDive:Get(), refs.gkLegit:Get()
\t\t\txcfg.aim = refs.aim:Get()
\t\t\tmd.sp.on = refs.spass:Get()
\t\t\tdo local _, am = refs.aimMode:Get() if am then xcfg.aimmode = am end end
\t\t\txcfg.aimpower = refs.aimPower:Get()
\t\t\txcfg.arrows, xcfg.perfectangler = refs.aimArrows:Get(), refs.aimAngler:Get()
\t\t\tmd.p.on = refs.platform:Get()
\t\t\tdo local _, pv = refs.platformPick:Get() if pv then md.p.v = pv end end
\t\t\tmd.a.on, md.a.n = refs.avatar:Get(), refs.avatarName:Get()
\t\t\tsync()
\t\t\txync()
\t\t\tif xcfg.aim then aim.save(true) end
\t\tend

\t\tlocal applyCfg = win.ApplyConfig
\t\tfunction win:ApplyConfig(data)
\t\t\tapplyCfg(self, data)
\t\t\tpushAll()
\t\tend

\t\tif win.ConfigsTab then win:ConfigsTab() end

\t\ttcsMod = {
\t\t\tactive = true,
\t\t\twindow = win,
\t\t\tconfig = md,
\t\t\taim = xcfg,
\t\t\thambolo = hcfg,
\t\t\tsync = sync,
\t\t\taimSync = xync,
\t\t\tstop = stopTCS,
\t\t}
\t\tpcall(function()
\t\t\t_G.TCS = tcsMod
\t\t\tlocal env = getgenv and getgenv() or _G
\t\t\tenv.TCS = tcsMod
\t\tend)
\tend
'''
# bloco raw: preserva \" dos strings Lua; a indentacao veio como backslash-t literal
UI = UI.replace(chr(92) + "t", chr(9))


def patch_engine(eng: str) -> str:
    lines = eng.split("\n")

    # 1) xcfg/xscfg: sem leitura/escrita do wolfztcscfg.json (load limpo, sem disco)
    start = next(i for i, l in enumerate(lines) if l.startswith("local xcfg, xflg, xync, xstep = "))
    end = next(i for i, l in enumerate(lines) if l.startswith("local hcfg = { HamboloEnabled"))
    if end <= start:
        raise SystemExit("ABORT: bloco xcfg/xscfg fora de ordem no tcs_engine.txt")
    block = [
        "local xcfg, xflg, xync, xstep = { aim = false, aimpower = 2.5, aimmode = \"Legit\", arrows = false, perfectangler = false }, {}, nil, nil",
        "local function xscfg(k, v)",
        "\txcfg[k] = v",
        "end",
    ]
    lines[start:end] = block
    eng = "\n".join(lines)

    # 2) notificacao do Set Target: usa o Notify do Sirocco (wui do vea nao existe aqui)
    old_notify = '\t\tif not sl and wui and wui.Notify then wui:Notify({ Title = "VEA", Content = "Target saved", Duration = 3, Icon = "crosshair" }) end'
    new_notify = '\t\tif not sl and tcsNotify then tcsNotify("Target saved") end'
    if eng.count(old_notify) != 1:
        raise SystemExit("ABORT: linha de notify do aim.save nao casou 1 vez no tcs_engine.txt")
    eng = eng.replace(old_notify, new_notify, 1)
    return eng


def load_sirocco() -> str:
    raw = SRC.read_bytes().decode("utf-8").replace("\r\n", "\n")
    lines = raw.split("\n")
    if lines[SIROCCO_FIRST - 1] != "local __siroccoCache":
        raise SystemExit("ABORT: linha 2 de script mps.txt nao e 'local __siroccoCache'")
    if lines[SIROCCO_LAST - 1] != "end" or lines[SIROCCO_LAST - 2] != "    return __siroccoCache":
        raise SystemExit("ABORT: fim da lib Sirocco nao esta nas linhas 3144/3145")
    return "\n".join(lines[SIROCCO_FIRST - 1:SIROCCO_LAST])


def build() -> str:
    eng = patch_engine(ENGINE.read_bytes().decode("utf-8").replace("\r\n", "\n"))
    if "\r" in eng:
        raise SystemExit("ABORT: CR sobrou no motor")
    sirocco = load_sirocco()

    parts = [
        HEADER,
        sirocco,
        "",
        "local Sirocco = __loadSirocco()",
        "",
        "local TCSModule = (function()",
        "\tlocal tcsNotify, tcsMod",
        eng,
        UI,
        "\treturn tcsMod",
        "end)()",
        "",
        "return TCSModule",
        "",
    ]
    return "\n".join(parts)


def main() -> int:
    text = build()
    out = text.replace("\n", "\r\n").encode("utf-8")
    DST.write_bytes(out)
    DIST.parent.mkdir(parents=True, exist_ok=True)
    DIST.write_bytes(out)
    print(f"ok: {DST.name} {len(out)} bytes ({len(text.splitlines())} linhas)")
    print(f"ok: dist/{DIST.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
