# SOAP Rubric Spec (from student template "SOAP Format updated 10-2026")

Source: student SOAP template shared by Sebastian, 2026-12-03.
Code: PurpleFishStudios/MA-Desk-Assistant, branch `main`, commit `a35088b` ("chat vitals", pushed 2026-12-03 21:32).

## Handoff (2026-12-03, 21:35) — read this first
All work from 2026-12-03 is in `main` at `a35088b`. The 11 Swift files in that commit were compared byte-for-byte with the delivered versions and match.
Confirmed working by Sebastian (built and run): ROS/exam library; "check my note" rubric + AI; S/O/A/P PDF; new note fields (visit type, PMH, family, social, vitals + BMI, diagnostics); ICD auto-attach fix; Home recall; clean chat drafts; vitals from chat; visit-type guess from chat.
Pushed but not yet confirmed by Sebastian: last `PracticeNoteChatDraft.swift` change — strips leading age/sex from the complaint ("60 year old male f/u diabetes" → "F/u diabetes"), "presents for" wording for visit reasons, request-only visits ("here for annual physical") fill chief complaint and title, vitals removed from request text.
Commit also includes `project.pbxproj` (new files added to target), a user `xcschememanagement.plist` change, and a copy of this spec as `soap-rubric-spec.md` at repo root.
Next candidate tasks: confirm the complaint fix; "Cervical lymphadenopathy" trigger also matching other node sites; Home hint line saying "Nothing is open" while a case is open; consider adding `xcuserdata/` to `.gitignore`.

## 1. Visit type drives the rules
- **Episodic (acute)**: focused PE, working dx + ≥2 differentials, OPQRST in HPI.
- **Well visit**: comprehensive PE, no differentials, life-stage education + anticipatory guidance. Problem found → "well visit with abnormal findings".
- **Chronic follow-up**: each chronic condition + ICD-10 + status. Not the acute format.
Rubric: visit type not chosen → MISSING, and episodic rules apply. Chat guesses: well cues ("annual physical", "checkup"…) → Well; "f/u", "follow up", "refill", "recheck", "chronic" → Chronic; otherwise Episodic.

## 2. Section order for the note and PDF
Subjective: CC; HPI; Past Medical History (conditions with year, meds with dose/adherence, allergies with reactions, surgical with dates, hospital/ER past 12 mo, immunizations with dates); Family history (3 generations, named); Social (always alcohol, tobacco/vape, drugs; others as relevant); ROS (≥13 systems).
Objective: Vital signs (BP, HR, RR, Temp °F, SpO2, Ht in, Wt lb, BMI calculated; head circ 0–24 mo); PE (General, Respiratory, CV, Psych always; 2–3 findings per system); Diagnostic results.
Assessment by visit type. Plan per problem: meds (dose/frequency/duration), diagnostics, non-drug, referrals, specific education, exact follow-up + return precautions.
PDF: omit unused headings; no instructions in the final note.

## 3. ROS systems — app has 14 (Endocrine added). "Skin" = Integumentary.
## 4. PE systems — app has Vascular, Chest/Breast (no normal breast findings), GU (CVA/suprapubic only), Lymphatic, plus Vital Signs fields and Diagnostic Results.

## 5. Rubric checks (`PracticeNoteRubric.swift`, mostly keyword based)
Visit type set; CC ≤ 8 words; HPI length + OPQRST (episodic only); past history keywords; family history field; social alcohol/tobacco/drugs; ROS ≥13 systems, 2–3 per system, positives addressed in HPI; vitals fields complete (else typed-vitals or missing); PE required systems + 2–3 per system; ICD-10 attached; differentials (episodic) / chronic status (chronic) / not needed (well); citations; follow-up with time; return precautions; education; anticipatory guidance (well); medication dose+frequency+duration; phrase flags ("up to date", "education was given", vague follow-up, "grandparents"/"kids"); app draft text left in note.

## 6. AI response rules (local model)
Gets the note (new fields capped at 400 chars) + up to 8 rubric gap lines. Starts from MISSING then REVIEW; suggests questions to ask the fictional patient; rule-in/out questions for differentials; never invents citations, ICD-10 codes, doses, findings, or patient answers; keeps the safety line.

## 7. ICD-10 auto-attach
Attach only when every meaningful word of the term appears in the code description (filler words ignored, one-letter typos allowed). Otherwise nothing is attached and the student looks it up and attaches by exact code.

## 8. Chat note drafts
No app instructions in note text. HPI = demographic + "presents with/for" + complaint; stated history → PMH; vitals parsed (BP, HR, RR, temp with °C→°F, SpO2, height ft/in or cm, weight lb/kg) into Vital Signs and removed from complaint/exam/request text; Assessment empty; Plan = CPT draft block (skipped by PDF and rubric).

## 9. Migration note
`PracticeCase` has no versioned schema; new properties use defaults (same pattern as `planNote`, `cptDraftData`) for SwiftData lightweight migration. Test with fictional cases; do not reset the store as troubleshooting.
