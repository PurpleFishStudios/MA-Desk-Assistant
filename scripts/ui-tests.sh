#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
cache=${MA_SOURCE_PACKAGES:-}
if [[ -z $cache ]]; then
    for path in "$HOME"/Library/Developer/Xcode/DerivedData/MADeskAssistant-*/SourcePackages; do
        if [[ -d $path/checkouts ]]; then cache=$path; break; fi
    done
fi
[[ -d $cache/checkouts ]] || { echo 'Set MA_SOURCE_PACKAGES to a populated Xcode SourcePackages directory'; exit 2; }
tmp=$(mktemp -d)
echo "UI test results: $tmp/Interactions.xcresult"
id=$(xcrun simctl create "MA Desk UITests $$" "${1:-com.apple.CoreSimulator.SimDeviceType.iPhone-17}")
[[ $id =~ ^[0-9A-Fa-f-]{36}$ ]] || exit 2
cleanup() {
    xcrun simctl shutdown "$id" || true
    xcrun simctl delete "$id" || exit 1
}
trap cleanup EXIT
xcrun simctl bootstatus "$id" -b
xcodebuild test -project MADeskAssistant.xcodeproj -scheme MADeskInteractions \
    -destination "platform=iOS Simulator,id=$id" -configuration Debug \
    -clonedSourcePackagesDirPath "$cache" -disableAutomaticPackageResolution -skipPackageUpdates \
    -parallel-testing-enabled NO -resultBundlePath "$tmp/Interactions.xcresult"
xcrun xcresulttool get test-results tests --path "$tmp/Interactions.xcresult" > "$tmp/tests.json"
python3 Tests/UI/check-results.py < "$tmp/tests.json"
