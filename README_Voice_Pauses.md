# MA Desk voice pauses — checkpoint 2

## Baseline and scope
Repository default-branch HEAD reviewed: 72d7a5d27b052dbf2bc56159d677e2de282f1d97 (November 20, 2026).
The uploaded DeskVoiceCapture.swift and DictationTestView.swift are the local source baseline. They are newer than GitHub's workshop files. DeskDictationModule.swift was re-read from GitHub. The DeskDraftTools.swift helper is not in GitHub; integration uses the exact DeskSOAPPreview/DeskDraftROS API supplied earlier in this conversation, including clear(), source, isBusy, and generation-token invalidation. If that helper has been locally changed, inspect it before integrating.

Replace ONLY:
- MADeskAssistant/DeskVoiceCapture.swift
- MADeskAssistant/DictationTestView.swift

These are complete replacement files with original filenames. Do not add duplicate files or duplicate type definitions. No new Swift files, package changes, data-model changes, Xcode setting changes, or GitHub writes are included. Keep the already-working microphone configuration and existing DeskDraftTools.swift.

## Behavior
- Short command pause: default 1.2 seconds.
- Dictation chunk pause: default 3.0 seconds.
- Adjustable pause times and sound threshold appear under Pause detection settings.
- The detector is a simple RMS sound-level plus transcript-change heuristic, NOT a trained voice activity detector and NOT semantic end-of-turn AI. Background sound can delay finalization; low-volume speech can be cut off.
- A pause explicitly ends audio input, waits for the recognizer, retains the chunk, then restarts listening. Finalization can add up to 2 seconds after the pause threshold. A recognizer can also deliver a final result earlier than the chosen threshold.
- Wake commands execute only after a final recognition result. On timeout or finalization error, partial dictated content is retained but pending commands do NOT execute. Repeat the command and pause if warned.
- Pauses do not auto-summarize and do not turn off wake listening. Dictation remains active between chunks: ordinary speech continues appending until stop dictation is recognized. Wake mode discards ordinary speech.
- A 45-second session limit remains as a fallback. There are brief capture gaps at finalization/session boundaries; wait for the listening status before continuing. This is not gapless encounter recording or full-duplex voice interaction.
- New commands: 'hey computer add more' and 'hey computer continue dictation'. Both switch to dictation, preserve the source, and invalidate a pending summary.
- Existing commands: start dictation, stop dictation, summarize my notes, summarize notes, stop listening, all prefixed by 'hey computer'. Say each command as a separate utterance ending in a pause.
- Live source changes invalidate an in-progress SOAP preview so the older completion cannot publish through the existing helper's generation guard. Cancellation of underlying model computation is best-effort; suppression of obsolete output uses clear(). Already completed summaries remain visible with the existing stale warning if the source changes.
- There is no speech playback in this screen. Spoken-response interruption, echo cancellation, immediate acoustic barge-in, and system-wide listening are NOT implemented. Saying add more while wake listening is the supported command-based interruption path.

## Permissions and optional resume
The controller checks real macOS microphone and speech permission status. It asks only for notDetermined states. Authorized states proceed without requesting again; denied/restricted states show a Settings message. This does not bypass macOS or fix repeated system prompts caused by application identity/signing or system permission state changes.

'RESUME HEY COMPUTER LISTENING WHEN THIS SCREEN OPENS' is OFF by default, stored in AppStorage, and applies to all profiles on this installation. It stores only this preference, not clinical content or an authorization flag. Enabling the toggle does not itself start capture mid-screen; next entry attempts wake listening if both permissions already exist. For the first grant, use a listening button. Automatic resume never prompts.

This is not true app-launch/Home-screen background listening. The app must be open on the workshop screen. Navigating away, changing profiles, discarding, or clicking Stop Microphone stops capture. A manual stop does not disable the resume preference; if you want future entries to remain off, also turn off the toggle. Changing profiles stops and clears the workshop without immediately auto-resuming.

## First verification: build before feature testing
Source has been inspected and generated, but NOT built, launched, or manually tested in Xcode. A small Python-based equivalent test passed 9 command-regex cases; that is not a Swift compilation test or an audio test. No claim of build success or clinical validation is made.

1. Replace the two files, then build. Paste the FIRST root error plus filename if it fails. Do not change package versions, reset the store, or clear caches routinely.
2. With fictional input, click Dictate Now and say 'Patient reports cough.' Pause about 3 seconds plus finalization time. Check completed chunks increments and source retains the sentence.
3. After the listening status returns, say 'Also reports muscle aches. No fever.' Confirm new text appends and the original sentence is not duplicated. Review ROS selections.
4. Say 'hey computer stop dictation' and pause. The app should return to wake listening, not microphone-off.
5. Say 'hey computer summarize my notes' and pause. While a preview is pending, say 'hey computer add more' and pause. Check it returns to dictation and does not later publish the obsolete pending summary. Dictate another fictional sentence.
6. Say 'hey computer stop listening' and pause, or use Stop Microphone. Confirm status is off.
7. Enable the optional resume toggle, leave this screen, and return. With existing permissions, wake listening should start without another app-requested permission dialog. Stop capture, quit and relaunch, then navigate to this screen to test the persisted preference. Automatic capture on Home is not included.
8. Check imported-file transcription, typed edits with the microphone off, SOAP preview, temporary ROS, profile change cleanup, and leaving the screen all still work. Confirm no saved practice case was modified.

If pause completion is delayed in a noisy room, test in a quiet room first. Then increase the sound threshold toward -35 dBFS cautiously; less-negative thresholds ignore more sound but can miss quiet speech. More-negative thresholds pick up quieter speech and more background noise. Finish Turn Now is a manual fallback.

## Continuity
User-reported last working baseline: original workshop launched and microphone/dictation worked on November 23, 2026. Summary accuracy, ROS accuracy, automated tests, and long-session reliability were not thereby verified.
Current next checkpoint: build these two files, then confirm two paused dictation chunks append without duplication. Tune timing only after this passes. Preserve fictional-data-only testing and review-before-save boundaries.
