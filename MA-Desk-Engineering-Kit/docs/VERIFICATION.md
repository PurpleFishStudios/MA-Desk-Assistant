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

## Future automation
Audit existing scripts first. Propose a unified Scripts/verify.sh and CI using discovered schemes. Return nonzero on required check failure; explicitly report unavailable checks. Do not silently skip failures.
