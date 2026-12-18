# Automatic feature checks

Start with the repository workflows in AGENTS.md. Announce and read installed skills that match the actual work. Use the current session catalog to resolve names. If missing, record the gap and use the repository procedure or native tools. Never install a replacement automatically.

| Trigger | Skills to consider | Required evidence |
|---|---|---|
| New behavior or defect | engineering:testing-strategy, engineering:debug, build-macos-apps:test-triage | Synthetic input, expected output, failing reproduction for defects, passing rerun |
| SwiftUI layout, glass or native controls | build-macos-apps:swiftui-patterns, view-refactor, liquid-glass or appkit-interop from that plugin as applicable | Minimum and wide Mac geometry, keyboard, contrast, Reduce Motion |
| Mobile UI | mobile-app-design:ios-review or ios-flows, design:accessibility-review | Compact iPhone and iPad, rotation, Dynamic Type, VoiceOver |
| Linked Figma work | figma:figma-design-to-code and figma:figma-swiftui | Compare requested frames with synthetic screenshots |
| Build or launch | build-macos-apps:build-run-debug | Build, launch and observed interaction reported separately |
| Profile, storage or privacy | codex-security:assess-patch-risk | Local review, synthetic Alpha to Beta switch during pending work, check isolation |
| Completion | engineering:code-review, engineering:documentation | Independent review, updated test index and verification gaps |

Use only local processing for project tests and reviews. No external uploads of clinical text or sensitive artifacts. Skills cannot grant permissions.

## Development loop
1. Map the change to a feature and define observable checks. Capture the baseline before fixing a defect. Include empty, invalid, offline and cancellation paths where relevant.
2. Add the smallest repeatable test alongside its peers. Register it in the verifier. New standalone Tests/Voice files need a compile recipe in scripts/voice-check.sh. Document uncovered behavior and why if automation is blocked.
3. During authorized implementation, repair only regressions attributable to this work within scope. Rerun the failing case and the complete verifier. Stop automatic repair at any approval boundary, unrelated failure or unresolved cause. Preserve failing evidence and propose the next action.
4. Follow Verify. After a successful simulator build run the smoke script per VERIFICATION.md for UI changes. Inspect the screenshot, then exercise the feature, an edge case and a fictional profile switch on isolated devices. Record missing interactions. Never use an existing personal store for a walkthrough.
5. Report per feature and current revision including dirty state, commands, targets, individual exits, review findings, remaining risks and manual confirmation status. Update the index when coverage changes. Do not persist stale green results as guarantees.

## Scheduled maintenance
Inspect the checkout and scripts first. Run the local verifier only on trusted code. Leave source, dependencies, profiles and settings unchanged. Use temporary test outputs and normal build caches. Report failures and blockers separately. Compare with previous evidence only when available. On Sundays review performance, architecture, security and dependencies. On the first of each month review SDK compatibility. At quarter start review public reference releases and licensing. Report proposed updates for approval. Never publish or install them.
