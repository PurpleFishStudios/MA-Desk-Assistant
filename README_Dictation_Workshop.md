# MA Desk Dictation Workshop — checkpoint 1

Reviewed repository commit: 72d7a5d27b052dbf2bc56159d677e2de282f1d97 (default-branch HEAD, November 20, 2026).
Generated for the November 23, 2026 request. Source-inspected only; NOT compiled, launched, or clinically validated.

## Replace existing file
- MADeskAssistant/DictationTestView.swift — REPLACE the existing file. Do not add a second copy or duplicate DictationTestView type.

## Add new files
- MADeskAssistant/DeskVoiceCapture.swift
- MADeskAssistant/DeskDraftTools.swift
Ensure both belong to the MADeskAssistant app target. The reviewed project uses a synchronized source folder.

DeskDictationModule.swift, HomeSpeech.swift, LocalAIService.swift, app navigation, data models, package versions, and saved data are unchanged. Existing imported-file WhisperKit support remains. Existing FoundationModels support is reused through an isolated summarization session, not the conversational session.

## Necessary local configuration exception
The reviewed project has ENABLE_RESOURCE_ACCESS_AUDIO_INPUT = NO in Debug and Release. Microphone input requires enabling it.
1. Quit the running app and close Xcode before running the supplied configuration helper.
2. From Terminal run: python3 <drag enable_desk_microphone.py here> <drag the repository folder here>
Use spaces between the arguments. Dragging paths into Terminal handles spaces.
The helper changes ONLY the two audio-input settings and creates a timestamped backup alongside project.pbxproj. Review the diff. Do not commit the backup as a project source file.
Alternatively enable Audio Input under the app target's App Sandbox configuration for both Debug and Release. Do not do both unless necessary; the helper is idempotent.
Existing microphone/speech privacy descriptions are preserved. No package updates are required. The reviewed Package.resolved pins argmax-oss-swift 1.1.1 and swift-argument-parser 1.8.2.

## First verification checkpoint
1. Build in Xcode. Stop at the FIRST root compiler error if it fails; paste the full error and filename. Do not reset caches or upgrade packages.
2. Open the existing Dictation sidebar entry. Type: Patient reports cough and muscle aches. No fever.
3. Expand ROS systems. Expected temporary selections: Cough; Muscle aches; No fever. No unrelated normal findings.
4. Change cough to sore throat. The old automatic cough selection should disappear.
5. Test: Mother has fever. / Possible fever. / Fever. No fever.
   Expected: no fever selection in each of these three separate tests (ambiguous/family/conflicting).
6. Click Enable Hey Computer. Grant microphone and speech permissions. With local English recognition available, say 'hey computer start dictation', then pause until the status says dictating. Wake listening discards ordinary speech before dictation begins.
7. Say: 'Patient reports cough and muscle aches. No fever.' Pause and check the source. Say 'hey computer stop dictation', then pause. Status should return to wake listening, NOT microphone-off. Say 'hey computer stop listening' or click Stop Microphone to turn the microphone off.
8. Stop the microphone, correct the transcript, and generate a SOAP preview. Confirm unsupported objective findings/diagnoses/treatments are not invented. Missing information should be marked not documented. Generation is not clinical verification.
9. The voice command 'hey computer summarize my notes' requests a preview after the utterance finalizes. It returns to wake-listening mode; explicitly stop the microphone when finished. The typed-source button is the primary test path.
10. Import a short fictional recording using the existing Prepare/Choose workflow to check that WhisperKit still works.
11. Leave the screen and return: drafts should be cleared and microphone off. Confirm that no saved practice case changed.

## Deliberate limits
- All testing uses fictional information. No new remote clinical processing or persistent recording was added.
- Local live recognition fails closed if the recognizer cannot report on-device support. It does not silently send audio to a server. Imported-file transcription still uses the existing WhisperKit module and may need its initial model download.
- Only this workshop screen is integrated. Home chat commands and saved-case ROS are NOT changed. Cross-screen assistant routing and reviewed insertion into a selected case are next steps after this checkpoint.
- Wake detection uses ordinary speech recognition, not a dedicated keyword model. Recognition may be delayed, miss commands, or falsely trigger. It does not wake a sleeping Mac or launch a closed app. Commands must end an utterance. Pause after each command. Say commands separately from note content.
- Listening sessions rotate approximately every 45 seconds. Audio can be missed at boundaries. Runtime recognition errors stop the microphone and retain the visible draft; restart explicitly. This is not a long-encounter recorder.
- Microphone capture disables source editing to prevent partial recognition from overwriting manual edits. Stop capture before correction.
- ROS rules are intentionally limited English phrase matching with basic negation and conservative ambiguity exclusions. They do not reliably understand complex grammar, historical/family context, speech corrections, question scope, or every synonym. Conflicting mentions suppress selection instead of guessing. No symptom match is a diagnosis.
- Automatic ROS is temporary and recomputed on source changes; manual preview changes do not persist across recomputation. No patient data store is modified.
- AI output is a separate read-only preview, may hallucinate or omit details, can be refused/unavailable, and must be compared against the source. An 8,000-character limit refuses long input without truncation. Source edits mark a prior summary stale.
- Apple's on-device model must be available for summaries. No dependency changes, EHR integration, coding decisions, automatic saving, or new treatment recommendations.

## Continuity
Last known repository baseline: commit above, not a locally verified build.
Next task: build and run this workshop with fictional data; then connect reviewed draft insertion and ROS updates to the selected practice case without overwriting manual findings.
