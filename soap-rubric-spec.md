# SOAP Rubric Spec (from student template "SOAP Format updated 10-2026")

Source: student SOAP template shared by Sebastian, 2026-12-03.
Code reviewed: PurpleFishStudios/MA-Desk-Assistant, branch `main`, commit `30393e9`.

## Handoff (2026-12-03, 19:25) — read this first
Confirmed working by Sebastian: steps 1–3 (library, "check my note" rubric + AI, S/O/A/P PDF).
Delivered but NOT BUILT (build all together, one batch):
- Step 4 — new note fields: `PracticeVitals.swift` (NEW), `PracticeCasesView.swift`, `PracticeNoteRubric.swift`, `PracticeNotePDFExporter.swift`, `ContentView.swift`.
- ICD auto-attach fix: `HomeICDLookup.swift` (attach only when all meaningful words match; filler words like "with" ignored; one-letter typos allowed).
- Home recall of new fields + ROS/PE readable-text fix: `HomeCaseConversation.swift`.
- Chat "start a note" copies stated history to Past Medical History: `HomePracticeNoteController.swift`.
First check after building: existing cases still open with their data (step 4 changes the saved model). If not, get the first Xcode/runtime error; do not reset the store.
Nothing committed or pushed.
Next candidate tasks (after build confirmation): visit-type cues from chat; vitals from chat ("BP 120/80"); remove app draft text from new chat notes; "Cervical lymphadenopathy" trigger also matching other node sites; Home hint line saying "Nothing is open" while a case is open.

## 1. Visit type drives the rules
- **Episodic (acute)**: focused PE, working dx + ≥2 differentials, OPQRST in HPI.
- **Well visit**: comprehensive PE, no differentials, life-stage education + anticipatory guidance. Problem found → "well visit with abnormal findings".
- **Chronic follow-up**: each chronic condition + ICD-10 + status. Not the acute format.
Rubric: visit type not chosen → MISSING, and episodic rules apply.

## 2. Section order for the note and PDF
Subjective: CC; HPI; Past Medical History (conditions with year, meds with dose/adherence, allergies with reactions, surgical with dates, hospital/ER past 12 mo, immunizations with dates); Family history (3 generations, named); Social (always alcohol, tobacco/vape, drugs; others as relevant); ROS (≥13 systems).
Objective: Vital signs (BP, HR, RR, Temp °F, SpO2, Ht in, Wt lb, BMI calculated; head circ 0–24 mo); PE (General, Respiratory, CV, Psych always; 2–3 findings per system); Diagnostic results.
Assessment by visit type. Plan per problem: meds (dose/frequency/duration), diagnostics, non-drug, referrals, specific education, exact follow-up + return precautions.
PDF: omit unused headings; no instructions in the final note.

## 3. ROS systems — app has 14 (Endocrine added). "Skin" = Integumentary.
## 4. PE systems — app now has Vascular, Chest/Breast (no normal breast findings), GU (CVA/suprapubic only), Lymphatic, plus Vital Signs fields and Diagnostic Results.

## 5. Rubric checks (`PracticeNoteRubric.swift`, mostly keyword based)
Visit type set; CC ≤ 8 words; HPI length + OPQRST (episodic only); past history keywords; family history field; social alcohol/tobacco/drugs; ROS ≥13 systems, 2–3 per system, positives addressed in HPI; vitals fields complete (else typed-vitals or missing); PE required systems + 2–3 per system; ICD-10 attached; differentials (episodic) / chronic status (chronic) / not needed (well); citations; follow-up with time; return precautions; education; anticipatory guidance (well); medication dose+frequency+duration; phrase flags ("up to date", "education was given", vague follow-up, "grandparents"/"kids"); app draft text left in note.

## 6. AI response rules (local model)
Gets the note (new fields capped at 400 chars) + up to 8 rubric gap lines. Starts from MISSING then REVIEW; suggests questions to ask the fictional patient; rule-in/out questions for differentials; never invents citations, ICD-10 codes, doses, findings, or patient answers; keeps the safety line.

## 7. Migration note
`PracticeCase` has no versioned schema; new properties use defaults (same pattern as `planNote`, `cptDraftData`) for SwiftData lightweight migration. Test with fictional cases; do not reset the store as troubleshooting.
