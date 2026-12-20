# MA Desk Assistant — Feature Map

## Purpose
This document provides a shared vocabulary for Sebastian and coding agents. It describes intended user-facing behavior and verification requirements, not proof of implementation.

## ENG-001 implementation index
Local main at ebcbf4d plus existing uncommitted navigation, Home and documentation edits. All groups are implemented-unverified at feature level. The Student Encounter harness exercises selected parsing and drafting rules only. See [verification](docs/VERIFICATION.md) and [issues](docs/KNOWN_ISSUES.md). The app targets macOS, iPhone and iPad.

| Area | Sources under MADeskAssistant/ |
|---|---|
| NAV-001 · Shell and appearance | `MADeskAssistantApp.swift`, `AppShellView.swift`, `AppSection.swift`, `DeskTabBar.swift`, `DeskTheme.swift`, `ExpressionLabView.swift`, `DeskPerformer.swift` |
| HOME-001 · Home and conversation | `ContentView.swift`, `HomeChatThread.swift`, `HomeConversationMemory.swift`, `HomeCaseConversation.swift`, `HomeCaseRecallView.swift` |
| PROFILE-001 · Profile selection and preferences | `ProfileMenuButton.swift`, `SettingsClinicView.swift` |
| DOC-001 · SOAP and templates | `HomePracticeNoteController.swift`, `PracticeNoteChatDraft.swift`, `PracticeNoteRubric.swift`, `PracticeTemplateEditor.swift`, `PracticeTemplateLibrary.swift`, `PracticeNotePDFExporter.swift`, `DeskDraftTools.swift` |
| DOC-002 / DATA-001 · Cases and encounters | `PracticeCasesView.swift`, `PracticeVitals.swift`, `PracticeCodeSuggester.swift`, `StudentEncounter.swift`, `StudentEncounterView.swift` |
| ICD-010 · Local reference | `HomeICDLookup.swift`, `ICD10ReferenceView.swift` |
| CPT reference | `CPTReferenceView.swift`, `PracticeCPTLibrary.swift` |
| TASK-001 · Tasks and timers | `TasksView.swift`, `TimersView.swift`, `DeskTimerAlerts.swift` |
| VOICE-001 · Speech and audio | `DeskAudioSession.swift`, `DeskDictationModule.swift`, `DeskVoiceCapture.swift`, `DictationTestView.swift`, `HomeSpeech.swift` |
| AI-001 · Local generation | `LocalAIService.swift`, `LocalAITestView.swift` |

## ENG-002 automated coverage
DOC-001 and DOC-002 use Tests/Clinical/Drafts.swift for encounter rules, section placement and draft grounding. ICD-010 uses Tests/Clinical/ICD.swift for site retention, description matching and exact and incomplete reference queries. Run scripts/verify.sh. See [failures and scope](docs/ENG-002.md).

## Implementation notes and history
Merged from the working copy of [the earlier map](claude/feature-map.md). Earlier build and device reports below retain their original scope. Use this root map for subsequent updates.

## App skeleton
| Area | Files | Notes |
|---|---|---|
| Entry point | `MADeskAssistantApp.swift` | SwiftData container for `PracticeCase` and `PracticeCodeReference` |
| Navigation | `AppShellView.swift`, `AppSection.swift`, `DeskTabBar.swift` | `NavigationSplitView`. Mac uses separate toolbar capsules. On iPhone and iPad, `NativeDeskTabs` wraps UIKit’s `UITabBar` for system selection effects across Cases, Tasks, ICD-10, CPT, and Ask (Home). The `.plants` section currently hosts Face Lab |
| Theme | `DeskTheme.swift` | Abyss navy background, cyan accent, glass cards, `.deskScreen()`, `.deskCard()` |
| Profiles | `ContentView.swift` (`DeskProfile`, `AssistantViewModel.activeProfileID`), `ProfileMenuButton.swift` | Profiles live in UserDefaults. Tasks save under the loaded owner ID. New profiles get UUIDs. Reusing a removed name does not restore its records. |

## Pages
| Page | Main file | Supporting files |
|---|---|---|
| Home (chat, eyes, dock) | `ContentView.swift` | `HomeChatThread.swift` (per-profile conversation thread, in memory only), `HomeConversationMemory.swift` (turn routing, short model memory), `HomeCaseConversation.swift`, `HomeCaseRecallView.swift`, `HomePracticeNoteController.swift` (chat edits to notes, undo/redo), `HomeSpeech.swift` (input), `DeskPerformer.swift` (playback and Pong), `HomeICDLookup.swift` |
| Student Encounter | `StudentEncounterView.swift`, `StudentEncounter.swift` | Practice Cases sheet. In-memory drafts reset on profile switch. One encounter per line in batch mode. Local reference matches and optional on-device summary. iOS copies stay local and expire after two minutes. Mac uses DeskClipboard with a shared clipboard notice and no automatic expiration. Fictional checks in `claude/tests/main.swift`. |
| Practice Cases / SOAP notes | `PracticeCasesView.swift` (holds the `@Model` types) | `PracticeNoteChatDraft.swift`, `PracticeNoteRubric.swift`, `PracticeTemplateEditor.swift`, `PracticeTemplateLibrary.swift`, `PracticeVitals.swift`, `PracticeCPTLibrary.swift`, `PracticeCodeSuggester.swift`, `PracticeNotePDFExporter.swift`, `DeskDraftTools.swift` |
| Tasks | `TasksView.swift` | `DeskTask` lives in `ContentView.swift` |
| Timers | `TimersView.swift` | `DeskTimerAlerts.swift` (notifications and sound), `DeskTimer` lives in `ContentView.swift` |
| ICD-10 Reference | `ICD10ReferenceView.swift` | Local `ICD10CM` package |
| CPT Reference | `CPTReferenceView.swift` | `PracticeCPTLibrary.swift` |
| Dictation Test | `DictationTestView.swift` | `DeskDictationModule.swift` (WhisperKit), `DeskVoiceCapture.swift`, `DeskAudioSession.swift` |
| Local AI | `LocalAITestView.swift` | `LocalAIService.swift` (Apple FoundationModels, on-device; prompt gets last turn + up to 3 earlier shortened turns) |
| Face Lab | `ExpressionLabView.swift` | `CharacterState` lives in `ContentView.swift` |
| Settings | `SettingsClinicView.swift` | Eye color, profiles, spoken replies |
| Navigation art | `Assets.xcassets` | Dock and Tab icons, selected Cases and mini eye layers from Figma. Asset suffixes follow AppSection raw values. |

## Home controls, expressions, and audio

- **Liquid Glass** — `ContentView.commandButtons` groups the input capsule, speaker, microphone, and more menu. On Mac, `homeDock` uses plain buttons with untinted interactive glass, white labels, and cyan icons. The app-wide cyan tint previously filled the shortcuts when they used the glass button style.
- **Touch** — `CharacterView` lets you drag the eyes together on iPhone and iPad. Release to recenter. A poke on either eye briefly triggers the angry expression. Tapping outside the eyes keeps the Home status action.
- **Idle rotation** — `CharacterView.blinkLoop` alternates ordinary blinks or glances with Newton’s cradle (`EyeCradle`), Pong (`EyeRally` in `DeskPerformer.swift`), and alternating winks. Reduce Motion skips these three routines.
- **Speech** — The Home speaker button, Voice settings, and Settings share `ProfileSpeech` by profile ID. Each profile starts silent. The old global opt-in remains unused. `recordTurn` reads ordinary replies only when enabled, the mic is off, and the assistant is awake and outside Quiet mode. `DeskPerformer` looks for an installed speech voice named Hatsune Miku and otherwise raises the pitch of a system voice. Heart is the default on supported devices without a saved voice selection. System handles unsupported devices. On Apple silicon devices running 26.6 or later (excluding Simulator), Home Voice and Settings share device-wide Bella (Miku-inspired, adjustable pitch) and Heart (natural) options with adjustable speed. First use downloads Kokoro English assets through FluidAudio. Speech is synthesized locally. Home can preview a fictional phrase even with automatic read-aloud off. Quiet mode, sleep and the active mic block previews. Changing voices or profiles stops pending playback. Synthesis errors fall back to System. No official Miku voice bank is bundled.
- **Playback exceptions** — Explicit song requests and the pod bay joke can play with spoken replies off. They stop microphone capture before playback. Quiet mode suppresses both. Face Lab previews the expressions without playing the audio.

### Home commands

`submitHomeInput` handles these typed or submitted voice commands while awake and outside pending note entry. See `CharacterState.requestedExpression` and `DeskSong.requested` in `ContentView.swift`.

| Try | Result |
|---|---|
| “Turn on voice” or “Turn off voice” | Changes spoken replies. Enabling replies stops microphone capture. |
| “Heart eyes” or 😍 | Pulsing pink hearts |
| “Open the pod bay doors” | Red eyes and a refusal addressed to the selected profile |
| “Hello Teto” or “Yay Teto” | With read-aloud enabled, play a device-wide WAV imported in Voice settings or use the selected speech voice. Voice requests stop capture before audible playback. No Synthesizer V content ships with the app. |
| “I thinking Miku” or “I’m thinking Miku” | Humming animation for the imported Miku WAV duration, falling back to a four-second hum modeled on Heart, following the Miku intro pickup and first phrase at 127 BPM in `MikuHum.wav` |
| “Hum Daisy Bell” | Humming animation and `DaisyHum.wav` (6.44 seconds) |
| “Hum Ievan Polkka” or “Hum Levan Polka” | Humming animation and `PolkkaHum.wav` (6.72 seconds) |

## Home chat thread (how it works)

- HOME-001 · Pulse uses a direct, curious voice in on-device chat. Standalone greetings, introductions, thanks and dad jokes work offline. `Tests/Pulse.swift` checks matching and prompt guidance via `scripts/verify.sh`. Generated tone needs a live model check. `Tests/Voice/TypingFace.swift` checks requests and typing resets for curious (greetings), excited (thanks), embarrassed (jokes), concerned (no note to check), and hyperfocused (ICD search). Preview in Expression Lab. `Tests/UI/Interactions.swift` checks the greeting, excited reply and profile switch in `testPulseConversation`.
- `AssistantViewModel.chatThreads` (`HomeChatThreads`) holds one thread per profile ID. Not saved: clears on app quit.
- Every finished Home reply goes through `ContentView.recordTurn(user:reply:)`, which updates both the thread and `chatMemory`. `pendingUserText` holds the message whose reply is still running.
- Stopped turns (stop, profile switch) are stored with `isStopped`; they are shown but never used as the reply to revise.
- On profile switch the running turn is filed under the old profile as stopped; `restoreChatMemory()` reloads the new profile's last completed turn.

## Data and storage
- **SwiftData:** `PracticeCase` (with `ownerProfileID`, which defaults to `"guest"`) and `PracticeCodeReference` (with `planNote`). Changing either model is a one-way door (see below).
- **UserDefaults:** profiles, tasks, some settings.
- **Packages:** WhisperKit 1.1.1 (`argmax-oss-swift`, resolved). ICD10CM is a local package at `../../backup projects/ICD_10_CM_Oct_26_RAG`, **outside the repo**, so fresh clones and the cloud build can't resolve it.
- **Network:** a code search found no app calls to URLSession. WhisperKit may still download its models.

## Profile separation

`bash Tests/Security/persisted.sh` runs in the portable verifier. It reopens fictional SwiftData records, switches profiles with separate persisted tasks and read-aloud choices, exercises the Home reply guard after switching and cancellation, and checks ambiguous ownership. Cases without an owner stay stored and hidden. Explicit Guest ownership remains visible to Guest.

`PrivacyCover.swift` covers the window during scene inactivity on iOS and app inactivity on Mac. `DeskClipboard.swift` limits Student Encounter and Code Finder copies to the current Mac with no automatic expiration. AppKit exposes separate check and clear operations, so a delayed clear could erase a later copy. The same suite checks for delayed writers and exercises a private pasteboard, an isolated Mac window and a simulated attached sheet. The preference fixture uses a temporary plist across two processes. Verify actual app-switcher snapshots and presented sheets separately using fictional data.
Async Home replies use `assistant.acceptsReply` to check the nonempty profile ID and current request ID before showing or recording a result (`ContentView.swift`, `generateReply`, `searchHomeICD`, `beginPracticeNote`). Cases are filtered by `ownerProfileID` in `HomeCaseConversation.ownedCases`, `HomeCaseRecallView` and `PracticeCasesView`. Chat threads are keyed by profile ID. Keep these checks in any new async feature.

## Historical verification status
- **Home and navigation (Dec 14)** — macOS and iOS Simulator builds passed after the toolbar and native tab bar changes. Local checks covered command matching, song routing, and cradle motion. The latest layout and selection effect still need visual confirmation. Touch and audio still need physical device checks.
- **Test target:** none yet.
- **Chat thread:** app launched on Mac and showed two turns in order (user screenshot, Dec 6). iPad walkthrough and profile-switch test not yet reported.
- **Cloud build:** `.github/workflows/ma-desk-build.yml`, run by hand only, builds for the iOS Simulator, and is expected to fail until ICD10CM is reachable.
- **Good first test targets:** pure functions that don't need the database, such as `HomeChatThreads` (`trimmed`, `earlierTurns`, `lastCompleted`, `promptHistory`), `HomeICDLookup.searchTerm`, `meaningfulWords`, `describes`; `PracticeNoteChatRouter.action`; `HomeTurnRouter.interpret`; `PracticeNoteRubric.report`; `PracticeVitalsStore`; `PracticeCPTStore`.

## One-way doors (stop and get explicit approval)
1. Changing `@Model` types (`PracticeCase`, `PracticeCodeReference`): saved data may stop loading.
2. Deleting or resetting the SwiftData store or UserDefaults keys.
3. Any change to `project.pbxproj`, entitlements or signing.
4. Package upgrades or removals (WhisperKit pin, ICD10CM path).
5. Git commits, pushes, branches, PRs.
6. Anything that sends clinical text off the device.

## Known suspected bugs (read in code, not yet tested)
- **Home AI general questions:** "what does HPI stand for?" got a reply about the blank note instead of the answer (seen Dec 6). The prompt leans hard on the open case.
- **Safety footer repeats** on every AI reply in the thread.
- **Face Lab:** CPU stays high with Reduce Motion on (needs a Time Profiler run).
- **Stale docs:** `notes.md` still describes Spezi and FHIR as current.

## Acceptance contracts
The following scenarios are requirements. See the checkpoint report for executed checks.

## HOME-001 — Home assistant
- Purpose: provide a central interface for clinical assistance and reference lookup.
- Expected behavior: accept a query, display loading and results, distinguish errors from successful responses, and support ICD-10 lookup through the established reference engine.
- Dependencies to inspect: navigation, AI services, active profile, ICD10CM package.
- Verification: submit a synthetic query, test ICD-10 lookup, cancellation, unavailable model and offline behavior. Confirm no cross-profile context leakage.

## Code Finder

Open the magnifying glass in the CPT or ICD-10 toolbar. AppShellView presents FinderAccess from CodeFinderView.swift. ICD-10-CM, CPT and HCPCS Level II share a query. ICD results use the local store with relaxed fallback and unapproved synonyms disabled. ICDCodeDetail is shared with ICD10ReferenceView. HomeICDLookup requires whole words including three-letter sites for automatic description matching. This filter cannot validate clinical context.

PracticeCPTLibrary ranks whole terms and prefixes across labels, groups and aliases in the 26-entry teaching subset. The same search serves Home and the CPT picker. FinderRules scopes stars and the ten most recent code identifiers by profile. Encounter text and suggestions live only in the open finder. Switching profile changes view identity. Apple Foundation Models can suggest draft phrases to search after review. No automatic note changes originate in the finder.

ICDBrowseHit in HomeICDLookup.swift handles manual Home, ICD Reference and Code Finder search. It filters explicit laterality and can expand an exact index parent to a matching child for one requested side. This path does not attach codes. Automatic attachment continues to use referenceMatches separately.

HCPCSLibrary.swift loads HCPCS-2026-10.tsv locally. The HCPCS scope and All search descriptions, code prefixes and exact codes. Results are limited to 50. Saved HCPCS identifiers start with HCPCS/ to distinguish them from ICD codes. The prefix is omitted on copy. No HCPCS note attachment, billing validation or automatic updates.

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

## Clinical Tools (working tree, ad14850)
AppSection.swift and AppShellView.swift expose Clinical Tools through the sidebar, toolbar and compact Home menu. ClinicalToolsView.swift and ClinicalLibrary.swift provide abbreviation search and caution filters. ClinicalStudyView.swift and ClinicalStudy.swift add 100 unvalidated study cards, optional on-device keyword extraction, spoken names, temporary stars, flashcards, fixed-unit practice math, insulin education and two clarithromycin interaction examples. All state is temporary and reset by profile identity. Online links are optional and DailyMed search sends the selected catalog name to DailyMed when opened. No chart integration or general interaction screening. Tests/Tools/main.swift runs via scripts/verify.sh.

### Phase 2 • Medication details
DrugLabel.swift loads bundled DrugLabels.json by generic name. ClinicalStudyView shows the selected product and route separately from the example brand. DrugLabelView presents versioned DailyMed excerpts and current-label links. Loratadine and fexofenadine use MedlinePlus summaries for mechanism and side effects and OTC Do not use text. Static extracts omit tables, figures and some sections. No clinical sign-off or automatic updates. Tests/Tools checks coverage, identity, warning text, routes and selected use regressions. Verify both built bundles include the JSON.

### Phase 3 • Converters
DeskConversion.swift and DeskConverterView.swift provide nine offline measurement categories in Clinical Tools. Categories and source changes clear input. Target changes retain the value. ClinicalStudyView keeps multi-input dosage exercises separate. Decimal-point input only. US customary volume uses the US liquid gallon of 231 cubic inches. Percent strength is weight per volume only. No patient data, medication selection or device settings. Tests/Tools runs with scripts/verify.sh.

### Phase 4 • Dosage math
DoseLesson.swift shares unit setup, calculation and answer grading across nine fictional exercise topics. DoseLessonView.swift provides Calculator and Practice inside ClinicalStudyView. Each focused set has three problems and the mixed set has 27. First-try scores exclude hints, retries and reveals. All state stays in the current profile-scoped view. No persistence, dosage selection or clinical rounding. Tests/Tools/main.swift checks independent answer values, units and session behavior via scripts/verify.sh.

### Phase 5 • IV study and insulin label practice
InfusionStudy.swift and InfusionStudyView.swift add six IV calculations, 18 fictional questions and an exact mg/mL comparison under IV study. Insulin study covers eight fixed label comparisons across strength, product, device, missing information and transfer concerns. No dose selection, pen conversion, pump programming or clinical authorization. ClinicalStudyView scopes progress to the current tool and profile. Tests/Tools/main.swift runs via scripts/verify.sh.

### Phase 6 • Flashcards & quizzes
MedicationTutor.swift and MedicationTutorView.swift support filtered sets, self-rating, four-choice quizzes and missed-card review. ClinicalStudyView retains the product-label sheet. Optional on-device speech selects a choice for confirmation. The local model selects a coaching strategy from a fixed list with offline fallback. No transcript reaches the model. No saved scores. The profile-scoped view discards study state on exit. Tests/Tools/main.swift runs from scripts/verify.sh.

### Phase 7 • Interaction study
InteractionLibrary.swift and InteractionStudyView.swift replace the two-example Boolean check with 193 selected unordered label examples. ClinicalStudyView hosts a five-name comparison and a six-question practice set. Class membership is explicit. Unknown pairs remain unchecked. The library is educational, static and incomplete. Current DailyMed links may differ from the bundled source version. The tool never evaluates actual timing, patient factors or IV compatibility. No list persistence or medication changes. Tests/Tools/main.swift and scripts/verify.sh check the catalog pair space and scoring.

### Dermatology and primary care study
ClinicalStudyView routes to CareStudyView.swift, CareStudy.swift and CareTopics.json. Selected US controlled examples, class filters, temporary vitals and label arithmetic. ContentView handles study prompts outside note intake. Tests/Tools covers offline lookups and math.

### Home command layout and profile changes
ContentView.homeWorkspace bounds the transcript and pins commandPanel. Run bash Tests/Window/home-layout.sh in a Mac graphical session for synthetic geometry checks. HomeSpeech discards transcript state on a profile change. AppShellView resets PracticeCasesView by profile and case removal uses profileCases. Tests/Security/profile-boundary.sh guards these paths.

## Automated coverage index

These are test entry points, not verification results. Run [the verifier](docs/VERIFICATION.md) on the current tree. Only Sebastian confirms manual behavior.

| Feature | Automated evidence | Remaining walkthrough |
|---|---|---|
| NAV-001, HOME-001 | Tests/Window/check.sh and home-layout.sh, scripts/simulator-smoke.sh | Resize, minimize, keyboard and navigation |
| VOICE-001 | Tests/Voice/*.swift via scripts/voice-check.sh | Real microphone, denial, playback and interruption |
| PROFILE-001, TASK-001 | Tests/Security/check.sh, profile-boundary.sh and persisted.sh | Switch profiles mid-task and mid-capture |
| DOC-001, DOC-002, DATA-001 | claude/tests/main.swift and Tests/Clinical/Drafts.swift | Review draft and saved case isolation |
| ICD-010, CPT, HCPCS | Tests/Clinical/ICD.swift and Finder.swift | Search, copy and switch profiles |
| Clinical Tools and study | Tests/Tools/main.swift | Keyboard, scoring and reset on exit |
| AI-001 | No live model suite | Exercise unavailable model and cancellation |

### Simulator interactions
Tests/UI/Interactions.swift exercises HOME-001 empty input and recovery, PROFILE-001 draft isolation and relaunch, and NAV-001 navigation through CPT Code Finder search and saved codes. Run [the isolated suite](docs/VERIFICATION.md#simulator-interaction-suite). These checks cover specific paths only. Live speech, on-device models and manual confirmation remain separate.

On iPad, Tests/UI/Interactions.swift checks the centered dock’s button alignment, width limit and Ask label in testDockNavigation. Run scripts/ui-tests.sh with the iPad device type in docs/VERIFICATION.md.
