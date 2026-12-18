#!/bin/bash
# Exercise the production profile methods with in-memory storage and fictional tasks.
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d)
{
cat <<'SWIFT'
import Foundation
typealias DeskTask = String
final class Memory {
    static let standard = Memory()
    var values = [String:Any]()
    func data(forKey key:String) -> Data? { values[key] as? Data }
    func string(forKey key:String) -> String? { values[key] as? String }
    func bool(forKey key:String) -> Bool { false }
    func set(_ value:Any, forKey key:String) { values[key] = value }
}
SWIFT
sed -n '/^struct DeskProfile:/,/^}/p; /^final class AssistantViewModel {/,/^    var characterState:/ { /var characterState:/!p; }' MADeskAssistant/ContentView.swift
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
sed -n '/^    private func profileID(for/,/^    func tellTime()/ { /func tellTime()/!p; }' MADeskAssistant/ContentView.swift
cat <<'SWIFT'
}
var failed = false
func check(_ ok: Bool, _ label: String) {
    print(ok ? "PASS" : "FAIL", label)
    if !ok { failed = true }
}
let m = AssistantViewModel()
m.tasks = ["Alpha"]
m.addProfile(named:"Blue")
let blue = m.activeProfileID
m.tasks = ["Beta"]
m.saveTasks()
let restored = AssistantViewModel()
restored.selectedUser = "Sebastian"
check(restored.tasks == ["Alpha"], "launch preserves first profile")
restored.tasks = ["Alpha"]
restored.selectedUser = "Blue"
check(restored.tasks == ["Beta"], "switch")
restored.renameActiveProfile(to:"Green")
check(restored.activeProfileID == blue && restored.tasks == ["Beta"], "rename preserves identity")
restored.selectedUser = "Sebastian"
check(restored.tasks == ["Alpha"], "rename preserves other tasks")
restored.tasks = ["Alpha"]
restored.selectedUser = "Green"
restored.removeProfile(restored.profiles.last!)
check(restored.tasks == ["Alpha"], "removal preserves other tasks")
restored.addProfile(named:"Blue")
check(restored.activeProfileID != blue && restored.tasks.isEmpty, "recreation isolates retained records")
restored.renameActiveProfile(to:" sebastian ")
check(restored.selectedUser == "Blue", "reject ambiguous rename")
let prior = restored.activeProfileID
restored.profiles.append(DeskProfile(id:"old-one",displayName:"Legacy"))
restored.profiles.append(DeskProfile(id:"old-two",displayName:"Legacy"))
restored.selectedUser = "Legacy"
check(restored.activeProfileID == prior && restored.selectedUser == "Blue", "reject ambiguous legacy selection")
if failed { exit(1) }
SWIFT
} | sed 's/UserDefaults.standard/Memory.standard/g' > "$tmp/main.swift"
swiftc -module-cache-path "$tmp/cache" "$tmp/main.swift" -o "$tmp/check"
result=0
"$tmp/check" || result=1
for token in localOnly expirationDate 'shared clipboard'; do
    grep -qi "$token" MADeskAssistant/StudentEncounterView.swift || { echo "FAIL missing $token"; result=1; }
done
if grep -q 'print("SwiftData Add Case Error' MADeskAssistant/PracticeCasesView.swift; then
    echo "FAIL raw save error"
    result=1
fi
exit "$result"
