#!/usr/bin/env python3
"""Build the installable Folio ZIP from tracked source paths, without network access."""
# SPDX-License-Identifier: AGPL-3.0-only
import hashlib
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
PLUGIN = ROOT / "folio.koplugin"
OUT = ROOT / "dist" / "folio.koplugin.zip"


def build():
    files = {p.name: p for p in PLUGIN.glob("*.lua")}
    files.update({
        "assets/coast.png": PLUGIN / "assets" / "coast.png",
        "LICENSE": ROOT / "LICENSE",
        "CREDITS.md": ROOT / "design" / "CREDITS.md",
        "INSTALL.md": ROOT / "INSTALL.md",
    })
    required = {"_meta.lua", "main.lua", "folio_books.lua", "folio_paint.lua",
                "folio_reader.lua", "folio_index.lua", "folio_shell.lua", "folio_views.lua"}
    if not required <= files.keys():
        raise RuntimeError(f"Missing plugin files: {required - files.keys()}")
    OUT.parent.mkdir(exist_ok=True)
    tmp = OUT.with_suffix(".tmp")
    with zipfile.ZipFile(tmp, "w") as archive:
        for name, path in sorted(files.items()):
            if path.is_symlink() or not path.is_file():
                raise RuntimeError(f"Expected a regular file at {path}")
            entry = zipfile.ZipInfo("folio.koplugin/" + name, (2026, 1, 1, 0, 0, 0))
            entry.create_system = 3
            entry.external_attr = 0o100644 << 16
            entry.compress_type = zipfile.ZIP_STORED if name.endswith(".png") else zipfile.ZIP_DEFLATED
            archive.writestr(entry, path.read_bytes())
    with zipfile.ZipFile(tmp) as archive:
        if archive.testzip() or len(archive.infolist()) != len(files):
            raise RuntimeError("Archive failed integrity check")
        for name, path in files.items():
            if archive.read("folio.koplugin/" + name) != path.read_bytes():
                raise RuntimeError(f"Archive content mismatch in {name}")
    tmp.replace(OUT)
    print(f"{hashlib.sha256(OUT.read_bytes()).hexdigest()}  {OUT.name}")


if __name__ == "__main__":
    build()
