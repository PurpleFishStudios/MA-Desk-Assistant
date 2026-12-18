#!/bin/bash
# Only operate on a newly created, disposable simulator.
set -eu
app=${1:?Supply a freshly built MADeskAssistant.app for iOS Simulator}
bundle=PurplefishStudios.MADeskAssistant
[[ $(plutil -extract CFBundleIdentifier raw -o - "$app/Info.plist") == "$bundle" ]]
[[ $(plutil -extract DTPlatformName raw -o - "$app/Info.plist") == iphonesimulator ]]
tmp=$(mktemp -d)
swiftc "$(dirname "$0")/../Tests/Window/screen-content.swift" -o "$tmp/content"
id=$(xcrun simctl create "MA Desk smoke $$" "${2:-com.apple.CoreSimulator.SimDeviceType.iPhone-17}")
[[ $id =~ ^[0-9A-Fa-f-]{36}$ ]] || exit 2
cleanup() {
    xcrun simctl shutdown "$id" || true
    xcrun simctl delete "$id" || { echo "Temporary simulator cleanup failed for $id" >&2; exit 1; }
}
trap cleanup EXIT
xcrun simctl bootstatus "$id" -b
xcrun simctl install "$id" "$app"
launch=$(xcrun simctl launch "$id" "$bundle")
pid=${launch##* }
[[ $pid =~ ^[0-9]+$ ]]
for attempt in {1..8}; do
    sleep 8
    kill -0 "$pid"
    shot="$tmp/home-$attempt.png"
    xcrun simctl io "$id" screenshot "$shot"
    if "$tmp/content" "$shot"; then
        kill -0 "$pid"
        echo "PASS simulator launch and nonuniform screen. Inspect $shot"
        exit 0
    fi
done
echo "FAIL no visible content. Inspect $shot" >&2
exit 1
