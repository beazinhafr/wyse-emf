#!/usr/bin/env python3
"""Gera wyse_emf.lua STANDALONE (Wyse base + aba EMF Futsal, sem o HUB CBM).

Antes o wyse_emf.lua era wyse_cbm.lua + o modulo EMF (o HUB CBM ia junto, dormindo
atras de IS_CBM). Agora o EMF sai direto de "script mps.txt": mesma aba/modulo
(EMF_MODULE de patch_wyse_emf.py, codigo identico ao validado no [EMF] Futsal),
sem nenhum patch do CBM. O wyse_cbm.lua ja e separado (patch_wyse_cbm.py).

Rodar depois de patch_wyse_cbm.py (que gera o wyse_cbm.lua) para nao misturar.
"""
import pathlib
import sys

import patch_wyse_emf as emf

ROOT = pathlib.Path(__file__).resolve().parent
SRC = ROOT / "script mps.txt"
DST = ROOT / "wyse_emf.lua"
DIST = ROOT.parent / "dist" / "wyse_emf.lua"

PATCHES = [
    (
        "IS_EMF: detecta o universo do [EMF] Futsal (GameId/PlaceId)",
        "-- Wyse + UI Sirocco (Luau)\nlocal __siroccoCache",
        "-- Wyse + UI Sirocco (Luau)\n"
        "-- EMF: [EMF] Futsal (GameId 10774027564 / PlaceId 121477099199072) tem aba\n"
        "-- propria no Wyse; build standalone, sem os patches do CBM.\n"
        "local IS_EMF = game.GameId == 10774027564 or game.PlaceId == 121477099199072\n"
        "local __siroccoCache",
    ),
    (
        "aba EMF Futsal criada entre Visuals e Settings, so em IS_EMF",
        'Tabs.Visuals = Window:AddTab("Visuals", "eye")\n'
        'Tabs.Config = Window:AddTab("Settings", "settings")\n',
        'Tabs.Visuals = Window:AddTab("Visuals", "eye")\n'
        'if IS_EMF then Tabs.EMF = Window:AddTab("EMF Futsal", "volleyball") end\n'
        'Tabs.Config = Window:AddTab("Settings", "settings")\n',
    ),
    (
        "modulo EMF (hook React + balistica + UI) logo apos a criacao das abas",
        'Tabs.Config = Window:AddTab("Settings", "settings")\n'
        'ReachGroup = Tabs.Reach:AddLeftGroupbox("Bigfoot")\n',
        'Tabs.Config = Window:AddTab("Settings", "settings")\n'
        + emf.EMF_MODULE
        + 'ReachGroup = Tabs.Reach:AddLeftGroupbox("Bigfoot")\n',
    ),
    (
        "unload chama EMFModule.stop()",
        "        p16_v1(function()\n"
        "            stopBallCurve()\n"
        "            do return end\n"
        "        end)\n",
        "        p16_v1(function()\n"
        "            stopBallCurve()\n"
        "            do return end\n"
        "        end)\n"
        "        p16_v1(function()\n"
        "            EMFModule.stop()\n"
        "            do return end\n"
        "        end)\n",
    ),
    (
        "_G.Wyse expoe isEMF/emf",
        "_G.Wyse = { config = moveConfig, smooth = autoguardConfig, boosters = boosterState, setFrameUnlock = setFrameUnlock, unload = function()",
        "_G.Wyse = { isEMF = IS_EMF, emf = EMFModule, config = moveConfig, smooth = autoguardConfig, boosters = boosterState, setFrameUnlock = setFrameUnlock, unload = function()",
    ),
]


def main() -> int:
    raw = SRC.read_bytes().decode("utf-8")
    text = raw.replace("\r\n", "\n")
    for label, old, new in PATCHES:
        n = text.count(old)
        if n != 1:
            print(f"ABORT: '{label}' casou {n} vezes (esperado 1)")
            return 1
        text = text.replace(old, new, 1)
    out = text.replace("\n", "\r\n").encode("utf-8")
    DST.write_bytes(out)
    DIST.write_bytes(out)
    print(f"ok: {DST.name} {len(out)} bytes ({len(text.splitlines())} linhas)")
    print(f"ok: dist/{DIST.name}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
