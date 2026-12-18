#!/bin/bash
set -eu
cd "$(dirname "$0")/../../MADeskAssistant"
profile=$(sed -n '/onChange(of: assistant.activeProfileID) { oldProfile/,/cancelGeneration()/p' ContentView.swift)
result=0
if ! grep -Fq 'speech.discardForProfileSwitch()' <<<"$profile"; then
    echo "FAIL Home stops capture without discarding the displayed transcript"
    result=1
else
    tmp=$(mktemp -d)
    {
        echo 'struct Capture { var latest = "fictional"; var liveText = "fictional"; var stopped = false'
        echo 'mutating func stop(reason: String) { stopped = true }'
        sed -n '/^    func discardForProfileSwitch()/,/^    }/p' HomeSpeech.swift | sed 's/func discardForProfileSwitch/mutating func discardForProfileSwitch/'
        echo '}'
        echo 'var c = Capture(); c.discardForProfileSwitch(); precondition(c.stopped && c.latest.isEmpty && c.liveText.isEmpty)'
    } > "$tmp/main.swift"
    swiftc -module-cache-path "$tmp/cache" "$tmp/main.swift" -o "$tmp/check"
    "$tmp/check"
fi
if grep -Eq 'Set\(cases.map|items = cases.filter|if !cases.isEmpty' PracticeCasesView.swift; then
    echo "FAIL global query used for case selection or deletion"
    result=1
fi
exit "$result"
