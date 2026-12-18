"""Rebuild the offline October 2026 HCPCS Level II snapshot using Python's standard library."""
import hashlib
from pathlib import Path
import re
import sys
import zipfile

# https://www.cms.gov/files/zip/october-2026-alpha-numeric-hcpcs-file.zip
archive = Path(sys.argv[1])
if hashlib.sha256(archive.read_bytes()).hexdigest() != "08c2202fa92c1d1fb6f31b808b61c767bc487954f6930b6a0f8d09c89af5992f":
    raise ValueError("Unexpected CMS release. Review its layout, rights and dates before importing.")
with zipfile.ZipFile(archive) as source:
    records = source.read("HCPC2026_OCT_ANWEB_09232026.txt").decode("cp1252").splitlines()

rows = {}
for line in records:
    if not line.strip():
        continue
    code, kind = line[:5], line[10]
    # Exclude modifiers, numeric CPT and dental CDT. Layout positions are one-based.
    if kind in "78" or not re.fullmatch("[A-CE-Z][0-9]{4}", code):
        continue
    if kind == "3":
        previous = code
        sequence = 100
        start, end = line[268:276], line[284:292].strip()
        if start > "20261001" or (end and end < "20261001"):
            continue
        if code in rows or len(line) != 293:
            raise ValueError(code)
        rows[code] = [line[91:119].strip(), line[11:91].strip()]
    elif kind == "4" and code == previous:
        sequence += 100
        if code in rows:
            rows[code].append(line[11:91].strip())
    else:
        raise ValueError(code)
    if int(line[5:10]) != sequence:
        raise ValueError("Unexpected sequence for " + code)

if len(rows) != 7448:
    raise ValueError("Unexpected snapshot size")
target = Path(__file__).resolve().parents[1] / "MADeskAssistant" / "HCPCS-2026-10.tsv"
target.write_text("".join(f"{code}\t{short}\t{' '.join(parts)}\n"
                          for code, (short, *parts) in sorted(rows.items())), encoding="utf-8")
