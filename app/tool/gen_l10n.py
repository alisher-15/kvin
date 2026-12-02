#!/usr/bin/env python3
"""Builds lib/l10n/app_{ru,kk,en,fa}.arb from l10n/strings.csv (single source for translators).

Edit l10n/strings.csv (Excel/Google Sheets: UTF-8 CSV), then run:
    python3 tool/gen_l10n.py && flutter gen-l10n
"""
import csv, json, re, pathlib, sys

root = pathlib.Path(__file__).resolve().parent.parent
rows = list(csv.DictReader(open(root / "l10n/strings.csv", encoding="utf-8")))
langs = ["ru", "kk", "en", "fa"]
ph = re.compile(r"\{(\w+)\}")
errors = []
for lang in langs:
    arb = {"@@locale": lang}
    for r in rows:
        key, text = r["key"], (r.get(lang) or "").strip()
        if not text:
            errors.append(f"{key}: empty {lang}")
            text = r["ru"]
        arb[key] = text
        names = sorted(set(ph.findall(r["ru"])))
        if set(ph.findall(text)) != set(names):
            errors.append(f"{key}: placeholders differ in {lang}")
        if lang == "ru" and names:
            arb["@" + key] = {"placeholders": {n: {"type": "String"} for n in names}}
    (root / "lib/l10n" / f"app_{lang}.arb").write_text(json.dumps(arb, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(f"{len(rows)} strings x {len(langs)} languages")
if errors:
    print("\n".join(errors)); sys.exit(1)
