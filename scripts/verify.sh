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
project=MADeskAssistant.xcodeproj
lock=$project/project.xcworkspace/xcshareddata/swiftpm/Package.resolved
ready=yes
icdReady=no
block() { ready=no; report BLOCKED "$1"; }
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
if run swiftc -version; then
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
run xcodebuild -version || block "Select full Xcode for builds"
for sdk in macosx iphonesimulator; do
    dest=platform=macOS
    [[ $sdk == iphonesimulator ]] && dest='generic/platform=iOS Simulator'
    if [[ $ready != yes ]] || ! run xcrun --sdk "$sdk" --show-sdk-path; then
        report BLOCKED "$sdk build requires the listed dependencies and SDK"
    elif run xcodebuild -project "$project" -scheme MADeskAssistant -configuration Debug -destination "$dest" -clonedSourcePackagesDirPath "$cache" -disableAutomaticPackageResolution -skipPackageUpdates CODE_SIGNING_ALLOWED=NO build; then
        report PASS "$sdk build"
    else
        report FAIL "$sdk build failed. Check Xcode diagnostics and cached packages against $lock"
    fi
done
echo "Overall exit $result"
exit "$result"
