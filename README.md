# Wyse — CBM, EMF Futsal e TCS

Duas builds saem do menu **Wyse** (`build/script mps.txt`) e a do TCS e standalone na UI nativa do Sirocco (lib Sirocco + motor TCS); nenhuma carrega codigo da outra:

- `dist/wyse_emf.lua` — build do **[EMF] Futsal** (`GameId 10774027564` / `PlaceId 121477099199072`): Wyse + aba **EMF Futsal** (chute teleguiado até o gol, tipo míssil). Sem o HUB CBM (403.121 bytes)
- `dist/wyse_cbm.lua` — build do **[CBM] HUB** (`GameId 5449948450`): Wyse + HUB CBM + Char Skin/lista PRS. Sem a aba EMF (363.150 bytes)
- `dist/wyse_tcs.lua` ? build do **TCS** (`GameId 4743794878` / `PlaceId 17028263624`): script **standalone** na UI nativa do **Sirocco** (sem Wyse base, sem aba) com o motor TCS: abas Bola (Reach, Reach Ball, Shield, Ball ESP, Ball Trail, Ball Predict), Auto (Auto Tackle, Auto Domain, Auto Leg, Auto Follow, Hambolo), GK, Silent Aim (Silent Aim Pass, Silent Aim, Teleguiado), Skin (Char Skin, Lista PRS) e Misc, mais Configs e Settings (353.310 bytes)
- `dist/emf_pitch_assist.lua` — assist EMF standalone (mesma lógica teleguiada, sem o Wyse; 24.001 bytes)
- `loader.luau` — loader remoto (raw.githubusercontent → jsDelivr → build local do Workspace; escolhe o `dist/` pelo `GameId`/`PlaceId`; 9.229 bytes)

## Estrutura

```
loader.luau                 loader remoto (gerado por build/make_loader.py)
VERSION                     versão do build
dist/
  wyse_emf.lua              build do EMF Futsal (Wyse + aba EMF, sem CBM)
  wyse_cbm.lua              build do CBM (Wyse + HUB CBM, sem aba EMF)
  wyse_tcs.lua              build do TCS (standalone: UI nativa Sirocco + motor TCS)
  emf_pitch_assist.lua      standalone
build/
  script mps.txt            fonte base do Wyse
  patch_wyse_cbm.py         script mps.txt -> wyse_cbm.lua (HUB CBM, gate IS_CBM)
  patch_wyse_emf_only.py    script mps.txt -> wyse_emf.lua (EMF_MODULE de patch_wyse_emf.py; sem CBM)
  patch_tcs_sirocco.py      script mps.txt (lib Sirocco, linhas 2..3145) + tcs_engine.txt -> wyse_tcs.lua (script standalone do TCS, UI nativa Sirocco)
  tcs_engine.txt            motor TCS (sem UI externa, sem painel de keybinds e sem download de icone)
  patch_wyse_emf.py         modulo EMF_MODULE (importado por patch_wyse_emf_only.py)
  wyse_cbm.lua              build do CBM (copia de build)
  wyse_emf.lua              build do EMF (copia de build)
  wyse_tcs.lua              build do TCS (copia de build)
  loader.template.luau      template do loader (marcadores __OWNER_REPO__ / __BRANCH__)
  make_loader.py            injeta owner/repo + branch no template e escreve loader.luau
  gen_prs_list.py           prstracker.gg -> prs_players_s17.json + prs_players_s17.lua (lista PRS)
  prs_players_s17.json      snapshot da season 17 (1060 jogadores: classe + posicao)
  prs_players_s17.lua       bloco Lua PRS_PLAYERS (colado em script mps.txt)
```

## Usar no executor

Loader (escolhe a build pelo `GameId`/`PlaceId` do jogo, pega a mais nova do branch e mostra um toast rápido no tema do Wyse):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/beazinhafr/wyse-emf/main/loader.luau"))()
```

| jogo | GameId / PlaceId | build servida pelo loader |
|---|---|---|
| [EMF] Futsal | `10774027564` / `121477099199072` | `dist/wyse_emf.lua` |
| [CBM] HUB | `5449948450` (e qualquer jogo desconhecido) | `dist/wyse_cbm.lua` |
| TCS | `4743794878` / `17028263624` | `dist/wyse_tcs.lua` |

Builds diretos:

```lua
-- EMF Futsal (sem CBM)
loadstring(game:HttpGet("https://raw.githubusercontent.com/beazinhafr/wyse-emf/main/dist/wyse_emf.lua"))()
-- CBM (sem EMF)
loadstring(game:HttpGet("https://raw.githubusercontent.com/beazinhafr/wyse-emf/main/dist/wyse_cbm.lua"))()
-- TCS (script standalone: UI nativa Sirocco + motor TCS)
loadstring(game:HttpGet("https://raw.githubusercontent.com/beazinhafr/wyse-emf/main/dist/wyse_tcs.lua"))()
```

CBM e EMF saem direto de `build/script mps.txt` pelo seu `patch_*.py`; o TCS sai de `patch_tcs_sirocco.py`, que usa a lib Sirocco das linhas 2..3145 do mesmo `script mps.txt` + `build/tcs_engine.txt`. Uma build nao traz a aba nem o modulo da outra.

Evite o link direto do jsDelivr (`cdn.jsdelivr.net/gh/beazinhafr/wyse-emf@main/...`): ele guarda cache de `@main` por até 12 h e serviria build velho depois de um push; o loader já usa o raw primeiro justamente por isso.

O loader tenta `dist/<build do jogo>` primeiro no `raw.githubusercontent` (sempre o commit atual), depois no jsDelivr (CDN, pode cachear `@main` por até ~12 h), compila, e só então executa. Se a rede falhar nos dois, cai no arquivo local do Workspace do executor (`wyse_tcs.lua` / `wyse_emf.lua` / `wyse_cbm.lua`).

Durante o carregamento aparece um toast pequeno no centro-inferior da tela, no visual do header do Wyse: painel `#16181C` com canto 9 e contorno branco 11%, bolinha/wordmark **Wyse** em `#F6C06A` (GothamBold 19), linha de status (fonte 12) que muda de cor (`muted` baixando, `accent` "menu carregado", `danger` erro) e uma barra fina de progresso na base. Ele some sozinho 2,4 s depois do "menu carregado" (6 s em erro). O toast é opcional e isolado em `pcall`: se o executor não aceitar `CanvasGroup`/`gethui`, o load segue igual e só o console loga `[Wyse] carregado (...)`.

- No **[EMF] Futsal** (`GameId 10774027564` / `PlaceId 121477099199072`) o Wyse abre com a aba **EMF Futsal** entre `Visuals` e `Settings`: silent aim **teleguiado** — em vez da balística aberta antiga (0,3 s de hold reto + gravidade), o assist troca a `BodyVelocity` do `React` por um `BodyVelocity` próprio (`EMF_AssistGuide`) reescrito todo `Heartbeat` para a bola perseguir um ponto que anda sobre uma curva senoidal até o alvo dentro do gol escolhido. Como o `FutsalRoll` do jogo vê um mover na bola (`kickActive`), ele não aplica arrasto longo, curva de chão nem o teto de Y que atrapalhavam o chute.
  - **Gol (destino)**: `Auto` (gol adversário pelo time; se o time não identificar, pela posição no campo), `Away (+Z)` (boca em z 167,0) ou `Home (-Z)` (boca em z -178,9).
  - **Canto do gol (lado X)**: escolhe só o lado em X — `Auto` (longe do adversário mais perto da boca), `Poste 13.8` (x 13,8), `Poste 34.0` (x 34,0) ou `Centro` (x 23,9). Não muda a altura.
  - **Altura no gol (2=rasteiro, 11=alto)**: altura do centro da bola no plano do gol, 1,5–11, padrão **5,0** (2,2 = rasteiro; 9–11 = alto, abaixo do travessão em y 13,6 com centro até ~12,0 sem bater na trave).
  - **Arco (sobe e desce no meio)**: 0–8 studs de altura extra no meio do voo (padrão 0 = reta inclinada do chute até o alvo).
  - **Potência** (0,5–5,0×): multiplica a velocidade de cruzeiro base de 120 studs/s; **Velocidade máx** (60–600) é o teto (acima de ~600 studs/s a bola pode atravessar a rede). O guia **não freia**: a bola cruza o plano do gol na velocidade de cruzeiro cheia (tipo bala de sniper) e o mover é destruído ao cruzar o plano do gol/net, tocar `Post`/`Net`/`NetGuard`/`Wall`, perder controle da bola, em 6 s ou com o Silent Aim desligado.
  - **Curva** (0–30 studs): desvio lateral máximo no meio do voo (0 nas pontas, `bend` em s=0,5, 0 no alvo — a bola ainda fecha no gol); toggle de lado.
  - **Silent hold (bola parada antes do chute)** (default off, **Tempo parado antes de sair** default 5,0 s, 0–10): depois do `Shoot` a bola fica parada no ponto do chute por esse tempo e só então sai na direção do gol escolhido, a 120 studs/s de cruzeiro; o timeout de 6 s do guia só começa a contar quando ela sai. Ver seção "Silent Hold no EMF (v1.2.10)".
  - **Trajetória da bola** (`EMF Trajetorias` → `Trajetoria da bola`): `Normal` (míssil reto/curvo de sempre), `Slingshot` (vai fundo na área perto do gol, puxa para trás e volta), `Boomerang` (chuta para trás subindo quase até o teto — ápice ~70 studs, 2–3 studs abaixo das vigas do telhado — e volta com tudo para o gol escolhido), `Helice` (espiral de 3 voltas; o raio acompanha a velocidade: 6 studs a 120, ~22 a 600), `Zigue-zague` (2 ondas laterais de 14 studs) e `Pulos` (3 saltos de 7 studs). Nos modos trick o guia persegue o ponto da curva amostrada mais próximo da bola (193 pontos, lookahead ~1 frame) em vez do relógio de voo, e o plano do gol só encerra o guia depois de 85% da curva. O `Arco` soma altura nos modos com `sin(pi*u)` e a `Curva` soma metade do desvio lateral nos modos Catmull-Rom (Slingshot/Boomerang) e vira desvio lateral total no `Pulos`.
  - O guia para ao tocar `Post`/`Net`/`NetGuard`/`Wall`, em jogador, ao perder controle da bola, em 6 s ou com o Silent Aim desligado. Contato com o próprio chutador (o `Shoot` chama `React` de dentro do `Touched` da perna, então a bola começa o guia encostada no jogador local) e com o personagem local é ignorado, e nos primeiros 0,12 s qualquer contato humano é ignorado — antes disso o `ball.Touched` matava o guia no mesmo contato do chute e a bola só saía com o empurrão raso inicial.
- **Anti-Tackle (G)** (`EMF Anti-Tackle (G)` → `Anti-push`, `Anti-slow`, `Anti-ankle`, todos default off): corta no cliente os três efeitos do Tackle que chegam por `EMF_Gameplay.OnClientEvent` (`Pushed`/`Slow`/`Ankle`) e trava o `AnkleModule` (`Should=false`, `Humillate=noop`). Ver seção "Anti-Tackle no EMF (v1.2.8)".
- **GK Auto (save/dive)** (`EMF GK Auto (Save / Dive)`) e **Ímã** (`EMF Ima (puxa a bola)`): auto-save/auto-dive do goleiro pelos mesmos métodos do `ToolManagment` que a tool `Save` usa, e um ímã que puxa a bola local para o HRP. Ver seção "GK Auto e Ímã no EMF (v1.2.9)".
- **Load limpo (v1.2.11)**: ao executar o script **nenhum toggle vem ligado** (todos os `Default` e os dados internos correspondentes nascem `false`, no CBM e no EMF) e o Autoguard não tem mais keybind (`LeftAlt` removido). Ver seção "Load limpo (v1.2.11)".
- No **TCS** (`GameId 4743794878` / `PlaceId 17028263624`) o `wyse_tcs.lua` e um script standalone: abre so a janela do Sirocco (`name = "tcs"`, abas Bola, Auto, GK, Silent Aim, Skin, Misc, Configs, Settings) com os toggles do motor TCS e os extras portados (Ball ESP/Ball Trail, Teleguiado, Char Skin + Lista PRS). Ver secao "TCS".
- No **[CBM] HUB** (`GameId 5449948450`) tudo do CBM funciona como antes, exceto Reach/Reach Ball, que viraram só locais (ver seção "Reach no CBM"); a aba EMF não é criada.
- Em qualquer outro jogo o Wyse base abre sem as abas EMF/TCS e sem os hooks delas.
- `_G.Wyse.unload()` desliga os módulos do jogo ativo (EMF/TCS/CBM) e restaura o `ToolManagment.React` original.

## Anti-Tackle no EMF (v1.2.8)

Grupo **EMF Anti-Tackle (G)** na aba EMF. Quando o adversario acerta o Tackle (G), o servidor nao cria mover no seu boneco — manda `EMF_Gameplay:FireClient(vitima, ...)` e o `EMF_GameplayClient` do jogo aplica tudo no cliente (`decomp2/EMF_GameplayClient.txt:105-145`):

- `Pushed` → `BodyVelocity` `EMF_Pushed` no `HumanoidRootPart` (`MaxForce 40000,0,40000`, `Velocity = direcao * 14`, `Debris 0.22 s`).
- `Slow` → `WalkSpeed` cai para `19 * fator` (fator 0.2–1) por 0.1–4 s, com rampa de volta.
- `Ankle` → `require(Backpack.AnkleModule):Humillate()` (o jogador cai).

O anti-tackle neutraliza os tres no cliente, sem mandar nada ao servidor e sem criar instancia/mover no personagem:

- **Anti-push** (`AntiPush`, default off): filtra o evento `Pushed` no `EMF_Gameplay.OnClientEvent` (troca cada conexao do jogo por uma guarda que so repassa o que nao esta bloqueado) e, como fallback que nao depende de `getconnections`, um `ChildAdded` no `HumanoidRootPart` destroi o `EMF_Pushed` no instante em que o script do jogo faz `Parent = HRP` — antes do proximo passo de fisica.
- **Anti-slow** (`AntiSlow`, default off): filtra o evento `Slow` pelo mesmo caminho (depende de `getconnections` no executor; sem ele so avisa no log).
- **Anti-ankle** (`AntiAnkle`, default off): filtra o evento `Ankle` e trava o `AnkleModule` do Backpack — `Should() = false` (o `Shoot` chama `v2:Should(n)` durante o chute e, se true, faz `v3 = false; Kick = false; v2:Humillate()`, cancelando o chute — `Shoot_Shoot.txt:285-291`) e `Humillate() = no-op`. Funciona mesmo sem `getconnections`, porque o `ankle()` do `EMF_GameplayClient` chama `Humillate()` do modulo.
- Loop de 0.25 s reinstala o filtro se o script do jogo reconectar (respawn), re-gancha o HRP da nova personagem e pega o `AnkleModule` da vez. `unload`/`stop` desconecta as guardas, devolve as conexoes originais e restaura `Should`/`Humillate`.
- Nao cria mover no corpo: `EMF_CharacterIntegrity` (mover esquecido > 4 s, FlyFix) e `EMF_AuditChecks`/`LOL_Client` (mover novo no personagem → `Exploit:FireServer("Inside", ...)`) ficam de fora por construcao.

## Load limpo (v1.2.11)

Nada nasce ligado e o Autoguard perdeu a keybind. Vale para o CBM, o EMF e qualquer outro jogo (os patches do `build/patch_wyse_cbm.py` e `build/patch_wyse_emf.py` mudam o default e o dado real que o loop lê, não só a caixinha):

- **Autoguard sem keybind**: a linha `AutoguardToggle:AddKeyPicker("AutoguardKeybind", { Default = "LeftAlt", ... })` saiu (o `LeftAlt` disparava o toggle sem querer em todo load). O Autoguard liga/desliga só pela caixinha do menu.
- **Reach (Bigfoot)**: `ReachMasterToggle` `Default = false` e `visConfig.MasterToggle = false` — o Reach (`firetouchinterest`) não age mais sozinho no load. Antes o toggle e o dado nasciam `true` (no EMF o patch derrubava o dado para `not IS_EMF`; agora cai para os dois).
- **Ball Predict**: `ballPredictConfig.Enabled = false` em todo jogo (o CBM ligava o preditor e o `GoalMark` no load) e o `GoalMarkToggle` nasce `false`; o bloco `if IS_CBM then ballPredictConfig.Enabled = true; syncBallPredict() end` saiu — o loop só começa pelo toggle.
- **Pulsos/badge/avisos**: `VisualizerPulse`, `BallVisualizerPulse`, `BallCurveBadge`, `AutoLegDebug` e os dados `Pulse` (dos dois visualizers), `Badge` (`ballCurveConfig`) e `AutoLeg.debug` nascem `false`.
- **Custom Cursor**: `ShowCustomCursor` `false` no toggle, no `Library` e no `CreateWindow`.
- **EMF Futsal** (`emfConfig` e os 12 toggles da aba): `Enabled`, `OnlyShoot`, `Hold`, `CurveRight`, `Verbose`, `AntiPush`, `AntiSlow`, `AntiAnkle`, `GKAutoSave`, `GKAutoCatch`, `GKAutoDive`, `Magnet` todos `false`; com o Silent Aim desligado o poll não instala o hook do `ToolManagment.React`; com o AntiPush desligado o loop do anti-tackle nem conecta a guarda do `EMF_Pushed` no HRP; o Stepped do GK/ímã fica conectado mas sai na primeira linha (`Magnet`/`GKAutoSave`/`GKAutoCatch` false).
- Sliders e dropdowns mantêm o valor padrão (são valores, não estados); `KeybindMenuOpen` segue `Library.KeybindFrame.Visible` (false) e o `MenuKeybind` (tecla de abrir o menu) continua `RightShift`.

## Silent Hold no EMF (v1.2.10)

Grupo `EMF Chute` → **Silent hold (bola parada antes do chute)** (`Hold`, default off) + **Tempo parado antes de sair (s)** (`HoldTime`, default 5,0; 0–10, passo 0,1). Muda o início do guia teleguiado (`startGuide`/`stepGuide` no `patch_wyse_emf.py`), sem remote novo e sem instância nova:

- No `startGuide`, com `HoldTime > 0` o guia nasce com `holdPos = posição da bola no chute` e `holdUntil = os.clock() + HoldTime`, e o `BodyVelocity` (`EMF_AssistGuide`) nasce com `Velocity = 0` — a bola fica parada no lugar em vez de já sair no empurrão raso de 120 studs/s.
- Todo `Heartbeat`, enquanto `os.clock() < holdUntil`, o `stepGuide` só reescreve `mover.Velocity = (holdPos - ball.Position) * 15` (se algo tira a bola do lugar, ela volta — 1 stud de desvio vira 15 studs/s de correção) e zera `AssemblyAngularVelocity`; não há `PointToObjectSpace`, nem perseguição de curva, nem avanço de relógio.
- Ao fim do hold: `holdUntil = nil`, `started = os.clock()` (o timeout de `MAX_FLIGHT` = 6 s, e o `maxFlight` do modo trick, passam a contar só o voo) e o mesmo empurrão inicial de antes — `dir` para o primeiro ponto da curva/alvo × velocidade de cruzeiro.
- No fim do hold a bola ainda está no ponto do chute, e o `stepGuide` cai no caminho normal (alvo, curva, arco, gol) do frame seguinte: é o mesmo chute teleguiado de sempre, só atrasado pelo tempo do hold.
- Durante o hold, contato de jogador (`Humanoid`) não cancela o chute (o `Touched` ignora enquanto `g.holdUntil` existe); `Post`/`Net`/`NetGuard`/`Wall`, bola `Anchored`/com `wrld`/fora de `Balls`, Silent Aim desligado, `stopAllGuides` e um chute novo na mesma bola ainda encerram o guia na hora.
- `Hold=false` ou `HoldTime=0`: comportamento antigo (empurrão imediato, `holdUntil` nil) — os dois caminhos do `startGuide` fazem o mesmo empurrão quando não há hold.
- O log do chute ganhou o campo `hold=%.1fs`, e o fim do hold loga `silent: hold acabou, disparando pro gol <label>`.

## GK Auto (save/dive) e Ímã no EMF (v1.2.9)

Um único loop, em `RunService.Stepped` (pré-simulação, logo depois do `RenderStepped` onde o jogo atualiza a bola e antes do passo de física), lê a bola `EMF` de `workspace.Balls` e roda o ímã e o GK a cada frame. `Stepped` é desconectado no `stop`/`unload`.

### Por que pelos métodos do `ToolManagment`

O save do goleiro no EMF não tem remote solto: tudo passa pelo módulo do Backpack (`decomp2/ToolManagment.txt`) e o servidor valida cada pedido (distância, cooldown, posse, `PKKicker`/`EMF_RestartSide`).

- `t4.GKReact(ball, limb)` (`ToolManagment.txt:1180-1372`) — espalma/defende. Sai cedo se a bola tem `wrld`, está `Anchored`, `restartBlocked(ball)`, `PKKicker` sem `canSave`, ou `EMF_GKArea.Blocked(LocalPlayer)` (1201-1210). O membro passa por `EMF_GKSweep.ClosestLimb(Character, ball, limb)` (1218). Calcula o rebote por `lookdirection` (1280-1290) + correção do plano do gol (z ±178.946/166.953, 40 studs, fator 0.45), e chama `BallClient.claimSave(ball, membro, CFrame, clamp(sqrt(vx²+vz²)/2, 1, 60), posições, orientações, v70)` (1337-1347). `claimSave` → `requestControl(..., "NEWU GK ROACT", ...)` (`Acla_BallClient.txt:875-904`, 611-824): com posse da bola e a ≤ 7,5 studs do HRP do GK dispara `MainEvent:FireServer("NEWU GK ROACT", ...)`, senão `MainFunction:InvokeServer(...)` e espera `true`; aceito, reescreve `AssemblyLinearVelocity` da bola com `v70` e põe um `BodyVelocity` de 0,3 s (1353-1357).
- `t4:atac(ball, pose)` (`ToolManagment.txt:1533-1874`) — encaixa a bola: `abletoreact(ball)` (1501-1505 exige `EMF` não-anchored, sem `wrld`, com `Force`/`Stop`/`BodyGyro`), `EMF_GKArea.Blocked` falso, `closeForReact(ball, true)` (≤ 7,5 studs, `Acla_BallClient.txt:40-48`) → `MainEvent:FireServer("MEGA HYPER SUPER ATAC BAL", ball, ball.CFrame, Offset, pose)` (1605-1611), senão `InvokeServer` (1613-1621). Aceito: cria o `Motor6D "wrld"` no `Torso` (1651-1656), marca `FutsalRoll.Held`, mostra o `SixSecond` da `MainUI` e solta sozinho em 6 s via `dontatac(false)` → `InvokeServer("Drop", ...)` (1846-1871, 1895). `pose` é `"High Catch"` (C0 y +3) ou `"Low Catch"` (C0 y −1,75) — 1770-1817.
- `t4.InputDiving(true/false)` (`ToolManagment.txt:189-194`) é o "segurar o mergulho" do jogo; com `Diving` ligado, `atac` entra no ramo do dive (1769-1778) e o `wrld` faz o tween de `High/Low Catch` em vez do catch parado.
- `EMF_HighDiveT` no `Character` (1220-1236, 1584-1600): se marcado há ≤ 1,6 s e `|v| ≥ 22`, `GKReact`/`atac` mandam `EMF_CrowdFX:FireServer("HighDiveSave", ball)` e limpam o atributo (só FX de torcida).

Quem chama isso no jogo é o LocalScript da tool `Save` do GK, que não está no `decomp2`; o build chama os mesmos métodos, com os mesmos pré-requisitos.

### Grupo `EMF GK Auto (Save / Dive)` (coluna esquerda)

- **Auto-save (goleiro espalma)** (`GKAutoSave`, default off) → `ToolManagment.GKReact(ball, limb)`. Só com o time `…GK` (`Team.txt:12-15`: `"-Home GK"`/`"-Away GK"`), a tool `Save` na mão (ou `Pivot` com `PowerAs = "Save"`), `Scoring` ausente e a bola **vindo** para a boca do gol defendido (Home defende `z −178,9`, Away defende `z 167,0`; o time `Home` ataca `+Z` no `pickGoal`), a ≤ **Alcance do save** (default 14 studs do HRP, 5-30) e a ≥ **GKMinSpeed** 8 studs/s dentro do **GKZone** (default 46 studs da boca, 20-80). O membro é o mais próximo da bola entre `Right Arm/Left Arm/Right Leg/Left Leg/Torso/Head`.
- **Auto-catch / auto-dive (encaixa a bola)** (`GKAutoCatch`, default off) → `t4:atac(ball, pose)`. Bola a ≤ **Alcance do encaixe** (default 7, 3-12; o jogo usa `closeForReact` 7,5) e (`incoming` ou ≤ 25 studs/s ou ≤ 4 studs do HRP). `pose = "High Catch"` se o centro da bola está > 1,5 stud acima do `Torso`, senão `"Low Catch"`. `atac` recebe `arg55 = nil`, igual à tool: segura por 6 s e solta sozinho.
- **Auto-dive (mergulho)** (`GKAutoDive`, default off): chama `InputDiving(true)` antes do `atac` e `InputDiving(false)` 0,9 s depois (no mesmo loop); em bola ≥ 22 studs/s marca `EMF_HighDiveT = os.clock()` para o `HighDiveSave` (catch e save).
- Sliders: **Alcance do save** (14), **Alcance do encaixe** (7), **Zona de ameaça do gol** (46), **Intervalo entre tentativas** (`GKCooldown`, 0,4 s, 0.2-1.5) — o jogo ainda tem o próprio cooldown/`ReactDecline` e o `t1[ball]` anti-spam do `requestControl` (`Acla_BallClient.txt:637-644`), então a tentativa repetida devolve `false` sem criar mover.

### Grupo `EMF Ímã (puxa a bola)` (coluna direita)

- **Ímã (puxa a bola pra mim)** (`Magnet`, default off): a cada `Stepped`, se a bola `EMF` está a ≤ **Raio do ímã** (default 18 studs do HRP, 4-60) e > 2 studs, e o `EMF_NetOwner` da bola é o `UserId` local (o mesmo dono que o `hasControl` do jogo exige, `Acla_BallClient.txt:36-38`), reescreve `AssemblyLinearVelocity = v:Lerp(dir * want, 1 - exp(-12·dt))` com `want = min(Velocidade máx, max(along, 0) + Força·dt)` (`MagnetPull` 90 studs/s², `MagnetMaxSpeed` 60 studs/s).
- Não cria instância nenhuma na bola nem no personagem (é o que `EMF_CharacterIntegrity`/`EMF_AuditChecks`/`LOL_Client` vigiam): só reescreve a velocidade da bola que a física local já simula — o mesmo que o `FutsalRoll.Step` do cliente faz na bola local (`ballc.txt:105-106`).
- Não age: em bola presa (`wrld`), ancorada, sem `Force`/`Stop`, com qualquer `BodyVelocity`/`LinearVelocity` na bola (o chute guiado `EMF_AssistGuide` não é puxado), nem em bola de outro dono — nessa o `Acla_BallSync` reescreve CFrame/velocidade todo frame (pré-simulação, `Acla_BallSync.txt:490-499`) e o servidor só aceita a posição de quem tem o controle (`SendBallPosition`, 474-481). Ou seja: o ímã só é efetivo quando a bola já é "sua" para o jogo (você tem o controle/`EMF_NetOwner`); numa bola de passe do adversário ele não faz nada.

### Riscos conhecidos

- `GKReact`/`atac` terminam em `MainEvent:FireServer` / `MainFunction:InvokeServer` (os mesmos de um save/catch legítimo, com o gate de distância do jogo). Se o servidor recusar, `requestControl`/`atac` retornam sem efeito; tentativa repetida a cada 0,4 s enquanto a condição valer pode contar como padrão de bot no servidor.
- `atac` lê `LocalPlayer.Shop_Database.Miscellaneous.Ball_Animation.Data.Value` fora de `pcall` (1582): se esse caminho não existir no cliente, o erro cai no `pcall` do loop (loga `gk catch erro`) e nenhum remote sai.

## Reach no CBM (v1.2.7)

No `[CBM] HUB` (`IS_CBM`) **o Reach e o Reach Ball são só locais**: a hitbox é posicionada e o `visualizer` desenha, mas `updateReachPart` retorna antes do `firetouchinterest` — nenhum toque sai do cliente pelo script. Fora do CBM (EMF e outros jogos) o loop original por parte do corpo continua inteiro.

- **Por quê**: o `MechanicsModule.React` do CBM chama `MainFunction:InvokeServer("Ownership", ...)` e o servidor valida/derruba o `Owner` fora do alcance real. Medido ao vivo: `React` a ~185 studs volta `true` no cliente, `Owner` é revertido pelo servidor em <0,5 s; `React` a 55,2 studs devolveu `Ownership ... res=false` em 22 ms e a conta levou **ban "Code 505"** da experiência na sequência. O anticheat do HUB (`IntegrityController` + `Event.MainEvent` com `ClientCheckCrash=true`) também marca toque de bola em membro fora dos pés via `ClientCheck` ("Gap"/"Rate"/"Contact"). Não dá para chegar com o corpo na bola longe sem cair no mesmo invoke.
- **Reach Ball**: em `getBallReach`, no CBM a bola precisa estar dentro da caixa do **Reach do corpo** (`getReachBox`/`getReachCenter`: `Size`, tamanho personalizado, Comp Reach, Infinite e offsets), com a folga do raio da bola — então Reach pequeno = alcance pequeno. Antes a caixa ficava centrada na bola (sempre dentro dela) e, com `MaxDist 0`, qualquer bola do mapa entrava. `MaxDist > 0` continua como limite extra.
- O bloco antigo `silenceWatch`/`touchReach`/`REACH_LIMBS` foi removido (não silenciava o watcher de verdade e o toque a distância é o que bane).
- UI: no CBM o toggle do Reach aparece como `Master Toggle (so visual no CBM)`, o tooltip do Reach Ball avisa que só ativa dentro do Reach do corpo (visual, sem toque), e o `MaxDist` diz `0 = segue o Reach do corpo`.

## Char Skin — Lista PRS (prstracker.gg)

No grupo **Char Skin** (aba `Visuals`) o campo `Nome do jogador` continua aceitando username/display/ID, e abaixo do toggle `Manter ao renascer` entrou a lista de jogadores do `prstracker.gg` (season 17) separada por **classe** e **posição**:

- `PRS_PLAYERS[classe][posicao] = { {username, roblox_id}, ... }` — 1060 jogadores (contas primárias, sem username-lixo). Classes: `X` (5), `S+` (3), `S` (18), `S-` (10), `A+` (10), `A` (47), `A-` (22), `B+` (22), `B` (251), `B-` (69), `C+` (37), `C` (251), `C-` (53), `D` (153) e sem classe (109). Posições: `GK` (43), `DEF` (219), `MID` (209), `FWD` (99) e sem posição (490 — o site não tem registro de posição para esses).
- A classe vem da convocatória S17 (`s17_squads[].players[].cls`, que tem X e S+) quando existe; senão do `rank` do diretório de jogadores do site. A posição segue a mesma ordem do site: `POS_OVERRIDE` → `position`/`pos`/`positions`/`pos_by_team` → última rating com `pos`, normalizada para GK/DEF/MID/FWD.
- Controles no grupo: `Lista PRS - classe` (Todas + X, S+, S, S-, A+, A, A-, B+, B, B-, C+, C, C-, D, Sem classe), `Lista PRS - posicao` (Todas, GK, DEF, MID, FWD, Sem pos), `Lista PRS - buscar nome` (campo de busca ao vivo, `Finished = false`: filtra a cada tecla por trecho do username/display sem diferenciar maiúsculas, ignora espaços nas pontas e, se o texto for só dígitos, também casa pelo começo do ID; combina com classe/posição — deixe as duas em `Todas` para buscar nos 1060), `Lista PRS - jogador` (12 por página, ordenado por classe de X a D e depois por nome; cada item aparece como `nome  [CLASSE POS]`) e os botões `Lista PRS - pagina anterior` / `Lista PRS - proxima pagina`.
- Escolher um jogador preenche o `Nome do jogador`, guarda `Skin.pendingName` e chama `Skin.previewName` — o username do PRS é o da conta Roblox, então o `Skin.resolve` acha o id (`GetUserIdFromNameAsync`) e o viewport gira o boneco. O `ctrl:Set` do Card:Dropdown sai cedo quando o índice não muda, então um wrapper no `Options.SkinPRSPlayer.ctrl.Set` zera o índice antes de reaplicar: clicar no item 1 da página (o que já aparece no campo) também dispara o preview.
- Preview: o rig de `CreateHumanoidModelFromDescription` já vem com `AccessoryWeld` (Handle → parte do corpo), mas o ViewportFrame não simula física, então o Handle ficava parado na posição crua do template (o cabelo e a roupa apareciam longe do corpo, atrás do personagem). `Skin.snapAccessoryWelds` agora aplica o weld nos dois sentidos (`Handle → parte` e `parte → Handle`, `CFrame = Parte * C * C:Inverse()`) antes do `vp:SetModel`, e `Skin.weldAccessory` só aceita weld cujo outro lado pertence ao personagem (weld quebrado é destruído e refeito pelo attachment `HairAttachment`/`HatAttachment`/etc. ou pelo topo da cabeça). Resultado: cabelo, chapéu, máscara e roupa encaixam na cabeça/corpo no preview.
- Para regenerar a lista (quando a season mudar): `python gen_prs_list.py` em `build/` baixa o site de novo e reescreve `prs_players_s17.json` + `prs_players_s17.lua` (`--cached` só regera o Lua a partir do snapshot). Depois troque o bloco entre `-- >>> PRS_PLAYERS_DATA` e `-- <<< PRS_PLAYERS_DATA` no `script mps.txt` e rode os dois patchers.

## TCS

`dist/wyse_tcs.lua` e o script **standalone** do jogo novo (`GameId 4743794878` / `PlaceId 17028263624`, bola `TPS`; o jogo parenteia a bola em `Workspace` e em `Workspace.WorkspaceStadiumSounds`). Nao usa o Wyse base nem cria aba dentro do Wyse: a janela e so do TCS, na UI nativa do **Sirocco** (lib embutida no arquivo). Sai de `build/patch_tcs_sirocco.py`, que junta:

- linhas 2..3145 de `build/script mps.txt` = lib Sirocco completa (wrapper `__loadSirocco`, cache em `__siroccoCache`);
- `build/tcs_engine.txt` = motor TCS, ja sem o Auto Skill e sem o modulo `skl`. O bloco do motor que lia/gravava a config em disco foi removido (load limpo: Silent Aim nasce desligado), o notify do Set Target chama o `Notify` do Sirocco (`tcsNotify`) e os nomes internos foram renomeados (ver secao "Auto Skill fora e nomes internos neutros (v1.2.15)");
- a UI nativa Sirocco e os extras portados: **Ball ESP** / **Ball Trail**, **Teleguiado** (chute guiado, card na aba Silent Aim) e **Char Skin** / **Lista PRS** (aba Skin); a tabela `PRS_PLAYERS` (1060 jogadores da season 17) sai de `build/prs_players_s17.lua` e e injetada no placeholder `{{PRS_DATA}}` do UI.

Estrutura do arquivo: limpeza da instancia anterior (`_G.TCS.stop()`) -> lib Sirocco -> `local Sirocco = __loadSirocco()` -> `local TCSModule = (function() <motor> <UI> end)()`. O loader continua roteando `4743794878`/`17028263624` para `dist/wyse_tcs.lua` (o retorno do chunk e o modulo; o loader so loga o retorno). O modulo fica em `_G.TCS`/`getgenv().TCS`: `active`, `window`, `config` (`cfg`), `curveAim` (`aimCfg`), `hambolo` (`hamboloCfg`), `guide` (`gd`), `guideStopAll`, `skin` (`Skin`), `prs` (`PRS_VIEW`), `sync`, `aimSync` (`aimRefresh`), `stop`.

UI: `Sirocco.new({ name = "tcs", accentFrom = 4, menuKey = Enum.KeyCode.Insert, interfaceName = "Settings" })`. Abas: **Bola** (`volleyball`), **Auto** (`target`), **GK** (`user`), **Silent Aim** (`eye`), **Skin** (`copy`), **Misc** (`footprints`), **Configs** (`win:ConfigsTab()`, salva em `Sirocco/configs/*.json`) e **Settings** (criada pela propria lib). Todos os controles sao ligados direto em `cfg`/`hamboloCfg`/`aimCfg` + `sync()`/`aimRefresh()`/`setAimFlag()`; os keybinds usam `mode = "Toggle"` com `sync` no checkbox do grupo (a tecla inverte o toggle real do checkbox). Nada nasce ligado (35 checkboxes, todos `false`; 89 controles no total). `win:ApplyConfig` foi sobrescrito para reempurrar o estado carregado no motor (`pushAll()`).

| aba | card | opcoes | o que faz |
|---|---|---|---|
| Bola | Reach | Reach (+ keybind), Infinite Reach, Reach Size (0,5-100, padrao 10), Visualizer + Visualizer Color | hook em `__index` (Position) + `__namecall` (`GetPartBoundsInBox`) + `firetouchinterest` nos membros a cada 0,03 s; claim por `ChangeOwner(b, "Tackle")` (+ `ChangeValue`) quando a bola nao e sua, com throttle de 0,1 s. Bola chutada por outro jogador (`BodyVelocity` com nome diferente do seu e velocidade >= 20, ou em voo com posse rival): ima (vector magnet) adota a BV dele, forca `MaxForce = 1e7`, reescreve a `Velocity` rumo aos seus pes (25-95 studs/s), puxa `AssemblyLinearVelocity` quando a rede e sua e dispara `ChangeOwner`/`ChangeValue`/`React(b, 1.5e7, want)`, com throttle de 0,1 s; o alcance efetivo vira 3x o Reach Size (minimo 30) enquanto a bola esta quente. Nunca toca a BV com o seu nome (chute proprio fica intacto) e ignora `ReactDecline`/`DribbleDecline` no alvo (de volta na v1.2.24: sem ele o Reach parava na bola chutada). Reach e Ball Reach podem ficar ligados ao mesmo tempo: valem os dois limites juntos (corpo-bola <= Reach Size e membro-bola <= Ball Reach Size), cada um com o seu visualizador; Infinite Reach continua exclusivo com Reach (liga-lo desliga o Reach, mas nao o Ball Reach) |
| Bola | Reach Ball | Ball Reach (+ keybind), Ball Reach Size (0,5-100, padrao 10), Visualizer + cor | mesmo hook com o alcance/visualizador na bola (distancia maxima membro-bola); pode ficar ligado junto com o Reach (os dois limites valem ao mesmo tempo) e desenha um segundo visualizador (`orb2`) na bola |
| Bola | Shield | Shield (+ keybind), Shield Range (2-12, padrao 7) | mantem posse: 7x `ChangeOwner` + `ChangeValue` por `TPS` dentro do raio, a cada 0,02 s |
| Bola | Ball ESP | Ball ESP, Fill Color (alfa = opacidade), Outline Color | `Highlight` (padrao branco 50% / contorno cinza 200) com `Adornee` = bola. O jogo destroi `Highlight` filho direto da bola, entao o Highlight mora numa pasta da camera (`ws.CurrentCamera`) com `Adornee` apontando para a bola |
| Bola | Ball Trail | Ball Trail, Trail Color, Lifetime (0,1-1,0 s, padrao 0,5) | `Trail` (`FaceCamera`, `LightEmission 1`, `LightInfluence 0`, transparencia 0,2->1, largura 1->0) com dois `Attachment` (`TCS_Trail0` em (0,0,0), `TCS_Trail1` em (0,0.5,0)). O jogo destroi `Attachment` filho da bola, entao o Trail mora num Part-ancora invisivel (0,01^3, anchored, `CanQuery=false`) na pasta da camera, com os Attachment dentro, e o CFrame do ancora segue a bola a cada Heartbeat |
| Bola | Ball Predict | Trajectory, Predict Color | trajetoria prevista em triangulos + circulo de pouso (so visual; o visualizador so desenha com a bola em movimento, >= 3 studs/s) |
| Auto | Auto Tackle | Auto Tackle (+ keybind), Tackle Ms (1-1000), Custom Reach, Reach Size (1-45) | `ChangeOwner(b, "Tackle")` quando a bola passa perto de um rival, com intervalo minimo e alcance opcional |
| Auto | Auto Domain | Auto Domain (+ keybind), Move (chest / stop ball / precision dribble), Distance (1-30), Cooldown (0-0,5), Custom Reach, Reach Size (1-45) | domina a bola que chega via `firesignal` nos botoes (`Chest`, `Stop Ball`, `Precision Dribble`) ou `KeyF`/`KeyQ` |
| Auto | Auto Leg | Auto Leg (+ keybind) | troca o pe (`ToolManagement.Set` R/L + `check`) conforme o lado de onde a bola chega e atualiza o botao `Foot` |
| Auto | Auto Follow | Follow Ball (+ keybind), Joystick (PlayerModule), Show Joystick | `Humanoid:Move()` (`cfg.f.legit`) atras da bola com previsao; para quando voce move o controle |
| Auto | Hambolo | Hambolo (+ keybind), Height (1-5), Auto Jump, Auto Domain (falling ball) | no pulo levanta a bola (`AssemblyLinearVelocity.Y`) por ~0,22 s para passar por cima do rival; Auto Jump pula sozinho; Auto Domain domina na queda |
| GK | GK Catch | Auto Catch (+ keybind), Catch Range (3-45, padrao 7) | goleiro: `ToolManagement.CatchTheBall()` + `firetouchinterest` |
| GK | GK Dive | Auto Dive (+ keybind), Auto dive legitclick (+ keybind) | mergulho por `firesignal` nos botoes GK de `PlayerGui.Start.ImageLabel` ou clique em `GKFrame` |
| Silent Aim | Silent Aim Pass | Silent Aim Pass (+ keybind) | corrige a direcao do passe (mover `BodyVelocity` com nome do player, >= 40 studs/s) para o aliado mais aberto |
| Silent Aim | Silent Aim | Silent Aim (+ keybind), Mode (Legit/Blatant), Curve Strength (1-5, padrao 2,5), Set Target (camera center), Arrows (move target), Perfect angler bar, Bola no angulo do meu lado (auto, sem bolinha) | curva a bola em voo para o alvo salvo (ou para o canto do gol do meu lado, ver v1.2.22); ao ligar chamado `curveAim.lockTarget(true)`; Set Target marca o ponto no centro da camera e avisa pelo Notify do Sirocco; Arrows mostra o painel de ajuste nas setas; Perfect angler trava `AngleBarValue` em 27 (R) / 13 (normal) e, desde a v1.2.21, liga e desliga junto com o Silent Aim (o checkbox acompanha; continua podendo ser marcado sozinho) |
| Silent Aim | Teleguiado | Teleguiado (+ keybind), Trajectory (Normal / Slingshot / Boomerang / Helice / Zigue-zague / Pulos), Goal (Auto / Gol -Z / Gol +Z), Corner (Auto / Poste esquerdo / Poste direito / Centro), Aim Y (1-11, padrao 5), Power (0,5-3x, padrao 1), Max Speed (60-600, padrao 200), Curve (0-40), Curve Right, Arc (0-40), Hold (silent), Hold Time (0-12 s, padrao 5), Only Shoot (tool Shoot), Verbose | chute guiado: detecta a `BodyVelocity` do chute (nome = `lp.Name`, >= 45 studs/s) em qualquer bola `isBall`, adota essa mesma BV (`MaxForce` 1e6, `P` 4000) e reescreve a velocidade todo Heartbeat para a bola seguir uma curva ate um ponto dentro do gol do mapa ativo; ver secao "Teleguiado e Skin no TCS (v1.2.14)" |
| Skin | Char Skin | Nome do jogador (username / display / ID), preview 3D (Viewport), Atualizar preview, Aplicar Skin, Restaurar minha skin, Manter ao renascer | copia a aparencia de outro jogador no SEU personagem (visual local): troca corpo (cabeca headless, pacotes), acessorios, roupas, rosto e cores; R15 via `AddAccessory`, R6 por solda manual; `Manter ao renascer` reaplica no `CharacterAdded` (wait 1.5 s); preview gira o rig no ViewportFrame, com snap dos welds para o cabelo nao sair da cabeca |
| Skin | Lista PRS | classe (Todas / X..D / Sem classe), posicao (Todas / GK / DEF / MID / FWD / Sem pos), buscar nome, jogador (12 por pagina), pagina anterior, proxima pagina, label da pagina | jogadores da season 17 (1060); escolher um preenche o campo do nome e dispara o preview do Char Skin; filtros mutam a tabela `items` do dropdown e forcam refresh (`index = 0` + `Set(1)` com suppress); wrapper no `Set` do dropdown libera clicar de novo no item ja marcado |
| Misc | Platform | Platform Spoofer, Platform (pc/mobile/console) | forca `lp.Platform` via `ReplicatedStorage.Client:FireServer("Platform", 1/2/3)` e mantem o atributo |
| Misc | Avatar | Copiar Avatar, Username | veste acessorios/corpo de outro jogador |
| Misc | Panic | Desligar tudo (TCS), Fechar e descarregar | `allOff()` zera todos os `cfg.*.on`/`hamboloCfg.*`/`aimCfg.*`, desliga ESP/Trail e sincroniza os checkboxes; `stopTCS()` e o desligar tudo + teardown |

Teardown (`TCS.stop()`): `allOff()` (zera `cfg.*.on`, `cfg.r.inf`, `cfg.g.catch/dive/legitdive`, `hamboloCfg.*`, `hamboloUntil = 0`, `aimCfg.curveAim/arrows/perfectangler`, ESP/Trail, `gd.on = false` + `gdSync()` (solta os guias), `Skin.keep = false`, chama `sync()`/`aimRefresh()` e poe todos os checkboxes em `Set(false, true)`), `stopAllGuides("stop")`, `Skin.keep/target/targetName = false/nil/nil`, `shieldMod.disable()`, `passAssist.clear()`, `keeperMod.stop()`, desconecta `jC` e `conns`/`armConns`, remove Highlight/Trail e as pastas da camera, `win:Unload()` e marca `active = false`. Reexecutar o script tambem derruba a instancia anterior pelo topo do arquivo.

Validado ao vivo (bola sintetica: Part `TPS` 2,5^3, nao anchored, filho `Owner`, em `Workspace`): load limpo (0 de 35 checkboxes ligados), exclusividade Reach/Ball Reach/Infinite Reach, keybind Toggle sincronizado, sliders/cores/dropdown/segment, Ball ESP na pasta da camera com Adornee = bola sobrevivendo a limpeza do jogo, Ball Trail no Part-ancora seguindo a bola, cores/lifetime, Platform, Avatar username, `stop()` (todos os `cfg.*`/`hamboloCfg.*`/`aimCfg.*` zerados, guia solto, Sirocco removido, sem sobras na camera) e reexecucao. Na v1.2.14, com a bola do lobby (parada, fora do campo, sem posse do cliente): Teleguiado detectando a `BodyVelocity` sintetica do chute (`lp.Name`, 55 studs/s) e adotando-a (velocidade reescrita para 120 studs/s na direcao do alvo calculado, `Goal +Z`, `cantoX -4.0`, alvo `(-4.0, -27.8, 377.2)`), os 6 modos de trajetoria sem erro, Power+Max Speed (240), Curve 20 + Curve Right e Arc 25 no vetor inicial, Hold (velocidade 0 durante o hold, 120 depois), Only Shoot sem tool nao inicia, desligar o toggle solta a BV; Char Skin resolve/preview/aplicar (aerovah: 2 acessorios, `CharacterMesh` do pacote proprio removido)/restaurar (volta acc=0, `CharacterMesh`=1) pelos botoes reais, Lista PRS filtros/busca/paginacao (1->2->1) e escolha pelo dropdown (preenche o input + preview, clique repetido no mesmo item funcionando), round-trip de config (`CaptureConfig` 21 chaves novas -> `ApplyConfig` restaura gd/Skin/PRS e os controles) e `stop()` com guia rodando. Na v1.2.15 (build final 346.796 bytes): 89 flags (35 checkboxes, 7 color, 8 dropdown, 3 input, 15 keybind, 1 segment, 20 slider), 0 checkboxes ligados no load, nenhum texto de Auto Skill no Sirocco, toggles Reach/Silent Aim/Teleguiado/Auto Leg ok, `Avatar:Copiar Avatar` no lugar do antigo Avatar Stealer, exports `config`/`curveAim`/`hambolo`/`guide`/`skin`/`prs`, `stop()` -> `active = false` e reexecucao levanta de novo; com `Goal` = `Gol +Z` o Teleguiado adotou a BV sintetica no lobby (vel 120, alvo `(-4.0, -27.8, 377.2)`) em Normal e Slingshot (com `Goal` = `Auto` nao age porque a bola do lobby esta atras da linha do gol -Z). Nao validado: voo real do teleguiado numa partida (a bola do lobby nao e simulada pelo cliente: escrever `AssemblyLinearVelocity` nao move a bola e nem a `BodyVelocity` com `MaxForce` 1e6 a tira do lugar, entao o voo so da para conferir chutando de verdade), time `Home`/`Away` no Auto do Goal, GK, Silent Aim, Auto Tackle/Domain e a reaplicacao do `Manter ao renascer` (exigiria morrer/renascer no jogo).

O `build/patch_wyse_tcs.py` (Wyse base + aba TCS) foi aposentado e removido; o TCS agora e so `build/patch_tcs_sirocco.py`.

## Teleguiado e Skin no TCS (v1.2.14)

Porte do script EMF para o motor TCS: **Teleguiado** (card na aba Silent Aim, lado direito) e **Char Skin + Lista PRS** (aba Skin, icone `copy`).

Teleguiado ? como funciona no TCS:

- Disparo: polling no Heartbeat enquanto o toggle esta ligado; em cada bola `isBall` procura `b:FindFirstChild(lp.Name)` que seja `BodyVelocity` com `Velocity.Magnitude >= 45` (a mesma assinatura que o `passAssist` usa com >= 40). Guarda a instancia ja vista (tabela fraca) para nao re-disparar no mesmo chute. `Only Shoot` so aceita a tool equipada `Shoot` (ou `Pivot` com `GetAttribute("PowerAs") == "Shoot"`).
- Motor: o script do jogo limpa qualquer filho desconhecido da bola em ~1 frame (BodyVelocity/BodyForce/Attachment com outro nome somem; so a `BodyVelocity` com o nome do jogador sobrevive), entao o guia NAO cria mover proprio: ele adota a `BodyVelocity` do chute (`MaxForce = 1e6`, `P = 4000`) e reescreve `Velocity` todo Heartbeat; se o jogo remover a BV no meio do voo, cai para `AssemblyLinearVelocity` direto (vale quando o cliente tem a posse da bola). Ao terminar (cruzou o plano do gol, tocou rede/trave/jogador, timeout de 6 s ou toggle desligado) a BV e destruida.
- Alvo: `(cornerX, yBase + AimY, mouth + dir * 1.2)`, com `AimY` clampado em [0.6, altura do gol - 1.2]; `dir = -1` no Goal1 (lado -Z) e `+1` no Goal2 (lado +Z); `mouth` e a face do gol mais perto do campo. O mapa ativo e o filho do Workspace com `Goal1` e `Goal2` que tem `Grass` visivel/colidivel (senao mais BaseParts visiveis, senao o mais perto da bola); a AABB sai do CFrame (os gols de Map1/Map2 sao rotacionados).
- `Goal`: `Auto` usa o time (Home -> +Z, Away -> -Z) e, sem time conhecido, o lado do meio-campo em que o jogador esta. `Corner`: `Auto` mira o poste oposto ao X do jogador mais perto da boca do gol; senao o poste longe do X da bola; `Poste esquerdo`/`Poste direito` sao relativos ao atacante (olhando para -Z, direita = +X). Postes a 2,2 studs da trave.
- Velocidade: `Power * 120` clampado em [35, MaxSpeed], e abaixo de 30 studs de distancia limitada a `max(40, D/0.22)`. Sem freio na reta final; `Curve` (desvio lateral `sin(pi*s)`), `Arc` (altura extra `sin(pi*s)`), `Hold` (segura a bola em `(holdPos - pos) * 15` e zera o giro ate `HoldTime`, depois zera o relogio do voo).
- Trajetorias trick (Slingshot, Boomerang, Helice, Zigue-zague, Pulos) usam curva Catmull-Rom/amostrada em 193 pontos, progresso pelo ponto mais proximo da bola e lookahead de ~1 frame; Boomerang sobe ate `pitchY + 66` (limitado por raycast ao teto); o plano do gol so encerra depois de 85% da curva.

Char Skin + Lista PRS: `Skin.apply` monta o rig do jogador alvo (via `GetHumanoidDescriptionFromUserId` + `CreateHumanoidModelFromDescription`, caindo para `GetCharacterAppearanceAsync`), remove acessorios/roupas atuais, troca as partes do corpo diferentes (R15 por MeshId; R6 por SpecialMesh da cabeca + CharacterMesh dos pacotes), copia attachments que faltam, adiciona acessorios (R15 por `AddAccessory`; R6 clonando e soldando na mao com fallback no topo da cabeca), copia o rosto e devolve contagem para o Notify (`Aplicada: <nome> (... acessorios, ... partes do corpo, ... em camada 3D ajustados)`). `Skin.run` usa guarda `busy` e `task.spawn`; `Restaurar minha skin` reaplica `lp.UserId`. O preview (`Skin.previewName`) usa `Card:Viewport` (rig gira no ViewportFrame; welds colados antes de renderizar). A Lista PRS tem 1060 jogadores em `PRS_PLAYERS` (classes X..D e posicoes GK/DEF/MID/FWD) com 12 por pagina.

## Auto Skill fora e nomes internos neutros (v1.2.15)

O **Auto Skill** saiu da build: no UI sumiram o card da aba Auto (`Auto Skill`, keybind, `Mode`, `Delay`, `Skill 1..10`) e no motor sumiram `md.sk`, o modulo `skl` inteiro e a chamada `skl.step` do Heartbeat. Os controles passaram de 104 para 89 (35 checkboxes, todos `false` no load) e o arquivo de 352.040 para 346.796 bytes.

Os simbolos internos e textos que denunciavam a origem foram renomeados no proprio gerador (`build/patch_tcs_sirocco.py`: `RENAMES_QUALIFIED`, `RENAMES_SHARED`, `RENAMES_ENGINE` aplicados em `rename_symbols()`, com asserts de que nenhum nome antigo sobra no build):

| antes | depois | onde |
|---|---|---|
| `md` | `cfg` | motor + UI |
| `hcfg`, `xcfg`, `xflg`, `xscfg`, `xync`, `xsflg`, `xstep` | `hamboloCfg`, `aimCfg`, `aimHooks`, `setAimOpt`, `aimRefresh`, `setAimFlag`, `aimTicker` | motor + UI (export `aimSync = aimRefresh`) |
| `xcfg.aim`, `xcfg.arrows`, `xcfg.perfectangler` | `aimCfg.curveAim`, `aimCfg.arrows`, `aimCfg.perfectangler` | motor + UI |
| `hU`, `oops`, `rnd`, `bls`, `isb`, `cons`, `arm` | `hamboloUntil`, `reportError`, `randTag`, `ballSet`, `isBall`, `conns`, `armConns` | motor + UI |
| `gk`, `leg`, `spass`, `shd` | `keeperMod`, `legSwap`, `passAssist`, `shieldMod` | motor + UI |
| `rch`, `gl`, `dom`, `plat`, `fol`, `ava`, `prd`, `aui`, `ang`, `lmb`, `near` | `reachMod`, `goalGeom`, `actionMod`, `platformMod`, `followMod`, `avatarMod`, `predictMod`, `arrowPanel`, `anglerBar`, `limbs`, `closestBall` | motor |
| `aim.save` / `.nudge` / `.clear` / `.step` | `curveAim.lockTarget` / `shiftTarget` / `dropTarget` / `update` | motor |
| `spass.reset`, `spass.step`, `shd.step`, `shd.stop`, `gk.free`, `gk.path`, `gk.settle` | `passAssist.clear`, `passAssist.update`, `shieldMod.update`, `shieldMod.disable`, `keeperMod.release`, `keeperMod.solvePath`, `keeperMod.onCatch` | motor |
| `rch.step`, `rch.sync`, `rch.bind`, `dom.step`, `dom.tackle`, `leg.step` | `reachMod.update`, `reachMod.refresh`, `reachMod.attach`, `actionMod.update`, `actionMod.autoTackle`, `legSwap.update` | motor |
| `plat.sync`, `fol.sync`, `ava.sync`, `prd.sync`, `ava.bind`, `aui.set`, `ang.set`, `gl.own` | `platformMod.refresh`, `followMod.refresh`, `avatarMod.refresh`, `predictMod.refresh`, `avatarMod.attach`, `arrowPanel.toggle`, `anglerBar.toggle`, `goalGeom.pick` | motor |

Textos: `warn("[vea] ...")` virou `warn("[TCS] ...")`, o notify do Set Target chama `tcsNotify("Target saved")` (sem titulo antigo), `hxPress`/`hxFlash` viraram `tcsPress`/`tcsFlash`, o elemento do painel de setas virou `tcsArrows`, `Avatar Stealer` virou `Copiar Avatar`, descricoes sem nome de site/grupo antigo, e a lib Sirocco embutida saiu sem comentarios/`warn` com o nome do Wyse (`[Wyse]` -> `[Sirocco]`). Ficaram como estavam: `PRS_VIEW`/`PRS_PLAYERS`, labels e flags `Lista PRS:*`, chaves de config e o campo `sync` dos keybinds. No build final: 0 ocorrencias de `Wyse|wyse|EMF|WindUI|wolfz|prstracker|Auto Skill|Stealer|skid|VEA|hxPress|hxFlash|skl|md.sk`.

## Reach com ima na bola rival (v1.2.16)

> Removido na v1.2.23: o ima (vector magnet), o alcance quente de 3x (`mlim`) e o estado `mb`/`mt` sairam do `reachMod`; ficaram o hook, o claim `ChangeOwner(tg, "Tackle")` e o `firetouchinterest`. Texto abaixo e historico.

O Reach nao conseguia agir quando um rival chutava ou roubava a bola. Tres causas no motor antigo: o `pick` desistia do alvo se existisse `ReactDecline` na bola ou se `now - lost < 0.4`; o claim so chamava `ChangeOwner` com `Owner == nil` (bola de rival nunca entrava); e escrever fisica local nao move a bola sem posse de rede.

O que mudou no modulo `rch` (`build/tcs_engine.txt`, renomeado para `reachMod` no build):

- `pick`: sairam os bails por `ReactDecline` e por `lost < 0.4`. Continuam o teto de `Reach Size`/`Ball Reach Size`, o corte em `gap <= 2` (bola ja nos pes), `held()` e Infinite Reach.
- Claim: quando `owner(tg) ~= lp` (nao so `nil`) dispara `ChangeOwner:FireServer(tg, "Tackle")` com throttle de 0,1 s; se `owner(tg) == nil` o `ChangeOwner` simples continua.
- Ima (vector magnet): detecta `BodyVelocity` filha da bola com `Name ~= lp.Name` e `Velocity.Magnitude >= 20` (ou bola com posse rival e velocidade >= 18), poe `MaxForce = 1e7`, reescreve `Velocity` apontando para os pes (`hrp.Position - (0, 1.6, 0)`) com velocidade `clamp(max(vel_da_BV, d/0.2), 25, 95)`, puxa `AssemblyLinearVelocity` se `isnetworkowner(bola)`, e a cada 0,1 s dispara `ChangeOwner(tg, "Tackle")`, `ChangeValue(tg)` e `React(tg, Vector3(1.5e7, 1.5e7, 1.5e7), want)` ? o mesmo caminho do `ApplyForce` do jogo.
- Alcance quente: enquanto a bola esta quente (BV rival/posse rival/no ima) o alcance vira `max(sz * 3, 30)`; o visualizador mantem o `sz` normal.
- Chute proprio intacto: `BodyVelocity` com `Name == lp.Name` e `Magnitude >= 45` marca `kick = now` e o loop de `firetouchinterest` fica parado 0,6 s (o handler do jogo destroi BVs locais ao aceitar o toque). A BV propria nunca e alterada.
- Visualizador (`orb`) so e criado/removido no `sync()`; `stop()` limpa `tg`/`lb`/`mb`, desliga hooks e restaura os `AddPowers` originais.

Validado ao vivo no lobby (bola `TPS`, personagem `MeshDLer`):

- Reach ligado com bola a 8,2 studs: `reach on=true`, `Owner` restaurado; `BodyVelocity` sintetica `RivalProbe` (vel 80, `MaxForce` 0) + `ReactDecline` na bola: BV reescrita com `dot = 1.00` rumo ao `hrp`, `MaxForce = 10000000`, e com `Owner = nil` o magnet disparou `ChangeOwner(TPS,Tackle)`, `ChangeValue(TPS)`, `React(TPS, V(15000000,15000000,15000000), V(-19.8,0,-77.5))`; a BV rival foi removida pelo handler do jogo durante o teste (nao sobrou BV orfa).
- Chute proprio (`BodyVelocity` `MeshDLer`, vel 60): `Velocity` intacta (`0,0,-60`), 0 remotes.
- Reach desligado: BV rival intacta (`0,0,-80`), 0 remotes. Bola parada com `Owner = nil`: so `ChangeOwner` (sem `React`), 3 disparos em ~0,36 s (throttle 0,1 s).
- Regressao: 89 flags, 0 checkboxes ligados, nenhum `warn` do TCS, `pcall` dos probes ok.

Nao validado ao vivo: aceitacao server-side de `ChangeOwner(ball, "Tackle")`/`React` com `Owner` de um rival real (sem segundo jogador na sessao), e se o jogo cria `ReactDecline`/`DribbleDecline` e por quanto tempo em partida real.

## Char Skin e preview consertados (v1.2.17)

Sintoma: no TCS, o preview 3D mostrava `Nao consegui carregar o preview` / `Jogador nao encontrado` e o Aplicar Skin limpava acessorios, roupas e BodyColors do personagem sem por nada no lugar (personagem pelado/sem corpo).

Causa: neste cliente, chamar com `:` os metodos de avatar do `Players` (`GetHumanoidDescriptionFromUserId`, `GetCharacterAppearanceAsync`, `CreateHumanoidModelFromUserId`) devolve `(Players, id, resultado)` em vez de so o resultado. O codigo fazia `local ok, desc = pcall(function() return plrs:Get...(id) end)`, entao `desc`/`model` virava o proprio servico `Players`:

- no preview, `CreateHumanoidModelFromDescription(Players, ...)` estourava e o `rig` ficava nil;
- no apply, `model = Players` passava no `if okM and model`, o personagem perdia acessorios/roupas/BodyColors e o loop em `source:GetChildren()` nao achava nenhum Accessory/Shirt/Pants (o servico so tem Players como filhos), entao nada era copiado e o rig nunca era montado;
- no Avatar (Misc) o mesmo `GetCharacterAppearanceAsync` com `:` devolvia `Players` e o `Copiar Avatar` vestia lixo.

Correcao em `build/patch_tcs_sirocco.py` (Char Skin / preview) e `build/tcs_engine.txt` (modulo `ava`):

- helpers `skinDesc(id)`, `skinRig(desc, rigType)` e `skinApp(id)` chamam os metodos com ponto (`plrs.GetHumanoidDescriptionFromUserId(plrs, id)` etc.) e validam `typeof == "Instance"` + a classe (`HumanoidDescription` / `Model`) antes de usar;
- `Skin.resolve` usa `pcall(plrs.GetUserIdFromNameAsync, plrs, name)` e exige `type(id) == "number"`;
- preview tenta `skinDesc` + `skinRig` e cai para `skinApp` se o rig falhar;
- apply usa os helpers, e o rig/modelo temporario `source` e destruido no fim do apply (antes ficava orfao);
- `ava.uid`/`ava.wear` (`Copiar Avatar` em Misc) passam a chamar `GetUserIdFromNameAsync`/`GetCharacterAppearanceAsync` com ponto.

Validado ao vivo no lobby (personagem R6, `MeshDLer`):

- `previewName("MeshDLer")`: modelo carregado no ViewportFrame (7 partes, `Head` em Y 19.5 / `Torso` 18.0, bbox 4x5x1), camera a 9.5 studs com `LookVector` apontando para o centro (`dot = 1.00`), hint vazio e oculto;
- `previewName("playoffskinq")`: 5 acessorios (Hoodie, headphones, hair, 2 mesh accessories), todos com `Handle` entre 0.2 e 1.0 stud da cabeca, 0 `WrapLayer`/scripts restantes;
- `Skin.run(lp.UserId)`: personagem segue com 100 de vida, 7 partes, pior distancia de parte ao HRP 2.1 studs, `Shirt`/`Pants`/`CharacterMesh`/`BodyColors` aplicados;
- `Skin.run(43134643 "playoffskinq")`: 100 de vida, 7 partes, 5 acessorios soldados na cabeca (0.2-1.0 stud), `Shirt`/`Pants`/`BodyColors`; depois `Restaurar minha skin` volta ao proprio avatar com 100 de vida e 7 partes;
- 89 flags, nenhum `warn` do TCS, `Skin.busy = false` ao fim.

Nao validado: R15 (o cliente esta R6; os ramos R15 do swapBody/AddAccessory continuam sem teste ao vivo) e a copia de avatar pela aba Misc (`ava.wear`) depois da troca para chamada com ponto.

## Reach + Reach Ball juntos (v1.2.18)

Antes os checkboxes eram exclusivos: ligar um desligava o outro (e o `Infinite Reach` desligava os dois) e o `pick` sobrescrevia o teste de distancia do Reach pelo do Ball Reach.

- `pick` (`build/tcs_engine.txt`): `far` comeca como `not (md.r.on or md.b.on)`; com Reach ligado marca `far = true` se `(bola - hrp).Magnitude > Reach Size` e com Ball Reach ligado marca `far = true` se `gap(bola, membros) > Ball Reach Size`. Com os dois ligados o alvo so passa se caber nos **dois** limites (intersecao); com um so ligado o comportamento antigo continua identico. O `rch.lend` do GK (lb dentro de `md.g.cr`) continua vencendo o `far`. O multiplicador de bola quente (`3x`/minimo 30) vale por limite.
- Visualizador: `rch.sync()` cria dois orbs (`orb` e `orb2`); `draw` pinta o orb no `hrp` quando `md.r.on` e o outro na bola quando `md.b.on`, entao com os dois ligados aparecem os dois ao mesmo tempo, cada um com tamanho/cor/alfa do seu card.
- UI (`build/patch_tcs_sirocco.py`): Reach e Ball Reach nao desligam mais um ao outro. `Infinite Reach` continua desligando o `Reach` (ligar os dois nao faz sentido: Infinite ignora distancia), mas nao mexe no `Ball Reach`; com Infinite + Ball ligados o `pick` retorna a bola direto (Infinite domina).

Validado ao vivo no lobby (bola `TPS` a 8,2 studs do HRP, `gap ~6,7`, `Owner = nil`, contando `ChangeOwner:FireServer` em janelas de 0,35 s):

- desligados: 0 claims; Reach so (r=10, b=3): 3 claims; Ball so (r=10, b=3): 0; Ball so (r=10, b=10): 4 claims;
- ambos (r=10, b=3): 0 claims (barrado pelo Ball); ambos (r=10, b=10): 4 claims;
- ambos com bola a 14 studs: r=10/b=20 -> 0 claims (barrado pelo Reach); r=20/b=20 -> 4 claims;
- checkboxes: marcar Reach nao desmarca Ball (`cfg.r.on=true`, `cfg.b.on=true`, ambos os controles `true`);
- visualizadores com os dois ligados: 2 orbs na camera (`size=20` centrado no HRP, `size=12` centrado na bola); so Reach: 1 orb size 20; so Ball: 1 orb size 12; tudo desligado: 0 orbs;
- Infinite + Ball: marcar Infinite desliga Reach e mantem Ball; claims disparam com a bola a 14 studs;
- 89 flags, nenhum erro, bola e `Owner` restaurados ao estado inicial.

## Visualizador do Reach quadrado (v1.2.20)

O visualizador do Reach (e o do Reach Ball) deixou de ser esfera e virou caixa igual ao do EMF. A UI volta a ser o Sirocco padrao (a v1.2.19 tinha trocado o tema; revertida). Mudanca so no motor (`build/tcs_engine.txt`):

- `newOrb()`: `Shape = Enum.PartType.Block` no lugar de `Ball` (continua `Material.ForceField`, `Transparency` e `Color` vindos do controle "Visualizer Color").
- Contorno igual ao EMF: cada visualizador ganha um filho `SelectionBox` (`name` igual ao da part, `Color3` acompanha a cor do visualizador, `LineThickness = 0.025`, `SurfaceTransparency = 1`, `Transparency = 0.15`, `Adornee = part`). `paint()` atualiza a cor do `SelectionBox` junto com a da part.
- Tamanho segue igual: `m.sz * 2` em cada eixo (caixa `20x20x20` com Reach Size 10), centrado no HRP (Reach) ou na bola (Reach Ball); os dois podem aparecer juntos como antes.

Validado ao vivo no lobby (exec do `wyse_tcs.lua`, 0 `warn`):

- UI padrao de volta: `accent=#f6c06a`, `opacity=72`, `blur=4`, `conns=4`, Body `#16181c` tr 0.28 R `0, 12`, Rail `#000000` tr 0.82 R `0, 9`, 381 `UICorner` (290 nao-zero), 8 frames `Shadow`, Settings com `Glass opacity` / `Blur`;
- Reach + Visualizer: 1 part na camera, `Shape=Block`, `Material=ForceField`, `Size=20, 20, 20`, `Transparency=0.80`, `Color=#ffffff`, com `SelectionBox` filho (`Adornee = part`, `#ffffff`, `LineThickness=0.025`, `SurfaceTransparency=1`, `Transparency=0.15`);
- Reach + Reach Ball + Visualizer: 2 caixas `20, 20, 20` (HRP e bola), as duas com contorno;
- Visualizer desligado e tudo desligado: 0 parts na camera, 0 checkboxes ligados, `TCS.active=true`.

Nao validado: aparencia renderizada do contorno (so os atributos do `SelectionBox` foram lidos; sem screenshot).

## Ima de volta e Predictor mais leve (v1.2.24 / v1.2.25)

v1.2.24: sem o ima o Reach parava na bola chutada/em voo, entao o bloco `rch`/`reachMod` da v1.2.22 voltou inteiro (magnet, `kickbv` com cache de 0,05 s, `mlim` 3x, `mhot`, `mb`/`mt`, `React`/`ChangeOwner`/`ChangeValue` com throttle de 0,1 s), junto com todo o resto da v1.2.22 (canto automatico do Silent Aim, sem marker ball, otimizacao dos loops, Sirocco). A remocao da v1.2.23 fica so como historico.

v1.2.25, no Predictor (`build/tcs_engine.txt`, modulo `prd`, vira `predictMod` no build):

- `trace`: antes fazia um raycast a cada 4 passos da simulacao (~37 rays por trace, 10-20 traces/s). Agora faz um unico ray da bola ate o pouso previsto: caminho livre (quase sempre) = passos direto da simulacao, de 6 em 6, sem raycast; so quando o ray bate em algo o passe detalhado de 4 em 4 com ray por segmento roda, e para no primeiro obstaculo como antes.
- O filtro do raycast deixou de ser tabela nova a cada trace: `filt[1]` e reaproveitada (4 posicoes reescritas), `Vector3.new(0, -60, 0)` fica em `down60`.
- Retrace de 0,1 s / 0,05 s (velocidade mudando > 8) para 0,12 s / 0,06 s; desenho (BulkMoveTo dos triangulos) de 0,03 s para 0,04 s (~25 Hz). O rastro continua grudado na bola porque `pts[first] = b.Position` segue todo frame.
- Igual: predicao (150 passos, piso, gravidade, bounce), piscada dos triangulos, hexagono no chao e o visualizador inteiro.

Build: 353.310 bytes, sha256 `58a188f4e52dfa92` (4 copias).

## Ima (vector magnet) removido (v1.2.23)

O alcance dos pes por ima atrapalhava (puxava a bola chutada pelo rival para voce e disparava `React`): saiu inteiro do motor.

Removido de `build/tcs_engine.txt` (bloco `rch`, vira `reachMod` no build): funcoes `kickbv`, `mlim`, `mhot`, `magnet`; variaveis `mb`, `mt`, `lrx`; o remote `rx` (`React`); o ramo `elseif ron and (kickbv(tg) or mhot(now, tg, own)) then magnet(...)` do `rch.step`; e o `pick` perdeu o `hot`/3x (o alcance e so `md.r.sz` / `md.b.sz`), com a assinatura virando `pick(b)`.

Ficou igual: hook `__index`/`__namecall` (Position e `GetPartBoundsInBox`), `firetouchinterest` nos membros a cada 0,03 s, claim `ChangeOwner(tg, "Tackle")` com throttle de 0,1 s quando a bola e sem dono ou de outro jogador, pausa de 0,6 s quando o chute e seu, `Reach`/`Reach Ball`/`Infinite Reach` com os mesmos tamanhos e visualizadores. A descricao do card Reach no menu foi atualizada.

Build: 350.437 bytes, sha256 `5de55df92e0db26d` (4 copias).

## Angulo do meu lado, sem bolinha e otimizacao (v1.2.22)

Tres mudancas no Silent Aim + uma passada de otimizacao nos loops do script:

- **checkbox novo** no card Silent Aim: **Bola no angulo do meu lado (auto, sem bolinha)**. Ligado, o alvo do
  Silent Aim deixa de ser o ponto salvo no Set Target e passa a ser recalculado todo Heartbeat pelo motor:
  gol que eu ataco = o dos dois gols medidos por `gl.both()` (novo, mesma geometria do `gl.own`) mais longe de
  mim; canto = o poste do lado em que eu estou, pelo sinal de `(hrp.Position - goal.c):Dot(goal.r)`, a 2,2 studs
  da trave (`min(2.2, hw/2)`); altura = 55% da altura do gol a partir do piso medido;
- **marker ball removido**: o Part esfera Neon 2 studs (cinza, transparencia 0.3) que o Silent Aim criava na
  camera em cima do alvo (`put`) nao existe mais; `aim.save`/`nudge`/`clear` so mexem no ponto salvo em memoria.
  Com o checkbox ligado nao ha nada para marcar na tela;
- **otimizacao** (comportamento igual, so menos custo por frame):
  - `rch.step` (motor): `GetUsing()` e `bag()` passam a ser conferidos a cada 0,05 s em vez de todo Heartbeat;
  - `kickbv` e `owner` (motor): cache de 0,05 s / 0,1 s por bola (antes `GetChildren()` e `FindFirstChild` todo frame);
  - `paint` (motor): so escreve `CFrame` do visualizador quando a posicao mudou;
  - `held()`: estado do `handsOn` mantido por `ChildAdded`/`ChildRemoved` no braco em vez de 2 `FindFirstChild` por chamada;
  - `tm()`: o modulo `ToolManagement` fica em cache enquanto o pai existir (recheque a cada 0,25 s se sumir);
  - Ball Predict: retrace a cada 0,05 s no minimo (antes refazia o trace a cada oscilacao > 8 studs/s), trace com
    passo 4 na tabela de pontos, desenho limitado a ~30 Hz;
  - angler: `tgt()` le direto `act[R]`/`act[T]` em vez de varrer a tabela;
  - Ball ESP / Ball Trail: `ballList`, `live` do ESP e `live` do Trail reutilizam tabelas com `table.clear` em vez de
    alocar tabelas novas todo frame;
  - lib Sirocco: `ensureAnimLoop` reaproveita a lista de animacoes (sem tabela nova por frame) e o RenderStepped do
    Viewport de skin checa `ctrl.model` antes de chamar `Step` (sem `pcall` por frame quando nao ha modelo).

Medido no lobby (cliente 22076, sem partida) com bola falsa em circulo a 5 studs do jogador (25 studs/s), 2 s por
amostra, `Stats.PerformanceStats.CPU`, RenderStepped:

- v1.2.21, Reach + Reach Visualizer + Reach Ball + Ball ESP + Ball Trail + Predict + Silent Aim + Teleguiado:
  79 fps, 12,66 ms/frame medio, CPU 19,51 ms;
- v1.2.22, mesmos flags: 141 fps, 7,08 ms/frame medio, CPU 7,70 ms;
- v1.2.22, tudo desligado: 199 fps, 5,04 ms/frame medio, CPU 5,11 ms.

Validado ao vivo no lobby (exec do `wyse_tcs.lua`, 0 `warn`; sem screenshot): `flags=90`, UI `accent=#f6c06a`,
`opacity=72`, `blur=4`, `conns=4`; Silent Aim ON: `curveAim.curveAim=true`, `perfectangler=true`,
`autocorner=false`, 0 Parts na camera; `Set Target` deixa 0 Parts na camera (marker ball sumiu); checkbox do canto ON:
`autocorner=true`, 0 Parts na camera; fim: 0 checkboxes ligados, `tcs.active=true`. Nao validado: chute real com bola e
segundo jogador (aceite server-side, se o alvo cai no canto esperado em partida).

## Angler automatico no Silent Aim (v1.2.21)

O angler (o "Perfect angler bar", que trava `AngleBarValue` em 27 com `R`/`T` segurado e 13 no chute normal) agora entra junto com o Silent Aim, sem precisar marcar o checkbox:

- motor (`build/tcs_engine.txt`, `xync`): `ang.set(xcfg.perfectangler or xcfg.aim)` - com o Silent Aim ligado o angler roda sempre;
- UI (`build/patch_tcs_sirocco.py`, card Silent Aim): o checkbox do Silent Aim tica/destica o "Perfect angler bar (auto no Silent Aim)" junto (`ac:Set(v, true)` + `xsflg("perfectangler", v)`), entao o estado fica visivel e o checkbox sozinho continua funcionando com o Silent Aim desligado;
- teleguiado nao mudou.

Validado ao vivo no lobby (exec do `wyse_tcs.lua`, 0 `warn`; `AngleBarValue` do jogo = 28 no lobby):

- Silent Aim ON: `aim.curveAim=true`, `aim.perfectangler=true`, checkbox do angler `true`, `AngleBarValue=13`, `AngleBar=true`;
- Silent Aim OFF: `curveAim=false`, `perfectangler=false`, checkbox `false`, `AngleBarValue` volta a 28;
- angler marcado sozinho (sem Silent Aim): `AngleBarValue=13`; ligar e desligar o Silent Aim em cima dele desliga os dois;
- fim: 89 flags, 0 checkboxes ligados, 0 parts na camera, `TCS.active=true`, UI igual (`accent=#f6c06a`, `opacity=72`, `blur=4`, `conns=4`).

Nao validado: efeito do angler num chute real (a leitura foi do `AngleBarValue`/`AngleBar` replicados e dos campos do `aim`).

## Rebuild

Dentro de `build/` (os patchers leem e escrevem na própria pasta):

```
python patch_wyse_cbm.py
python patch_wyse_emf_only.py
python patch_tcs_sirocco.py
copy /Y wyse_cbm.lua ..\dist\wyse_cbm.lua
copy /Y wyse_emf.lua ..\dist\wyse_emf.lua
copy /Y wyse_tcs.lua ..\dist\wyse_tcs.lua
```

O build é determinístico (cada âncora dos patchers exige exatamente 1 ocorrência e aborta sem escrever se não casar — nada de patch silencioso).

Gerar o loader depois de criar o repositório no GitHub:

```
python build/make_loader.py <owner>/<repo> main
```

Isso reescreve `loader.luau` com o slug do repositório (o único lugar que precisa do owner/repo).

## Repositório remoto

Publicado em `https://github.com/beazinhafr/wyse-emf` (branch `main`).

Para atualizar depois de mexer no build:

```
python build/make_loader.py beazinhafr/wyse-emf main
copy /Y build\wyse_emf.lua dist\wyse_emf.lua
git add -A
git commit -m "build: <descrição>"
git push
```

O `gh` está autenticado como `beazinhafr`: o token fica na entrada `gh:_refreshable:github.com:beazinhafr` do Windows Credential Manager. Em shell não interativo o `gh auth status` pode dizer "not logged in"; nesse caso exporte esse access token em `GH_TOKEN` para o `git push` (ou rode `gh auth login` de novo). Nenhum token fica em arquivo do repo nem em URL.

Se um dia mudar de conta/repositório, rode `python build/make_loader.py <owner>/<repo> main` — é o único lugar que carrega o slug (os dois URLs dentro do `loader.luau`).

Alternativa com GitHub CLI para criar um repo novo:

```
gh auth login
gh repo create <owner>/<repo> --public --source . --push
```

### Público vs privado

- **Público**: raw.githubusercontent e jsDelivr funcionam direto, sem token (é o caso do `beazinhafr/wyse-emf`).
- **Privado**: jsDelivr não serve repositório privado; `raw.githubusercontent.com` exige token no header, e o `game:HttpGet` padrão não manda header custom. Para privado, use `request({Url=..., Headers={Authorization="Bearer <token>"}})` (se o executor tiver `request`) ou abaixe `wyse_emf.lua` manualmente para o Workspace e rode o fallback local do loader.

Nunca commite token/credencial dentro dos scripts: o loader só precisa de um repositório público.

## Hashes do build atual

| arquivo | bytes | sha256 (16 primeiros) |
|---|---|---|
| `dist/wyse_emf.lua` | 403121 | `b74f22d8c1c859a3` |
| `dist/wyse_cbm.lua` | 363150 | `507505b11982fca7` |
| `dist/wyse_tcs.lua` | 353310 | `58a188f4e52dfa92` |
| `dist/emf_pitch_assist.lua` | 24001 | `85ee710339d44505` |
| `build/wyse_cbm.lua` | 363150 | `507505b11982fca7` |
| `build/wyse_emf.lua` | 403121 | `b74f22d8c1c859a3` |
| `build/wyse_tcs.lua` | 353310 | `58a188f4e52dfa92` |
| `build/script mps.txt` | 344802 | `4e874efa8ecce92a` |
| `build/tcs_engine.txt` | 79693 | `d70b1d81f24e9ca6` |
| `loader.luau` | 9229 | gerado por `build/make_loader.py` |
