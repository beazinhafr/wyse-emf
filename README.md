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

Loader (sempre pega o `dist/wyse_emf.lua` mais novo do branch):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/<owner>/<repo>/main/loader.luau"))()
```

Ou o build direto:

```lua
loadstring(game:HttpGet("https://cdn.jsdelivr.net/gh/<owner>/<repo>@main/dist/wyse_emf.lua"))()
```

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

## Conectar ao GitHub (primeira vez)

O repositório local já está em `wyse-repo/` com commit inicial no branch `main` (histórico local). Falta só criar o repositório remoto e dar push:

1. Crie o repositório no site (github.com → New repository → nome, ex. `wyse-emf`, **sem** README/.gitignore/license para não conflitar). Público é o caminho simples: raw.githubusercontent e jsDelivr servem repositório público sem token.
2. No terminal, dentro de `wyse-repo/`:

   ```
   git remote add origin https://github.com/<owner>/<repo>.git
   git push -u origin main
   ```

   Na primeira vez o Git Credential Manager abre o navegador para autorizar (ou use um Personal Access Token como senha).
3. Gere o loader para o seu slug: `python build/make_loader.py <owner>/<repo> main`, depois `git add loader.luau`, `git commit -m "loader: aponta para <owner>/<repo>"` e `git push`.
4. Copie / adicione o link em `load` no seu executor:

   ```lua
   loadstring(game:HttpGet("https://raw.githubusercontent.com/<owner>/<repo>/main/loader.luau"))()
   ```

Alternativa com GitHub CLI (se instalar `gh` via `winget install GitHub.cli`):

```
gh auth login
gh repo create <owner>/<repo> --public --source . --push
```

### Público vs privado

- **Público**: raw.githubusercontent e jsDelivr funcionam direto, sem token.
- **Privado**: jsDelivr não serve repositório privado; `raw.githubusercontent.com` exige token no header, e o `game:HttpGet` padrão não manda header custom. Para privado, use `request({Url=..., Headers={Authorization="Bearer <token>"}})` (se o executor tiver `request`) ou abaixe `wyse_emf.lua` manualmente para o Workspace e rode o fallback local do loader.

Nunca commite token/credencial dentro dos scripts: o loader só precisa de um repositório público.

## Hashes do build atual

| arquivo | bytes | sha256 (16 primeiros) |
|---|---|---|
| `dist/wyse_emf.lua` | 337282 | `9c57defb97191552` |
| `dist/emf_pitch_assist.lua` | 12297 | `cd07c6076ad17339` |
| `build/wyse_cbm.lua` | 321567 | `8a81e3d27f485eb9` |
