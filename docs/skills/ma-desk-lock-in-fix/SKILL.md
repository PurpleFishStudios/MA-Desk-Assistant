---
name: "ma-desk-lock-in-fix"
description: "Turn an MA Desk Assistant bug or a correction into a permanent check: failing test first, then the fix, then a log entry."
---

# Lock in an MA Desk fix

From the checkout root read AGENTS.md, FEATURE_MAP.md, docs/skills/ma-desk-start/SKILL.md and docs/skills/bug-investigation.md. Use synthetic data only. Respect review-only tasks and all approval boundaries.

1. Record the fictional input, expected behavior and observed failure. Trace the relevant source and inspect scripts/verify.sh for the commands actually run.
2. For an authorized fix, add a regression to the closest existing harness, such as claude/tests/main.swift or Tests/Clinical/. Run it locally and record the intended failure before editing production code. If reproduction is blocked, explain what is missing. Ask before changing the Xcode project or clinical safety behavior.
3. Make the smallest authorized fix. Rerun the same check and follow docs/skills/ma-desk-verify/SKILL.md. Report remaining failures separately.
4. For a process correction, update the owning workflow when authorized and add a repeatable check where practical. Record verified changes in docs/CHANGELOG.md and unresolved defects in docs/KNOWN_ISSUES.md when in scope. Preserve historical notes.
