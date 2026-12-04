#!/usr/bin/env python3
from collections import Counter
import json
from pathlib import Path
import re
import subprocess

root = Path(__file__).resolve().parents[1]
features = sorted((root / "specs/features").glob("*.feature"))
sources = [*root.glob("FlightSearchKit/Tests/**/*.swift"), *root.glob("UITests/**/*.swift")]
tests = Counter(name for path in sources for name in re.findall(r"\bfunc (test\w+)\(", path.read_text()))
categories = ["happy_path", "sad_path", "edge_case"]
scenario_ids, linked_tests = set(), set()

def require(condition, message):
    if not condition:
        raise SystemExit(message)

for path in features:
    text = path.read_text()
    require(text.startswith("# language: en\nFeature: "), f"Missing English feature header in {path.name}")
    examples = re.findall(r"^  (@[^\n]+)\n  Scenario: ([^\n]+)\n((?:    [^\n]+\n?)+)", text, re.M)
    require(examples and len(examples) == text.count("  Scenario: "), f"Incomplete scenario in {path.name}")
    previous = -1
    for tags, title, steps in examples:
        names = {tag[1:] for tag in tags.split()}
        identifiers = [name for name in names if re.fullmatch(r"FS\d+", name)]
        kinds = [index for index, name in enumerate(categories) if name in names]
        methods = {name for name in names if name.startswith("test")}
        require(len(identifiers) == 1 and identifiers[0] not in scenario_ids, f"Duplicate or missing ID in {title}")
        require(len(kinds) == 1 and kinds[0] >= previous, f"Scenario category/order in {path.name}: {title}")
        require(methods and all(tests[name] == 1 for name in methods), f"Invalid XCTest reference in {title}")
        require(re.search(r"^    Given .+\n    When .+\n    Then .+", steps, re.M), f"Incomplete steps in {title}")
        previous = kinds[0]
        scenario_ids.add(identifiers[0])
        linked_tests.update(methods)

require(set(tests) == linked_tests, f"Unlinked XCTests: {sorted(set(tests) - linked_tests)}")
project = root / "FlightSearch.xcodeproj/project.pbxproj"
objects = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(project)]))["objects"]
groups = [item for item in objects.values() if item.get("isa") == "PBXGroup" and item.get("name") == "BDD"]
require(len(groups) == 1 and groups[0]["path"] == "specs/features", "Missing BDD group in Xcode")
visible = {objects[child]["path"] for child in groups[0]["children"]}
require(visible == {path.name for path in features}, "Xcode's BDD group differs from the specification files")
print(f"{len(features)} feature files · {len(scenario_ids)} scenarios · {len(tests)} linked XCTest methods")
