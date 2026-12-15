# Clinical safety and privacy
This document specifies design requirements, not a claim of regulatory compliance or clinical validation.

- Use synthetic fixtures only for development, screenshots, logs and test artifacts. Never commit patient identifiers or credentials.
- AI output is a draft requiring human review. Never fabricate symptoms, exam findings, diagnoses, medications, procedures or patient statements. Preserve uncertainty, negation, laterality and chronology.
- Keep source facts distinct from generated suggestions. Do not silently turn suggestions into documented findings or final orders.
- Validate ICD-10 data version and code completeness; distinguish reference lookup from a confirmed clinical diagnosis or billing decision.
- Scope storage, caches, retrieval and AI context to the active authorized profile. Test switching and cancellation of in-flight operations.
- Prefer local processing. Document any external data flow and obtain authorization before enabling it. Avoid sensitive data in diagnostics.
- Handle errors explicitly; avoid silent data loss. Review migrations, backups and recovery before changing persistence.
- Require human approval for high-risk clinical, security, data migration and AI behavior changes. Passing tests does not establish HIPAA compliance or suitability for clinical deployment.
