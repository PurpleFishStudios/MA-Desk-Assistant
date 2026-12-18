#!/bin/bash
# Only operate on a newly created, disposable simulator.
set -eu
app=${1:?Supply a freshly built MADeskAssistant.app for iOS Simulator}
bundle=PurplefishStudios.MADeskAssistant
[[ $(plutil -extract CFBundleIdentifier raw -o - "$app/Info.plist") == "$bundle" ]]
[[ $(plutil -extract DTPlatformName raw -o - "$app/Info.plist") == iphonesimulator ]]
id=$(xcrun simctl create "MA Desk smoke $$" "${2:-com.apple.CoreSimulator.SimDeviceType.iPhone-17}")
[[ $id =~ ^[0-9A-Fa-f-]{36}$ ]] || exit 2
cleanup() {
    xcrun simctl shutdown "$id" || true
    xcrun simctl delete "$id" || echo "Temporary simulator cleanup failed for $id" >&2
}
trap cleanup EXIT
xcrun simctl bootstatus "$id" -b
xcrun simctl install "$id" "$app"
launch=$(xcrun simctl launch "$id" "$bundle")
pid=${launch##* }
[[ $pid =~ ^[0-9]+$ ]]
sleep 8
kill -0 "$pid"
shot=$(mktemp -d)/home.png
xcrun simctl io "$id" screenshot "$shot"
kill -0 "$pid"
echo "PASS simulator launch and process survival. Inspect $shot"
