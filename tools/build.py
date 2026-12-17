#!/usr/bin/env python3
"""Build a playable FS25 ZIP from the exact runtime manifest."""
from pathlib import Path
import xml.etree.ElementTree as ET
import zipfile
ROOT=Path(__file__).resolve().parents[1]
desc=ET.parse(ROOT/"modDesc.xml").getroot()
assert desc.attrib["descVersion"]=="116"
version=desc.findtext("version")
assert version=="0.5.6.4"
assert f"local VERSION='{version}'" in (ROOT/"scripts/MarketIntegration.lua").read_text()
files=["modDesc.xml","icon.dds","LICENSE","README.md","README.de.md","CHANGELOG.md"]
files += [n.attrib["filename"] for n in desc.findall("./extraSourceFiles/sourceFile")]
files += ["gui/AgrarMarket.xml","gui/marketIcon.dds"]
assert len(files)==len(set(files))==17
out=ROOT/"dist"/"FS25_LivingEconomy.zip"
out.parent.mkdir(exist_ok=True)
with zipfile.ZipFile(out,"w",compression=zipfile.ZIP_DEFLATED,compresslevel=9) as z:
    for name in files:
        path=ROOT/name
        assert path.is_file(),name
        info=zipfile.ZipInfo(name,date_time=(2026,12,17,0,0,0))
        info.compress_type=zipfile.ZIP_DEFLATED
        z.writestr(info,path.read_bytes(),compresslevel=9)
with zipfile.ZipFile(out) as z:
    assert z.testzip() is None
    assert z.namelist()==files
print(out)
