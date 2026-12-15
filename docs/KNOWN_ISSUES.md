# Known issues
These entries reflect previously reported project context, not a fresh reproduction.

| ID | Issue | Status | Acceptance criteria |
|---|---|---|---|
| ICD-001 | Child-code navigation issue | Reported; reproduce before fixing | Correct child navigation without search regressions |
| ICD-002 | External relative ICD10CM dependency | Previously reported; current migration status unverified | Clean checkout resolves approved pinned dependency and complete database |

ICD-001 is out of scope for the dependency migration. Do not publish ICD10CM until redistribution rights and repository contents are reviewed and approved.

## New issue template
- ID / title / severity / status:
- Observed commit and platform:
- Reproduction steps (synthetic data):
- Expected vs actual behavior:
- Evidence and suspected cause (distinguish hypothesis):
- Acceptance criteria and regression test:
- Resolution commit and verification:

## ENG-001 findings superseding initial status

| ID | Evidence | Next proof |
|---|---|---|
| ICD-002 | Confirmed external relative package path. Manifest and SQLite header present locally. | Verify an authorized clean checkout, resource version and content after a separately approved portability decision. |
| ICD-003 | HomeICDLookup.meaningfulWords drops tokens shorter than four characters. describes permits substring matches. | Test “ear pain” against unrelated pain descriptions and “ache” against “headache”. Incorrect attachment remains unconfirmed. |
| TEST-001 | One application target. The manual simulator workflow omits the standalone harness. | Run synthetic rules on every change independently of the database. |
| PROFILE-001 | Profile guards exist. The harness does not exercise delayed results or store isolation. | Complete an A → B switch while an A request is pending and check both histories. |
| DOC-003 | notes.md describes FHIRStore and FHIRModels absent from current app dependencies. | Treat it and the older voice instructions as historical references. |

## Reports awaiting reproduction
ICD-001 remains open. Also check general questions with a blank note open, repeated safety footers and Face Lab CPU with Reduce Motion enabled. Preserve the original reports in the [feature map](../FEATURE_MAP.md). No clinical or performance failure was reproduced by ENG-001.
