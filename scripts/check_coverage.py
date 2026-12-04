#!/usr/bin/env python3
import json
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parents[1]
sources = root / "FlightSearchKit/Sources"
app = root / "App"
expected = {*sources.rglob("*.swift"), *app.rglob("*.swift")}
lines = {}
for item in json.loads(Path(sys.argv[1]).read_text())["data"][0]["files"]:
    path = Path(item["filename"]).resolve()
    if path in expected:
        summary = item["summary"]["lines"]
        lines[path] = (summary["covered"], summary["count"])
for target in json.loads(Path(sys.argv[2]).read_text())["targets"]:
    for item in target["files"]:
        path = Path(item["path"]).resolve()
        if path.is_relative_to(app):
            counts = (item["coveredLines"], item["executableLines"])
            previous = lines.get(path, (0, 0))
            if counts[0] >= previous[0]:
                lines[path] = counts
enum_cases_only = re.compile(r"\s*public enum \w+\s*:\s*[\w, ]+\s*\{\s*case\s+[\w, ]+\s*\}\s*")
missing = {path for path in expected - lines.keys() if not enum_cases_only.fullmatch(path.read_text())}
if missing:
    raise SystemExit("Missing coverage for " + ", ".join(sorted(str(path.relative_to(root)) for path in missing)))

def report(label, counts, minimum):
    covered, total = map(sum, zip(*counts))
    percent = 100 * covered / total
    print(f"{label}: {percent:.2f}% ({covered}/{total} executable lines)")
    if percent < minimum:
        raise SystemExit(f"{label} is below {minimum}%")

report("Product", lines.values(), 80)
for name in ("RecentBoard.swift", "SearchBoard.swift", "FindFlights.swift", "LoadNextFlights.swift"):
    report(name, [value for path, value in lines.items() if path.name == name], 95)
