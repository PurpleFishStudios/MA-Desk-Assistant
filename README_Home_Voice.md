# Home voice: answer after a pause + stop-listening commands

## Replace, do not duplicate
Replace these complete existing files in MADeskAssistant/:
- HomeSpeech.swift
- ContentView.swift

No new Swift files. Keep the working Dictation Workshop files, microphone settings, package versions, and saved data unchanged. No GitHub writes were made.

## Sources reviewed
GitHub default-branch HEAD: 72d7a5d27b052dbf2bc56159d677e2de282f1d97 (November 20, 2026).
The uploaded complete ContentView.swift has Git blob SHA 6d28719493bb9bdb1289028120173935db9f64fb, matching the repository version exactly. HomeSpeech.swift and LocalAIService.swift were re-read through the GitHub connector. This update targets Home, not Workshop.

## Enable the feature deliberately
1. Replace both files, then build.
2. Open Home and enable 'Send Home voice messages after a pause'. It is OFF by default. Changing the setting stops current capture; click the microphone afterward.
3. Ask 'What time is it?' and pause. The existing Ask handler should run once without clicking Ask.
4. Once listening resumes, say 'you can stop now' and pause. The microphone should turn fully off.

The auto-send preference persists across launches and profiles. It does not automatically start capture on app launch. Microphone access starts only with the microphone button. No permission prompt is requested for already-authorized states; denied/restricted states show Settings guidance.

IMPORTANT: auto-send uses the unchanged existing Ask router, including routes that save or edit fictional practice cases, ROS, codes, or tasks. Recognition may be wrong. Enable it only when you intend finalized speech to run those commands. Leave it OFF to review first. Fictional data only; no external AI endpoint added.

## Supported Home stop phrases
Say a separate utterance, then pause:
- stop listening
- stop listening now
- you can stop now
- you can stop listening
- you can stop listening now
- stop the microphone
- turn off the microphone
- turn off microphone
- microphone off
- stop recording

Optional leading 'hey computer', followed by optional 'please', and optional trailing 'please' are accepted. Case, punctuation and repeated whitespace are normalized. A bare 'stop' is intentionally excluded as ambiguous. A stop phrase is consumed locally and never submitted to AI or note/task command routes.

Matching is whole-utterance, not substring: 'What does stop listening mean?' and 'Do not stop listening' do not turn off capture. A stand-alone quoted exact command cannot be distinguished from an intentional command; type that content with the microphone off if needed. Recognition can still make mistakes. Use the microphone button as the immediate manual fallback.

Once capture is off, spoken words cannot restart it: click the microphone. There is no separate background wake detector. The Workshop is unchanged; use its existing 'hey computer stop listening' command there.

## Pause behavior and limits
Default pause is 1.5 seconds, followed by recognition finalization (up to about 2 additional seconds). Home voice pause settings allow tuning the delay and sound threshold. A less-negative threshold ignores more quiet sound but can miss quiet speech. This is a simple RMS sound-level plus transcript-stability heuristic, not a trained VAD or semantic turn detector. Noise can delay completion; final recognition can also occur earlier than the selected delay.

Auto-send ON: each finalized utterance is sent once via Ask. Listening restarts afterward. No wake phrase is required while Home capture is explicitly on; an optional leading 'hey computer' is removed before submitting. Auto-send OFF: recognized speech remains in the input and capture stops for review before Ask.

Unfinalized questions are NOT auto-submitted on timeout or recognition error. The partial text is retained for manual review and capture stops. Exact stop commands can fail safe at the finalization timeout.

During asynchronous response generation or a note/lookup operation, capture accepts ONLY stop-listening commands. Other speech during processing is ignored, not queued. Microphone-off does not cancel a pending answer or undo saved changes, and capture does not automatically restart after a stop command. The existing generation Stop button retains its original behavior and saved-note caveat.

No full-duplex interruption to replace the current question, spoken-response playback, or echo cancellation is added. The speaker button remains the existing quiet-mode control. Replies display using the existing response panel.

Typing is disabled while capture starts/runs to prevent recognition overwriting manual edits. Manual Ask stops capture to avoid duplicate submission. Changing profiles, clearing Home, or leaving Home stops capture. Capture has brief gaps during turn finalization and the 45-second fallback rotation; wait for the listening status before continuing. This is not continuous encounter recording.

## Verification checklist (fictional data only)
1. Build. If it fails, send the FIRST root compiler error and filename; do not reset saved data or upgrade packages.
2. Auto-send OFF: dictate 'What time is it?', pause, and confirm it waits for Ask.
3. Auto-send ON: restart the microphone, repeat the question, and confirm one reply after the pause.
4. Say 'you can stop now'. Confirm capture turns off, no AI question is submitted, and later speech does nothing until the microphone button is clicked.
5. Test 'stop listening', 'Hey computer, stop listening', and 'turn off the microphone please'.
6. Test the negative case 'What does stop listening mean?' It should remain a question.
7. Ask a question requiring a generated reply, then say 'stop listening' while it is processing. Capture should stop without discarding the pending reply or auto-restarting afterward. Ordinary speech during processing is ignored.
8. Check manual Ask, profile switching, Clear, existing fictional note/task commands, and the separate Workshop. Inspect any saved fictional case produced by auto-send; speech recognition is not validation.

## Status and continuity
Source-inspected and generated; NOT compiled, launched, audio-tested, or clinically validated. Sixteen Python-equivalent stop-matching checks passed, not Swift/audio tests. Source-preservation checks confirmed the existing Ask routing body, the pre-ContentView types, and 17 unrelated Home methods/properties are unchanged.
Last user-reported working baseline: Home microphone transcribes but waits for Ask. Next checkpoint: one question produces one reply after a pause, then 'you can stop now' turns capture fully off.
