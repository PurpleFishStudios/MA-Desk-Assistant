# Engineering roadmap
Priorities are proposals, not permission to implement or publish.

1. ENG-001 completed the local inventory. Keep the root feature map and architecture inventory synchronized.
2. Maintain scripts/verify.sh and extend synthetic regression coverage. See ENG-001.md for remaining blockers.
3. Complete approved ICD10CM portability work only after licensing/content review; keep ICD-001 separate.
4. Resolve ENG-002 failures in separately approved changes. Expand profile isolation and offline coverage.
5. Evaluate SwiftLint and formatting checks; introduce incrementally with approval.
6. Establish macOS CI with pinned dependencies and synthetic fixtures; confirm private package access without leaking secrets.
7. Expand agent autonomy only after reliable checks exist; keep human review for high-risk changes.

For each milestone record owner, acceptance criteria, dependencies, evidence and approval status. Avoid unrelated feature work within a migration checkpoint.
