#!/usr/bin/env python3
"""Gera wyse_tcs.lua (build standalone do jogo novo) a partir de "script mps.txt".

Jogo novo: GameId 4743794878 / PlaceId 17028263624 ("Servidor Privado" / guigoals).
Base = Wyse + Sirocco original (sem os ajustes do CBM e sem a aba EMF).

Quando IS_TCS: cria a aba "TCS" no Wyse e roda o motor do vea hub tcs (arquivo
tcs_engine.txt = linhas 3..2306 do "vea hub tcs.txt", sem a UI WindUI, sem o painel
de keybinds e sem o download do icone), ligado aos mesmos toggles/sliders:
Reach, Ball Reach, Shield, Silent Aim Pass, Ball Predict, Silent Aim, GK (Auto Catch /
Auto Dive / Auto dive legitclick), Auto Tackle, Auto Domain, Auto Leg, Auto Skill,
Auto Follow, Hambolo, Platform Spoofer, Avatar Stealer.

Fora do TCS nada disso e criado: o Wyse base roda como sempre.
Cada substituicao exige exatamente 1 ocorrencia; se algo nao casar, aborta sem escrever.
"""
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / "script mps.txt"
ENGINE = ROOT / "tcs_engine.txt"
DST = ROOT / "wyse_tcs.lua"
DIST = ROOT.parent / "dist" / "wyse_tcs.lua"


TCS_UI = r'''
    -- === UI Wyse/Sirocco ======================================================
    -- No vea hub isso era um painel WindUI + painel flutuante de keybinds. Aqui os
    -- mesmos campos viram toggles/sliders/dropdowns do Wyse; keybinds ficam nos
    -- keypickers dos toggles principais (SyncToggleState, igual a aba EMF).
    md.r.sz = md.r.sz or 10
    md.b.sz = md.b.sz or 10
    md.g.cr = md.g.cr or 7

    local tcsOffFns = {}
    local function tcsTrack(obj)
        tcsOffFns[#tcsOffFns + 1] = function()
            pcall(function() obj:SetValue(false) end)
        end
        return obj
    end
    local function tcsKey(obj, idx, text)
        obj:AddKeyPicker(idx .. "Keybind", {
            Default = "None",
            Text = text or "Toggle Key",
            SyncToggleState = true,
            Mode = "Toggle",
        })
        return tcsTrack(obj)
    end

    -- ---------------- Reach ----------------
    local grpReach = Tabs.TCS:AddLeftGroupbox("TCS Reach")
    local reachTog, reachInfTog, ballReachTog
    reachTog = grpReach:AddToggle("TCSReachToggle", {
        Text = "Reach",
        Default = false,
        Tooltip = "Alcanca a bola: hook em Position + GetPartBoundsInBox e firetouchinterest nos membros a cada 0.03 s; claim por ChangeOwner quando a bola esta livre. Desligue o Reach do Wyse base (os dois hookam __index/__namecall).",
        Callback = function(on)
            md.r.on = on
            if on and md.b.on then
                md.b.on = false
                if ballReachTog then pcall(function() ballReachTog:SetValue(false) end) end
            end
            sync()
        end,
    })
    reachTog = tcsKey(reachTog, "TCSReach", "Reach Toggle")
    reachInfTog = grpReach:AddToggle("TCSReachInfToggle", {
        Text = "Infinite Reach",
        Default = false,
        Tooltip = "Sem limite de distancia: pick devolve a bola sempre",
        Callback = function(on)
            md.r.inf = on
            if on and md.r.on then
                md.r.on = false
                if reachTog then pcall(function() reachTog:SetValue(false) end) end
            end
            sync()
        end,
    })
    grpReach:AddSlider("TCSReachSizeSlider", {
        Text = "Reach Size (studs)",
        Default = md.r.sz,
        Min = 0.5,
        Max = 100,
        Rounding = 1,
        Tooltip = "Distancia maxima bola-corpo para o Reach atuar; tambem e o raio do visualizador (x2)",
        Callback = function(v)
            md.r.sz = v
            sync()
        end,
    })
    grpReach:AddToggle("TCSReachVisToggle", {
        Text = "Visualizer",
        Default = false,
        Tooltip = "Esfera no alvo do Reach",
        Callback = function(on)
            md.r.vis = on
            sync()
        end,
    }):AddColorPicker("TCSReachVisColor", {
        Default = md.r.c,
        Title = "Visualizer Color",
        Transparency = 1 - md.r.a,
        Callback = function(c)
            md.r.c = c
        end,
    })
    grpReach:AddSlider("TCSReachVisTransSlider", {
        Text = "Visualizer Transparency",
        Default = md.r.a,
        Min = 0,
        Max = 1,
        Rounding = 2,
        Callback = function(v)
            md.r.a = v
        end,
    })

    -- ---------------- Ball Reach ----------------
    local grpBallReach = Tabs.TCS:AddLeftGroupbox("TCS Reach Ball")
    ballReachTog = grpBallReach:AddToggle("TCSBallReachToggle", {
        Text = "Ball Reach",
        Default = false,
        Tooltip = "Reach com o alcance/visualizador na bola (tamanho = distancia maxima membro-bola)",
        Callback = function(on)
            md.b.on = on
            if on then
                if md.r.on then
                    md.r.on = false
                    if reachTog then pcall(function() reachTog:SetValue(false) end) end
                end
                if md.r.inf then
                    md.r.inf = false
                    if reachInfTog then pcall(function() reachInfTog:SetValue(false) end) end
                end
            end
            sync()
        end,
    })
    ballReachTog = tcsKey(ballReachTog, "TCSBallReach", "Ball Reach Toggle")
    grpBallReach:AddSlider("TCSBallReachSizeSlider", {
        Text = "Ball Reach Size (studs)",
        Default = md.b.sz,
        Min = 0.5,
        Max = 100,
        Rounding = 1,
        Tooltip = "Distancia maxima dos membros ate a bola",
        Callback = function(v)
            md.b.sz = v
            sync()
        end,
    })
    grpBallReach:AddToggle("TCSBallReachVisToggle", {
        Text = "Visualizer",
        Default = false,
        Tooltip = "Esfera na bola",
        Callback = function(on)
            md.b.vis = on
            sync()
        end,
    }):AddColorPicker("TCSBallReachVisColor", {
        Default = md.b.c,
        Title = "Visualizer Color",
        Transparency = 1 - md.b.a,
        Callback = function(c)
            md.b.c = c
        end,
    })
    grpBallReach:AddSlider("TCSBallReachVisTransSlider", {
        Text = "Visualizer Transparency",
        Default = md.b.a,
        Min = 0,
        Max = 1,
        Rounding = 2,
        Callback = function(v)
            md.b.a = v
        end,
    })

    -- ---------------- Shield ----------------
    local grpShield = Tabs.TCS:AddLeftGroupbox("TCS Shield")
    local shieldTog = grpShield:AddToggle("TCSShieldToggle", {
        Text = "Shield",
        Default = false,
        Tooltip = "Trava a posse: 7x ChangeOwner + ChangeValue por TPS a <= Shield Range, a cada 0.02 s",
        Callback = function(on)
            md.s.on = on
            sync()
        end,
    })
    tcsKey(shieldTog, "TCSShield", "Shield Toggle")
    grpShield:AddSlider("TCSShieldRangeSlider", {
        Text = "Shield Range (studs)",
        Default = md.s.r,
        Min = 2,
        Max = 12,
        Rounding = 0,
        Tooltip = "So trava bolas (TPS) dentro desse raio do HRP",
        Callback = function(v)
            md.s.r = v
        end,
    })

    -- ---------------- Silent Aim Pass ----------------
    local grpSpass = Tabs.TCS:AddLeftGroupbox("TCS Silent Aim Pass")
    local spassTog = grpSpass:AddToggle("TCSSpassToggle", {
        Text = "Silent Aim Pass",
        Default = false,
        Tooltip = "Corrige a direcao da bola no piersching (BodyVelocity com nome do player, >= 40 studs/s) para o aliado mais aberto",
        Callback = function(on)
            md.sp.on = on
            spass.reset()
            sync()
        end,
    })
    tcsKey(spassTog, "TCSSpass", "Silent Aim Pass Toggle")

    -- ---------------- Silent Aim ----------------
    local grpAim = Tabs.TCS:AddLeftGroupbox("TCS Silent Aim")
    grpAim:AddDropdown("TCSAimModeDropdown", {
        Values = { "Legit", "Blatant" },
        Default = xcfg.aimmode,
        Text = "Aim Mode",
        Callback = function(v)
            local m = type(v) == "table" and v[1] or v
            if m == "Legit" or m == "Blatant" then xscfg("aimmode", m) end
        end,
    })
    local aimTog = grpAim:AddToggle("TCSAimToggle", {
        Text = "Silent Aim",
        Default = false,
        Tooltip = "Curva a bola em voo (velocidade horizontal >= 8 studs/s) para o alvo salvo; clique em Set Target para marcar o ponto",
        Callback = function(on)
            xsflg("aim", on)
            if on then aim.save(true) end
        end,
    })
    tcsKey(aimTog, "TCSAim", "Silent Aim Toggle")
    grpAim:AddSlider("TCSAimPowerSlider", {
        Text = "Curve Strength",
        Default = xcfg.aimpower,
        Min = 1,
        Max = 5,
        Rounding = 1,
        Callback = function(v)
            xscfg("aimpower", v)
        end,
    })
    grpAim:AddButton("TCSAimTargetBtn", {
        Text = "Set Target (mira no centro da camera)",
        Func = function()
            aim.save()
        end,
    })
    grpAim:AddToggle("TCSAimArrowsToggle", {
        Text = "Arrows (mover alvo)",
        Default = false,
        Tooltip = "Mostra o painel nas setas para ajustar o alvo salvo (up/down/left/right)",
        Callback = function(on)
            xsflg("arrows", on)
        end,
    })
    grpAim:AddToggle("TCSAimAnglerToggle", {
        Text = "Perfect angler bar",
        Default = false,
        Tooltip = "Trava AngleBarValue em 27 (R) / 13 (normal) enquanto segura R ou T",
        Callback = function(on)
            xsflg("perfectangler", on)
        end,
    })

    -- ---------------- GK ----------------
    local grpGK = Tabs.TCS:AddLeftGroupbox("TCS GK")
    local gkCatchTog = grpGK:AddToggle("TCSGKCatchToggle", {
        Text = "Auto Catch",
        Default = false,
        Tooltip = "Goleiro: chama ToolManagement.CatchTheBall() + firetouchinterest quando a bola vem pro gol",
        Callback = function(on)
            md.g.catch = on
            sync()
        end,
    })
    tcsKey(gkCatchTog, "TCSGKCatch", "Auto Catch Toggle")
    grpGK:AddSlider("TCSGKCatchRangeSlider", {
        Text = "Catch Range (studs)",
        Default = md.g.cr,
        Min = 3,
        Max = 45,
        Rounding = 0,
        Tooltip = "Distancia maxima bola-HRP para o Auto Catch",
        Callback = function(v)
            md.g.cr = v
        end,
    })
    local gkDiveTog = grpGK:AddToggle("TCSGKDiveToggle", {
        Text = "Auto Dive",
        Default = false,
        Tooltip = "Goleiro: calcula a bola e dispara o mergulho (firesignal nos botoes GK do Start.ImageLabel)",
        Callback = function(on)
            md.g.dive = on
            sync()
        end,
    })
    tcsKey(gkDiveTog, "TCSGKDive", "Auto Dive Toggle")
    local gkLegitTog = grpGK:AddToggle("TCSGKLegitDiveToggle", {
        Text = "Auto dive legitclick",
        Default = false,
        Tooltip = "Mesmo mergulho, porem clicando os botoes da GKFrame (golpe legitimo de input)",
        Callback = function(on)
            md.g.legitdive = on
            sync()
        end,
    })
    tcsKey(gkLegitTog, "TCSGKLegitDive", "Auto dive legitclick Toggle")

    -- ---------------- Auto Tackle ----------------
    local grpTackle = Tabs.TCS:AddRightGroupbox("TCS Auto Tackle")
    local tackleTog = grpTackle:AddToggle("TCSTackleToggle", {
        Text = "Auto Tackle",
        Default = false,
        Tooltip = "ChangeOwner(b, \"Tackle\") quando a bola passa perto de um rival",
        Callback = function(on)
            md.t.on = on
            sync()
        end,
    })
    tcsKey(tackleTog, "TCSTackle", "Auto Tackle Toggle")
    grpTackle:AddSlider("TCSTackleMsSlider", {
        Text = "Tackle Ms",
        Default = md.t.ms,
        Min = 1,
        Max = 1000,
        Rounding = 0,
        Tooltip = "Intervalo minimo entre tackles (ms)",
        Callback = function(v)
            md.t.ms = v
        end,
    })
    grpTackle:AddToggle("TCSTackleReachToggle", {
        Text = "Custom Reach",
        Default = false,
        Tooltip = "Usa Reach Size em vez da distancia padrao do tackle",
        Callback = function(on)
            md.t.reach = on
        end,
    })
    grpTackle:AddSlider("TCSTackleReachSizeSlider", {
        Text = "Reach Size (studs)",
        Default = md.t.rs,
        Min = 1,
        Max = 45,
        Rounding = 1,
        Callback = function(v)
            md.t.rs = v
        end,
    })

    -- ---------------- Auto Domain ----------------
    local grpDom = Tabs.TCS:AddRightGroupbox("TCS Auto Domain")
    local domTog = grpDom:AddToggle("TCSDomainToggle", {
        Text = "Auto Domain",
        Default = false,
        Tooltip = "Domina a bola que chega: Chest / Stop Ball / Precision Dribble (firesignal ou KeyF/KeyQ)",
        Callback = function(on)
            md.d.on = on
            sync()
        end,
    })
    tcsKey(domTog, "TCSDomain", "Auto Domain Toggle")
    grpDom:AddDropdown("TCSDomainMoveDropdown", {
        Values = { "chest", "stop ball", "precision dribble" },
        Default = md.d.mv,
        Text = "Move",
        Callback = function(v)
            md.d.mv = v
        end,
    })
    grpDom:AddSlider("TCSDomainDistSlider", {
        Text = "Distance (studs)",
        Default = md.d.dist,
        Min = 1,
        Max = 30,
        Rounding = 0,
        Callback = function(v)
            md.d.dist = v
        end,
    })
    grpDom:AddSlider("TCSDomainCdSlider", {
        Text = "Cooldown (s)",
        Default = md.d.cd,
        Min = 0,
        Max = 0.5,
        Rounding = 2,
        Callback = function(v)
            md.d.cd = v
        end,
    })
    grpDom:AddToggle("TCSDomainReachToggle", {
        Text = "Custom Reach",
        Default = false,
        Tooltip = "Usa Reach Size em vez de Distance",
        Callback = function(on)
            md.d.reach = on
        end,
    })
    grpDom:AddSlider("TCSDomainReachSizeSlider", {
        Text = "Reach Size (studs)",
        Default = md.d.rs,
        Min = 1,
        Max = 45,
        Rounding = 1,
        Callback = function(v)
            md.d.rs = v
        end,
    })

    -- ---------------- Auto Leg ----------------
    local grpLeg = Tabs.TCS:AddRightGroupbox("TCS Auto Leg")
    local legTog = grpLeg:AddToggle("TCSLegToggle", {
        Text = "Auto Leg",
        Default = false,
        Tooltip = "Troca o pe (ToolManagement.Set R/L + check) conforme o lado de onde a bola chega e atualiza o botao Foot",
        Callback = function(on)
            md.l.on = on
            sync()
        end,
    })
    tcsKey(legTog, "TCSLeg", "Auto Leg Toggle")

    -- ---------------- Auto Skill ----------------
    local grpSkill = Tabs.TCS:AddRightGroupbox("TCS Auto Skill")
    local skillTog = grpSkill:AddToggle("TCSSkillToggle", {
        Text = "Auto Skill",
        Default = false,
        Tooltip = "Com a bola e um rival perto: executa a skill (inputs das GuiButton via firesignal; os KeyX achados por filtergc)",
        Callback = function(on)
            md.sk.on = on
            sync()
        end,
    })
    tcsKey(skillTog, "TCSSkill", "Auto Skill Toggle")
    grpSkill:AddDropdown("TCSSkillModeDropdown", {
        Values = { "lateral", "drag back", "lambreta", "fake shot", "custom" },
        Default = md.sk.mode,
        Text = "Mode",
        Callback = function(v)
            md.sk.mode = v
        end,
    })
    grpSkill:AddSlider("TCSSkillDelaySlider", {
        Text = "Delay Ms",
        Default = md.sk.delay,
        Min = 100,
        Max = 800,
        Rounding = 0,
        Tooltip = "Espera entre skills (ms)",
        Callback = function(v)
            md.sk.delay = v
        end,
    })
    grpSkill:AddDivider()
    for i = 1, 10 do
        local key = "k" .. i
        local cur = md.sk[key]
        grpSkill:AddInput("TCSSkillKeyInput" .. i, {
            Text = "Skill " .. i .. " (custom)",
            Default = (cur == nil or cur == "none") and "" or cur,
            Placeholder = "q / e / r / t / y / f / g / h / z / x / c / v / b / n / m",
            Callback = function(v)
                local s = string.lower(string.match(tostring(v or ""), "^%s*(.-)%s*$") or "")
                if s == "" then s = "none" end
                md.sk[key] = s
            end,
        })
    end

    -- ---------------- Auto Follow ----------------
    local grpFollow = Tabs.TCS:AddRightGroupbox("TCS Auto Follow")
    local followTog = grpFollow:AddToggle("TCSFollowToggle", {
        Text = "Follow ball",
        Default = false,
        Tooltip = "Humanoid:Move() na direcao da bola com previsao (para quando voce move o controle)",
        Callback = function(on)
            md.f.on = on
            sync()
        end,
    })
    tcsKey(followTog, "TCSFollow", "Follow ball Toggle")
    grpFollow:AddToggle("TCSFollowJoyToggle", {
        Text = "Joystick (thumbstick legit)",
        Default = md.f.joy == true,
        Tooltip = "Usa o controle do PlayerModule (ctl:Move) em vez de Humanoid:Move; mostra o joystick na tela",
        Callback = function(on)
            md.f.joy = on
            sync()
        end,
    })

    -- ---------------- Hambolo ----------------
    local grpHambolo = Tabs.TCS:AddRightGroupbox("TCS Hambolo")
    local hamboloTog = grpHambolo:AddToggle("TCSHamboloToggle", {
        Text = "Hambolo",
        Default = false,
        Tooltip = "No pulo: levanta a bola (AssemblyLinearVelocity.Y) por ~0.22 s para passar por cima do rival",
        Callback = function(on)
            hcfg.HamboloEnabled = on
            if not on then hU = 0 end
            sync()
        end,
    })
    tcsKey(hamboloTog, "TCSHambolo", "Hambolo Toggle")
    grpHambolo:AddSlider("TCSHamboloHeightSlider", {
        Text = "Hambolo Height (1..5)",
        Default = hcfg.AlturaHambolo,
        Min = 1,
        Max = 5,
        Rounding = 0,
        Callback = function(v)
            hcfg.AlturaHambolo = v
        end,
    })
    grpHambolo:AddToggle("TCSHamboloJumpToggle", {
        Text = "Auto Jump",
        Default = false,
        Tooltip = "Pula sozinho quando a bola chega perto no ar/na frente",
        Callback = function(on)
            hcfg.AutoJump = on
            sync()
        end,
    })
    grpHambolo:AddToggle("TCSHamboloDomToggle", {
        Text = "Auto Domain (bola caindo)",
        Default = false,
        Tooltip = "Quando o Hambolo levanta a bola, domina ao cair (mesmo Move/Cd do Auto Domain)",
        Callback = function(on)
            hcfg.AutoDomain = on
            sync()
        end,
    })

    -- ---------------- Ball Predict ----------------
    local grpPredict = Tabs.TCS:AddRightGroupbox("TCS Ball Predict")
    grpPredict:AddToggle("TCSPredictToggle", {
        Text = "Ball Predict (trajetoria)",
        Default = false,
        Tooltip = "Trajetoria prevista da bola em triangulos + circulo de pouso",
        Callback = function(on)
            md.v.on = on
            sync()
        end,
    }):AddColorPicker("TCSPredictColor", {
        Default = md.v.c,
        Title = "Predict Color",
        Callback = function(c)
            md.v.c = c
        end,
    })

    -- ---------------- Misc ----------------
    local grpMisc = Tabs.TCS:AddRightGroupbox("TCS Misc")
    grpMisc:AddToggle("TCSPlatformToggle", {
        Text = "Platform Spoofer",
        Default = false,
        Tooltip = "Forca lp.Platform via ReplicatedStorage.Client:FireServer(\"Platform\", 1|2|3) e mantem o atributo",
        Callback = function(on)
            md.p.on = on
            sync()
        end,
    })
    grpMisc:AddDropdown("TCSPlatformDropdown", {
        Values = { "pc", "mobile", "console" },
        Default = md.p.v,
        Text = "Platform",
        Callback = function(v)
            md.p.v = v
            sync()
        end,
    })
    grpMisc:AddDivider()
    grpMisc:AddToggle("TCSAvaToggle", {
        Text = "Avatar Stealer",
        Default = false,
        Tooltip = "Veste no seu personagem os acessorios/corpo de outro jogador (mesmo esquema do vea hub)",
        Callback = function(on)
            md.a.on = on
            sync()
        end,
    })
    grpMisc:AddInput("TCSAvaNameInput", {
        Text = "Username (avatar)",
        Default = md.a.n or "",
        Placeholder = "username robux",
        Callback = function(v)
            md.a.n = tostring(v or "")
            sync()
        end,
    })
    grpMisc:AddDivider()
    grpMisc:AddButton("TCSStopAllBtn", {
        Text = "Desligar tudo (TCS)",
        DoubleClick = false,
        Func = function()
            for _, m in md do if m.on then m.on = false end end
            md.g.dive, md.g.catch, md.g.legitdive = false, false, false
            md.r.inf = false
            hcfg.HamboloEnabled, hcfg.AutoJump, hcfg.AutoDomain = false, false, false
            hU = 0
            for _, f in tcsOffFns do f() end
            sync()
        end,
    })

    -- === teardown (chamado por _G.Wyse.unload) ================================
    local function stopTCS()
        for _, m in md do if m.on then m.on = false end end
        md.g.dive, md.g.catch, md.g.legitdive = false, false, false
        md.r.inf = false
        hcfg.HamboloEnabled, hcfg.AutoJump, hcfg.AutoDomain = false, false, false
        md.p.on, md.a.on = false, false
        hU = 0
        for _, f in tcsOffFns do f() end
        sync()
        shd.stop()
        gk.stop()
        if xstep then pcall(function() xstep:Disconnect() end); xstep = nil end
        if jC then pcall(function() jC:Disconnect() end); jC = nil end
        ang.set(false)
        aim.clear()
        aui.set(false)
        for _, c in cons do pcall(function() c:Disconnect() end) end
        for _, c in arm do pcall(function() c:Disconnect() end) end
        table.clear(cons)
        table.clear(arm)
    end

    xync()

    return {
        active = true,
        config = md,
        aim = xcfg,
        hambolo = hcfg,
        sync = sync,
        aimSync = xync,
        stop = stopTCS,
    }
end)()
'''


def build_module() -> str:
    eng = ENGINE.read_text(encoding="utf-8").replace("\r\n", "\n")
    # Load limpo: o vea hub lia "wolfztcscfg.json" (aim/arrows/perfectangler podiam
    # nascer ligados). No Wyse nada nasce ligado; o resto do motor fica igual.
    old = (
        'local xcfg_name, xsq = "wolfztcscfg.json", false\n'
        'if isfile and readfile then\n'
        '\tlocal ok, d = pcall(function() return hs:JSONDecode(readfile(xcfg_name)) end)\n'
        '\tif ok and type(d) == "table" then\n'
        '\t\tfor k, v in xcfg do\n'
        '\t\t\tif type(d[k]) == type(v) then xcfg[k] = d[k] end\n'
        '\t\tend\n'
        '\tend\n'
        'end\n'
    )
    new = (
        'local xcfg_name, xsq = "wolfztcscfg.json", false\n'
        '-- load limpo: nao le o wolfztcscfg.json do vea hub (Silent Aim nasce desligado)\n'
    )
    if eng.count(old) != 1:
        raise SystemExit("ABORT: bloco de leitura do wolfztcscfg.json nao casou 1 vez no tcs_engine.txt")
    eng = eng.replace(old, new, 1)

    head = (
        "-- === [TCS] ==================================================================\n"
        "-- Aba do jogo novo (GameId 4743794878 / PlaceId 17028263624). Motor do vea hub tcs\n"
        '-- (tcs_engine.txt = linhas 3..2306 do "vea hub tcs.txt", sem WindUI, sem o painel\n'
        "-- de keybinds e sem o icone) ligado aos toggles do Wyse/Sirocco. So existe em IS_TCS.\n"
        "local TCSModule = (function()\n"
        "    if not IS_TCS then return { active = false, stop = function() end } end\n"
    )
    return head + eng + TCS_UI


def main() -> int:
    module = build_module()
    raw = SRC.read_bytes().decode("utf-8")
    text = raw.replace("\r\n", "\n")

    patches = [
        (
            "IS_TCS: detecta o jogo novo (GameId 4743794878 / PlaceId 17028263624)",
            "-- Wyse + UI Sirocco (Luau)\nlocal __siroccoCache",
            "-- Wyse + UI Sirocco (Luau)\n"
            "-- TCS: build standalone do jogo novo (GameId 4743794878 / PlaceId 17028263624).\n"
            "-- Fora dele o script roda exatamente como o Wyse base.\n"
            "local IS_TCS = game.GameId == 4743794878 or game.PlaceId == 17028263624\n"
            "local __siroccoCache",
        ),
        (
            "aba TCS criada entre Visuals e Settings, so em IS_TCS",
            'Tabs.Visuals = Window:AddTab("Visuals", "eye")\n'
            'Tabs.Config = Window:AddTab("Settings", "settings")\n',
            'Tabs.Visuals = Window:AddTab("Visuals", "eye")\n'
            'if IS_TCS then Tabs.TCS = Window:AddTab("TCS", "target") end\n'
            'Tabs.Config = Window:AddTab("Settings", "settings")\n',
        ),
        (
            "modulo TCS (motor + UI Sirocco) logo apos a criacao das abas",
            'Tabs.Config = Window:AddTab("Settings", "settings")\n'
            'ReachGroup = Tabs.Reach:AddLeftGroupbox("Bigfoot")\n',
            'Tabs.Config = Window:AddTab("Settings", "settings")\n'
            + module
            + 'ReachGroup = Tabs.Reach:AddLeftGroupbox("Bigfoot")\n',
        ),
        (
            "unload chama TCSModule.stop()",
            "        p16_v1(function()\n"
            "            stopBallCurve()\n"
            "            do return end\n"
            "        end)\n",
            "        p16_v1(function()\n"
            "            stopBallCurve()\n"
            "            do return end\n"
            "        end)\n"
            "        p16_v1(function()\n"
            "            TCSModule.stop()\n"
            "            do return end\n"
            "        end)\n",
        ),
        (
            "_G.Wyse expoe isTCS/tcs",
            "_G.Wyse = { config = moveConfig, smooth = autoguardConfig, boosters = boosterState, setFrameUnlock = setFrameUnlock, unload = function()",
            "_G.Wyse = { isTCS = IS_TCS, tcs = TCSModule, config = moveConfig, smooth = autoguardConfig, boosters = boosterState, setFrameUnlock = setFrameUnlock, unload = function()",
        ),
    ]

    for label, old, new in patches:
        n = text.count(old)
        if n != 1:
            print(f"ABORT: '{label}' casou {n} vezes (esperado 1)")
            return 1
        text = text.replace(old, new, 1)

    out = text.replace("\n", "\r\n").encode("utf-8")
    DST.write_bytes(out)
    DIST.parent.mkdir(parents=True, exist_ok=True)
    DIST.write_bytes(out)
    print(f"ok: {DST.name} {len(out)} bytes ({len(text.splitlines())} linhas)")
    print(f"ok: dist/{DIST.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
