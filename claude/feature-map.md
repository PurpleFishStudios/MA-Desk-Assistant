# MA Desk Assistant — Feature Map

Home, navigation, and audio entries checked against the working tree on December 14, 2026. The earlier inventory used main at `6079b64`. Keep duplicate files under `Claude outputs/` outside the app target.

All Swift files live in `MADeskAssistant/`. The project uses a file-system-synchronized group, so any `.swift` file placed in that folder is compiled automatically. Do not add a second copy of a file or type.

## App skeleton
| Area | Files | Notes |
|---|---|---|
| Entry point | `MADeskAssistantApp.swift` | SwiftData container for `PracticeCase` and `PracticeCodeReference` |
| Navigation | `AppShellView.swift`, `AppSection.swift`, `DeskTabBar.swift` | `NavigationSplitView`. Mac uses separate toolbar capsules. On iPhone and iPad, `NativeDeskTabs` wraps UIKit’s `UITabBar` for system selection effects across Cases, Tasks, ICD-10, CPT, and Ask (Home). The `.plants` section currently hosts Face Lab |
| Theme | `DeskTheme.swift` | Abyss navy background, cyan accent, glass cards, `.deskScreen()`, `.deskCard()` |
| Profiles | `ContentView.swift` (`DeskProfile`, `AssistantViewModel.activeProfileID`), `ProfileMenuButton.swift` | Profiles and tasks are stored in UserDefaults, keyed by profile ID |

## Pages
| Page | Main file | Supporting files |
|---|---|---|
| Home (chat, eyes, dock) | `ContentView.swift` | `HomeChatThread.swift` (per-profile conversation thread, in memory only), `HomeConversationMemory.swift` (turn routing, short model memory), `HomeCaseConversation.swift`, `HomeCaseRecallView.swift`, `HomePracticeNoteController.swift` (chat edits to notes, undo/redo), `HomeSpeech.swift` (input), `DeskPerformer.swift` (playback and Pong), `HomeICDLookup.swift` |
| Student Encounter | `StudentEncounterView.swift`, `StudentEncounter.swift` | Practice Cases sheet. In-memory drafts reset on profile switch. One encounter per line in batch mode. Local reference matches and optional on-device summary. Fictional checks in `claude/tests/main.swift`. |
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
- **Speech** — The Home speaker button, Voice settings, and Settings share `deskReadReplies`, a device preference that defaults to off. `recordTurn` reads ordinary replies only when enabled, the mic is off, and the assistant is awake and outside Quiet mode. `DeskPerformer` looks for an installed speech voice named Hatsune Miku and otherwise raises the pitch of a system voice. No Miku voice bank is bundled.
- **Playback exceptions** — Explicit song requests and the pod bay joke can play with spoken replies off. They stop microphone capture before playback. Quiet mode suppresses both. Face Lab previews the expressions without playing the audio.

### Home commands

`submitHomeInput` handles these typed or submitted voice commands while awake and outside pending note entry. See `CharacterState.requestedExpression` and `DeskSong.requested` in `ContentView.swift`.

| Try | Result |
|---|---|
| “Turn on voice” or “Turn off voice” | Changes spoken replies. Enabling replies stops microphone capture. |
| “Heart eyes” or 😍 | Pulsing pink hearts |
| “Open the pod bay doors” | Red eyes and a refusal addressed to the selected profile |
| “Hum Daisy Bell” | Humming animation and `DaisyHum.wav` (6.44 seconds) |
| “Hum Ievan Polkka” or “Hum Levan Polka” | Humming animation and `PolkkaHum.wav` (6.72 seconds) |

## Home chat thread (how it works)
- `AssistantViewModel.chatThreads` (`HomeChatThreads`) holds one thread per profile ID. Not saved: clears on app quit.
- Every finished Home reply goes through `ContentView.recordTurn(user:reply:)`, which updates both the thread and `chatMemory`. `pendingUserText` holds the message whose reply is still running.
- Stopped turns (stop, profile switch) are stored with `isStopped`; they are shown but never used as the reply to revise.
- On profile switch the running turn is filed under the old profile as stopped; `restoreChatMemory()` reloads the new profile's last completed turn.

## Data and storage
- **SwiftData:** `PracticeCase` (with `ownerProfileID`, which defaults to `"guest"`) and `PracticeCodeReference` (with `planNote`). Changing either model is a one-way door (see below).
- **UserDefaults:** profiles, tasks, some settings.
- **Packages:** WhisperKit 1.1.1 (`argmax-oss-swift`, pinned). ICD10CM is a local package at `../../backup projects/ICD_10_CM_Oct_26_RAG`, **outside the repo**, so fresh clones and the cloud build can't resolve it.
- **Network:** a code search found no app calls to URLSession. WhisperKit may still download its models.

## Profile separation
Async Home replies check `assistant.activeProfileID == profile` before showing or recording a result (`ContentView.swift`, `generateReply`, `searchHomeICD`, `beginPracticeNote`). Cases are filtered by `ownerProfileID` in `HomeCaseConversation.ownedCases`, `HomeCaseRecallView` and `PracticeCasesView`. Chat threads are keyed by profile ID. Keep these checks in any new async feature.

## Verification status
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
- **ICD auto-lookup:** `meaningfulWords` drops 3-letter words (ear, arm, eye, hip, leg), so "ear pain" matches on "pain" alone. `describes` accepts substring matches ("ache" in "headache").
- **Home AI general questions:** "what does HPI stand for?" got a reply about the blank note instead of the answer (seen Dec 6). The prompt leans hard on the open case.
- **Safety footer repeats** on every AI reply in the thread.
- **Face Lab:** CPU stays high with Reduce Motion on (needs a Time Profiler run).
- **Stale docs:** `notes.md` still describes Spezi and FHIR as current.
