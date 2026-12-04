#!/usr/bin/env python3
import argparse
from collections import Counter
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
from select_simulator import selected_device

ROOT = Path(__file__).resolve().parents[1]
SCHEMES = ("FlightSearch", "FlightSearch-Live")
CATEGORIES = ("happy_path", "sad_path", "edge_case")
HOST_TARGET = "DeliveryValidationTests"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def enabled_methods(inventories):
    identifiers = set()
    for inventory in inventories:
        require(not inventory["errors"], f"Xcode enumeration failed: {inventory['errors']}")
        for plan in inventory["values"]:
            identifiers.update(test["identifier"] for test in plan["enabledTests"])
    return Counter(identifier.rsplit("/", 1)[-1].removesuffix("()") for identifier in identifiers)


def verify_links(references, methods):
    for name in sorted(references):
        require(methods[name] != 0, f"Missing executable XCTest: {name}")
        require(methods[name] == 1, f"Ambiguous executable XCTest: {name}")
    require(set(methods) == references, f"Unlinked XCTests: {sorted(set(methods) - references)}")


def examples(features, project):
    ids, product, tooling = set(), set(), set()
    for path in features:
        source = path.read_text()
        require(source.startswith("# language: en\nFeature: "), f"Missing English feature header in {path.name}")
        scenarios = re.findall(r"^  (@[^\n]+)\n  Scenario: ([^\n]+)\n((?:    [^\n]+\n?)+)", source, re.M)
        require(scenarios and len(scenarios) == source.count("  Scenario: "), f"Incomplete scenario in {path.name}")
        previous = -1
        for tags, title, steps in scenarios:
            names = {tag[1:] for tag in tags.split()}
            identifiers = [name for name in names if re.fullmatch(r"FS\d+", name)]
            kinds = [index for index, name in enumerate(CATEGORIES) if name in names]
            methods = {name for name in names if name.startswith("test")}
            require(len(identifiers) == 1 and identifiers[0] not in ids, f"Duplicate or missing ID in {title}")
            require(len(kinds) == 1 and kinds[0] >= previous, f"Scenario category/order in {path.name}: {title}")
            require(methods, f"Missing XCTest reference in {title}")
            require(re.search(r"^    Given .+\n    When .+\n    Then .+", steps, re.M), f"Incomplete steps in {title}")
            previous = kinds[0]
            ids.add(identifiers[0])
            (tooling if "tooling" in names else product).update(methods)
    objects = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(project)]))["objects"]
    groups = [item for item in objects.values() if item.get("isa") == "PBXGroup" and item.get("name") == "BDD"]
    require(len(groups) == 1 and groups[0]["path"] == "specs/features", "Missing BDD group in Xcode")
    visible = {objects[child]["path"] for child in groups[0]["children"]}
    require(visible == {path.name for path in features}, "Xcode's BDD group differs from the specification files")
    return product, tooling, len(ids)


def xcode_inventory(device, results):
    inventories = []
    for scheme in SCHEMES:
        path = results / f"{scheme}-tests.json"
        subprocess.run(["xcodebuild", "-project", str(ROOT / "FlightSearch.xcodeproj"), "-scheme", scheme,
                        "-destination", f"platform=iOS Simulator,id={device}", "-derivedDataPath", str(results / "build"),
                        "test", "-enumerate-tests", "-test-enumeration-format", "json", "-test-enumeration-style", "flat",
                        "-test-enumeration-output-path", str(path)], check=True)
        inventories.append(json.loads(path.read_text()))
    return enabled_methods(inventories)


def host_inventory(results):
    listing = subprocess.check_output(["xcrun", "swift", "test", "--package-path", str(ROOT / "FlightSearchKit"),
                                       "--scratch-path", str(results / "swift"), "list", "--disable-swift-testing"], text=True)
    (results / "SwiftPM-tests.txt").write_text(listing)
    return Counter(line.rsplit("/", 1)[-1] for line in listing.splitlines() if line.startswith(HOST_TARGET + "."))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--device")
    parser.add_argument("--results", type=Path)
    args = parser.parse_args()
    features = sorted((ROOT / "specs/features").glob("*.feature"))
    product, tooling, count = examples(features, ROOT / "FlightSearch.xcodeproj/project.pbxproj")
    with tempfile.TemporaryDirectory() as temporary:
        results = (args.results or Path(temporary)).resolve()
        results.mkdir(parents=True, exist_ok=True)
        verify_links(product, xcode_inventory(args.device or selected_device(), results))
        verify_links(tooling, host_inventory(results))
    print(f"{len(features)} feature files · {count} scenarios · {len(product)} Xcode and {len(tooling)} host XCTests")


if __name__ == "__main__":
    main()
