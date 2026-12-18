# MA Desk Assistant — Feature Map

## Purpose
This document provides a shared vocabulary for Sebastian and coding agents. It describes intended user-facing behavior and verification requirements, not proof of implementation.

## Repository status
- Repository: https://github.com/PurpleFishStudios/MA-Desk-Assistant
- Platforms: macOS and iPadOS (verify supported targets in Xcode).
- Architecture direction: local-first clinical desk assistant.
- Status: preliminary map based on prior project descriptions. The mixed dictation entry records a focused source and test review. Other features still need a full audit.

Before editing a feature, inspect the repository, identify its actual source files and tests, and record the branch and commit. Do not invent paths or mark features verified without evidence.

## Feature index

| ID | Feature | Status |
|---|---|---|
| HOME-001 | Home assistant | Previously reported; reverify |
| ICD-010 | ICD-10-CM reference and search | Previously tested; reverify |
| DOC-001 | SOAP note drafting | Mixed dictation checks passed, device confirmation pending |
| DOC-002 | Clinical cases | Project scope; inspect implementation |
| TASK-001 | Clinical tasks | Project scope; inspect implementation |
| VOICE-001 | Dictation and transcription | Home routing checked, live audio confirmation pending |
| AI-001 | Local AI and model management | Project scope; inspect implementation |
| PROFILE-001 | User profiles | Project scope; inspect implementation |
| DATA-001 | Local persistence | Project scope; inspect implementation |
| NAV-001 | Navigation and platform behavior | Audit required |

## HOME-001 — Home assistant
- Purpose: provide a central interface for clinical assistance and reference lookup.
- Expected behavior: accept a query, display loading and results, distinguish errors from successful responses, and support ICD-10 lookup through the established reference engine.
- Dependencies to inspect: navigation, AI services, active profile, ICD10CM package.
- Verification: submit a synthetic query, test ICD-10 lookup, cancellation, unavailable model and offline behavior. Confirm no cross-profile context leakage.

## ICD-010 — ICD-10-CM reference
- Purpose: provide accurate, locally available medical coding reference information.
- Expected behavior: exact code lookup, descriptive search, incomplete-code warnings, seventh-character definitions and code hierarchy navigation. Preserve source provenance and release version where available.
- Dependencies to inspect: ICD10CM package, bundled database, package resolution and home assistant integration.
- Regression checks:
  - E11.9 returns the correct exact code.
  - Hypertension search returns relevant results.
  - S72.001 produces the expected incomplete-code warning.
  - Seventh-character definitions match the reference dataset.
  - Home assistant lookup agrees with standalone lookup.
  - Reference search works without a network connection after installation.
  - Clean checkout resolves the approved dependency and includes the required database.
- Known issue ICD-001: child-code navigation; previously reported, not independently reproduced here. Do not fix as part of the dependency migration.
- Migration constraint: confirm redistribution rights before publishing the package; preserve the tested engine and database; pin the approved revision. Do not change storage configuration or unrelated dependencies without approval.

## DOC-001 — SOAP note drafting
- Purpose: transform user-provided clinical information into an editable draft.
- Expected behavior: separate subjective, objective, assessment and plan; preserve uncertainty, negation, laterality and attribution; identify missing information rather than inventing it.
- Dependencies to inspect: case context, AI services, prompts, draft editor and persistence.
- Verification: synthetic cases with missing vitals, negated symptoms, uncertain diagnoses, conflicting information and medication details. Confirm no unsupported findings, diagnoses, doses or procedures. Confirm drafts require human review and edits persist appropriately.

### Clinical dictation and coding commands

In Home chat, say “Start a note” and wait for the prompt. Dictate the visit in one message. Label each code with CPT or ICD-10. Commands can come before, during or after the clinical story.

> Patient has cough. Add CPT code 99214. Patient reports symptoms are worse at night. Add ICD-10 code R05.9.

| Part of the fictional message | Destination |
|---|---|
| Cough and symptoms worsening at night | The HPI keeps both details. The ROS can select cough. |
| Add CPT code 99214 | The CPT section and plan record a draft for review. |
| Add ICD-10 code R05.9 | The app checks the exact code locally before attaching an ICD-10-CM reference. |

The app removes recognized coding instructions before drafting the title, chief complaint, HPI, past history and ROS. A code alone does not establish a symptom or exam finding. A standalone “Add CPT 99214” edits the open case in the active profile. It cannot start a visit by itself.

- **Multiple codes.** Repeat the label for each code. The app keeps distinct codes and skips duplicates.
- **Speech variations.** The parser accepts “at CPT code” and joins a spaced ICD value such as “E 11.9” before lookup.
- **Unclear input.** If the app can isolate an unclear value, it saves the visit and asks for the affected code again. If the command boundary or intent is unclear, it holds the editable message without saving. Check the draft before use.
- **Evidence.** On 2026-12-17, all 38 MIX checks in `Tests/Clinical/Drafts.swift` passed on `main` at `b0970a8` plus working changes. A temporary in-memory SwiftData check covered six fictional saves and one cancellation. Live microphone behavior still needs device confirmation.

## DOC-002 — Clinical cases
- Purpose: organize case-specific information and associate relevant documentation.
- Expected behavior: maintain correct case identity and prevent accidental context mixing when switching cases.
- Dependencies to inspect: case models, profile identity, persistence and assistant context.
- Verification: create and switch between two synthetic cases; check edits, relaunch persistence and isolation. Test deletion only if supported, using disposable data.

## TASK-001 — Clinical tasks
- Purpose: organize clinical desk work.
- Expected behavior: supported task operations preserve task identity, status and ownership.
- Dependencies to inspect: task models, UI, persistence and active profile.
- Verification: exercise supported create, edit, complete and delete operations; confirm persistence and profile isolation. Treat reminders and scheduling as unconfirmed until inspected.

## VOICE-001 — Dictation and transcription
- **Home microphone.** `HomeSpeech.swift` filters quieter audio by sound level. Nearby voices can still trigger capture. The app cannot identify the speaker.
- **Home chat.** `ContentView.swift` routes typed and recognized text through `PracticeNoteChatDraft.swift`. `HomePracticeNoteController.swift` saves the active profile’s draft. See [Clinical dictation and coding commands](#clinical-dictation-and-coding-commands).
- Purpose: convert speech into editable text for supported workflows.
- Expected behavior: clear recording state, explicit microphone permission, correct start/stop/cancel handling and recoverable errors. Preserve clinical wording; do not silently convert uncertain transcription into clinical facts.
- Dependencies to inspect: audio capture, transcription provider, Argmax integration where present, model resources and permissions.
- Verification: synthetic audio, denied microphone access, cancellation, silence, interruption and offline behavior when supported. Confirm recording stops and sensitive audio is handled according to documented policy.

## AI-001 — Local AI and model management
- Purpose: support clinical assistance and drafting through configured AI services.
- Expected behavior: explicit model availability, responsive interface, cancellation and recoverable failures. Do not silently route local data to a remote provider.
- Dependencies to inspect: model runtime, model loading, prompts, concurrency and network configuration.
- Verification: available/unavailable model, cancellation, repeated requests, offline execution for supported local models and profile/case context isolation.

## PROFILE-001 — User profiles
- Purpose: maintain separate user-specific settings and information.
- Expected behavior: switching profiles updates all relevant context and prevents access to another profile's data through ordinary application workflows.
- Dependencies to inspect: profile identifiers, storage namespaces, caches, navigation and AI context.
- Verification: create two synthetic profiles; verify separation of cases, tasks, notes, settings and AI context where supported; switch repeatedly and relaunch.
- Note: profile separation alone does not establish authentication, encryption or regulatory compliance.

## DATA-001 — Local persistence
- Purpose: preserve supported application data reliably across sessions.
- Expected behavior: correct save/load behavior, recoverable storage failures and safe schema changes.
- Dependencies to inspect: actual persistence framework, storage locations, migrations and profile scoping.
- Verification: save/relaunch, interrupted writes where feasible, migration using disposable fixtures and storage failure handling. Never test destructive operations against real user data.

## NAV-001 — Navigation and platform behavior
- Purpose: provide predictable access to supported features across macOS and iPadOS.
- Expected behavior: stable selection, correct back navigation, responsive layouts and accessible controls.
- Dependencies to inspect: app entry point, navigation state, platform-specific views and Xcode targets.
- Verification: launch supported targets, visit each confirmed feature, switch profiles/cases, test keyboard and accessibility behavior where applicable. Record simulator/device limitations.

## Cross-feature safety invariants
- Use synthetic patient data for development, logs, screenshots and tests.
- Never fabricate clinical facts or silently promote AI drafts into finalized clinical documentation.
- Do not expose patient information through logs, diagnostics, commits or unapproved network requests.
- Preserve profile and case isolation.
- Preserve documented offline behavior; distinguish initial resource downloads from offline operation.
- Do not claim HIPAA compliance, clinical validation or security guarantees from this map or passing tests alone.
- Require human approval for high-risk clinical, security, persistence and publication changes.

## Agent verification workflow
1. Identify feature ID, branch, commit and working-tree state.
2. Locate actual implementation, dependencies and tests.
3. Define acceptance criteria and reproduce defects before editing where practical.
4. Make the smallest authorized change and add appropriate regression coverage.
5. Run relevant checks, builds and runtime verification using available tooling.
6. Review the diff and record actual results, including skipped checks and blockers.
7. Update this map only with verified implementation details and approved changes.

## Feature record template
For each feature, maintain: ID; implementation status; user entry point; source paths; symbols; dependencies; data ownership; expected behavior; failure states; test identifiers; verification command; last verified commit; known issues.

Allowed status labels: proposed, implemented-unverified, verified-at-commit, blocked, deprecated. A passing build is not equivalent to verified behavior.
