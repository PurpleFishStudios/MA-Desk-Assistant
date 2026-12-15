# Engineering roadmap
Priorities are proposals, not permission to implement or publish.

1. Audit current source and reconcile FEATURE_MAP.md and ARCHITECTURE.md.
2. Inventory existing build/test scripts; establish a reproducible verification baseline.
3. Complete approved ICD10CM portability work only after licensing/content review; keep ICD-001 separate.
4. Add focused regression coverage for SOAP grounding, ICD-10, profile isolation and offline behavior.
5. Evaluate SwiftLint and formatting checks; introduce incrementally with approval.
6. Establish macOS CI with pinned dependencies and synthetic fixtures; confirm private package access without leaking secrets.
7. Expand agent autonomy only after reliable checks exist; keep human review for high-risk changes.

For each milestone record owner, acceptance criteria, dependencies, evidence and approval status. Avoid unrelated feature work within a migration checkpoint.
