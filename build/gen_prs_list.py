#!/usr/bin/env python3
"""Gera a lista PRS (prstracker.gg, season 17 atual) para colar no Wyse.

Fonte: https://prstracker.gg/ (SPA com o DB inteiro em <script id="data">).
Saida: build/prs_players_s17.json (snapshot) e build/prs_players_s17.lua
(bloco Lua `PRS_PLAYERS[classe][posicao] = { {nome, id}, ... }`).

Regras (espelham o diretorio de jogadores do site):
  - jogadores de DB.seasons["17"].players, so contas primarias (PERSONS) e sem
    username-lixo (isPrimary + !isJunkPlayer).
  - posicao: POS_OVERRIDE do site -> position/pos/positions/pos_by_team ->
    ultima rating com pos; normalizada para GK/DEF/MID/FWD ("" quando o site
    nao tem registro de posicao para o jogador).
  - classe: cls da convocatoria S17 (DB.s17_squads, que tem X e S+) quando
    existir; senao DB.seasons["17"].players[rid].rank ("" = sem classe).

Uso:
  python gen_prs_list.py            # baixa o site e regenera JSON + Lua
  python gen_prs_list.py --cached   # usa build/prs_players_s17.json se existir e so regera o Lua
"""
import json
import pathlib
import re
import sys
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent
SNAPSHOT = ROOT / "prs_players_s17.json"
LUA_OUT = ROOT / "prs_players_s17.lua"
URL = "https://prstracker.gg/"

CLASS_ORDER = ["X", "S+", "S", "S-", "A+", "A", "A-", "B+", "B", "B-", "C+", "C", "C-", "D", "", "E", "F"]
POS_ORDER = ["GK", "DEF", "MID", "FWD", ""]
POS_OVERRIDE = {
    "101867050": "CM",
    "1906529": "RWB",
    "1945306926": "GK",
    "103125661": "GK",
    "342202706": "CB",
    "263753523": "CB",
}


def fetch_db() -> dict:
    req = urllib.request.Request(
        URL, headers={"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) Chrome/131 Safari/537.36"}
    )
    html = urllib.request.urlopen(req, timeout=90).read().decode("utf-8", "replace")
    m = re.search(r'<script id="data"[^>]*>', html)
    if not m:
        raise SystemExit("DB inline (<script id=\"data\">) nao encontrado no HTML")
    end = html.find("</script>", m.end())
    return json.loads(html[m.end():end])


def pos_raw(rid: str, p: dict, ratings: dict):
    if rid in POS_OVERRIDE:
        return POS_OVERRIDE[rid]
    for key in ("position", "pos"):
        v = p.get(key)
        if v:
            return v
    v = p.get("positions")
    if isinstance(v, list) and v:
        return v[0]
    pbt = p.get("pos_by_team")
    if isinstance(pbt, dict) and pbt:
        return next(iter(pbt.values()))
    for r in reversed(ratings.get(rid) or []):
        if r.get("pos"):
            return r["pos"]
    return None


def bucket(raw):
    if not raw:
        return ""
    u = re.sub(r"[^A-Z]", "", str(raw).upper())
    if "GK" in u:
        return "GK"
    if re.search(r"LB|RB|CB|SW|WB|DEF", u):
        return "DEF"
    if re.search(r"DM|CM|AM|LM|RM|MID", u):
        return "MID"
    if re.search(r"LW|RW|LF|RF|ST|CF|SS|ATT|FWD", u):
        return "FWD"
    return ""


def build_snapshot(db: dict) -> dict:
    players = db["seasons"]["17"]["players"]
    persons = db["persons"]
    squads = {}
    for sq in db.get("s17_squads") or []:
        for pl in sq.get("players") or []:
            squads[str(pl.get("rid"))] = pl.get("cls")
    ratings = db.get("ratings") or {}

    rows = []
    for rid, p in players.items():
        person = persons.get(rid)
        if person and person.get("primary") != rid:
            continue
        name = str(p.get("username") or "")
        if not re.search(r"[a-z0-9]", name, re.I):
            continue
        cls = squads.get(rid) or p.get("rank") or ""
        cls = str(cls).strip().upper()
        if cls in ("N/A", "NA"):
            cls = ""
        if cls not in CLASS_ORDER:
            cls = ""
        pos = bucket(pos_raw(rid, p, ratings))
        out_id = str(p.get("roblox_id") if p.get("roblox_id") is not None else rid)
        rows.append((cls, pos, out_id, name))

    data = {}
    for c in CLASS_ORDER:
        by_pos = {}
        for pos in POS_ORDER:
            entries = sorted(((rid, n) for cc, pp, rid, n in rows if cc == c and pp == pos), key=lambda x: x[1].lower())
            if entries:
                by_pos[pos] = [[n, rid] for rid, n in entries]
        if by_pos:
            data[c] = by_pos
    return {"source": URL, "season": "17", "generated": True, "classes": CLASS_ORDER, "positions": POS_ORDER, "data": data}


def q(s: str) -> str:
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def emit_lua(snap: dict) -> str:
    data = snap["data"]
    total = sum(len(v) for by_pos in data.values() for v in by_pos.values())
    lines = [
        "-- >>> PRS_PLAYERS_DATA (gerado por build/gen_prs_list.py; nao editar a mao)",
        "-- Jogadores do prstracker.gg (season 17), separados por classe e posicao.",
        "-- classe: X, S+, S, S-, A+, A, A-, B+, B, B-, C+, C, C-, D; \"\" = sem classe.",
        "-- posicao: GK, DEF, MID, FWD; \"\" = o site nao tem posicao registrada.",
        "-- cada linha e { username, roblox_id }. Total: %d jogadores." % total,
        "local PRS_PLAYERS = {",
    ]
    for c in snap["classes"]:
        by_pos = data.get(c)
        if not by_pos:
            continue
        lines.append("    [%s] = {" % q(c))
        for pos in snap["positions"]:
            entries = by_pos.get(pos)
            if not entries:
                continue
            lines.append("        [%s] = {" % q(pos))
            row = []
            for name, rid in entries:
                row.append("{%s,%s}" % (q(name), q(rid)))
            # 3 por linha para o arquivo nao ficar gigante em linhas
            for i in range(0, len(row), 3):
                lines.append("            " + ", ".join(row[i:i + 3]) + ",")
            lines.append("        },")
        lines.append("    },")
    lines.append("}")
    lines.append("-- <<< PRS_PLAYERS_DATA")
    return "\n".join(lines) + "\n"


def main(argv) -> int:
    cached = "--cached" in argv
    if cached and SNAPSHOT.exists():
        snap = json.loads(SNAPSHOT.read_text(encoding="utf-8"))
        print("snapshot cached:", SNAPSHOT.name)
    else:
        db = fetch_db()
        snap = build_snapshot(db)
        SNAPSHOT.write_text(json.dumps(snap, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        print("snapshot:", SNAPSHOT.name, SNAPSHOT.stat().st_size, "bytes")
    lua = emit_lua(snap)
    LUA_OUT.write_text(lua, encoding="utf-8", newline="\n")
    data = snap["data"]
    total = sum(len(v) for by_pos in data.values() for v in by_pos.values())
    print("lua:", LUA_OUT.name, len(lua), "bytes,", total, "jogadores")
    for c in snap["classes"]:
        by_pos = data.get(c)
        if by_pos:
            print("  %-3s %4d  %s" % (c or "SC", sum(len(v) for v in by_pos.values()), " ".join("%s=%d" % (p or "--", len(v)) for p, v in by_pos.items())))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
