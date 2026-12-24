# Wyse — CBM + EMF Futsal

Build do menu **Wyse** com o HUB do CBM e a aba **EMF Futsal** (chute teleguiado até o gol escolhido, tipo míssil) embutida.

- `dist/wyse_emf.lua` — build principal (Wyse + CBM + aba EMF Futsal + lista PRS no Char Skin, 404.325 bytes)
- `dist/wyse_cbm.lua` — build do CBM (Wyse + HUB CBM + Char Skin/lista PRS, sem a aba EMF, 363.159 bytes)
- `dist/emf_pitch_assist.lua` — assist EMF standalone (mesma lógica teleguiada, sem o Wyse; 24.001 bytes)
- `loader.luau` — loader remoto (raw.githubusercontent → jsDelivr → `wyse_emf.lua` local do Workspace; 8.731 bytes)

## Estrutura

```
loader.luau                 loader remoto (gerado por build/make_loader.py)
VERSION                     versão do build
dist/
  wyse_emf.lua              build final servido pelo loader (Wyse + CBM + EMF)
  wyse_cbm.lua              build do CBM (Wyse + HUB CBM, sem aba EMF; mesmo Char Skin/PRS)
  emf_pitch_assist.lua      standalone
build/
  script mps.txt            fonte base do Wyse
  patch_wyse_cbm.py         script mps.txt -> wyse_cbm.lua (HUB CBM, gate IS_CBM)
  wyse_cbm.lua              build intermediário (CBM)
  patch_wyse_emf.py         wyse_cbm.lua -> wyse_emf.lua (aba EMF Futsal, gate IS_EMF)
  loader.template.luau      template do loader (marcadores __OWNER_REPO__ / __BRANCH__)
  make_loader.py            injeta owner/repo + branch no template e escreve loader.luau
  gen_prs_list.py           prstracker.gg -> prs_players_s17.json + prs_players_s17.lua (lista PRS)
  prs_players_s17.json      snapshot da season 17 (1060 jogadores: classe + posicao)
  prs_players_s17.lua       bloco Lua PRS_PLAYERS (colado em script mps.txt)
```

## Usar no executor

Loader (sempre pega o `dist/wyse_emf.lua` mais novo do branch, e mostra um toast rápido no tema do Wyse):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/beazinhafr/wyse-emf/main/loader.luau"))()
```

Ou o build direto:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/beazinhafr/wyse-emf/main/dist/wyse_emf.lua"))()
```

Build do CBM (mesmo Wyse + HUB CBM + Char Skin/lista PRS, sem a aba EMF — funciona em qualquer jogo, e no universo do CBM `GameId 5449948450` é o mesmo código do build principal):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/beazinhafr/wyse-emf/main/dist/wyse_cbm.lua"))()
```

Evite o link direto do jsDelivr (`cdn.jsdelivr.net/gh/beazinhafr/wyse-emf@main/...`): ele guarda cache de `@main` por até 12 h e serviria build velho depois de um push; o loader já usa o raw primeiro justamente por isso.

O loader tenta `dist/wyse_emf.lua` primeiro no `raw.githubusercontent` (sempre o commit atual), depois no jsDelivr (CDN, pode cachear `@main` por até ~12 h), compila, e só então executa. Se a rede falhar nos dois, cai no `wyse_emf.lua` local do Workspace do executor.

Durante o carregamento aparece um toast pequeno no centro-inferior da tela, no visual do header do Wyse: painel `#16181C` com canto 9 e contorno branco 11%, bolinha/wordmark **Wyse** em `#F6C06A` (GothamBold 19), linha de status (fonte 12) que muda de cor (`muted` baixando, `accent` "menu carregado", `danger` erro) e uma barra fina de progresso na base. Ele some sozinho 2,4 s depois do "menu carregado" (6 s em erro). O toast é opcional e isolado em `pcall`: se o executor não aceitar `CanvasGroup`/`gethui`, o load segue igual e só o console loga `[Wyse] carregado (...)`.

- No **[EMF] Futsal** (`GameId 10774027564` / `PlaceId 121477099199072`) o Wyse abre com a aba **EMF Futsal** entre `Visuals` e `Settings`: silent aim **teleguiado** — em vez da balística aberta antiga (0,3 s de hold reto + gravidade), o assist troca a `BodyVelocity` do `React` por um `BodyVelocity` próprio (`EMF_AssistGuide`) reescrito todo `Heartbeat` para a bola perseguir um ponto que anda sobre uma curva senoidal até o alvo dentro do gol escolhido. Como o `FutsalRoll` do jogo vê um mover na bola (`kickActive`), ele não aplica arrasto longo, curva de chão nem o teto de Y que atrapalhavam o chute.
  - **Gol (destino)**: `Auto` (gol adversário pelo time; se o time não identificar, pela posição no campo), `Away (+Z)` (boca em z 167,0) ou `Home (-Z)` (boca em z -178,9).
  - **Canto do gol (lado X)**: escolhe só o lado em X — `Auto` (longe do adversário mais perto da boca), `Poste 13.8` (x 13,8), `Poste 34.0` (x 34,0) ou `Centro` (x 23,9). Não muda a altura.
  - **Altura no gol (2=rasteiro, 11=alto)**: altura do centro da bola no plano do gol, 1,5–11, padrão **5,0** (2,2 = rasteiro; 9–11 = alto, abaixo do travessão em y 13,6 com centro até ~12,0 sem bater na trave).
  - **Arco (sobe e desce no meio)**: 0–8 studs de altura extra no meio do voo (padrão 0 = reta inclinada do chute até o alvo).
  - **Potência** (0,5–5,0×): multiplica a velocidade de cruzeiro base de 120 studs/s; **Velocidade máx** (60–600) é o teto (acima de ~600 studs/s a bola pode atravessar a rede). O guia **não freia**: a bola cruza o plano do gol na velocidade de cruzeiro cheia (tipo bala de sniper) e o mover é destruído ao cruzar o plano do gol/net, tocar `Post`/`Net`/`NetGuard`/`Wall`, perder controle da bola, em 6 s ou com o Silent Aim desligado.
  - **Curva** (0–30 studs): desvio lateral máximo no meio do voo (0 nas pontas, `bend` em s=0,5, 0 no alvo — a bola ainda fecha no gol); toggle de lado.
  - **Trajetória da bola** (`EMF Trajetorias` → `Trajetoria da bola`): `Normal` (míssil reto/curvo de sempre), `Slingshot` (vai fundo na área perto do gol, puxa para trás e volta), `Boomerang` (chuta para trás subindo quase até o teto — ápice ~70 studs, 2–3 studs abaixo das vigas do telhado — e volta com tudo para o gol escolhido), `Helice` (espiral de 3 voltas; o raio acompanha a velocidade: 6 studs a 120, ~22 a 600), `Zigue-zague` (2 ondas laterais de 14 studs) e `Pulos` (3 saltos de 7 studs). Nos modos trick o guia persegue o ponto da curva amostrada mais próximo da bola (193 pontos, lookahead ~1 frame) em vez do relógio de voo, e o plano do gol só encerra o guia depois de 85% da curva. O `Arco` soma altura nos modos com `sin(pi*u)` e a `Curva` soma metade do desvio lateral nos modos Catmull-Rom (Slingshot/Boomerang) e vira desvio lateral total no `Pulos`.
  - O guia para ao tocar `Post`/`Net`/`NetGuard`/`Wall`, em jogador, ao perder controle da bola, em 6 s ou com o Silent Aim desligado. Contato com o próprio chutador (o `Shoot` chama `React` de dentro do `Touched` da perna, então a bola começa o guia encostada no jogador local) e com o personagem local é ignorado, e nos primeiros 0,12 s qualquer contato humano é ignorado — antes disso o `ball.Touched` matava o guia no mesmo contato do chute e a bola só saía com o empurrão raso inicial.
- **Anti-Tackle (G)** (`EMF Anti-Tackle (G)` → `Anti-push`, `Anti-slow`, `Anti-ankle`, todos default on): corta no cliente os três efeitos do Tackle que chegam por `EMF_Gameplay.OnClientEvent` (`Pushed`/`Slow`/`Ankle`) e trava o `AnkleModule` (`Should=false`, `Humillate=noop`). Ver seção "Anti-Tackle no EMF (v1.2.8)".
- No **[CBM] HUB** (`GameId 5449948450`) tudo do CBM funciona como antes, exceto Reach/Reach Ball, que viraram só locais (ver seção "Reach no CBM"); a aba EMF não é criada.
- Em qualquer outro jogo o Wyse abre sem a aba EMF e sem hook.
- `_G.Wyse.unload()` desliga e restaura o `ToolManagment.React` original.

## Anti-Tackle no EMF (v1.2.8)

Grupo **EMF Anti-Tackle (G)** na aba EMF. Quando o adversario acerta o Tackle (G), o servidor nao cria mover no seu boneco — manda `EMF_Gameplay:FireClient(vitima, ...)` e o `EMF_GameplayClient` do jogo aplica tudo no cliente (`decomp2/EMF_GameplayClient.txt:105-145`):

- `Pushed` → `BodyVelocity` `EMF_Pushed` no `HumanoidRootPart` (`MaxForce 40000,0,40000`, `Velocity = direcao * 14`, `Debris 0.22 s`).
- `Slow` → `WalkSpeed` cai para `19 * fator` (fator 0.2–1) por 0.1–4 s, com rampa de volta.
- `Ankle` → `require(Backpack.AnkleModule):Humillate()` (o jogador cai).

O anti-tackle neutraliza os tres no cliente, sem mandar nada ao servidor e sem criar instancia/mover no personagem:

- **Anti-push** (`AntiPush`, default on): filtra o evento `Pushed` no `EMF_Gameplay.OnClientEvent` (troca cada conexao do jogo por uma guarda que so repassa o que nao esta bloqueado) e, como fallback que nao depende de `getconnections`, um `ChildAdded` no `HumanoidRootPart` destroi o `EMF_Pushed` no instante em que o script do jogo faz `Parent = HRP` — antes do proximo passo de fisica.
- **Anti-slow** (`AntiSlow`, default on): filtra o evento `Slow` pelo mesmo caminho (depende de `getconnections` no executor; sem ele so avisa no log).
- **Anti-ankle** (`AntiAnkle`, default on): filtra o evento `Ankle` e trava o `AnkleModule` do Backpack — `Should() = false` (o `Shoot` chama `v2:Should(n)` durante o chute e, se true, faz `v3 = false; Kick = false; v2:Humillate()`, cancelando o chute — `Shoot_Shoot.txt:285-291`) e `Humillate() = no-op`. Funciona mesmo sem `getconnections`, porque o `ankle()` do `EMF_GameplayClient` chama `Humillate()` do modulo.
- Loop de 0.25 s reinstala o filtro se o script do jogo reconectar (respawn), re-gancha o HRP da nova personagem e pega o `AnkleModule` da vez. `unload`/`stop` desconecta as guardas, devolve as conexoes originais e restaura `Should`/`Humillate`.
- Nao cria mover no corpo: `EMF_CharacterIntegrity` (mover esquecido > 4 s, FlyFix) e `EMF_AuditChecks`/`LOL_Client` (mover novo no personagem → `Exploit:FireServer("Inside", ...)`) ficam de fora por construcao.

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

## Rebuild

Dentro de `build/` (os patchers leem e escrevem na própria pasta):

```
python patch_wyse_cbm.py
python patch_wyse_emf.py
copy /Y wyse_cbm.lua ..\dist\wyse_cbm.lua
copy /Y wyse_emf.lua ..\dist\wyse_emf.lua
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
| `dist/wyse_emf.lua` | 404325 | `0daf8b3cb93ef19b` |
| `dist/wyse_cbm.lua` | 363159 | `01247b4c8341a27b` |
| `dist/emf_pitch_assist.lua` | 24001 | `85ee710339d44505` |
| `build/wyse_cbm.lua` | 363159 | `01247b4c8341a27b` |
| `build/wyse_emf.lua` | 404325 | `0daf8b3cb93ef19b` |
| `build/script mps.txt` | 344700 | `9ab75e2c0cccbd6d` |
| `loader.luau` | 8731 | gerado por `build/make_loader.py` |
