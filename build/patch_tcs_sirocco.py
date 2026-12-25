#!/usr/bin/env python3
"""Gera wyse_tcs.lua: script standalone do TCS com UI nativa do Sirocco.

Jogo: GameId 4743794878 / PlaceId 17028263624.
Estrutura do arquivo:
  1. limpeza da instancia anterior (_G.TCS.stop)
  2. lib Sirocco embutida (linhas 2..3145 de "script mps.txt", wrapper __loadSirocco)
  3. modulo TCS: motor (build/tcs_engine.txt) + UI nativa Sirocco (abas Bola, Auto,
     GK, Silent Aim, Skin, Misc, Configs, Settings) + Ball ESP / Ball Trail,
     Teleguiado (chute guiado) e Char Skin + Lista PRS
     (PRS_PLAYERS vem de build/prs_players_s17.lua)
  4. retorna o modulo e expoe em _G.TCS / getgenv().TCS

Cada transformacao no motor exige exatamente 1 ocorrencia; se algo nao casar,
aborta sem escrever nada. Depois de patch_engine, rename_symbols troca os nomes
internos (motor + UI) de uma vez so, e o build confere que nao sobrou nome antigo.
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / "script mps.txt"          # linha 1 = header; 2..3145 = lib Sirocco
ENGINE = ROOT / "tcs_engine.txt"
PRS_SRC = ROOT / "prs_players_s17.lua"  # tabela PRS_PLAYERS (1060 jogadores)
DST = ROOT / "wyse_tcs.lua"
DIST = ROOT.parent / "dist" / "wyse_tcs.lua"

SIROCCO_FIRST = 2
SIROCCO_LAST = 3145

HEADER = """-- TCS standalone - UI nativa Sirocco + motor TCS (Luau)
-- Jogo: GameId 4743794878 / PlaceId 17028263624 (Servidor Privado / guigoals).
-- Janela unica na UI Sirocco: abas Bola, Auto, GK, Silent Aim, Skin, Misc,
-- Configs e Settings.
-- Lib Sirocco = linhas 2..3145 de build/script mps.txt; motor = build/tcs_engine.txt
-- Reexecutar encerra a instancia anterior (TCS.stop).
do
\tlocal env = (getgenv and getgenv()) or _G
\tlocal t = env.TCS or _G.TCS
\tif type(t) == "table" and type(t.stop) == "function" then pcall(t.stop) end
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
\t\t\topacity = 100,
\t\t\tblur = 0,
\t\t})
\t\ttcsNotify = function(msg) pcall(function() win:Notify(msg) end) end
\t\t-- RightShift tambem abre/fecha (quando a tecla do menu nao for RightShift)
\t\twin.conns[#win.conns + 1] = uis.InputBegan:Connect(function(input, gp)
\t\t\tif gp or input.UserInputType ~= Enum.UserInputType.Keyboard then return end
\t\t\tif input.KeyCode ~= Enum.KeyCode.RightShift then return end
\t\t\tif win.menuKey == Enum.KeyCode.RightShift or win.listening then return end
\t\t\tif uis:GetFocusedTextBox() then return end
\t\t\twin:SetOpen(not win.open)
\t\tend)

\t\t-- defaults iniciais lidos pelo motor (os valores nascem nos controles)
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

\t\t-- ---------- visuais da bola (Ball ESP / Ball Trail) ----------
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
\t\tlocal reachCard = tabBola:Card("Reach", "Alcanca a bola: hook em Position + GetPartBoundsInBox e firetouchinterest nos membros a cada 0.03 s. Pode ligar junto com o Reach Ball (os dois limites valem junto). Bola chutada por outro jogador (BodyVelocity de outro nome ou em voo): ima (vector magnet) adota a BV, puxa a bola para os pes e pede posse com ChangeOwner/React, em alcance de 3x o Reach Size (minimo 30)", { side = "left" })
\t\treachCtrl = track("reach", reachCard:Checkbox("Reach", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\tmd.r.on = v
\t\t\t\tif v and md.r.inf then md.r.inf = false if infCtrl then infCtrl:Set(false, true) end end
\t\t\t\tsync()
\t\t\tend,
\t\t}))
\t\treachCard:Keybind("Reach Key", { default = nil, mode = "Toggle", sync = reachCtrl })
\t\tinfCtrl = track("reachInf", reachCard:Checkbox("Infinite Reach", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\tmd.r.inf = v
\t\t\t\tif v and md.r.on then md.r.on = false if reachCtrl then reachCtrl:Set(false, true) end end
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

\t\tlocal ballCard = tabBola:Card("Reach Ball", "Reach com o alcance e o visualizador na bola (tamanho = distancia maxima membro-bola). Pode ficar ligado junto com o Reach: os dois limites valem ao mesmo tempo (corpo-bola <= Reach Size e membro-bola <= Ball Reach Size) e cada modo desenha o seu visualizador", { side = "left" })
\t\tballReachCtrl = track("ballReach", ballCard:Checkbox("Ball Reach", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\tmd.b.on = v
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

\t\tlocal trailCard = tabBola:Card("Ball Trail", "Rastro na bola: Trail preso em dois Attachment na bola (TCS_Trail0/1)", { side = "right" })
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

\t\t-- ======================== TELEGUIADO (chute guiado) ========================
\t\t-- Chute teleguiado: detecta o BodyVelocity do
\t\t-- chute (nome = lp.Name, >= 45 studs/s) em qualquer bola isb e dirige a bola
\t\t-- pela propria BodyVelocity do chute ate um ponto dentro de um dos gols do
\t\t-- mapa ativo (o jogo limpa qualquer mover extra posto na bola em ~1 frame).
\t\tlocal gd = {
\t\t\ton = false, OnlyShoot = false, Goal = "Auto", Corner = "Auto", Traj = "Normal",
\t\t\tPower = 1.0, MaxSpeed = 200, Curve = 0, CurveRight = false, Arc = 0,
\t\t\tHold = false, HoldTime = 5.0, AimY = 5.0, Verbose = false,
\t\t}
\t\tlocal Gd = {
\t\t\tBASE_SPEED = 120, GOAL_INSET = 1.2, MAX_FLIGHT = 6, KICK_SPEED = 45,
\t\t\tCORNER_INSET = 2.2, MAX_FORCE = Vector3.new(1e6, 1e6, 1e6),
\t\t\tTRICKS = { "Normal", "Slingshot", "Boomerang", "Helice", "Zigue-zague", "Pulos" },
\t\t}
\t\tlocal function gdLog(...)
\t\t\tif gd.Verbose then print("[TCS/Teleguiado]", ...) end
\t\tend
\t\t-- AABB no mundo de uma BasePart (as parts dos gols sao rotacionadas em X/Y)
\t\tlocal function goalAABB(part)
\t\t\tlocal cf, sz = part.CFrame, part.Size
\t\t\tlocal r, u, l, p = cf.RightVector, cf.UpVector, cf.LookVector, cf.Position
\t\t\tlocal hx = (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(l.X) * sz.Z) * 0.5
\t\t\tlocal hy = (math.abs(r.Y) * sz.X + math.abs(u.Y) * sz.Y + math.abs(l.Y) * sz.Z) * 0.5
\t\t\tlocal hz = (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(l.Z) * sz.Z) * 0.5
\t\t\treturn p.X - hx, p.X + hx, p.Y - hy, p.Y + hy, p.Z - hz, p.Z + hz
\t\tend
\t\t-- Mapa ativo: filho direto do Workspace com Goal1 e Goal2 BasePart. Prefere o que
\t\t-- tem part visivel (so um mapa fica visivel por vez), senao o de mais BaseParts
\t\t-- visiveis, senao o mais perto da bola.
\t\tlocal function mapVisible(c, grass)
\t\t\tif grass and grass:IsA("BasePart") and (grass.Transparency < 0.99 or grass.CanCollide) then return true end
\t\t\tlocal n = 0
\t\t\tfor _, d in ipairs(c:GetDescendants()) do
\t\t\t\tif d:IsA("BasePart") and d.Transparency < 0.99 then
\t\t\t\t\tn = n + 1
\t\t\t\t\tif n >= 6 then return true end
\t\t\t\tend
\t\t\tend
\t\t\treturn false
\t\tend
\t\tlocal function buildMap(c, g1, g2)
\t\t\tlocal _, _, _, _, z0, z1 = goalAABB(g1)
\t\t\tlocal _, _, _, _, w0, w1 = goalAABB(g2)
\t\t\tlocal minus, plus = g1, g2
\t\t\tif (z0 + z1) > (w0 + w1) then minus, plus = g2, g1 end
\t\t\tlocal function mk(part, isMinus)
\t\t\t\tlocal x0, x1, y0, y1, m0, m1 = goalAABB(part)
\t\t\t\treturn {
\t\t\t\t\tx = (x0 + x1) * 0.5, xmin = x0, xmax = x1,
\t\t\t\t\tyBase = y0, yTop = y1, height = y1 - y0,
\t\t\t\t\tmouth = isMinus and m1 or m0,
\t\t\t\t\tdir = isMinus and -1 or 1,
\t\t\t\t\tlabel = isMinus and "Goal -Z" or "Goal +Z",
\t\t\t\t}
\t\t\tend
\t\t\tlocal m = { folder = c, gMinus = mk(minus, true), gPlus = mk(plus, false) }
\t\t\tlocal grass = c:FindFirstChild("Grass", true)
\t\t\tif grass and grass:IsA("BasePart") then
\t\t\t\tlocal gx0, gx1, _, gy1 = goalAABB(grass)
\t\t\t\tm.xMin, m.xMax, m.pitchY = gx0 + 6, gx1 - 6, gy1
\t\t\telse
\t\t\t\tlocal cx, ty = (m.gMinus.x + m.gPlus.x) * 0.5, math.min(m.gMinus.yBase, m.gPlus.yBase)
\t\t\t\tm.xMin, m.xMax, m.pitchY = cx - 70, cx + 70, ty
\t\t\tend
\t\t\tm.zMin, m.zMax = m.gMinus.mouth + 9, m.gPlus.mouth - 9
\t\t\treturn m
\t\tend
\t\tlocal function findMap(ballPos)
\t\t\tlocal cands = {}
\t\t\tfor _, c in ipairs(ws:GetChildren()) do
\t\t\t\tif c:IsA("Model") or c:IsA("Folder") then
\t\t\t\t\tlocal g1, g2 = c:FindFirstChild("Goal1", true), c:FindFirstChild("Goal2", true)
\t\t\t\t\tif g1 and g2 and g1:IsA("BasePart") and g2:IsA("BasePart") then
\t\t\t\t\t\tlocal grass = c:FindFirstChild("Grass", true)
\t\t\t\t\t\tif mapVisible(c, grass) then return buildMap(c, g1, g2) end
\t\t\t\t\t\tcands[#cands + 1] = { c = c, g1 = g1, g2 = g2 }
\t\t\t\t\tend
\t\t\t\tend
\t\t\tend
\t\t\tlocal best, bestN, bestD = nil, -1, math.huge
\t\t\tfor _, k in ipairs(cands) do
\t\t\t\tlocal n = 0
\t\t\t\tfor _, d in ipairs(k.c:GetDescendants()) do
\t\t\t\t\tif d:IsA("BasePart") and d.Transparency < 0.99 then n = n + 1 end
\t\t\t\tend
\t\t\t\tlocal dist = (k.g1.Position - ballPos).Magnitude
\t\t\t\tif n > bestN or (n == bestN and dist < bestD) then best, bestN, bestD = k, n, dist end
\t\t\tend
\t\t\tif not best then return nil end
\t\t\treturn buildMap(best.c, best.g1, best.g2)
\t\tend
\t\tlocal function pickGoal(map, fromPos)
\t\t\tif gd.Goal == "Gol -Z" then return map.gMinus end
\t\t\tif gd.Goal == "Gol +Z" then return map.gPlus end
\t\t\tlocal t = lp.Team and string.lower(lp.Team.Name or "") or ""
\t\t\tif t:find("home") then return map.gPlus end
\t\t\tif t:find("away") then return map.gMinus end
\t\t\tlocal z = hrp and hrp.Position.Z or fromPos.Z
\t\t\tlocal mid = (map.gMinus.mouth + map.gPlus.mouth) * 0.5
\t\t\treturn if z > mid then map.gPlus else map.gMinus
\t\tend
\t\tlocal function pickCornerX(goal, ballPos)
\t\t\tlocal lowX, highX = goal.xmin + Gd.CORNER_INSET, goal.xmax - Gd.CORNER_INSET
\t\t\tlocal mode = gd.Corner
\t\t\t-- atacando o gol -Z o jogador olha para -Z, entao a direita dele e +X
\t\t\tlocal rightIsHigh = goal.dir == -1
\t\t\tif mode == "Poste esquerdo" then return rightIsHigh and lowX or highX end
\t\t\tif mode == "Poste direito" then return rightIsHigh and highX or lowX end
\t\t\tif mode == "Centro" then return goal.x end
\t\t\tlocal nearX, nearD = nil, math.huge
\t\t\tfor _, pl in ipairs(plrs:GetPlayers()) do
\t\t\t\tif pl ~= lp then
\t\t\t\t\tlocal c = pl.Character
\t\t\t\t\tlocal hr = c and c:FindFirstChild("HumanoidRootPart")
\t\t\t\t\tif hr then
\t\t\t\t\t\tlocal pos = hr.Position
\t\t\t\t\t\tif math.abs(pos.Z - goal.mouth) <= 18 and pos.X >= goal.xmin - 8 and pos.X <= goal.xmax + 8 then
\t\t\t\t\t\t\tlocal d = math.abs(pos.X - goal.x)
\t\t\t\t\t\t\tif d < nearD then nearD, nearX = d, pos.X end
\t\t\t\t\t\tend
\t\t\t\t\tend
\t\t\t\tend
\t\t\tend
\t\t\tif nearX then return if nearX > goal.x then lowX else highX end
\t\t\treturn if ballPos.X < goal.x then highX else lowX
\t\tend
\t\tlocal function cruiseSpeed(D)
\t\t\tlocal speed = Gd.BASE_SPEED * (tonumber(gd.Power) or 1)
\t\t\tif speed ~= speed then speed = Gd.BASE_SPEED end
\t\t\tspeed = math.clamp(speed, 35, gd.MaxSpeed)
\t\t\tif D < 30 then speed = math.min(speed, math.max(40, D / 0.22)) end
\t\t\treturn speed
\t\tend
\t\tlocal function signedBend()
\t\t\tlocal bend = tonumber(gd.Curve) or 0
\t\t\tif not gd.CurveRight then bend = -bend end
\t\t\treturn bend
\t\tend
\t\t-- Ponto da trajetoria no progresso s (0 = origem, 1 = alvo): arco senoidal
\t\t-- lateral (desvio 0 nas pontas, bend studs no meio) + arc vertical.
\t\tlocal function pathPoint(g, s)
\t\t\tlocal pt = g.start:Lerp(g.target, s)
\t\t\tif g.bend ~= 0 then pt = pt + g.right * (g.bend * math.sin(math.pi * s)) end
\t\t\tif g.arc ~= 0 then pt = pt + Vector3.new(0, g.arc * math.sin(math.pi * s), 0) end
\t\t\treturn pt
\t\tend
\t\t-- Catmull-Rom pelos pontos de controle (pontas duplicadas).
\t\tlocal function catmull(pts, u)
\t\t\tlocal n = #pts
\t\t\tif n < 2 then return pts[1] or Vector3.new(0, 0, 0) end
\t\t\tlocal f = math.clamp(u, 0, 1) * (n - 1)
\t\t\tlocal i = math.min(math.floor(f) + 1, n - 1)
\t\t\tlocal t = f - (i - 1)
\t\t\tlocal p0, p1, p2, p3 = pts[math.max(i - 1, 1)], pts[i], pts[i + 1], pts[math.min(i + 2, n)]
\t\t\tlocal t2 = t * t
\t\t\tlocal t3 = t2 * t
\t\t\treturn (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
\t\tend
\t\t-- Ponto no campo do mapa ativo: X dado, Y dado, Z recuado backDist a partir do
\t\t-- alvo (lado do campo), clampado pra nao sair da quadra nem entrar no gol.
\t\tlocal function fieldPoint(map, target, axis, backDist, x, y)
\t\t\tlocal z = target.Z - axis.Z * backDist
\t\t\treturn Vector3.new(math.clamp(x, map.xMin, map.xMax), y, math.clamp(z, map.zMin, map.zMax))
\t\tend
\t\t-- teto acima do alvo: o Boomerang sobe ate pitchY+66, mas para abaixo do teto
\t\tlocal function roofAt(map, x, z, ignore)
\t\t\tlocal ok, hit = pcall(function()
\t\t\t\tlocal rp = RaycastParams.new()
\t\t\t\trp.FilterType = Enum.RaycastFilterType.Exclude
\t\t\t\trp.FilterDescendantsInstances = { ignore }
\t\t\t\tlocal h = ws:Raycast(Vector3.new(x, map.pitchY + 2, z), Vector3.new(0, 600, 0), rp)
\t\t\t\treturn h and h.Position.Y or nil
\t\t\tend)
\t\t\treturn ok and hit or nil
\t\tend
\t\t-- Modos trick: P(u), u em [0,1], do inicio ao alvo. `speed` e a velocidade de
\t\t-- cruzeiro: a curva fechada (helice) abre o raio conforme a velocidade.
\t\tlocal function buildTrickPath(mode, start, target, right, axis, D, goal, bend, arc, speed, map, apexY)
\t\t\tlocal sY, tY = start.Y, target.Y
\t\t\tlocal function lift(u)
\t\t\t\treturn if arc ~= 0 then arc * math.sin(math.pi * u) else 0
\t\t\tend
\t\t\tif mode == "Slingshot" then
\t\t\t\tlocal outX = if target.X >= goal.x then 1 else -1
\t\t\t\tlocal pts = {
\t\t\t\t\tstart,
\t\t\t\t\tfieldPoint(map, target, axis, 10, target.X + outX * 30, sY + (tY - sY) * 0.35),
\t\t\t\t\tfieldPoint(map, target, axis, 75, target.X + outX * 46, sY + (tY - sY) * 0.55),
\t\t\t\t\tfieldPoint(map, target, axis, 38, target.X - outX * 18, tY + 4),
\t\t\t\t\ttarget,
\t\t\t\t}
\t\t\t\treturn function(u)
\t\t\t\t\tlocal p = catmull(pts, u)
\t\t\t\t\tif bend ~= 0 then p = p + right * (bend * math.sin(math.pi * u) * 0.5) end
\t\t\t\t\treturn p + Vector3.new(0, lift(u), 0)
\t\t\t\tend
\t\t\telseif mode == "Boomerang" then
\t\t\t\tlocal outX = if start.X >= target.X then 1 else -1
\t\t\t\tlocal back = math.min(52, math.max(24, D * 0.24))
\t\t\t\tlocal low = math.min(map.pitchY + 26, apexY - 4)
\t\t\t\tlocal pts = {
\t\t\t\t\tstart,
\t\t\t\t\tfieldPoint(map, target, axis, D + back, start.X + outX * 8, apexY),
\t\t\t\t\tfieldPoint(map, target, axis, D - math.min(40, D * 0.2), start.X - outX * 10, apexY - 2),
\t\t\t\t\tfieldPoint(map, target, axis, D * 0.30, target.X + outX * 4, low),
\t\t\t\t\ttarget,
\t\t\t\t}
\t\t\t\treturn function(u)
\t\t\t\t\tlocal p = catmull(pts, u)
\t\t\t\t\tif bend ~= 0 then p = p + right * (bend * math.sin(math.pi * u) * 0.5) end
\t\t\t\t\treturn p + Vector3.new(0, lift(u), 0)
\t\t\t\tend
\t\t\telseif mode == "Helice" then
\t\t\t\t-- raio acompanha a velocidade: em velocidade alta uma helice de raio
\t\t\t\t-- fixo viraria um poligono de poucos vertices por volta
\t\t\t\tlocal radius = math.max(6, (speed / 60) * 2.2)
\t\t\t\tlocal rise = math.min(radius, 12)
\t\t\t\treturn function(u)
\t\t\t\t\tlocal base = start:Lerp(target, u)
\t\t\t\t\tlocal ang = 2 * math.pi * 3 * u
\t\t\t\t\tlocal p = base + right * (radius * math.sin(ang))
\t\t\t\t\treturn p + Vector3.new(0, rise * (1 - math.cos(ang)) + lift(u), 0)
\t\t\t\tend
\t\t\telseif mode == "Zigue-zague" then
\t\t\t\treturn function(u)
\t\t\t\t\tlocal base = start:Lerp(target, u)
\t\t\t\t\tlocal p = base + right * (14 * math.sin(4 * math.pi * u))
\t\t\t\t\treturn p + Vector3.new(0, lift(u), 0)
\t\t\t\tend
\t\t\telseif mode == "Pulos" then
\t\t\t\treturn function(u)
\t\t\t\t\tlocal base = start:Lerp(target, u)
\t\t\t\t\tlocal bump = math.abs(math.sin(3 * math.pi * u)) * 7
\t\t\t\t\tlocal p = base + right * (bend * math.sin(math.pi * u))
\t\t\t\t\treturn p + Vector3.new(0, bump + lift(u), 0)
\t\t\t\tend
\t\t\tend
\t\t\treturn function(u)
\t\t\t\treturn start:Lerp(target, u)
\t\t\tend
\t\tend
\t\tlocal function samplePath(fn, n)
\t\t\tlocal pts, lens = {}, { 0 }
\t\t\tlocal prev
\t\t\tfor i = 1, n do
\t\t\t\tlocal p = fn((i - 1) / (n - 1))
\t\t\t\tpts[i] = p
\t\t\t\tif prev then lens[i] = lens[i - 1] + (p - prev).Magnitude end
\t\t\t\tprev = p
\t\t\tend
\t\t\treturn pts, lens
\t\tend
\t\tlocal function pointAt(pts, lens, d)
\t\t\tlocal n = #pts
\t\t\tif n == 0 then return Vector3.new(0, 0, 0) end
\t\t\tif d <= 0 then return pts[1] end
\t\t\tif d >= lens[n] then return pts[n] end
\t\t\tlocal lo, hi = 1, n
\t\t\twhile lo < hi do
\t\t\t\tlocal mid = math.floor((lo + hi) * 0.5)
\t\t\t\tif lens[mid] < d then lo = mid + 1 else hi = mid end
\t\t\tend
\t\t\tlocal d0, d1 = lens[lo - 1], lens[lo]
\t\t\tlocal t = if d1 > d0 then (d - d0) / (d1 - d0) else 0
\t\t\treturn pts[lo - 1]:Lerp(pts[lo], t)
\t\tend
\t\t-- Indice do ponto amostrado mais proximo da bola (varredura completa: 193
\t\t-- pontos por Heartbeat e barato e imune a bola cortar caminho).
\t\tlocal function closestOnPath(pts, pos)
\t\t\tlocal best, bestD = 1, math.huge
\t\t\tfor i = 1, #pts do
\t\t\t\tlocal q = pts[i]
\t\t\t\tlocal dx, dy, dz = q.X - pos.X, q.Y - pos.Y, q.Z - pos.Z
\t\t\t\tlocal d = dx * dx + dy * dy + dz * dz
\t\t\t\tif d < bestD then bestD, best = d, i end
\t\t\tend
\t\t\treturn best
\t\tend
\t\tlocal guides = {}
\t\tlocal function stopGuide(g, why)
\t\t\tif g.done then return end
\t\t\tg.done = true
\t\t\tif g.conn then g.conn:Disconnect() g.conn = nil end
\t\t\tif g.touch then g.touch:Disconnect() g.touch = nil end
\t\t\t-- o guia adota a BodyVelocity do proprio chute (o jogo limpa qualquer
\t\t\t-- filho estranho da bola em ~1 frame); ao terminar, solta a bola
\t\t\tif g.bv and g.bv.Parent then g.bv:Destroy() end
\t\t\tg.bv = nil
\t\t\tif guides[g.ball] == g then guides[g.ball] = nil end
\t\t\tgdLog("guia fim (" .. tostring(why) .. ")")
\t\tend
\t\tlocal function stopAllGuides(why)
\t\t\tfor _, g in pairs(guides) do stopGuide(g, why) end
\t\tend
\t\t-- empurra a bola: enquanto a BodyVelocity do chute existir ela e o motor
\t\t-- (o jogo nao reclama dela); se o jogo remover no meio do voo, escreve a
\t\t-- velocidade direto (funciona quando o cliente tem a posse da bola)
\t\tlocal function push(g, v)
\t\t\tlocal bv = g.bv
\t\t\tif bv and bv.Parent then
\t\t\t\tbv.MaxForce = Gd.MAX_FORCE
\t\t\t\tbv.Velocity = v
\t\t\telse
\t\t\t\tg.bv = nil
\t\t\t\tg.ball.AssemblyLinearVelocity = v
\t\t\tend
\t\tend
\t\tlocal function stepGuide(g)
\t\t\tif g.done then return end
\t\t\tif not gd.on then stopGuide(g, "desligado") return end
\t\t\tlocal ball = g.ball
\t\t\tif ball.Parent ~= g.balls or ball.Anchored then stopGuide(g, "bola sem controle") return end
\t\t\t-- Silent hold: a bola fica parada no ponto do chute ate holdUntil (o mover
\t\t\t-- puxa de volta se algo tirar ela do lugar e zera o giro). Quando solta, o
\t\t\t-- relogio do voo (g.started) zera junto, entao o timeout conta so o voo.
\t\t\tif g.holdUntil then
\t\t\t\tlocal now = os.clock()
\t\t\t\tif now < g.holdUntil then
\t\t\t\t\tpush(g, (g.holdPos - ball.Position) * 15)
\t\t\t\t\tball.AssemblyAngularVelocity = Vector3.new(0, 0, 0)
\t\t\t\t\treturn
\t\t\t\tend
\t\t\t\tg.holdUntil = nil
\t\t\t\tg.started = now
\t\t\t\tgdLog("silent: hold acabou, disparando pro gol " .. g.goal.label)
\t\t\tend
\t\t\tlocal pos = ball.Position
\t\t\tlocal target = g.target
\t\t\tlocal dist = (target - pos).Magnitude
\t\t\tlocal elapsed = os.clock() - g.started
\t\t\tlocal idx, progress = 1, 0
\t\t\tif g.trick then
\t\t\t\t-- progresso = ponto mais proximo da bola na curva amostrada (corte de
\t\t\t\t-- curva nao desincroniza como um relogio de voo)
\t\t\t\tidx = closestOnPath(g.pts, pos)
\t\t\t\tprogress = g.lens[idx] / g.total
\t\t\tend
\t\t\t-- passou do plano do alvo (ja dentro/atras da linha) ou chegou colado nele;
\t\t\t-- nos modos trick o plano so conta depois de 85% da curva
\t\t\tif dist <= 1.3 or (g.goal.dir * (pos.Z - target.Z) >= 0 and (not g.trick or progress >= 0.85)) then
\t\t\t\tstopGuide(g, "chegou no alvo")
\t\t\t\treturn
\t\t\tend
\t\t\tif elapsed > (g.maxFlight or Gd.MAX_FLIGHT) then stopGuide(g, "timeout") return end
\t\t\tif g.trick then
\t\t\t\t-- trick: persegue o ponto da curva ~1 frame a frente (lookahead
\t\t\t\t-- proporcional ao deslocamento por frame em 60 Hz)
\t\t\t\tlocal look = math.clamp((g.speed / 60) * 1.15, 2.5, 14)
\t\t\t\tlocal aim = pointAt(g.pts, g.lens, math.min(g.lens[idx] + look, g.total))
\t\t\t\tlocal dir = aim - pos
\t\t\t\tdir = if dir.Magnitude < 1e-3 then g.axis else dir.Unit
\t\t\t\tpush(g, dir * g.speed)
\t\t\t\treturn
\t\t\tend
\t\t\t-- progresso = projecao horizontal da bola no eixo origem -> alvo
\t\t\tlocal along = (pos - g.start):Dot(g.axis)
\t\t\tlocal s = math.clamp(along / g.D, 0, 1)
\t\t\tlocal lead = math.clamp((g.speed * 0.07) / g.D, 0.02, 0.12)
\t\t\tlocal aim = pathPoint(g, math.min(s + lead, 1))
\t\t\tlocal dir = aim - pos
\t\t\tdir = if dir.Magnitude < 1e-3 then g.axis else dir.Unit
\t\t\t-- cruzeiro constante ate o alvo: sem freio na reta final, a bola entra na
\t\t\t-- velocidade cheia; o guia so para ao cruzar o plano do gol, tocar
\t\t\t-- rede/trave/gol, perder controle ou em 6 s
\t\t\tpush(g, dir * g.speed)
\t\tend
\t\tlocal function startGuide(ball, bodyVelocity, goal, cornerX, map)
\t\t\tlocal old = guides[ball]
\t\t\tif old then stopGuide(old, "novo chute") end
\t\t\tlocal p = ball.Position
\t\t\tlocal aimY = math.clamp(tonumber(gd.AimY) or 5, 0.6, math.max(1, goal.height - 1.2))
\t\t\tlocal target = Vector3.new(cornerX, goal.yBase + aimY, goal.mouth + goal.dir * Gd.GOAL_INSET)
\t\t\tlocal delta = target - p
\t\t\tlocal D = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
\t\t\tif D < 0.75 then return false end
\t\t\tlocal axis = Vector3.new(delta.X / D, 0, delta.Z / D)
\t\t\tlocal right = Vector3.new(-axis.Z, 0, axis.X)
\t\t\tlocal bend = signedBend()
\t\t\tlocal arc = gd.Arc or 0
\t\t\tlocal cruise = cruiseSpeed(D)
\t\t\tlocal traj = gd.Traj
\t\t\tlocal trick = traj ~= "Normal"
\t\t\tlocal pts, lens, total
\t\t\tif trick then
\t\t\t\tlocal apexY = map.pitchY + 66
\t\t\t\tlocal roof = roofAt(map, target.X, target.Z, ball)
\t\t\t\tif roof then apexY = math.min(apexY, roof - 18) end
\t\t\t\tapexY = math.max(apexY, map.pitchY + 20)
\t\t\t\tlocal okPath, fn = pcall(buildTrickPath, traj, p, target, right, axis, D, goal, bend, arc, cruise, map, apexY)
\t\t\t\tif okPath and type(fn) == "function" then
\t\t\t\t\tpts, lens = samplePath(fn, 193)
\t\t\t\t\ttotal = lens[#lens]
\t\t\t\tend
\t\t\t\tif not total or total < 1 then trick, traj = false, "Normal" end
\t\t\tend
\t\t\t-- a BodyVelocity do chute (filha com o nome do jogador) e a UNICA coisa
\t\t\t-- que sobrevive na bola: o script do jogo destroe em ~1 frame qualquer
\t\t\t-- BodyVelocity/BodyForce/filho desconhecido da bola, entao o guia a adota
\t\t\t-- como motor em vez de criar um mover proprio. O BodyForce "BodyForce" do
\t\t\t-- jogo (curva do chute) fica: com MaxForce 1e6 na BV ele nao muda o voo.
\t\t\tlocal bv = bodyVelocity
\t\t\tbv.MaxForce = Gd.MAX_FORCE
\t\t\tbv.P = 4000
\t\t\tlocal holdTime = if gd.Hold then math.clamp(tonumber(gd.HoldTime) or 0, 0, 12) else 0
\t\t\tlocal g = {
\t\t\t\tball = ball, balls = ball.Parent, goal = goal, target = target, cornerX = cornerX,
\t\t\t\tstart = p, axis = axis, right = right, D = D, bend = bend, arc = arc, speed = cruise,
\t\t\t\tbv = bv, kicker = chr, trick = trick, pts = pts, lens = lens, total = total,
\t\t\t\tholdPos = if holdTime > 0 then p else nil,
\t\t\t\tholdUntil = if holdTime > 0 then os.clock() + holdTime else nil,
\t\t\t\tmaxFlight = if trick then math.clamp((total / cruise) * 2 + 1.0, 6, 14) else Gd.MAX_FLIGHT,
\t\t\t\tstarted = os.clock(), done = false,
\t\t\t}
\t\t\tguides[ball] = g
\t\t\tif holdTime > 0 then
\t\t\t\t-- silent: nasce parada no ponto do chute; o empurrao sai no fim do
\t\t\t\t-- hold, dentro do stepGuide
\t\t\t\tpush(g, Vector3.new(0, 0, 0))
\t\t\telse
\t\t\t\tlocal aim
\t\t\t\tif trick then
\t\t\t\t\taim = pointAt(pts, lens, math.min(total, math.max(2, cruise * 0.04)))
\t\t\t\telse
\t\t\t\t\tlocal lead = math.clamp((cruise * 0.05) / D, 0.02, 0.15)
\t\t\t\t\taim = pathPoint(g, lead)
\t\t\t\tend
\t\t\t\tlocal dir = aim - p
\t\t\t\tdir = if dir.Magnitude < 1e-3 then axis else dir.Unit
\t\t\t\tpush(g, dir * cruise)
\t\t\tend
\t\t\tg.conn = rs.Heartbeat:Connect(function()
\t\t\t\tlocal ok, err = pcall(stepGuide, g)
\t\t\t\tif not ok then
\t\t\t\t\tgdLog("erro no guia: " .. tostring(err))
\t\t\t\t\tstopGuide(g, "erro")
\t\t\t\tend
\t\t\tend)
\t\t\tg.touch = ball.Touched:Connect(function(hit)
\t\t\t\tlocal n = hit.Name
\t\t\t\tif n == "Post" or n == "Net" or n == "NetGuard" or n == "Wall" or n == "Goal1" or n == "Goal2" or n == "Goal1_Zone" or n == "Goal2_Zone" then
\t\t\t\t\tstopGuide(g, n)
\t\t\t\t\treturn
\t\t\t\tend
\t\t\t\tif g.holdUntil then return end
\t\t\t\tlocal model = hit:FindFirstAncestorOfClass("Model")
\t\t\t\tif not (model and model:FindFirstChildOfClass("Humanoid")) then return end
\t\t\t\t-- ignora o chutador e o personagem local; nos primeiros 0.12 s ignora
\t\t\t\t-- qualquer pessoa (contato residual do chute), depois so outro jogador para
\t\t\t\tif model == g.kicker or model == chr then return end
\t\t\t\tif os.clock() - g.started < 0.12 then return end
\t\t\t\tstopGuide(g, "jogador")
\t\t\tend)
\t\t\tgdLog(string.format(
\t\t\t\t"chute teleguiado [%s] -> gol %s cantoX=%.1f speed=%.0f curva=%.1f D=%.0f hold=%.1fs alvo=(%.1f, %.1f, %.1f)",
\t\t\t\ttraj, goal.label, cornerX, cruise, bend, D, holdTime, target.X, target.Y, target.Z
\t\t\t))
\t\t\treturn true
\t\tend
\t\tlocal function gdKick(ball, bv)
\t\t\tif gd.OnlyShoot then
\t\t\t\tlocal tool = chr and chr:FindFirstChildOfClass("Tool")
\t\t\t\tif not tool then return end
\t\t\t\tlocal name = tool.Name
\t\t\t\tif name == "Pivot" then name = tool:GetAttribute("PowerAs") or name end
\t\t\t\tif name ~= "Shoot" then return end
\t\t\tend
\t\t\tlocal p = ball.Position
\t\t\tlocal map = findMap(p)
\t\t\tif not map then gdLog("sem mapa com Goal1/Goal2 no Workspace") return end
\t\t\tlocal goal = pickGoal(map, p)
\t\t\t-- ja passou da linha do gol escolhido: nao puxa a bola pra tras
\t\t\tif goal.dir == 1 and p.Z > goal.mouth - 1.0 then return end
\t\t\tif goal.dir == -1 and p.Z < goal.mouth + 1.0 then return end
\t\t\tlocal cornerX = pickCornerX(goal, p)
\t\t\tlocal ok, res = pcall(startGuide, ball, bv, goal, cornerX, map)
\t\t\tif not ok then gdLog("erro no chute: " .. tostring(res)) end
\t\tend
\t\tlocal gdSeen = setmetatable({}, { __mode = "k" })
\t\tlocal gdWatch
\t\tlocal function gdStep()
\t\t\tfor b in bls do
\t\t\t\tif b.Parent and isb(b) then
\t\t\t\t\tlocal bv = b:FindFirstChild(lp.Name)
\t\t\t\t\tif bv and bv:IsA("BodyVelocity") and bv.Velocity.Magnitude >= Gd.KICK_SPEED and gdSeen[b] ~= bv then
\t\t\t\t\t\tgdSeen[b] = bv
\t\t\t\t\t\tif not guides[b] then gdKick(b, bv) end
\t\t\t\t\tend
\t\t\t\tend
\t\t\tend
\t\tend
\t\tlocal function gdSync()
\t\t\tif gd.on and not gdWatch then
\t\t\t\tgdWatch = rs.Heartbeat:Connect(function() xpcall(gdStep, oops) end)
\t\t\telseif not gd.on and gdWatch then
\t\t\t\tgdWatch:Disconnect()
\t\t\t\tgdWatch = nil
\t\t\t\tstopAllGuides("desligado")
\t\t\tend
\t\tend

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

\t\tlocal guideCard = tabAim:Card("Teleguiado", "Chute guiado: quando voce chuta (BodyVelocity com o seu nome, >= 45 studs/s), a bola voa ate o canto do gol escolhido", { side = "right" })
\t\tlocal gdCtrl = track("guide", guideCard:Checkbox("Teleguiado", {
\t\t\tdefault = false,
\t\t\tcallback = function(v)
\t\t\t\tgd.on = v
\t\t\t\tgdSync()
\t\t\tend,
\t\t}))
\t\tguideCard:Keybind("Teleguiado Key", { default = nil, mode = "Toggle", sync = gdCtrl })
\t\ttrack("guideTraj", guideCard:Dropdown("Trajectory", {
\t\t\titems = Gd.TRICKS, default = gd.Traj,
\t\t\tcallback = function(_, name) gd.Traj = name end,
\t\t}))
\t\ttrack("guideGoal", guideCard:Dropdown("Goal", {
\t\t\titems = { "Auto", "Gol -Z", "Gol +Z" }, default = gd.Goal,
\t\t\tcallback = function(_, name) gd.Goal = name end,
\t\t}))
\t\ttrack("guideCorner", guideCard:Dropdown("Corner", {
\t\t\titems = { "Auto", "Poste esquerdo", "Poste direito", "Centro" }, default = gd.Corner,
\t\t\tcallback = function(_, name) gd.Corner = name end,
\t\t}))
\t\ttrack("guideAimY", guideCard:Slider("Aim Y (acima da base do gol)", {
\t\t\tmin = 1, max = 11, step = 0.5, default = gd.AimY, format = "%.1f st",
\t\t\tcallback = function(v) gd.AimY = v end,
\t\t}))
\t\ttrack("guidePower", guideCard:Slider("Power", {
\t\t\tmin = 0.5, max = 3, step = 0.05, default = gd.Power, format = "%.2f x",
\t\t\tcallback = function(v) gd.Power = v end,
\t\t}))
\t\ttrack("guideMaxSpeed", guideCard:Slider("Max Speed", {
\t\t\tmin = 60, max = 600, step = 10, default = gd.MaxSpeed, format = "%.0f st/s",
\t\t\tcallback = function(v) gd.MaxSpeed = v end,
\t\t}))
\t\ttrack("guideCurve", guideCard:Slider("Curve", {
\t\t\tmin = 0, max = 40, step = 1, default = gd.Curve, format = "%.0f st",
\t\t\tcallback = function(v) gd.Curve = v end,
\t\t}))
\t\ttrack("guideCurveRight", guideCard:Checkbox("Curve Right", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) gd.CurveRight = v end,
\t\t}))
\t\ttrack("guideArc", guideCard:Slider("Arc", {
\t\t\tmin = 0, max = 40, step = 1, default = gd.Arc, format = "%.0f st",
\t\t\tcallback = function(v) gd.Arc = v end,
\t\t}))
\t\ttrack("guideHold", guideCard:Checkbox("Hold (silent)", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) gd.Hold = v end,
\t\t}))
\t\ttrack("guideHoldTime", guideCard:Slider("Hold Time", {
\t\t\tmin = 0, max = 12, step = 0.5, default = gd.HoldTime, format = "%.1f s",
\t\t\tcallback = function(v) gd.HoldTime = v end,
\t\t}))
\t\ttrack("guideOnlyShoot", guideCard:Checkbox("Only Shoot (tool Shoot)", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) gd.OnlyShoot = v end,
\t\t}))
\t\ttrack("guideVerbose", guideCard:Checkbox("Verbose (log no console)", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) gd.Verbose = v end,
\t\t}))

\t\t-- ======================== SKIN + LISTA PRS ========================
\t\t-- Char Skin: copia a aparencia de outro jogador no SEU personagem (visual local)
\t\tlocal Skin = { target = nil, targetName = nil, keep = false, busy = false, pendingName = "" }
\t\t-- Neste cliente, chamar estes metodos do Players com ":" devolve (Players, id, resultado)
\t\t-- e o primeiro valor vira o "desc"/"model". Usa chamada com ponto (self explicito) e
\t\t-- confere a classe do retorno antes de usar.
\t\tlocal function skinDesc(id)
\t\t\tlocal ok, d = pcall(plrs.GetHumanoidDescriptionFromUserId, plrs, id)
\t\t\tif ok and typeof(d) == "Instance" and d:IsA("HumanoidDescription") then return d end
\t\t\treturn nil
\t\tend
\t\tlocal function skinRig(desc, rigType)
\t\t\tlocal ok, r = pcall(plrs.CreateHumanoidModelFromDescription, plrs, desc, rigType)
\t\t\tif ok and typeof(r) == "Instance" and r:IsA("Model") then return r end
\t\t\treturn nil
\t\tend
\t\tlocal function skinApp(id)
\t\t\tlocal ok, m = pcall(plrs.GetCharacterAppearanceAsync, plrs, id)
\t\t\tif ok and typeof(m) == "Instance" and m:IsA("Model") then return m end
\t\t\treturn nil
\t\tend
\t\tfunction Skin.resolve(text)
\t\t\tlocal name = tostring(text or ""):gsub("^%s+", "")
\t\t\tname = name:gsub("%s+$", "")
\t\t\tif name == "" then return nil end
\t\t\tlocal lower = name:lower()
\t\t\tfor _, plr in ipairs(plrs:GetPlayers()) do
\t\t\t\tif plr.Name:lower() == lower or plr.DisplayName:lower() == lower then
\t\t\t\t\treturn plr.UserId, plr.Name
\t\t\t\tend
\t\t\tend
\t\t\tfor _, plr in ipairs(plrs:GetPlayers()) do
\t\t\t\tif plr.Name:lower():find(lower, 1, true) or plr.DisplayName:lower():find(lower, 1, true) then
\t\t\t\t\treturn plr.UserId, plr.Name
\t\t\t\tend
\t\t\tend
\t\t\tlocal ok, id = pcall(plrs.GetUserIdFromNameAsync, plrs, name)
\t\t\tif ok and type(id) == "number" and id > 0 then return id, name end
\t\t\tif tonumber(name) then return tonumber(name), name end
\t\t\treturn nil
\t\tend
\t\tlocal SKIN_R15_PARTS = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot" }
\t\tlocal function meshKey(id)
\t\t\treturn tostring(id or ""):match("%d+") or ""
\t\tend
\t\t-- Troca as partes do corpo que sao diferentes (cabeca headless, pernas Korblox, pacotes)
\t\tfunction Skin.swapBody(char, hum, rig)
\t\t\tlocal swapped, headSwapped = 0, false
\t\t\tif hum.RigType == Enum.HumanoidRigType.R15 then
\t\t\t\tlocal neckWas = hum.RequiresNeck
\t\t\t\tpcall(function() hum.RequiresNeck = false end)
\t\t\t\tfor _, name in ipairs(SKIN_R15_PARTS) do
\t\t\t\t\tlocal old, new = char:FindFirstChild(name), rig:FindFirstChild(name)
\t\t\t\t\tif old and new and old:IsA("MeshPart") and new:IsA("MeshPart") then
\t\t\t\t\t\tif meshKey(old.MeshId) ~= meshKey(new.MeshId) then
\t\t\t\t\t\t\tlocal clone = new:Clone()
\t\t\t\t\t\t\tfor _, ch in ipairs(clone:GetChildren()) do
\t\t\t\t\t\t\t\tif ch:IsA("Motor6D") then ch:Destroy() end
\t\t\t\t\t\t\tend
\t\t\t\t\t\t\tfor _, m in ipairs(char:GetDescendants()) do
\t\t\t\t\t\t\t\tif m:IsA("Motor6D") then
\t\t\t\t\t\t\t\t\tif m.Part0 == old then m.Part0 = clone end
\t\t\t\t\t\t\t\t\tif m.Part1 == old then m.Part1 = clone end
\t\t\t\t\t\t\t\tend
\t\t\t\t\t\t\tend
\t\t\t\t\t\t\tfor _, ch in ipairs(old:GetChildren()) do
\t\t\t\t\t\t\t\tif ch:IsA("Motor6D") then ch.Parent = clone end
\t\t\t\t\t\t\tend
\t\t\t\t\t\t\tclone.CFrame = old.CFrame
\t\t\t\t\t\t\tclone.Anchored = false
\t\t\t\t\t\t\tclone.Parent = char
\t\t\t\t\t\t\told:Destroy()
\t\t\t\t\t\t\tswapped = swapped + 1
\t\t\t\t\t\t\tif name == "Head" then headSwapped = true end
\t\t\t\t\t\telse
\t\t\t\t\t\t\tpcall(function() old.Color = new.Color end)
\t\t\t\t\t\tend
\t\t\t\t\tend
\t\t\t\tend
\t\t\t\ttask.delay(1, function()
\t\t\t\t\tpcall(function() hum.RequiresNeck = neckWas end)
\t\t\t\tend)
\t\t\telse
\t\t\t\t-- R6: cabeca (headless etc.) = SpecialMesh da cabeca; braços/pernas de
\t\t\t\t-- pacote vem como CharacterMesh (copiados depois)
\t\t\t\tlocal head, newHead = char:FindFirstChild("Head"), rig:FindFirstChild("Head")
\t\t\t\tif head and newHead then
\t\t\t\t\tlocal oldMesh = head:FindFirstChildOfClass("SpecialMesh")
\t\t\t\t\tlocal newMesh = newHead:FindFirstChildOfClass("SpecialMesh")
\t\t\t\t\tlocal differs = (oldMesh == nil) ~= (newMesh == nil)
\t\t\t\t\tif oldMesh and newMesh then
\t\t\t\t\t\tdiffers = meshKey(oldMesh.MeshId) ~= meshKey(newMesh.MeshId) or oldMesh.MeshType ~= newMesh.MeshType
\t\t\t\t\t\t\tor oldMesh.Scale ~= newMesh.Scale or oldMesh.Offset ~= newMesh.Offset or meshKey(oldMesh.TextureId) ~= meshKey(newMesh.TextureId)
\t\t\t\t\tend
\t\t\t\t\tif differs then
\t\t\t\t\t\tif oldMesh then oldMesh:Destroy() end
\t\t\t\t\t\tif newMesh then newMesh:Clone().Parent = head end
\t\t\t\t\t\tswapped = swapped + 1
\t\t\t\t\tend
\t\t\t\t\tpcall(function() head.Transparency = newHead.Transparency end)
\t\t\t\tend
\t\t\t\tfor _, name in ipairs({ "Head", "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" }) do
\t\t\t\t\tlocal old, new = char:FindFirstChild(name), rig:FindFirstChild(name)
\t\t\t\t\tif old and new then pcall(function() old.Color = new.Color end) end
\t\t\t\tend
\t\t\tend
\t\t\treturn swapped, headSwapped
\t\tend
\t\t-- Copia attachments que faltam (HairAttachment, HatAttachment, FaceFrontAttachment...)
\t\tfunction Skin.ensureAttachments(char, source)
\t\t\tfor _, srcPart in ipairs(source:GetChildren()) do
\t\t\t\tif srcPart:IsA("BasePart") then
\t\t\t\t\tlocal mine = char:FindFirstChild(srcPart.Name)
\t\t\t\t\tif mine then
\t\t\t\t\t\tfor _, at in ipairs(srcPart:GetChildren()) do
\t\t\t\t\t\t\tif at:IsA("Attachment") and not mine:FindFirstChild(at.Name) then
\t\t\t\t\t\t\t\tat:Clone().Parent = mine
\t\t\t\t\t\t\tend
\t\t\t\t\t\tend
\t\t\t\t\tend
\t\t\t\tend
\t\t\tend
\t\tend
\t\t-- Solda um acessorio que ja esta dentro do personagem: 1) attachment de mesmo
\t\t-- nome (HairAttachment, HatAttachment...); 2) fallback: topo da cabeca
\t\tfunction Skin.weldAccessory(char, acc)
\t\t\tlocal handle = acc:FindFirstChild("Handle")
\t\t\tif not handle then return false end
\t\t\tfor _, ch in ipairs(handle:GetChildren()) do
\t\t\t\tif ch:IsA("Weld") or ch:IsA("WeldConstraint") then
\t\t\t\t\tlocal usable = true
\t\t\t\t\tif ch:IsA("Weld") then
\t\t\t\t\t\tlocal p0, p1 = ch.Part0, ch.Part1
\t\t\t\t\t\tusable = p0 ~= nil and p1 ~= nil and p0 ~= p1 and (p0 == handle or p1 == handle)
\t\t\t\t\t\tif usable then
\t\t\t\t\t\t\tlocal cur, inside = (p0 == handle) and p1 or p0, false
\t\t\t\t\t\t\twhile cur do
\t\t\t\t\t\t\t\tif cur == char then inside = true break end
\t\t\t\t\t\t\t\tcur = cur.Parent
\t\t\t\t\t\t\tend
\t\t\t\t\t\t\tusable = inside
\t\t\t\t\t\tend
\t\t\t\t\tend
\t\t\t\t\tif usable then return true end
\t\t\t\t\tch:Destroy()
\t\t\t\tend
\t\t\tend
\t\t\t-- 1) so partes do corpo: nunca soldar em outro acessorio
\t\t\tfor _, at in ipairs(handle:GetChildren()) do
\t\t\t\tif at:IsA("Attachment") then
\t\t\t\t\tfor _, part in ipairs(char:GetDescendants()) do
\t\t\t\t\t\tlocal isBody = part:IsA("BasePart") and part ~= handle
\t\t\t\t\t\t\tand not (part.Parent and part.Parent:IsA("Accoutrement"))
\t\t\t\t\t\tif isBody then
\t\t\t\t\t\t\tlocal target = part:FindFirstChild(at.Name)
\t\t\t\t\t\t\tif target and target:IsA("Attachment") then
\t\t\t\t\t\t\t\tlocal weld = Instance.new("Weld")
\t\t\t\t\t\t\t\tweld.Name = "AccessoryWeld"
\t\t\t\t\t\t\t\tweld.Part0, weld.Part1 = part, handle
\t\t\t\t\t\t\t\tweld.C0, weld.C1 = target.CFrame, at.CFrame
\t\t\t\t\t\t\t\tweld.Parent = handle
\t\t\t\t\t\t\t\thandle.CFrame = part.CFrame * weld.C0 * weld.C1:Inverse()
\t\t\t\t\t\t\t\treturn true
\t\t\t\t\t\t\tend
\t\t\t\t\t\tend
\t\t\t\t\tend
\t\t\t\tend
\t\t\tend
\t\t\t-- 2) fallback: topo da cabeca
\t\t\tlocal head = char:FindFirstChild("Head")
\t\t\tif not head then return false end
\t\t\tlocal at = handle:FindFirstChildWhichIsA("Attachment")
\t\t\tlocal top = CFrame.new(0, head.Size.Y / 2, 0)
\t\t\tlocal weld = Instance.new("Weld")
\t\t\tweld.Name = "AccessoryWeld"
\t\t\tweld.Part0, weld.Part1 = head, handle
\t\t\tweld.C0 = at and (top * at.CFrame:Inverse()) or top
\t\t\tweld.C1 = CFrame.identity
\t\t\tweld.Parent = handle
\t\t\thandle.CFrame = head.CFrame * weld.C0 * weld.C1:Inverse()
\t\t\treturn true
\t\tend
\t\t-- R6: clona o acessorio e solda na mao. Os welds antigos do clone apontam para a
\t\t-- cabeca do rig de origem (fora do workspace) e nao atuam, entao saem junto.
\t\tfunction Skin.addAccessoryR6(char, item)
\t\t\tlocal clone = item:Clone()
\t\t\tlocal handle = clone:FindFirstChild("Handle")
\t\t\tif not handle then clone:Destroy() return false, false end
\t\t\tlocal hadLayers = false
\t\t\tfor _, ch in ipairs(handle:GetChildren()) do
\t\t\t\tif ch:IsA("WrapLayer") or ch:IsA("WrapTarget") then
\t\t\t\t\tch:Destroy()
\t\t\t\t\thadLayers = true
\t\t\t\telseif ch:IsA("Weld") or ch:IsA("WeldConstraint") or ch:IsA("Motor6D") then
\t\t\t\t\tch:Destroy()
\t\t\t\tend
\t\t\tend
\t\t\thandle.Anchored, handle.CanCollide, handle.Massless = false, false, true
\t\t\thandle.LocalTransparencyModifier = 0
\t\t\tclone.Parent = char
\t\t\tif not Skin.weldAccessory(char, clone) then
\t\t\t\tclone:Destroy()
\t\t\t\treturn false, hadLayers
\t\t\tend
\t\t\treturn true, hadLayers
\t\tend
\t\t-- ViewportFrame nao simula fisica: aplica os welds na mao antes de renderizar.
\t\t-- O rig de CreateHumanoidModelFromDescription ja vem com AccessoryWeld, mas o
\t\t-- Handle so encosta no corpo quando a fisica roda; no viewport ele fica parado
\t\t-- na posicao crua do template (longe do personagem) e o cabelo sai da cabeca.
\t\tfunction Skin.snapAccessoryWelds(model)
\t\t\tlocal snapped = 0
\t\t\tlocal function applyWeld(handle, weld)
\t\t\t\tlocal p0, p1 = weld.Part0, weld.Part1
\t\t\t\tif not p0 or not p1 or p0 == p1 then return false end
\t\t\t\tif p0 == handle then
\t\t\t\t\thandle.CFrame = p1.CFrame * weld.C1 * weld.C0:Inverse()
\t\t\t\t\treturn true
\t\t\t\telseif p1 == handle then
\t\t\t\t\thandle.CFrame = p0.CFrame * weld.C0 * weld.C1:Inverse()
\t\t\t\t\treturn true
\t\t\t\tend
\t\t\t\treturn false
\t\t\tend
\t\t\tlocal function snapHandle(handle)
\t\t\t\tlocal done = false
\t\t\t\tfor _, ch in ipairs(handle:GetChildren()) do
\t\t\t\t\tif ch:IsA("Weld") and applyWeld(handle, ch) then done = true end
\t\t\t\tend
\t\t\t\treturn done
\t\t\tend
\t\t\tfor _, acc in ipairs(model:GetChildren()) do
\t\t\t\tif acc:IsA("Accessory") then
\t\t\t\t\tlocal handle = acc:FindFirstChild("Handle")
\t\t\t\t\tif handle then
\t\t\t\t\t\tlocal done = snapHandle(handle)
\t\t\t\t\t\tif not done and Skin.weldAccessory(model, acc) then done = snapHandle(handle) end
\t\t\t\t\t\tif done then snapped = snapped + 1 end
\t\t\t\t\tend
\t\t\t\tend
\t\t\tend
\t\t\treturn snapped
\t\tend
\t\tfunction Skin.apply(userId)
\t\t\tlocal char = lp.Character
\t\t\tlocal hum = char and char:FindFirstChildOfClass("Humanoid")
\t\t\tif not hum then return false, "personagem nao encontrado" end
\t\t\tlocal desc = skinDesc(userId)
\t\t\t-- fonte da aparencia: rig completo montado a partir da descricao (corpo + acessorios + roupas)
\t\t\tlocal source, isRig = nil, false
\t\t\tif desc then
\t\t\t\tlocal rig = skinRig(desc, hum.RigType)
\t\t\t\tif rig then source, isRig = rig, true end
\t\t\tend
\t\t\tif not source then
\t\t\t\tlocal model = skinApp(userId)
\t\t\t\tif model then source = model end
\t\t\tend
\t\t\tif not source then
\t\t\t\tif desc and pcall(function() hum:ApplyDescription(desc) end) then
\t\t\t\t\treturn true, nil, 0, 0
\t\t\t\tend
\t\t\t\treturn false, "nao consegui carregar a aparencia desse jogador"
\t\t\tend
\t\t\tpcall(function() hum:RemoveAccessories() end)
\t\t\tfor _, ch in ipairs(char:GetChildren()) do
\t\t\t\tif ch:IsA("Accessory") or ch:IsA("Shirt") or ch:IsA("Pants") or ch:IsA("ShirtGraphic") or ch:IsA("BodyColors") or ch:IsA("CharacterMesh") then
\t\t\t\t\tch:Destroy()
\t\t\t\tend
\t\t\tend
\t\t\tlocal swapped, headSwapped = 0, false
\t\t\tif isRig then
\t\t\t\tlocal okS, n, h = pcall(Skin.swapBody, char, hum, source)
\t\t\t\tif okS then swapped, headSwapped = n, h end
\t\t\tend
\t\t\tpcall(Skin.ensureAttachments, char, source)
\t\t\tlocal accessories, layered = 0, 0
\t\t\tfor _, item in ipairs(source:GetChildren()) do
\t\t\t\tif item:IsA("Accessory") then
\t\t\t\t\tif hum.RigType == Enum.HumanoidRigType.R15 then
\t\t\t\t\t\tif pcall(function() hum:AddAccessory(item) end) then
\t\t\t\t\t\t\taccessories = accessories + 1
\t\t\t\t\t\telse
\t\t\t\t\t\t\tlocal clone = item:Clone()
\t\t\t\t\t\t\tclone.Parent = char
\t\t\t\t\t\t\taccessories = accessories + 1
\t\t\t\t\t\tend
\t\t\t\t\telse
\t\t\t\t\t\tlocal okAdd, hadLayers = Skin.addAccessoryR6(char, item)
\t\t\t\t\t\tif okAdd then
\t\t\t\t\t\t\taccessories = accessories + 1
\t\t\t\t\t\t\tif hadLayers then layered = layered + 1 end
\t\t\t\t\t\tend
\t\t\t\t\tend
\t\t\t\telseif item:IsA("Shirt") or item:IsA("Pants") or item:IsA("ShirtGraphic") or item:IsA("BodyColors") or item:IsA("CharacterMesh") then
\t\t\t\t\titem.Parent = char
\t\t\t\t\tif item:IsA("CharacterMesh") then swapped = swapped + 1 end
\t\t\t\tend
\t\t\tend
\t\t\tlocal myHead = char:FindFirstChild("Head")
\t\t\tlocal newHead = source:FindFirstChild("Head")
\t\t\tif myHead and newHead and not headSwapped then
\t\t\t\tlocal newFace = newHead:FindFirstChildOfClass("Decal")
\t\t\t\tlocal oldFace = myHead:FindFirstChildOfClass("Decal")
\t\t\t\tif oldFace then oldFace:Destroy() end
\t\t\t\tif newFace then newFace:Clone().Parent = myHead end
\t\t\tend
\t\t\tif source ~= char and source.Parent == nil then pcall(function() source:Destroy() end) end
\t\t\treturn true, nil, accessories, swapped, layered
\t\tend
\t\tfunction Skin.run(userId, label)
\t\t\tif Skin.busy then
\t\t\t\ttcsNotify("Skin: aguarde, ainda aplicando a skin anterior")
\t\t\t\treturn
\t\t\tend
\t\t\tSkin.busy = true
\t\t\ttask.spawn(function()
\t\t\t\tlocal okA, a, err, count, parts, layered = pcall(Skin.apply, userId)
\t\t\t\tSkin.busy = false
\t\t\t\tlocal ok = okA and a
\t\t\t\tif not okA then err = tostring(a) end
\t\t\t\tlocal msg = ok
\t\t\t\t\tand ("Aplicada: " .. tostring(label) .. " (" .. tostring(count or 0) .. " acessorios, " .. tostring(parts or 0) .. " partes do corpo" .. ((layered or 0) > 0 and (", " .. layered .. " em camada 3D ajustados") or "") .. ")")
\t\t\t\t\tor ("Falhou: " .. tostring(err))
\t\t\t\ttcsNotify("Skin: " .. msg)
\t\t\tend)
\t\tend
\t\tcons[#cons + 1] = lp.CharacterAdded:Connect(function()
\t\t\tif Skin.keep and Skin.target then
\t\t\t\ttask.wait(1.5)
\t\t\t\tSkin.run(Skin.target, Skin.targetName)
\t\t\tend
\t\tend)
\t\t-- Preview 3D da skin (viewport) antes de aplicar
\t\tfunction Skin.previewName(text)
\t\t\tlocal vp = Skin.viewport
\t\t\tif not (vp and vp.viewport and vp.viewport.Parent) then return end
\t\t\tSkin.previewToken = (Skin.previewToken or 0) + 1
\t\t\tlocal token = Skin.previewToken
\t\t\ttask.spawn(function()
\t\t\t\tif tostring(text or ""):match("^%s*$") then
\t\t\t\t\tvp:SetModel(nil)
\t\t\t\t\tvp:SetText("Digite um nome e aperte Enter para ver a skin")
\t\t\t\t\treturn
\t\t\t\tend
\t\t\t\tvp:SetText("carregando...")
\t\t\t\tlocal id = Skin.resolve(text)
\t\t\t\tif token ~= Skin.previewToken then return end
\t\t\t\tif not id then
\t\t\t\t\tvp:SetModel(nil)
\t\t\t\t\tvp:SetText("Jogador nao encontrado")
\t\t\t\t\treturn
\t\t\t\tend
\t\t\t\tlocal char = lp.Character
\t\t\t\tlocal hum = char and char:FindFirstChildOfClass("Humanoid")
\t\t\t\tlocal rigType = hum and hum.RigType or Enum.HumanoidRigType.R15
\t\t\t\tlocal desc = skinDesc(id)
\t\t\t\tlocal rig = desc and skinRig(desc, rigType) or nil
\t\t\t\tif token ~= Skin.previewToken then
\t\t\t\t\tif rig then rig:Destroy() end
\t\t\t\t\treturn
\t\t\t\tend
\t\t\t\tif not rig then
\t\t\t\t\trig = skinApp(id)
\t\t\t\t\tif token ~= Skin.previewToken then
\t\t\t\t\t\tif rig then rig:Destroy() end
\t\t\t\t\t\treturn
\t\t\t\t\tend
\t\t\t\tend
\t\t\t\tif not rig then
\t\t\t\t\tvp:SetModel(nil)
\t\t\t\t\tvp:SetText("Nao consegui carregar o preview")
\t\t\t\t\treturn
\t\t\t\tend
\t\t\t\tfor _, d in ipairs(rig:GetDescendants()) do
\t\t\t\t\tif d:IsA("BaseScript") or d:IsA("WrapLayer") then d:Destroy() end
\t\t\t\tend
\t\t\t\tfor _, acc in ipairs(rig:GetChildren()) do
\t\t\t\t\tif acc:IsA("Accessory") then pcall(Skin.weldAccessory, rig, acc) end
\t\t\t\tend
\t\t\t\tSkin.snapAccessoryWelds(rig)
\t\t\t\tpcall(function() rig.HumanoidRootPart.Anchored = true end)
\t\t\t\tif token ~= Skin.previewToken then rig:Destroy() return end
\t\t\t\tif vp.viewport and vp.viewport.Parent then
\t\t\t\t\tvp:SetModel(rig)
\t\t\t\t\tvp:SetText("")
\t\t\t\telse
\t\t\t\t\trig:Destroy()
\t\t\t\tend
\t\t\tend)
\t\tend
\t\t-- Jogadores da season 17 por classe e posicao (dados gerados)
\t\tlocal PRS_PLAYERS = {{PRS_DATA}}
\t\t-- Lista PRS: filtro por classe/posicao + seletor (12 por pagina) que carrega o
\t\t-- preview do Char Skin. Escolher um jogador preenche o campo do nome e dispara
\t\t-- Skin.previewName (o username da lista e o mesmo da conta Roblox).
\t\tlocal PRS_VIEW = {
\t\t\tcls = "*", pos = "*", query = "", page = 1, pageSize = 12,
\t\t\tall = {}, labels = {}, suppress = false, dd = nil, pageText = nil,
\t\t\tclassOrder = { "X", "S+", "S", "S-", "A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D", "" },
\t\t\tposOrder = { "GK", "DEF", "MID", "FWD", "" },
\t\t}
\t\tfunction PRS_VIEW.refresh()
\t\t\tlocal dd = PRS_VIEW.dd
\t\t\tif not dd then return end
\t\t\t-- muta a MESMA tabela que o Card:Dropdown guardou como items
\t\t\tlocal items = dd.items
\t\t\tfor i = #items, 1, -1 do items[i] = nil end
\t\t\tPRS_VIEW.labels = {}
\t\t\tlocal total = #PRS_VIEW.all
\t\t\tlocal pages = math.max(1, math.ceil(total / PRS_VIEW.pageSize))
\t\t\tPRS_VIEW.page = math.clamp(PRS_VIEW.page, 1, pages)
\t\t\tif total == 0 then
\t\t\t\titems[1] = "(nenhum jogador neste filtro)"
\t\t\telse
\t\t\t\tlocal first = (PRS_VIEW.page - 1) * PRS_VIEW.pageSize + 1
\t\t\t\tfor i = first, math.min(first + PRS_VIEW.pageSize - 1, total) do
\t\t\t\t\tlocal e = PRS_VIEW.all[i]
\t\t\t\t\tlocal label = e.name .. "  [" .. ((e.cls ~= "" and e.cls) or "SC") .. " " .. ((e.pos ~= "" and e.pos) or "--") .. "]"
\t\t\t\t\titems[#items + 1] = label
\t\t\t\t\tPRS_VIEW.labels[label] = e
\t\t\t\tend
\t\t\tend
\t\t\t-- ctrl:Set ignora quando o indice ja e 1; zera o indice pra forcar o texto do campo
\t\t\tPRS_VIEW.suppress = true
\t\t\tdd.index = 0
\t\t\tpcall(function() dd:Set(1) end)
\t\t\tPRS_VIEW.suppress = false
\t\t\tif PRS_VIEW.pageText then
\t\t\t\tPRS_VIEW.pageText.Text = string.format("Pagina %d/%d - %d jogadores", PRS_VIEW.page, pages, total)
\t\t\tend
\t\tend
\t\tfunction PRS_VIEW.build()
\t\t\tlocal out = {}
\t\t\tlocal q = tostring(PRS_VIEW.query or ""):lower():match("^%s*(.-)%s*$")
\t\t\tlocal qId = q:match("^%d+$") and q or nil
\t\t\tfor _, c in ipairs(PRS_VIEW.classOrder) do
\t\t\t\tif PRS_VIEW.cls == "*" or PRS_VIEW.cls == c then
\t\t\t\t\tlocal byPos = PRS_PLAYERS[c]
\t\t\t\t\tif byPos then
\t\t\t\t\t\tfor _, p in ipairs(PRS_VIEW.posOrder) do
\t\t\t\t\t\t\tif PRS_VIEW.pos == "*" or PRS_VIEW.pos == p then
\t\t\t\t\t\t\t\tfor _, row in ipairs(byPos[p] or {}) do
\t\t\t\t\t\t\t\t\tlocal name, id = row[1], row[2]
\t\t\t\t\t\t\t\t\tif q == "" or name:lower():find(q, 1, true) or (qId and id:sub(1, #q) == q) then
\t\t\t\t\t\t\t\t\t\tout[#out + 1] = { name = name, id = id, cls = c, pos = p }
\t\t\t\t\t\t\t\t\tend
\t\t\t\t\t\t\t\tend
\t\t\t\t\t\t\tend
\t\t\t\t\t\tend
\t\t\t\t\tend
\t\t\t\tend
\t\t\tend
\t\t\tPRS_VIEW.all = out
\t\t\tPRS_VIEW.page = 1
\t\t\tPRS_VIEW.refresh()
\t\tend

\t\tlocal tabSkin = win:Tab("Skin", "copy")
\t\tlocal skinCard = tabSkin:Card("Char Skin", "Copia a aparencia de outro jogador no SEU personagem (visual local, so voce ve) e reaplica ao renascer", { side = "left" })
\t\tlocal skinInput = track("skinUser", skinCard:Input("Nome do jogador", {
\t\t\tdefault = "", placeholder = "username, display name ou ID",
\t\t\tcallback = function(v)
\t\t\t\tSkin.pendingName = v
\t\t\t\tSkin.previewName(v)
\t\t\tend,
\t\t}))
\t\tSkin.viewport = track("skinPreview", skinCard:Viewport({ height = 220, placeholder = "Digite um nome e aperte Enter para ver a skin" }))
\t\tskinCard:Button("Atualizar preview", function() Skin.previewName(skinInput:Get()) end)
\t\tskinCard:Button("Aplicar Skin", function()
\t\t\tlocal id, label = Skin.resolve(skinInput:Get())
\t\t\tif not id then
\t\t\t\ttcsNotify("Skin: jogador nao encontrado")
\t\t\t\treturn
\t\t\tend
\t\t\tSkin.target, Skin.targetName = id, label
\t\t\tSkin.run(id, label)
\t\tend)
\t\tskinCard:Button("Restaurar minha skin", function()
\t\t\tSkin.target, Skin.targetName = nil, nil
\t\t\tSkin.run(lp.UserId, "minha skin")
\t\tend)
\t\ttrack("skinKeep", skinCard:Checkbox("Manter ao renascer", {
\t\t\tdefault = false,
\t\t\tcallback = function(v) Skin.keep = v end,
\t\t}))

\t\tlocal prsCard = tabSkin:Card("Lista PRS", "Jogadores da season 17 por classe e posicao; escolher um preenche o nome e carrega o preview", { side = "right" })
\t\ttrack("prsClass", prsCard:Dropdown("Lista PRS - classe", {
\t\t\titems = { "Todas", "X", "S+", "S", "S-", "A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D", "Sem classe" },
\t\t\tdefault = "Todas",
\t\t\tcallback = function(_, name)
\t\t\t\tPRS_VIEW.cls = (name == "Todas" and "*") or (name == "Sem classe" and "") or name or "*"
\t\t\t\tPRS_VIEW.build()
\t\t\tend,
\t\t}))
\t\ttrack("prsPos", prsCard:Dropdown("Lista PRS - posicao", {
\t\t\titems = { "Todas", "GK", "DEF", "MID", "FWD", "Sem pos" },
\t\t\tdefault = "Todas",
\t\t\tcallback = function(_, name)
\t\t\t\tPRS_VIEW.pos = (name == "Todas" and "*") or (name == "Sem pos" and "") or name or "*"
\t\t\t\tPRS_VIEW.build()
\t\t\tend,
\t\t}))
\t\ttrack("prsSearch", prsCard:Input("Lista PRS - buscar nome", {
\t\t\tdefault = "", placeholder = "parte do nome ou ID", finished = false,
\t\t\tcallback = function(v)
\t\t\t\tPRS_VIEW.query = v
\t\t\t\tPRS_VIEW.build()
\t\t\tend,
\t\t}))
\t\tlocal prsPlayer = track("prsPlayer", prsCard:Dropdown("Lista PRS - jogador", {
\t\t\titems = { "(carregando)" }, default = 1,
\t\t\tcallback = function(_, name)
\t\t\t\tif PRS_VIEW.suppress then return end
\t\t\t\tlocal entry = PRS_VIEW.labels[name]
\t\t\t\tif not entry then return end
\t\t\t\tskinInput:Set(entry.name, true)
\t\t\t\tSkin.pendingName = entry.name
\t\t\t\tSkin.previewName(entry.name)
\t\t\tend,
\t\t}))
\t\tPRS_VIEW.dd = prsPlayer
\t\t-- Card:Dropdown ignora o clique no item que ja esta marcado (Set sai quando
\t\t-- i == index); o refresh deixa o item 1 da pagina como atual, entao o wrapper
\t\t-- libera esse clique.
\t\tlocal prsPlayerSet = prsPlayer.Set
\t\tprsPlayer.Set = function(self, i, silent)
\t\t\tif not silent and i == self.index then self.index = 0 end
\t\t\treturn prsPlayerSet(self, i, silent)
\t\tend
\t\tprsCard:Button("Lista PRS - pagina anterior", function()
\t\t\tPRS_VIEW.page = PRS_VIEW.page - 1
\t\t\tPRS_VIEW.refresh()
\t\tend)
\t\tprsCard:Button("Lista PRS - proxima pagina", function()
\t\t\tPRS_VIEW.page = PRS_VIEW.page + 1
\t\t\tPRS_VIEW.refresh()
\t\tend)
\t\tlocal prsPageRow = prsCard:Label("Pagina 1/1 - 0 jogadores")
\t\tPRS_VIEW.pageText = prsPageRow:FindFirstChildWhichIsA("TextLabel")
\t\tPRS_VIEW.build()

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
\t\ttrack("avatar", avaCard:Checkbox("Copiar Avatar", {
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
\t\t\tfor _, k in ipairs({ "r", "b", "g", "l", "p", "s", "f", "a", "v", "t", "d", "sp" }) do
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
\t\t\tgd.on = false
\t\t\tgdSync()
\t\t\tSkin.keep = false
\t\t\tsync()
\t\t\tfor _, c in pairs(refs) do
\t\t\t\tif c.kind == "checkbox" then c:Set(false, true) end
\t\t\tend
\t\tend

\t\tstopTCS = function()
\t\t\tallOff()
\t\t\tstopAllGuides("stop")
\t\t\tSkin.keep, Skin.target, Skin.targetName = false, nil, nil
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
\t\t\tgd.on = refs.guide:Get() and true or false
\t\t\tdo local _, v = refs.guideTraj:Get() if v then gd.Traj = v end end
\t\t\tdo local _, v = refs.guideGoal:Get() if v then gd.Goal = v end end
\t\t\tdo local _, v = refs.guideCorner:Get() if v then gd.Corner = v end end
\t\t\tgd.AimY, gd.Power, gd.MaxSpeed = refs.guideAimY:Get(), refs.guidePower:Get(), refs.guideMaxSpeed:Get()
\t\t\tgd.Curve, gd.CurveRight, gd.Arc = refs.guideCurve:Get(), refs.guideCurveRight:Get(), refs.guideArc:Get()
\t\t\tgd.Hold, gd.HoldTime = refs.guideHold:Get(), refs.guideHoldTime:Get()
\t\t\tgd.OnlyShoot, gd.Verbose = refs.guideOnlyShoot:Get(), refs.guideVerbose:Get()
\t\t\tgdSync()
\t\t\tSkin.keep = refs.skinKeep:Get()
\t\t\tSkin.pendingName = refs.skinUser:Get()
\t\t\tdo local _, v = refs.prsClass:Get() PRS_VIEW.cls = (v == "Todas" and "*") or (v == "Sem classe" and "") or v or "*" end
\t\t\tdo local _, v = refs.prsPos:Get() PRS_VIEW.pos = (v == "Todas" and "*") or (v == "Sem pos" and "") or v or "*" end
\t\t\tPRS_VIEW.query = refs.prsSearch:Get()
\t\t\tPRS_VIEW.build()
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
\t\t\tguide = gd,
\t\t\tguideStopAll = stopAllGuides,
\t\t\tskin = Skin,
\t\t\tprs = PRS_VIEW,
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


# Renomeia os simbolos internos no build (motor e UI juntos) para nao carregar os
# nomes originais. Primeiro os pares modulo.funcao, depois tokens por palavra
# inteira; cada par e aplicado no texto todo de uma vez.
RENAMES_QUALIFIED = [
    (r"\baim\.save\b", "curveAim.lockTarget"),
    (r"\baim\.nudge\b", "curveAim.shiftTarget"),
    (r"\baim\.clear\b", "curveAim.dropTarget"),
    (r"\baim\.step\b", "curveAim.update"),
    (r"\bspass\.reset\b", "passAssist.clear"),
    (r"\bspass\.step\b", "passAssist.update"),
    (r"\bshd\.step\b", "shieldMod.update"),
    (r"\bshd\.stop\b", "shieldMod.disable"),
    (r"\bgk\.free\b", "keeperMod.release"),
    (r"\bgk\.path\b", "keeperMod.solvePath"),
    (r"\bgk\.settle\b", "keeperMod.onCatch"),
    (r"\brch\.step\b", "reachMod.update"),
    (r"\brch\.sync\b", "reachMod.refresh"),
    (r"\brch\.bind\b", "reachMod.attach"),
    (r"\bdom\.step\b", "actionMod.update"),
    (r"\bdom\.tackle\b", "actionMod.autoTackle"),
    (r"\bleg\.step\b", "legSwap.update"),
    (r"\bplat\.sync\b", "platformMod.refresh"),
    (r"\bfol\.sync\b", "followMod.refresh"),
    (r"\bava\.sync\b", "avatarMod.refresh"),
    (r"\bava\.bind\b", "avatarMod.attach"),
    (r"\bprd\.sync\b", "predictMod.refresh"),
    (r"\baui\.set\b", "arrowPanel.toggle"),
    (r"\bang\.set\b", "anglerBar.toggle"),
    (r"\bgl\.own\b", "goalGeom.pick"),
]

RENAMES_SHARED = {
    "md": "cfg",
    "hcfg": "hamboloCfg",
    "xcfg": "aimCfg",
    "xflg": "aimHooks",
    "xscfg": "setAimOpt",
    "xync": "aimRefresh",
    "xsflg": "setAimFlag",
    "xstep": "aimTicker",
    "hU": "hamboloUntil",
    "oops": "reportError",
    "rnd": "randTag",
    "bls": "ballSet",
    "isb": "isBall",
    "cons": "conns",
    "arm": "armConns",
    "gk": "keeperMod",
    "leg": "legSwap",
    "spass": "passAssist",
    "shd": "shieldMod",
    "aim": "curveAim",
}

RENAMES_ENGINE = {
    "rch": "reachMod",
    "gl": "goalGeom",
    "dom": "actionMod",
    "plat": "platformMod",
    "fol": "followMod",
    "ava": "avatarMod",
    "prd": "predictMod",
    "aui": "arrowPanel",
    "ang": "anglerBar",
    "lmb": "limbs",
    "near": "closestBall",
}

# nomes que nao podem sobrar no build
OLD_SHARED = [
    "md", "hcfg", "xcfg", "xflg", "xscfg", "xync", "xsflg", "xstep", "hU",
    "oops", "rnd", "bls", "isb", "cons", "arm", "gk", "leg", "spass", "shd",
    "aim", "skl", "seq", "wui",
]
OLD_ENGINE_ONLY = ["rch", "gl", "dom", "plat", "fol", "ava", "prd", "aui", "ang", "lmb", "near"]


def _token_pass(text: str, table: dict) -> str:
    if not table:
        return text
    rx = re.compile(r"\b(" + "|".join(sorted(table, key=len, reverse=True)) + r")\b")
    return rx.sub(lambda m: table[m.group(1)], text)


def rename_symbols(text: str, engine: bool) -> str:
    for pat, rep in RENAMES_QUALIFIED:
        text = re.sub(pat, rep, text)
    text = _token_pass(text, RENAMES_SHARED)
    if engine:
        text = _token_pass(text, RENAMES_ENGINE)
    return text


def load_prs() -> str:
    """Tabela PRS_PLAYERS (build/prs_players_s17.lua) para injetar no UI."""
    raw = PRS_SRC.read_bytes().decode("utf-8").replace("\r\n", "\n")
    head = "local PRS_PLAYERS = "
    start = raw.index(head) + len(head)
    end = raw.index("\n-- <<< PRS_PLAYERS_DATA", start)
    body = raw[start:end].rstrip()
    if not body.startswith("{") or not body.endswith("}"):
        raise SystemExit("ABORT: tabela PRS_PLAYERS invalida em prs_players_s17.lua")
    return body


def patch_engine(eng: str) -> str:
    lines = eng.split("\n")

    # 1) config do aim so em memoria (sem arquivo em disco)
    start = next(i for i, l in enumerate(lines) if l.startswith("local xcfg, xflg, xync, xstep = "))
    end = next(i for i, l in enumerate(lines) if l.startswith("local hcfg = { HamboloEnabled"))
    if end <= start:
        raise SystemExit("ABORT: bloco de config do aim fora de ordem no tcs_engine.txt")
    block = [
        "local xcfg, xflg, xync, xstep = { aim = false, aimpower = 2.5, aimmode = \"Legit\", arrows = false, perfectangler = false }, {}, nil, nil",
        "local function xscfg(k, v)",
        "\txcfg[k] = v",
        "end",
    ]
    lines[start:end] = block
    eng = "\n".join(lines)

    return eng


# Tema quadrado/mono (estilo EMF: fundo preto, caixa 0e0e0e, header 181818, destaque branco,
# canto reto, sem sombra/vidro). Aplicado so na lib embutida do TCS; o script mps.txt nao muda.
SQUARE_THEME = [
    (
        "corner()",
        r'''local function corner(o, r)
    return new("UICorner", { CornerRadius = (r == "full") and UDim.new(1, 0) or UDim.new(0, r) }, o)
end''',
        r'''local function corner(o, r)
    -- tema quadrado: todo canto e reto (pill, knob, checkbox, cards, campos)
    return new("UICorner", { CornerRadius = UDim.new(0, 0) }, o)
end''',
    ),
    (
        "COL",
        r'''local COL = {
    accent = Color3.fromRGB(0xF6, 0xC0, 0x6A),
    panel  = Color3.fromRGB(0x16, 0x18, 0x1C),
    text   = Color3.fromRGB(255, 255, 255),
    soft   = Color3.fromRGB(0xC3, 0xC5, 0xC9),
    muted  = Color3.fromRGB(0xA9, 0xAC, 0xB2),
    ink    = Color3.fromRGB(0x1B, 0x1C, 0x20),
    danger = Color3.fromRGB(0xFF, 0x8A, 0x7A),
    bubble = Color3.fromRGB(0x11, 0x11, 0x14),
    white  = Color3.new(1, 1, 1),
    black  = Color3.new(0, 0, 0),
}''',
        r'''local COL = {
    accent = Color3.fromRGB(255, 255, 255),
    panel  = Color3.fromRGB(0, 0, 0),
    card   = Color3.fromRGB(0x0E, 0x0E, 0x0E),
    header = Color3.fromRGB(0x18, 0x18, 0x18),
    text   = Color3.fromRGB(255, 255, 255),
    soft   = Color3.fromRGB(220, 220, 220),
    muted  = Color3.fromRGB(180, 180, 180),
    ink    = Color3.fromRGB(0, 0, 0),
    danger = Color3.fromRGB(0xFF, 0x8A, 0x7A),
    bubble = Color3.fromRGB(0x1A, 0x1A, 0x1A),
    white  = Color3.new(1, 1, 1),
    black  = Color3.new(0, 0, 0),
}''',
    ),
    (
        "TR",
        r'''local TR = {
    card      = 0.82, -- preto 18%
    line      = 0.93, -- branco 7%
    edge      = 0.89, -- branco 11%
    fill      = 0.92, -- branco 8%
    fillHot   = 0.87, -- branco 13%
    track     = 0.86, -- branco 14%
    switchOff = 0.82, -- branco 18%
    ring      = 0.70, -- branco 30%
}''',
        r'''local TR = {
    card      = 0.00, -- caixa solida (Card/Rail usam COL.card)
    line      = 0.86, -- divisor branco 14%
    edge      = 0.82, -- contorno branco 18%
    fill      = 0.90, -- branco 10%
    fillHot   = 0.80, -- branco 20%
    track     = 0.82, -- branco 18%
    switchOff = 0.78, -- branco 22%
    ring      = 0.58, -- branco 42%
}''',
    ),
    (
        "newShadow",
        r'''local function newShadow(parent, w, h, radius, spread, offY, strength)
    local layers = 8
    local obj = { items = {}, x = 0, y = 0, w = w, h = h, offY = offY, spread = spread }
    for i = layers, 1, -1 do
        local t = i / layers
        local g = spread * t
        local f = frame({ BackgroundColor3 = COL.black, ZIndex = 0, Name = "Shadow" }, parent)
        corner(f, radius + g)
        obj.items[#obj.items + 1] = { f = f, g = g, a = (1 - t) * (1 - t) * 0.16 * strength * 2.25 }
    end
    function obj:place(x, y, ww, hh)
        self.x, self.y, self.w, self.h = x, y, ww, hh
        for _, it in ipairs(self.items) do
            it.f.Position = px(x - it.g, y - it.g + self.offY)
            it.f.Size = px(ww + 2 * it.g, hh + 2 * it.g)
        end
    end
    function obj:set(vis)
        for _, it in ipairs(self.items) do it.f.BackgroundTransparency = 1 - it.a * vis end
    end
    function obj:destroy() for _, it in ipairs(self.items) do it.f:Destroy() end self.items = {} end
    obj:place(0, 0, w, h)
    obj:set(1)
    return obj
end''',
        r'''local function newShadow(parent, w, h, radius, spread, offY, strength)
    -- tema quadrado: sem sombra em camadas (flat)
    local obj = { items = {}, x = 0, y = 0, w = w, h = h, offY = offY, spread = spread }
    function obj:place(x, y, ww, hh) end
    function obj:set(vis) end
    function obj:destroy() end
    return obj
end''',
    ),
    (
        "blur padrao 0",
        r'''    self.blur = opts.blur or 4''',
        r'''    self.blur = opts.blur or 0''',
    ),
    (
        "header com barra",
        r'''    local header = frame({ Name = "Header", Size = px(L.menuW, L.headerH), ZIndex = 2 }, body)
    self.header = header''',
        r'''    local header = frame({ Name = "Header", Size = px(L.menuW, L.headerH), BackgroundColor3 = COL.header, BackgroundTransparency = 0, ZIndex = 2 }, body)
    frame({ Name = "HeaderLine", Position = px(0, L.headerH - 1), Size = px(L.menuW, 1), BackgroundColor3 = COL.white, BackgroundTransparency = TR.line, ZIndex = 3 }, body)
    self.header = header''',
    ),
    (
        "rail em caixa",
        r'''    local rail = frame({ Name = "Rail", Position = px(L.margin, L.headerH), Size = px(L.railW, railH), BackgroundColor3 = COL.black, BackgroundTransparency = TR.card, ZIndex = 2 }, self.body)
    corner(rail, L.cardR)''',
        r'''    local rail = frame({ Name = "Rail", Position = px(L.margin, L.headerH), Size = px(L.railW, railH), BackgroundColor3 = COL.card, BackgroundTransparency = 0, ZIndex = 2 }, self.body)
    corner(rail, L.cardR)
    stroke(rail, COL.white, TR.edge, 1)''',
    ),
    (
        "popup solido",
        r'''        Name = "Glass", Size = UDim2.fromScale(1, 1), BackgroundColor3 = mixColor(COL.panel, COL.white, lift or 0.05),
        BackgroundTransparency = 0.02, BorderSizePixel = 0, ZIndex = 2, GroupTransparency = 1,''',
        r'''        Name = "Glass", Size = UDim2.fromScale(1, 1), BackgroundColor3 = mixColor(COL.card, COL.white, lift or 0.05),
        BackgroundTransparency = 0, BorderSizePixel = 0, ZIndex = 2, GroupTransparency = 1,''',
    ),
    (
        "card em caixa com contorno",
        r'''        BackgroundColor3 = COL.black, BackgroundTransparency = TR.card, LayoutOrder = #self.cards,
    }, column)
    corner(card.frame, L.cardR)
    listLayout(card.frame, 0)''',
        r'''        BackgroundColor3 = COL.card, BackgroundTransparency = 0, LayoutOrder = #self.cards,
    }, column)
    corner(card.frame, L.cardR)
    stroke(card.frame, COL.white, TR.edge, 1)
    listLayout(card.frame, 0)''',
    ),
    (
        "campo com contorno",
        r'''    corner(field, L.fieldR)
''',
        r'''    corner(field, L.fieldR)
    stroke(field, COL.white, TR.edge, 1)
''',
    ),
    (
        "segmento com contorno",
        r'''    local box = frame({ Name = "Box", Position = px(0, L.segLabelH), Size = UDim2.new(1, 0, 0, L.fieldH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill }, row)
    corner(box, L.fieldR)
    local inner = frame({ Name = "Inner", Position = px(3, 3), Size = UDim2.new(1, -6, 1, -6) }, box)''',
        r'''    local box = frame({ Name = "Box", Position = px(0, L.segLabelH), Size = UDim2.new(1, 0, 0, L.fieldH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill }, row)
    corner(box, L.fieldR)
    stroke(box, COL.white, TR.edge, 1)
    local inner = frame({ Name = "Inner", Position = px(3, 3), Size = UDim2.new(1, -6, 1, -6) }, box)''',
    ),
    (
        "botao com contorno",
        r'''    corner(btn, L.fieldR)
''',
        r'''    corner(btn, L.fieldR)
    stroke(btn, COL.white, TR.edge, 1)
''',
    ),
    (
        "input com contorno",
        r'''    local box = frame({ Name = "Box", Position = px(0, L.segLabelH), Size = UDim2.new(1, 0, 0, L.fieldH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill }, row)
    corner(box, L.fieldR)
    local tb = new("TextBox", {''',
        r'''    local box = frame({ Name = "Box", Position = px(0, L.segLabelH), Size = UDim2.new(1, 0, 0, L.fieldH), BackgroundColor3 = COL.white, BackgroundTransparency = TR.fill }, row)
    corner(box, L.fieldR)
    stroke(box, COL.white, TR.edge, 1)
    local tb = new("TextBox", {''',
    ),
    (
        "linha de config em caixa",
        r'''        local row = frame({ Name = name, Size = UDim2.new(1, 0, 0, L.configRowH), BackgroundColor3 = COL.black, BackgroundTransparency = TR.card, LayoutOrder = index }, tab.left)''',
        r'''        local row = frame({ Name = name, Size = UDim2.new(1, 0, 0, L.configRowH), BackgroundColor3 = COL.card, BackgroundTransparency = 0, LayoutOrder = index }, tab.left)''',
    ),
    (
        "hover da linha de config",
        r'''            row.BackgroundColor3 = mixColor(COL.black, COL.white, v)
            row.BackgroundTransparency = lerp(TR.card, TR.fillHot, v)''',
        r'''            row.BackgroundColor3 = mixColor(COL.card, COL.white, v)
            row.BackgroundTransparency = lerp(0, 0.45, v)''',
    ),
    (
        "settings: menu/look",
        r'''    local menu = tab:Card("Menu", "Section description", { side = "left" })
    local key = menu:Keybind("Menu key", { default = self.menuKey, stateless = true, flag = "sirocco:menu_key" })
    key.onBind = function(k) self.menuKey = k end

    local look = tab:Card("Look", "Section description", { side = "right" })
    look:Color("Accent color", { default = self.accent, opacity = false, flag = "sirocco:accent", callback = function(c) self:SetAccent(c) end })
    look:Slider("Glass opacity", { min = 40, max = 100, default = self.opacity, format = "%.0f%%", flag = "sirocco:opacity", callback = function(v) self:SetOpacity(v) end })
    look:Slider("Blur", { min = 2, max = 5, default = self.blur, format = "%.0f", flag = "sirocco:blur", callback = function(v) self:SetBlur(v) end })''',
        r'''    local menu = tab:Card("Menu", "Tecla que abre e fecha o menu (RightShift tambem fecha)", { side = "left" })
    local key = menu:Keybind("Menu key", { default = self.menuKey, stateless = true, flag = "sirocco:menu_key" })
    key.onBind = function(k) self.menuKey = k end

    local look = tab:Card("Look", "Cor de destaque e opacidade do painel (100% = solido)", { side = "right" })
    look:Color("Accent color", { default = self.accent, opacity = false, flag = "sirocco:accent", callback = function(c) self:SetAccent(c) end })
    look:Slider("Opacity", { min = 40, max = 100, default = self.opacity, format = "%.0f%%", flag = "sirocco:opacity", callback = function(v) self:SetOpacity(v) end })
    look:Slider("Blur", { min = 0, max = 5, default = self.blur, format = "%.0f", flag = "sirocco:blur", callback = function(v) self:SetBlur(v) end })''',
    ),
]


def square_theme(lib: str) -> str:
    for name, old, new in SQUARE_THEME:
        n = lib.count(old)
        if n != 1:
            raise SystemExit(f"ABORT: tema quadrado '{name}': esperava 1 trecho, achei {n}")
        lib = lib.replace(old, new)
    return lib


def load_sirocco() -> str:
    raw = SRC.read_bytes().decode("utf-8").replace("\r\n", "\n")
    lines = raw.split("\n")
    if lines[SIROCCO_FIRST - 1] != "local __siroccoCache":
        raise SystemExit("ABORT: linha 2 de script mps.txt nao e 'local __siroccoCache'")
    if lines[SIROCCO_LAST - 1] != "end" or lines[SIROCCO_LAST - 2] != "    return __siroccoCache":
        raise SystemExit("ABORT: fim da lib Sirocco nao esta nas linhas 3144/3145")
    lib = "\n".join(lines[SIROCCO_FIRST - 1:SIROCCO_LAST])
    lib = square_theme(lib)
    # tira o nome antigo que sobrou nos comentarios/avisos da camada de compatibilidade
    lib = lib.replace("(usados pelas groupboxes do Wyse)", "(usados pelas groupboxes)")
    lib = lib.replace("o script Wyse chama", "o script chama")
    lib = lib.replace('warn("[Wyse] erro no callback de ', 'warn("[Sirocco] erro no callback de ')
    if "Wyse" in lib:
        raise SystemExit("ABORT: sobrou 'Wyse' na lib Sirocco")
    return lib


def build() -> str:
    eng = patch_engine(ENGINE.read_bytes().decode("utf-8").replace("\r\n", "\n"))
    if "\r" in eng:
        raise SystemExit("ABORT: CR sobrou no motor")
    eng = rename_symbols(eng, True)
    sirocco = load_sirocco()
    ui = rename_symbols(UI, False).replace("{{PRS_DATA}}", load_prs())
    if "{{PRS_DATA}}" in ui:
        raise SystemExit("ABORT: placeholder {{PRS_DATA}} nao foi substituido")
    for old in OLD_SHARED:
        for label, part in (("motor", eng), ("UI", ui)):
            if re.search(r"\b" + re.escape(old) + r"\b", part):
                raise SystemExit(f"ABORT: nome antigo '{old}' sobrou no {label}")
    for old in OLD_ENGINE_ONLY:
        if re.search(r"\b" + re.escape(old) + r"\b", eng):
            raise SystemExit(f"ABORT: nome antigo '{old}' sobrou no motor")

    parts = [
        HEADER,
        sirocco,
        "",
        "local Sirocco = __loadSirocco()",
        "",
        "local TCSModule = (function()",
        "\tlocal tcsNotify, tcsMod",
        eng,
        ui,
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
