# Engineering changelog
Record verified changes only. This kit does not assert a release or a completed migration.

## Unreleased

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
