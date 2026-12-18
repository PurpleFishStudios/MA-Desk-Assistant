---
name: "ma-desk-verify"
description: "Close an MA Desk Assistant change with proof: verification ladder, independent review, and a real-user walkthrough with fictional data."
---

# Verify an MA Desk change

From the checkout root read AGENTS.md, FEATURE_MAP.md, docs/VERIFICATION.md and docs/skills/verification.md. Use synthetic data only. Respect task scope and approval boundaries.

1. Record branch, HEAD, git status --short and git diff --check. Run scripts/verify.sh and capture its exit status. Report each check separately with platform, command, counts and failures or blockers. Run relevant checks omitted by the script. Report unavailable checks as NOT RUN.
2. Compare each acceptance criterion with the evidence. Inspect staged, unstaged and new files. For behavior changes obtain independent diff review using docs/skills/code-review.md and report findings or missing review.
3. For behavior changes provide a fictional walkthrough on the affected device including a profile switch and an edge case. Distinguish inspection, build, automated tests, launch and manual confirmation. Only Sebastian confirms manual feature verification.
4. Report changed files, rationale, risks and next step. Preserve unrelated changes. Never infer a passing check from an earlier run.
