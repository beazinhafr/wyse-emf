#!/usr/bin/env python3
"""Gera o loader.luau da raiz a partir de build/loader.template.luau.

Uso: python build/make_loader.py <owner/repo> [branch]
Ex.: python build/make_loader.py riyo/wyse-emf main
"""
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
TPL = ROOT / "build" / "loader.template.luau"
DST = ROOT / "loader.luau"

slug_re = re.compile(r"^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$")
branch_re = re.compile(r"^[A-Za-z0-9_./-]+$")


def main(argv: list[str]) -> int:
    if len(argv) not in (2, 3) or not slug_re.match(argv[1]):
        print("uso: make_loader.py <owner/repo> [branch]", file=sys.stderr)
        return 2
    branch = argv[2] if len(argv) == 3 else "main"
    if not branch_re.match(branch):
        print("branch invalido", file=sys.stderr)
        return 2
    text = TPL.read_bytes().decode("utf-8")
    for old, new in (("__OWNER_REPO__", argv[1]), ("__BRANCH__", branch)):
        if text.count(old) != 1:
            print(f"ABORT: marcador {old} nao aparece 1 vez no template", file=sys.stderr)
            return 1
        text = text.replace(old, new, 1)
    out = text.replace("\r\n", "\n").replace("\n", "\r\n").encode("utf-8")
    DST.write_bytes(out)
    print(f"ok: {DST.name} -> {argv[1]}@{branch} ({len(out)} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
