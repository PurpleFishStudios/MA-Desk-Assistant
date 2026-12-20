#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
# Mac expiration must stay disabled without an atomic ownership-and-clear API.
if grep -Eq 'clearContents|Task[[:space:]<{.]|DispatchQueue|Timer|asyncAfter|expire' MADeskAssistant/DeskClipboard.swift ||
   grep -Eq 'NSPasteboard' MADeskAssistant/{CodeFinderView,StudentEncounterView}.swift; then
    echo "FAIL Mac clipboard must only change during an explicit copy"
    exit 1
fi
grep -Fq '.currentHostOnly' MADeskAssistant/DeskClipboard.swift
grep -Fq 'do not expire automatically' MADeskAssistant/StudentEncounterView.swift
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# Compile the actual model declarations, case filter and profile methods against
# a fresh store and private file-backed defaults. Never start the application.
{
echo 'import Foundation
import SwiftData'
sed -n '/^@Model/,/^}/p' MADeskAssistant/PracticeCasesView.swift
echo 'struct CaseList {
let cases: [PracticeCase]
let activeProfileID: String'
sed -n '/private var normalizedProfileID:/,/^    }/p; /private var profileCases:/,/^    }/p' MADeskAssistant/PracticeCasesView.swift
echo 'var visible: [String] { profileCases.map(\.identifier).sorted() }
}'
} > "$tmp/Models.swift"
swiftc -module-cache-path "$tmp/cache" "$tmp/Models.swift" Tests/Security/Persisted.swift -o "$tmp/persisted"
"$tmp/persisted" "$tmp"
# Exercise the actual profile logic with an isolated preferences domain.
{
echo 'import Foundation
let fixture = try FixtureDefaults(file: URL(fileURLWithPath: CommandLine.arguments[2]))'
sed -n '/^struct DeskTask:/,/^}/p; /^struct DeskProfile:/,/^}/p; /^final class AssistantViewModel {/,/^    var characterState:/ { /var characterState:/!p; }; /^    var readReplies:/,/^    }/p' MADeskAssistant/ContentView.swift
cat <<'SWIFT'
    enum Mood { case idle, happy }
    var characterState = Mood.idle
    static let welcomeMessage = ""
    var responseText = "", commandText = "", eyeColorName = ""
    var isQuietMode = false, isSleeping = false
    var tasks = [DeskTask]()
    var profiles = DeskProfile.load()
    init() { loadSavedData() }
SWIFT
sed -n '/^    func acceptsReply(/,/^    func tellTime()/ { /func tellTime()/!p; }' MADeskAssistant/ContentView.swift
echo '}'
cat MADeskAssistant/ProfileSpeech.swift
cat Tests/Security/Switching.swift
} | sed 's/UserDefaults.standard/fixture/g' > "$tmp/main.swift"
swiftc -module-cache-path "$tmp/cache" "$tmp/main.swift" MADeskAssistant/HomeChatThread.swift Tests/Security/FixtureDefaults.swift -o "$tmp/switching"
suite="$tmp/preferences.plist"
"$tmp/switching" seed "$suite"
"$tmp/switching" reopen "$suite"
swiftc -module-cache-path "$tmp/cache" MADeskAssistant/{DeskClipboard,PrivacyCover}.swift Tests/Security/Surfaces.swift -o "$tmp/surfaces"
"$tmp/surfaces"
