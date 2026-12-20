#!/bin/bash
# Run from any directory. Bash 3.2 compatible.
set -u
cd "$(dirname "$0")/.." || exit 2
result=0
report() {
    printf '%s  %s\n' "$1" "$2"
    case $1 in
        FAIL) result=1 ;;
        BLOCKED) if [[ $result = 0 ]]; then result=2; fi ;;
    esac
}
run() {
    printf '+'
    printf ' %q' "$@"
    printf '\n'
    "$@"
    local rc=$?
    echo "exit $rc"
    return "$rc"
}
tmp=$(mktemp -d /tmp/ma-verify.XXXXXXXX) || { report BLOCKED "Cannot create temporary build directory"; exit 2; }
echo "Repository: $PWD | Temporary outputs: $tmp"
run git rev-parse HEAD
run git status --short
run git diff --check && report PASS "Tracked diff whitespace" || report FAIL "Review whitespace errors"
run git diff --cached --check && report PASS "Staged whitespace" || report FAIL "Staged whitespace"
project=MADeskAssistant.xcodeproj
lock=$project/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
ready=yes
icdReady=no
block() { ready=no; report BLOCKED "$1"; }
if [[ ${1:-} != --portable ]]; then
icd=$(sed -n 's/^[[:space:]]*relativePath = "\(.*\)";$/\1/p' "$project/project.pbxproj")
if [[ -z $icd || $icd == *$'\n'* ]]; then
    block "Cannot identify unique ICD10CM local package in $project/project.pbxproj"
else
    db=$icd/Sources/ICD10CM/Resources/ICD10CM.sqlite
    case "$icd" in
        ../*|/*) report BLOCKED "Checkout portability requires external ICD10CM at $icd. Review distribution rights before migration." ;;
        *) report PASS "Repository-relative package path $icd" ;;
    esac
    if [[ -s $icd/Package.swift && -r $icd/Package.swift ]]; then
        report PASS "ICD10CM manifest"
        icdReady=yes
    else
        block "Restore the approved local package at $icd (missing or unreadable Package.swift)"
    fi
    if [[ -f $db && -r $db && $(head -c 15 "$db") == 'SQLite format 3' ]]; then
        report PASS "SQLite header: $db"
    else
        icdReady=no
        block "Restore readable ICD10CM SQLite resource at $db"
    fi
fi
if [[ -s $lock ]] && grep -q '"fluidaudio"' "$lock" && grep -q '"argmax-oss-swift"' "$lock" && grep -q '"swift-argument-parser"' "$lock"; then
    pinCount=$(grep -c '"identity"' "$lock")
    cache=""
    for candidate in "${MA_SOURCE_PACKAGES:-}" "$HOME"/Library/Developer/Xcode/DerivedData/MADeskAssistant-*/SourcePackages; do
        [[ -n $candidate && -d $candidate/checkouts ]] || continue
        matches=0
        for ((i=0; i<pinCount; i++)); do
            name=$(plutil -extract pins.$i.identity raw -o - "$lock") || break
            revision=$(plutil -extract pins.$i.state.revision raw -o - "$lock") || break
            [[ -d "$candidate/checkouts/$name/.git" ]] || break
            [[ $(git -C "$candidate/checkouts/$name" rev-parse HEAD) == "$revision" ]] || break
            matches=$((matches+1))
        done
        if [[ $matches == "$pinCount" ]]; then cache=$candidate; break; fi
    done
    if [[ -n $cache ]]; then
        report PASS "All $pinCount locked revisions present in $cache"
    else
        block "Set MA_SOURCE_PACKAGES to an existing Xcode SourcePackages directory matching all revisions in $lock"
    fi
else
    block "Restore tracked lockfile with Argmax, FluidAudio and Argument Parser at $lock"
fi
else
    echo "NOT RUN  Portable mode excludes ICD, package checks, graphical layout and app builds"
fi
if run swiftc -version; then
    if run swiftc -swift-version 6 -module-cache-path "$tmp/cache" MADeskAssistant/HomeChatThread.swift Tests/Pulse.swift -o "$tmp/pulse" && run "$tmp/pulse"; then
        report PASS "Pulse chat"
    else
        report FAIL "Pulse chat"
    fi
    for required in Tests/Voice/{Clips,HomeTurnGateChecks,TypingFace}.swift; do
        [[ -s $required ]] || report FAIL "Missing required suite $required"
    done
    for test in Tests/Voice/*.swift; do
        suite=${test##*/}
        if run bash scripts/voice-check.sh "${suite%.swift}"; then report PASS "$test"; else report FAIL "$test"; fi
    done
    if [[ ${1:-} != --portable ]]; then
        if run bash Tests/Window/home-layout.sh; then report PASS "Mac Home layout"; else report FAIL "Mac Home layout"; fi
    fi
    for guard in Tests/Window/check.sh Tests/Security/profile-boundary.sh Tests/Security/check.sh Tests/Security/persisted.sh; do
        if run bash "$guard"; then report PASS "$guard"; else report FAIL "$guard"; fi
    done
    if run swiftc -swift-version 6 -module-cache-path "$tmp/cache" MADeskAssistant/{ClinicalLibrary,ClinicalStudy,DeskConversion,DoseLesson,InfusionStudy,MedicationTutor,InteractionLibrary,DrugLabel,PracticeVitals,CareStudy}.swift Tests/Tools/main.swift -o "$tmp/tools" && run "$tmp/tools" MADeskAssistant/DrugLabels.json; then
        report PASS "Clinical Tools"
    else
        report FAIL "Clinical Tools"
    fi
    if run swiftc -swift-version 6 -module-cache-path "$tmp/cache" MADeskAssistant/{PracticeVitals,PracticeCPTLibrary,PracticeCodeSuggester,StudentEncounter}.swift claude/tests/main.swift -o "$tmp/tests" && run "$tmp/tests"; then
        count=$(grep -c '^precondition(' claude/tests/main.swift)
        if ((count >= 14)); then
            report PASS "Student Encounter ($count preconditions)"
        else
            report FAIL "Student Encounter expected at least 14 preconditions, found $count"
        fi
    else
        report FAIL "Student Encounter compile or execution failed"
    fi
    if run swiftc -swift-version 6 -module-cache-path "$tmp/cache" MADeskAssistant/{PracticeVitals,PracticeCPTLibrary,PracticeCodeSuggester,StudentEncounter,PracticeTemplateLibrary,PracticeNoteChatDraft}.swift Tests/Clinical/{Checks,Drafts}.swift -o "$tmp/drafts" && run "$tmp/drafts"; then
        report PASS "Clinical drafts"
    else
        report FAIL "Clinical drafts"
    fi
    if run swiftc -swift-version 6 -module-cache-path "$tmp/cache" MADeskAssistant/{PracticeCPTLibrary,FinderRules,HCPCSLibrary}.swift Tests/Clinical/{Checks,Finder}.swift -o "$tmp/finder" && run "$tmp/finder"; then
        report PASS "Code finder"
    else
        report FAIL "Code finder"
    fi
    if [[ ${1:-} == --portable ]]; then exit "$result"; fi
    if [[ $icdReady == no ]]; then
        report BLOCKED "ICD regression suite requires local package and database"
    elif run mkdir -p "$tmp/Sources/ReferenceChecks" &&
        run cp Tests/Clinical/Package.swift "$tmp/" &&
        run cp Tests/Clinical/{Checks,ICD}.swift MADeskAssistant/HomeICDLookup.swift "$tmp/Sources/ReferenceChecks/" &&
        run ln -s "$(cd "$icd" && pwd -P)" "$tmp/ICD10CM" &&
        run swift run --package-path "$tmp" ReferenceChecks; then
        report PASS "ICD reference"
    else
        report FAIL "ICD reference"
    fi
else
    report BLOCKED "Select a Swift 6 Xcode toolchain for encounter, draft and ICD checks"
fi
[[ ${1:-} == --portable ]] && exit "$result"
run xcodebuild -version || block "Select full Xcode for builds"
simBuilt=no
for sdk in macosx iphonesimulator; do
    dest=platform=macOS
    [[ $sdk == iphonesimulator ]] && dest='generic/platform=iOS Simulator'
    if [[ $ready != yes ]] || ! run xcrun --sdk "$sdk" --show-sdk-path; then
        report BLOCKED "$sdk build requires the listed dependencies and SDK"
    elif run xcodebuild -project "$project" -scheme MADeskAssistant -configuration Debug -destination "$dest" -clonedSourcePackagesDirPath "$cache" -disableAutomaticPackageResolution -skipPackageUpdates CODE_SIGNING_ALLOWED=NO build; then
        report PASS "$sdk build"
        if [[ $sdk == iphonesimulator ]]; then simBuilt=yes; fi
    else
        report FAIL "$sdk build failed. Check Xcode diagnostics and cached packages against $lock"
    fi
done
if [[ $simBuilt != yes ]]; then
    report BLOCKED "XCUITest requires the simulator build"
elif run env MA_SOURCE_PACKAGES="$cache" bash scripts/ui-tests.sh "${MA_UI_DEVICE:-com.apple.CoreSimulator.SimDeviceType.iPhone-17}"; then
    report PASS "Simulator XCUITest interactions"
else
    uiStatus=$?
    if [[ $uiStatus == 2 ]]; then
        report BLOCKED "XCUITest prerequisites unavailable"
    else
        report FAIL "XCUITest interactions (exit $uiStatus)"
    fi
fi
echo "Overall exit $result"
exit "$result"
