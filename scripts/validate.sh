#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
case "$#" in
  0) live=false ;;
  1) if [[ "$1" != "--live" ]]; then echo "Usage: $0 [--live]" >&2; exit 2; fi; live=true ;;
  *) echo "Usage: $0 [--live]" >&2; exit 2 ;;
esac

parent="${FLIGHT_RESULTS_DIR:-${TMPDIR:-/tmp}}"
mkdir -p "$parent"
results="$(mktemp -d "$parent/flight-board.XXXXXXXX")"
echo "Validation evidence is in $results"

python3 scripts/check_examples.py
xcrun swift test --package-path FlightSearchKit --scratch-path "$results/swift" \
  --disable-swift-testing -Xswiftc -warnings-as-errors --enable-code-coverage
package_coverage="$(xcrun swift test --package-path FlightSearchKit --scratch-path "$results/swift" --show-codecov-path)"

device="${FLIGHT_SIMULATOR_ID:-}"
if [[ -z "$device" ]]; then
  device="$(xcrun simctl list devices available --json | python3 -c '
import json, sys
phones = [(dev["state"] == "Booted", tuple(map(int, runtime.rsplit("iOS-", 1)[1].split("-"))), dev["udid"])
          for runtime, devices in json.load(sys.stdin)["devices"].items() if "iOS-" in runtime
          for dev in devices if "iPhone" in dev["name"] and dev["isAvailable"]]
if not phones: sys.exit("Install an iPhone simulator in Xcode Settings > Components")
print(max(phones)[2])')"
fi

run_suite() {
  local scheme="$1" report="$2"
  xcodebuild -project FlightSearch.xcodeproj -scheme "$scheme" \
    -destination "platform=iOS Simulator,id=$device" -parallel-testing-enabled NO \
    -derivedDataPath "$results/build" -enableCodeCoverage YES -resultBundlePath "$report" test
}

run_suite FlightSearch "$results/Checks.xcresult"
xcrun xccov view --report --json "$results/Checks.xcresult" > "$results/app-coverage.json"
python3 scripts/check_coverage.py "$package_coverage" "$results/app-coverage.json"
if [[ "$live" == true ]]; then
  run_suite FlightSearch-Live "$results/Live.xcresult"
fi
