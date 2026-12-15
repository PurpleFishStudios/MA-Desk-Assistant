# Student Encounter verification

Run from the repository root on macOS with Xcode 27.3. Keep main.swift outside the app target.

```zsh
swiftc -swift-version 6 -module-cache-path /tmp/ma-enc-cache MADeskAssistant/{PracticeVitals,PracticeCPTLibrary,PracticeCodeSuggester,StudentEncounter}.swift claude/tests/main.swift -o /tmp/ma-enc-tests && /tmp/ma-enc-tests
xcodebuild -scheme MADeskAssistant -destination 'platform=macOS' -disableAutomaticPackageResolution CODE_SIGNING_ALLOWED=NO build
xcodebuild -scheme MADeskAssistant -destination 'generic/platform=iOS Simulator' -disableAutomaticPackageResolution CODE_SIGNING_ALLOWED=NO build
```

The 14 checks cover the Swift draft rules and batch parsing. The tests do not open the ICD database, run Apple Intelligence or exercise the UI.

## Device walkthrough

1. Open Practice Cases → Student Encounter. Turn off summarization. Enter “Cough. Denies fever. Advised rest.” and prepare the encounter.
2. Check the cough suggestion and absence of a fever suggestion. Edit the instructions and copy them. Paste into an empty scratch note to check that only your edited instructions appear.
3. Tap Next Patient. Check that the input is empty and summarization remains off. Enter only spaces and confirm the button stays disabled.
4. Choose Batch and paste these two fictional lines with a blank line between them.

   ```text
   • Medicare annual wellness. Swollen left foot. Advised elevation.

   • 62 year old here for a complete physical. Exam was normal. Reviewed previous labs.
   ```

5. Prepare both. Switch between results. Check that elevation appears only in the first and lab discussion only in the second. Edit one summary, switch back and confirm the change stayed with its encounter.
6. Close the sheet, switch profiles, then reopen Student Encounter. Check that the editor is empty. The system clipboard is independent of profile changes.
7. On a supported device, enable summarization. Repeat the batch and compare both summaries with their sources. Check that no birth date, test result or additional plan was added. Try Cancel during generation and confirm the original input remains available.
