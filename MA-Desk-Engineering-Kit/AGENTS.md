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
