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

The verifier checks the current single quoted local package path, SQLite header and two cached package revisions. Set MA_SOURCE_PACKAGES to an existing SourcePackages directory for custom caches. Header inspection cannot establish database content, version or bundle inclusion. The precondition count assumes one top-level precondition per line. Xcode uses normal DerivedData. The printed temporary directory holds the Swift harness and module cache.

See [ENG-001 evidence](ENG-001.md). No UI or clinical validation is implied.
