# Architecture at ENG-001

Source inspection of main ebcbf4d plus the existing working edits. MADeskAssistant.xcodeproj has one synchronized application target and scheme MADeskAssistant. Deployment targets are macOS 26.5 and iOS/iPadOS 26.0. Keep alternate Swift copies outside MADeskAssistant/.

## Inventory of 40 application sources
Each file appears once by primary responsibility. ContentView also owns AssistantViewModel, profile state, tasks and timers.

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

## State and execution
MADeskAssistantApp creates the SwiftData container for PracticeCase and PracticeCodeReference. AppShellView coordinates NavigationSplitView and selection. DeskTabBar bridges UIKit on mobile. Profile selection changes activeProfileID. Profiles, tasks and preferences use UserDefaults. Cases filter ownerProfileID with a guest fallback. Home chat threads are in memory per profile.

ContentView captures profile and request identity before asynchronous Home work and checks them before accepting results. This needs regression coverage across cancellation and profile changes. HomeICDLookup uses the local package for reference data. LocalAIService uses FoundationModels. HomeSpeech and DeskVoiceCapture request on-device recognition. DeskDictationModule uses WhisperKit and may download model files on first use.

## Dependencies and tests
The project references ../../backup projects/ICD_10_CM_Oct_26_RAG. Its manifest copies Sources/ICD10CM/Resources/ICD10CM.sqlite. The project workspace Package.resolved records argmax-oss-swift 1.1.1 (1bbc57cb7fe6410248a685b1c5a3c6d56adc2ed4) and swift-argument-parser 1.8.2 (6a52f3251125d74daf04fcbd5e6f08a75d074382).

claude/tests/main.swift runs independently of Xcode test targets. The manual .github/workflows/ma-desk-build.yml selects Xcode 26.6 and builds only the simulator. See [verification](VERIFICATION.md) for local coverage.

## ENG-002 test boundary
Tests/Clinical sits outside the synchronized application group. Checks.swift collects mismatches. Drafts.swift exercises StudentEncounter, PracticeNoteChatRouter, PracticeNoteTemplate and PracticeTemplateStore. ICD.swift runs isolated filter checks and two local database queries using HomeICDLookup. The staged SwiftPM executable uses the existing package resource bundle. See [verification](VERIFICATION.md).
