#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Build a reproducible LS25 mod ZIP; only runtime files and public docs."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import hashlib
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "dist" / "FS25_LivingEconomy.zip"
FILES = ["modDesc.xml", "icon.dds", "LICENSE", "README.md", "README.de.md", "CHANGELOG.md",
         *sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "scripts").glob("*.lua")),
         *sorted(p.relative_to(ROOT).as_posix() for p in (ROOT / "gui").iterdir() if p.is_file())]

def main():
    desc = ET.parse(ROOT / "modDesc.xml").getroot()
    assert desc.find("multiplayer").get("supported") == "false"
    assert all(f.attrib["filename"] in FILES for f in desc.findall(".//sourceFile"))
    OUT.parent.mkdir(exist_ok=True)
    with ZipFile(OUT, "w", compression=ZIP_DEFLATED, compresslevel=9) as z:
        for name in FILES:
            info = ZipInfo(name, (2026, 12, 16, 0, 0, 0))
            info.compress_type = ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, (ROOT / name).read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(OUT) as z:
        assert z.testzip() is None
        assert sorted(z.namelist()) == sorted(FILES)
        assert all(z.read(name) == (ROOT / name).read_bytes() for name in FILES)
    print(f"{desc.findtext('version')} | {OUT.name} | {len(FILES)} files | {OUT.stat().st_size} bytes")
    print(f"SHA256 {hashlib.sha256(OUT.read_bytes()).hexdigest()}")

if __name__ == "__main__":
    main()
