# Architecture
Status: proposed boundaries; repository audit required. Do not reorganize source merely to match this document.

| Area | Intended responsibility | Verified source paths |
|---|---|---|
| Presentation | SwiftUI views, navigation, accessible UI | Pending audit |
| Application | Clinical workflows and orchestration | Pending audit |
| Services | ICD-10, local AI, dictation | Pending audit |
| Data | Profile-scoped persistence and bundled resources | Pending audit |

Prefer explicit interfaces, typed data and dependency injection where appropriate. Keep persistence and network operations out of view rendering. Keep UI state updates on the appropriate actor. Avoid duplicate sources of truth. Preserve existing architecture until a focused change is approved.

## Audit inventory
Record branch/commit, app entry points, targets/schemes, minimum OS versions, package manifests and resolved revisions, persistence schemas, data flow, concurrency boundaries and actual test locations. Identify local paths and external services. Mark every unverified claim. Record architectural decisions in DECISIONS.md.
