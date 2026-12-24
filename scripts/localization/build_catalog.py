#!/usr/bin/env python3
"""Build Localizable.xcstrings from strings.txt.

    xcodebuild -exportLocalizations -project ShopSurvivors.xcodeproj -localizationPath out -exportLanguage en
    python3 scripts/localization/build_catalog.py "out/en.xcloc/Localized Contents/en.xliff"

The xliff lists the keys the compiler found in the code. The script stops when a key has no
translation, when a translation is no longer used, or when placeholders do not match.
"""
import json, re, sys
import xml.etree.ElementTree as ET
from pathlib import Path

HERE = Path(__file__).parent
OUT = HERE.parents[1] / "ShopSurvivors" / "Localizable.xcstrings"
LANGS = ["es", "fr", "de", "it", "pt-BR", "ja", "ko", "zh-Hans", "zh-Hant"]
# Developer benchmark screen and pure placeholders stay as they are.
SKIP = {"%@", "%lld", "%lld / %lld", "Avg", "Min", "BENCHMARK", "Measuring…", "Warming up…", "Scenario",
        "Scenarios mirror gameplay contact load. Avg over %@s after warmup · %lld Hz."}
SPEC = re.compile(r"%(?:\d+\$)?(@|lld)")

rows = {}
for line in (HERE / "strings.txt").read_text().splitlines():
    if not line or line.startswith("#"):
        continue
    key, *values = [c.replace("\\n", "\n") for c in line.split("|")]
    assert len(values) == len(LANGS), f"{len(values)} columns: {key}"
    assert key not in rows, f"duplicate: {key}"
    for lang, value in zip(LANGS, values):
        assert value.strip(), f"empty {lang}: {key}"
        assert sorted(SPEC.findall(key)) == sorted(SPEC.findall(value)), f"placeholders {lang}: {key}"
        assert key.count("\n") == value.count("\n"), f"line breaks {lang}: {key}"
    values[1] = re.sub(r" (?=[!?:;%])", "\u00a0", values[1])  # French spacing
    values = [re.sub(r"(?<=\d) %", "\u00a0%", v) for v in values]  # keep "15 %" on one line
    rows[key] = values

ns = {"x": "urn:oasis:names:tc:xliff:document:1.2"}
found = {}
for f in ET.parse(sys.argv[1]).findall(".//x:file", ns):
    if f.get("original").endswith("Localizable.xcstrings"):
        for unit in f.findall(".//x:trans-unit", ns):
            note = unit.find("x:note", ns)
            found[unit.get("id")] = note.text if note is not None else None

missing, unused = set(found) - set(rows) - SKIP, set(rows) - set(found)
if missing or unused:
    sys.exit(f"missing: {sorted(missing)}\nunused: {sorted(unused)}")

strings = {}
for key in sorted(found):
    entry = {"comment": found[key]} if found[key] else {}
    if key in SKIP:
        entry["shouldTranslate"] = False
    else:
        entry["localizations"] = {l: {"stringUnit": {"state": "translated", "value": v}} for l, v in zip(LANGS, rows[key])}
    strings[key] = entry
OUT.write_text(json.dumps({"sourceLanguage": "en", "strings": strings, "version": "1.0"}, ensure_ascii=False, indent=2, separators=(",", " : ")) + "\n")
print(f"{len(strings)} keys, {len(rows)} translated into {len(LANGS)} languages")
