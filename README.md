# Wyse — CBM + EMF Futsal

Build do menu **Wyse** com o HUB do CBM e a aba **EMF Futsal** (silent aim de chute + power + curva) embutida.

- `dist/wyse_emf.lua` — build principal (Wyse + CBM + aba EMF Futsal, 337.282 bytes)
- `dist/emf_pitch_assist.lua` — assist EMF standalone (mesma balística, sem o Wyse; 12.297 bytes)
- `loader.luau` — loader remoto (jsDelivr → raw.githubusercontent → `wyse_emf.lua` local do Workspace)

## Estrutura

```
loader.luau                 loader remoto (gerado por build/make_loader.py)
VERSION                     versão do build
dist/
  wyse_emf.lua              build final servido pelo loader
  emf_pitch_assist.lua      standalone
build/
  script mps.txt            fonte base do Wyse
  patch_wyse_cbm.py         script mps.txt -> wyse_cbm.lua (HUB CBM, gate IS_CBM)
  wyse_cbm.lua              build intermediário (CBM)
  patch_wyse_emf.py         wyse_cbm.lua -> wyse_emf.lua (aba EMF Futsal, gate IS_EMF)
  loader.template.luau      template do loader (marcadores __OWNER_REPO__ / __BRANCH__)
  make_loader.py            injeta owner/repo + branch no template e escreve loader.luau
```

## Usar no executor

Loader (sempre pega o `dist/wyse_emf.lua` mais novo do branch, e mostra um toast rápido no tema do Wyse):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/beazinhafr/wyse-emf/main/loader.luau"))()
```

Ou o build direto:

```lua
loadstring(game:HttpGet("https://cdn.jsdelivr.net/gh/beazinhafr/wyse-emf@main/dist/wyse_emf.lua"))()
```

O loader tenta `dist/wyse_emf.lua` no jsDelivr, depois em `raw.githubusercontent`, compila, e só então executa. Se a rede falhar nos dois, cai no `wyse_emf.lua` local do Workspace do executor.

Durante o carregamento aparece um toast pequeno no centro-inferior da tela, no visual do header do Wyse: painel `#16181C` com canto 9 e contorno branco 11%, bolinha/wordmark **Wyse** em `#F6C06A` (GothamBold 19), linha de status (fonte 12) que muda de cor (`muted` baixando, `accent` "menu carregado", `danger` erro) e uma barra fina de progresso na base. Ele some sozinho 2,4 s depois do "menu carregado" (6 s em erro). O toast é opcional e isolado em `pcall`: se o executor não aceitar `CanvasGroup`/`gethui`, o load segue igual e só o console loga `[Wyse] carregado (...)`.

- No **[EMF] Futsal** (`GameId 10774027564` / `PlaceId 121477099199072`) o Wyse abre com a aba **EMF Futsal** entre `Visuals` e `Settings`: silent aim no gol com canto automático, potência, velocidade máxima e curva.
- No **[CBM] HUB** (`GameId 5449948450`) tudo do CBM funciona como antes; a aba EMF não é criada.
- Em qualquer outro jogo o Wyse abre sem a aba EMF e sem hook.
- `_G.Wyse.unload()` desliga e restaura o `ToolManagment.React` original.

## Rebuild

Dentro de `build/` (os patchers leem e escrevem na própria pasta):

```
python patch_wyse_cbm.py
python patch_wyse_emf.py
copy /Y wyse_emf.lua ..\dist\wyse_emf.lua
```

O build é determinístico (cada âncora dos patchers exige exatamente 1 ocorrência e aborta sem escrever se não casar — nada de patch silencioso).

Gerar o loader depois de criar o repositório no GitHub:

```
python build/make_loader.py <owner>/<repo> main
```

Isso reescreve `loader.luau` com o slug do repositório (o único lugar que precisa do owner/repo).

## Repositório remoto

Publicado em `https://github.com/beazinhafr/wyse-emf` (branch `main`, commit inicial `f3b7010`).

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
| `dist/wyse_emf.lua` | 337282 | `9c57defb97191552` |
| `dist/emf_pitch_assist.lua` | 12297 | `cd07c6076ad17339` |
| `build/wyse_cbm.lua` | 321567 | `8a81e3d27f485eb9` |
| `loader.luau` | 8520 | gerado por `build/make_loader.py` |
