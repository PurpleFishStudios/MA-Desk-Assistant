# MA Desk Assistant — Feature Map

File inventory checked against main at `6079b64`. Since `c3b5ebe`, HomeChatThread and PracticeCodeSuggester joined the app and the two obsolete Spezi stubs were removed. Keep duplicate files under `Claude outputs/` outside the app target.

All Swift files live in `MADeskAssistant/`. The project uses a file-system-synchronized group, so any `.swift` file placed in that folder is compiled automatically. Do not add a second copy of a file or type.

## App skeleton
| Area | Files | Notes |
|---|---|---|
| Entry point | `MADeskAssistantApp.swift` | SwiftData container for `PracticeCase` and `PracticeCodeReference` |
| Navigation | `AppShellView.swift`, `AppSection.swift`, `DeskTabBar.swift` | `NavigationSplitView`. Mac: tool buttons in the top toolbar. iPhone/iPad: floating tab bar. The `.plants` section currently hosts Face Lab |
| Theme | `DeskTheme.swift` | Abyss navy background, cyan accent, glass cards, `.deskScreen()`, `.deskCard()` |
| Profiles | `ContentView.swift` (`DeskProfile`, `AssistantViewModel.activeProfileID`), `ProfileMenuButton.swift` | Profiles and tasks are stored in UserDefaults, keyed by profile ID |

## Pages
| Page | Main file | Supporting files |
|---|---|---|
| Home (chat, eyes, dock) | `ContentView.swift` (~2,900 lines) | `HomeChatThread.swift` (per-profile conversation thread, in memory only), `HomeConversationMemory.swift` (turn routing, short model memory), `HomeCaseConversation.swift`, `HomeCaseRecallView.swift`, `HomePracticeNoteController.swift` (chat edits to notes, undo/redo), `HomeSpeech.swift`, `HomeICDLookup.swift` |
| Student Encounter | `StudentEncounterView.swift`, `StudentEncounter.swift` | Practice Cases sheet. In-memory drafts reset on profile switch. One encounter per line in batch mode. Local reference matches and optional on-device summary. Fictional checks in `claude/tests/main.swift`. |
| Practice Cases / SOAP notes | `PracticeCasesView.swift` (2,364 lines; holds the `@Model` types) | `PracticeNoteChatDraft.swift`, `PracticeNoteRubric.swift`, `PracticeTemplateEditor.swift`, `PracticeTemplateLibrary.swift`, `PracticeVitals.swift`, `PracticeCPTLibrary.swift`, `PracticeCodeSuggester.swift`, `PracticeNotePDFExporter.swift`, `DeskDraftTools.swift` |
| Tasks | `TasksView.swift` | `DeskTask` lives in `ContentView.swift` |
| Timers | `TimersView.swift` | `DeskTimerAlerts.swift` (notifications and sound), `DeskTimer` lives in `ContentView.swift` |
| ICD-10 Reference | `ICD10ReferenceView.swift` | Local `ICD10CM` package |
| CPT Reference | `CPTReferenceView.swift` | `PracticeCPTLibrary.swift` |
| Dictation Test | `DictationTestView.swift` | `DeskDictationModule.swift` (WhisperKit), `DeskVoiceCapture.swift`, `DeskAudioSession.swift` |
| Local AI | `LocalAITestView.swift` | `LocalAIService.swift` (Apple FoundationModels, on-device; prompt gets last turn + up to 3 earlier shortened turns) |
| Face Lab | `ExpressionLabView.swift` | `CharacterState` lives in `ContentView.swift` |
| Settings | `SettingsClinicView.swift` | Eye color, profiles |
| Navigation art | `Assets.xcassets` | Dock and Tab icons, selected Cases and mini eye layers from Figma. Asset suffixes follow AppSection raw values. |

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
