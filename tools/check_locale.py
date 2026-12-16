#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-only
"""Prevent missing translations and inconsistent English release instructions."""
import ast
import re
from pathlib import Path

root = Path(__file__).resolve().parents[1]
locale = (root / "scripts/MarketLocale.lua").read_text(encoding="utf-8")
entries = re.findall(r'\[("(?:\\.|[^"\\])*")\]\s*=\s*("(?:\\.|[^"\\])*")', locale)
translations = {}
for k, v in entries:
    key, value = ast.literal_eval(k), ast.literal_eval(v)
    assert key not in translations, f"Duplicate translation: {key}"
    assert value, f"Empty English translation: {key}"
    translations[key] = value
calls = 0
for path in (root / "scripts").glob("*.lua"):
    if path.name == "MarketLocale.lua":
        continue
    for m in re.finditer(r"""\bT\(\s*('(?:\\.|[^'\\])*'|"(?:\\.|[^"\\])*")\s*\)""", path.read_text(encoding="utf-8")):
        key = ast.literal_eval(m[1])
        assert key in translations, f"Missing English translation in {path.name}: {key}"
        calls += 1
guide = (root / "README.md").read_text(encoding="utf-8")
for german in ("Agrarmarkt", "Verträge", "Automatik: An", "Meine Verträge", "Vertrag abrechnen", "Freier Verkauf"):
    assert german not in guide, f"German UI label in English instructions: {german}"
    assert translations[german] in guide, f"Actual English UI caption missing from README: {translations[german]}"
print(f"Localisation check: {calls} translation references, {len(translations)} unique keys; English guide matches UI.")
