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

device="$(python3 -B scripts/select_simulator.py)"
python3 -B scripts/check_examples.py --device "$device" --results "$results"
xcrun swift test --package-path FlightSearchKit --scratch-path "$results/swift" \
  --disable-swift-testing -Xswiftc -warnings-as-errors --enable-code-coverage
package_coverage="$(xcrun swift test --package-path FlightSearchKit --scratch-path "$results/swift" --show-codecov-path)"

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
