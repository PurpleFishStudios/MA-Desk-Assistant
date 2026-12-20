# Engineering changelog
Record verified changes only. This kit does not assert a release or a completed migration.

## Unreleased

- Phase 1 privacy. Added inactive-window covers, profile-specific spoken replies and explicit Mac-local copies without automatic expiration to protect later clipboard contents. Fictional regressions reproduced Guest seeing unassigned cases and duplicate IDs inheriting speech settings. Practice Cases now excludes unassigned records and profile selection rejects ambiguous ownership. No model changes or record migration. See `Tests/Security/persisted.sh`.

- Mac Home walkthrough. Reproduced a crash during accessibility hierarchy reads. ContentView groups selectable chat text before applying the speaker label. Tests/Window/check.sh guards both message types. In a separate full Mac build, 13 consecutive commands retained focus, including zoom and restore. Front Desk opened with a fresh thread and accepted the next command. User confirmation pending.

- Home keeps the command bar visible and aligns short conversations at the top. The isolated Mac layout test passed at two sizes. See the Mac Home walkthrough above.
- Profile changes discard Home speech text and reset case selection. Case removal uses only the current profile. Both security scripts pass.
- ENC-12 and SOAP-09 pass with contraction and uncertainty variants. Clinical drafts passed 97/97.

- Added the CMS October 2026 offline HCPCS Level II snapshot and improved manual ICD search for side-specific index entries. Finder checks pass 30/30 and ICD checks pass 17/17. These include decimal quantities, exclusion of a retired entry, dotted ICD separation and left/right ear searches. Device walkthrough pending.

- Code Finder. The 18 search and phrase checks pass, including EKG, blood draw, reordered CPT terms and rejection of unsupported phrases. All 12 ICD checks pass after retaining short sites and requiring whole-word matches. On-device AI output and the profile walkthrough await manual confirmation.

- Mac window sizing. New windows default to 1,000 × 740 points with a 720 × 540 content minimum. Home dock buttons can fall back to accessible icons. Run `bash Tests/Window/check.sh` for source checks. A synthetic split view using the scene modifiers restored at 760 × 592 after minimization. Full app walkthrough pending.

- Profile isolation. With fictional Alpha and Beta lists, startup, rename and removal previously overwrote Alpha. Recreating Blue reused its ID. Task saves now use the loaded owner, new profiles use UUIDs, and duplicate renames are rejected. Existing IDs are unchanged. Run `bash Tests/Security/check.sh` for eight in-memory checks and source checks for clipboard handling and raw save logging.
- Student Encounter uses two-minute local clipboard writes on iOS and warns about the shared clipboard on Mac. Removed raw Add Case error logging. Device confirmation pending.
- Home returns to idle eyes when a new draft follows a reply. All 16 expression rules passed in Tests/Voice/TypingFace.swift. Live typing and profile switching remain unconfirmed.
- 2026-12-17 · Mixed note dictation on main at b0970a8 plus working changes. “Patient has cough add CPT 99214 for three days add ICD 10 R 05.9” previously treated the remaining visit as code text. The chat router now separates labelled codes throughout an encounter, preserves clinical text and requests corrections for unclear values. The controller checks exact ICD references locally and saves distinct CPT drafts. All 38 MIX checks in Tests/Clinical/Drafts.swift passed. A temporary in-memory SwiftData harness verified six fictional saves and one cancellation. Live microphone behavior remains unconfirmed. Existing ENG-002 failures remain open.
- ENG-002 added synthetic encounter, SOAP and local ICD checks to scripts/verify.sh. [Reproduced defects](ENG-002.md) remain open. No application changes.
- ENG-001 integrated root instructions, feature inventory and local verification. See [evidence](ENG-001.md). No application changes.

## Entry template
- Date / version / commit:
- Added / changed / fixed / removed:
- User-visible effect:
- Tests and build evidence:
- Known limitations / migration notes:

### Dosage practice • 2026-12-18 (working tree ad14850)
Tests/Tools/main.swift covers all 27 fictional solutions and practice grading. An unsupported converter topic produced an empty practice set in a standalone reproduction. The same check passed after falling back to mixed practice. UI confirmation pending.

### Medication tutor • 2026-12-18 (working tree ad14850)
The quiz initially mapped interim speech to a selectable answer, which could survive a canceled utterance. A source-wiring regression failed before switching to completed turns and passed afterward. Tests/Tools includes that check. Microphone and permission flows still require device testing.
