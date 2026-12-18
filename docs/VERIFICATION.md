# Verification contract

## Baseline
Record `git status --short`, `git branch --show-current`, `git rev-parse HEAD`. Discover actual Xcode project/workspace, schemes, destinations and existing scripts before selecting commands. Do not guess scheme names. Use `xcodebuild -list` and `xcodebuild -showdestinations` with the discovered project and scheme as appropriate.

## Checks
- Build affected macOS and iPad targets where supported.
- Run relevant unit, integration and UI tests; record executed counts and failures.
- Check package resolution, pinned revisions, bundled resources and clean-checkout portability in an isolated checkout when authorized.
- Review `git diff` and `git diff --check`; inspect new files too.
- Run existing lint and formatting checks; do not install tools or reformat the repository without approval.
- Verify runtime behavior with synthetic data and screenshots/logs where possible.

## Clinical regression matrix
| Area | Expected behavior |
|---|---|
| ICD-10 | E11.9 exact lookup; hypertension search; S72.001 incomplete-code warning; seventh-character definitions; home assistant lookup; offline lookup |
| SOAP | No invented findings; missing facts remain missing; negation and laterality preserved; draft requires human review |
| Profiles | Switching profiles does not expose another profile's records or AI context |
| Persistence | Authorized records survive restart; failures do not silently discard data |
| Dictation | Permission denial and cancellation handled; transcription errors visible |

## Report
For each check record command, target, result (PASS/FAIL/NOT RUN), exit code, evidence and limitations. A successful build is not proof of clinical correctness. Never turn NOT RUN into PASS.

## Local baseline
Run `scripts/verify.sh` from the repository root. Exit 0 means all checks passed, 1 indicates failure, and 2 indicates a blocker without failures. FAIL takes priority. BLOCKED identifies an unmet prerequisite. External ICD10CM blocks checkout portability even when both local builds succeed. Missing resources block both builds while the standalone harness still runs.

The verifier checks the current single quoted local package path, SQLite header and three cached package revisions. Set MA_SOURCE_PACKAGES to an existing SourcePackages directory for custom caches. Header inspection cannot establish database content, version or bundle inclusion. The precondition count assumes one top-level precondition per line. Xcode uses normal DerivedData. The printed temporary directory holds the Swift harness and module cache.

See [ENG-001 evidence](ENG-001.md). No UI or clinical validation is implied.

## ENG-002 synthetic suites
Run `./scripts/verify.sh`. The original 14 preconditions run first. Tests/Clinical/Drafts.swift runs 97 additional checks against production encounter, narrative and template sources using swiftc. Tests/Clinical/ICD.swift runs 17 checks against HomeICDLookup. The verifier stages the test manifest, runner and production lookup in a temporary Swift package linked to the existing ICD10CM package. No project target or app dependency changes are needed. Use the unified script because the manifest expects this staging layout.

Each suite prints actual and expected values for mismatches and checks the executed count. Keep inputs synthetic. A clinical failure returns 1 even when portability is blocked. Both builds still run when prerequisites exist. Missing ICD resources block the reference suite independently of draft checks. No model, UI, profile store or live patient data participates. See [ENG-002](ENG-002.md).

## Code Finder walkthrough (manual confirmation pending)

The verifier also compiles Tests/Clinical/Finder.swift with PracticeCPTLibrary, HCPCSLibrary and FinderRules for 30 checks. These cover search, source phrase filtering and storage helpers. They do not run the model or interact with SwiftUI.

1. On Mac and compact iPhone, open CPT Reference as fictional Alpha, then select the toolbar magnifying glass. Search EKG, star 93000 and return to Results. Check Saved and Recently viewed.
2. Search S72.001 in All. Check the specificity warning and open a child if listed. Return to results and quickly change E11.9 to ear pain. Check the latest results replace the old ones.
3. Open Encounter and enter “Left ear pain. EKG performed. Denies fever.” Review suggestions against the original. A tap only searches. Reopen Encounter to check remaining suggestions. With AI unavailable, check that manual search still works.
4. Search “left ear pain” and verify H92.02 appears without H92.01. Try “right-sided ear pain” and check the reverse. In HCPCS search “handgrips crutches”, open E0114 and star it. Check Saved and copy the code to a fictional scratch note. The clipboard should contain only E0114.
5. Close the finder, switch to fictional Beta and reopen from ICD-10. Alpha's stars, history, text and suggestions must be absent. Return to Alpha and verify only code history and stars persist.

## Offline HCPCS release

Source is the [October 2026 CMS public use file](https://www.cms.gov/files/zip/october-2026-alpha-numeric-hcpcs-file.zip) from [CMS quarterly updates](https://www.cms.gov/medicare/coding-billing/healthcare-common-procedure-system/quarterly-update). Run `python3 scripts/import_hcpcs.py /path/to/october-2026-alpha-numeric-hcpcs-file.zip` at the repository root to regenerate the bundled file. The importer checks the archive SHA-256, record layout and continuation order. It selects five-character Level II entries active October 1, 2026, excluding modifiers, numeric CPT and dental D-series entries. Expected output is 7,448 distinct rows and SHA-256 `2f72ffe153fb38e95c0f9d354cce5c15387a5c5c42578191081e8e70956dd95a`.

For the next quarter review the new layout, effective dates, redistribution terms and record counts before changing the pinned archive, resource name, checks and UI date. The app does not download updates. Search is for reference and does not validate amounts, units, coverage or historical service dates.

## Automated maintenance
Follow [skill selection](skills/automation.md) and the [feature index](../FEATURE_MAP.md#automated-coverage-index). Run scripts/verify.sh in a graphical macOS session. It includes voice, synthetic Home layout, profile guards and Clinical Tools. The portable subset (bash scripts/verify.sh --portable) skips graphical layout, external ICD, package validation and both builds. GitHub runs this subset on push and pull request once the workflow is published. The full cloud build remains manual pending ICD portability. Include the new sources, fixtures and scripts together when publication is authorized.

After the iOS Simulator build succeeds, supply its exact product path to bash scripts/simulator-smoke.sh "/path/to/MADeskAssistant.app". An optional second argument selects a compatible device type. This creates a disposable simulator, checks process survival and samples a local PNG every eight seconds for up to 64 seconds for a nonuniform center and removes only its own simulator. Inspect the PNG for startup errors. This does not exercise taps or confirm a feature. On an isolated interactive device, use fictional Alpha, enter an empty command then a short command, switch to Beta and check no Alpha text remains. Repeat on affected form factors. Report inaccessible devices as NOT RUN.

## Simulator interaction suite
The full verifier runs bash scripts/ui-tests.sh after a successful iOS build. Portable CI omits XCUITest because the app requires the external ICD package. Use the script for targeted runs. For iPad use bash scripts/ui-tests.sh com.apple.CoreSimulator.SimDeviceType.iPad-Pro-11-inch-M4-8GB. Requires a compatible installed iOS runtime and the pinned SourcePackages cache. No physical device is targeted.

The shared MADeskInteractions scheme builds MADeskUITests and the application. The script creates a fresh simulator, runs serial tests and removes only that temporary simulator. The runner skips on ordinary simulators to avoid interacting with existing profiles. Inspect the printed local .xcresult path in Xcode for timings and failure screenshots. Use synthetic data only. Keep the required test names in Tests/UI/check-results.py synchronized with Tests/UI/Interactions.swift.

Manual confirmation remains separate. On a disposable test device submit an empty command, recover with “stop listening”, switch to Front Desk, type 742193, then switch to Guest and relaunch. Check the draft is absent. In CPT open Code Finder, filter to 93000, star it, reopen Saved, remove the star and return Home.
