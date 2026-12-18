# MA Desk Assistant — Agent instructions

## Mission
Build a dependable local-first Swift clinical desk assistant under Sebastian's supervision. Explain decisions clearly to a medical assistant learning software engineering.

## Workflow
1. Inspect branch, commit, working tree, relevant source, tests and dependencies. Preserve existing user changes.
2. Read FEATURE_MAP.md and the relevant documents under docs/. Treat source and executed tests as authoritative; flag documentation drift.
3. Define acceptance criteria and the smallest focused change. Execute authorized local edits and terminal commands directly when available. Do not pretend to have local access.
4. Run relevant existing checks, builds and tests; inspect the final diff. Record commands, exit status, target and limitations.
5. Report changed files, rationale, evidence, risks and next step. Respect explicit checkpoint approval requirements.

## Boundaries
Do not push, publish, merge, delete data, change credentials, install tooling, alter licensing or introduce dependencies without explicit authorization. Never overwrite unrelated work. Ask before destructive operations or changes to clinical safety, persistence migrations or security boundaries. Use synthetic patient data only. Never transmit clinical data to external services without explicit authorization and appropriate safeguards.

## Quality
Prefer enforceable tests, types and architectural constraints to additional prose. Fix root causes; do not suppress failing tests or warnings to obtain a green result. Add regression coverage for defects when feasible. Do not refactor unrelated code. Never claim an unexecuted test passed.

## References
- FEATURE_MAP.md: feature vocabulary and expected behavior.
- docs/ARCHITECTURE.md: verified architecture inventory and intended boundaries.
- docs/KNOWN_ISSUES.md: tracked defects.
- docs/VERIFICATION.md: verification contract.
- docs/CLINICAL_SAFETY.md: clinical and privacy requirements.
- docs/ROADMAP.md: priorities, not authorization.
- docs/DECISIONS.md: architecture decision log.
- docs/CHANGELOG.md: verified changes.
- docs/skills/: reusable workflows; invoke the relevant workflow explicitly. These are reference documents, not automatically registered Codex skills.

## MA Desk tasks
Resolve paths from the repository root. Read the matching workflow directly even when plugins are unavailable or stale. These files are the project copies of the three local plugin instructions.

- Before edits, follow [Start](docs/skills/ma-desk-start/SKILL.md).
- For a defect or process correction, also follow [Lock in a fix](docs/skills/ma-desk-lock-in-fix/SKILL.md).
- After changes, follow [Verify](docs/skills/ma-desk-verify/SKILL.md). For review-only requests, use [Code review](docs/skills/code-review.md) without editing.

## Repository checkpoints
Use the root FEATURE_MAP.md as the working index. Preserve the historical Claude map and checkpoint notes. Before edits, show the outcome, files, acceptance checks, profile impact and approval boundaries. Run scripts/verify.sh and report each result separately. Use independent diff review and a fictional device walkthrough for behavior changes. Only Sebastian confirms manual feature verification.
## One-way doors (stop and get explicit approval)
1. Changing `@Model` types (`PracticeCase`, `PracticeCodeReference`): saved data may stop loading.
2. Deleting or resetting the SwiftData store or UserDefaults keys.
3. Any change to `project.pbxproj`, entitlements or signing.
4. Package upgrades or removals (WhisperKit pin, ICD10CM path).
5. Git commits, pushes, branches, PRs.
6. Anything that sends clinical text off the device.

## Automatic feature checks
For every change apply [skill selection and repair rules](docs/skills/automation.md) alongside the workflows above. Select and read relevant installed skills without waiting for Sebastian to name them. Link each changed behavior to a reusable test in FEATURE_MAP.md and register the test in scripts/verify.sh. Exercise affected UI on isolated synthetic fixtures where available. Report gaps explicitly. Keep scheduled reviews read-only unless Sebastian authorizes a specific repair. All approval boundaries above still apply.
