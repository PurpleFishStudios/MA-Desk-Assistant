//
//  PracticeNoteRubric.swift
//  MADeskAssistant
//
//  Checks a fictional practice note against the student SOAP template
//  (project doc: claude/soap-rubric-spec.md). App code runs every check,
//  so the result is the same each time. The on-device model only explains
//  the result; it never decides it.
//
//  Most checks look for keywords, so they can miss text written another way.
//  This is a writing checklist for practice notes, not a clinical review.
//

import Foundation

enum PracticeRubricStatus: Int, Comparable {
    case missing = 0
    case review = 1
    case notChecked = 2
    case met = 3

    static func < (lhs: PracticeRubricStatus, rhs: PracticeRubricStatus) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

struct PracticeRubricItem: Identifiable, Equatable {
    let id: String
    let section: String
    let status: PracticeRubricStatus
    let message: String
}

/// Plain copy of the note fields the checks read. Keeps the checks free of
/// SwiftData so they can be tested with fictional text.
struct PracticeNoteRubricInput: Equatable {
    var title: String
    var reasonForVisit: String
    var hpi: String
    var ros: String
    var pe: String
    var assessment: String
    var plan: String
    var icdCodes: [String]
    var visitType: PracticeVisitType
    var pastHistory: String
    var familyHistory: String
    var socialHistory: String
    var vitals: PracticeVitals
    var diagnosticResults: String

    init(
        title: String = "",
        reasonForVisit: String = "",
        hpi: String = "",
        ros: String = "",
        pe: String = "",
        assessment: String = "",
        plan: String = "",
        icdCodes: [String] = [],
        visitType: PracticeVisitType = .notSet,
        pastHistory: String = "",
        familyHistory: String = "",
        socialHistory: String = "",
        vitals: PracticeVitals = .empty,
        diagnosticResults: String = ""
    ) {
        self.title = title
        self.reasonForVisit = reasonForVisit
        self.hpi = hpi
        self.ros = ros
        self.pe = pe
        self.assessment = assessment
        self.plan = plan
        self.icdCodes = icdCodes
        self.visitType = visitType
        self.pastHistory = pastHistory
        self.familyHistory = familyHistory
        self.socialHistory = socialHistory
        self.vitals = vitals
        self.diagnosticResults = diagnosticResults
    }

    init(case item: PracticeCase) {
        self.init(
            title: item.title,
            reasonForVisit: item.reasonForVisit,
            hpi: item.hpi,
            ros: item.ros,
            pe: item.pe,
            assessment: item.assessment,
            plan: item.plan,
            icdCodes: item.codeReferences.map(\.code),
            visitType: PracticeVisitType(stored: item.visitType),
            pastHistory: item.pastHistory,
            familyHistory: item.familyHistory,
            socialHistory: item.socialHistory,
            vitals: PracticeVitalsStore.load(item.vitalsData),
            diagnosticResults: item.diagnosticResults
        )
    }
}

enum PracticeNoteRubric {
    static let rosMinimumSystems = 13
    /// Exam systems the template requires for every patient (vitals are checked separately).
    static let requiredExamSystems = ["General", "Lungs", "Cardiovascular", "Psychiatric"]
    /// How many gaps the on-device model sees, so the prompt stays small.
    static let aiItemLimit = 8

    // MARK: - Commands

    private static let checkCommands: Set<String> = [
        "check my note", "check the note", "check this note", "check note",
        "check my soap note", "check my soap", "check the soap note",
        "check my note against the template", "check against the template",
        "template check", "rubric check", "run rubric check", "run the rubric",
        "grade my note", "grade this note",
        "what's missing", "whats missing", "what is missing",
        "what am i missing", "what's missing from my note", "whats missing from my note",
        "what is missing from my note", "what's missing in my note", "what is missing in my note",
        "what's missing from the note", "what is missing from the note"
    ]

    /// True for short requests such as "check my note" or "what's missing?".
    static func isCheckCommand(_ input: String) -> Bool {
        var text = input.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        for lead in ["hey ", "ok ", "okay ", "please ", "can you ", "could you "] where text.hasPrefix(lead) {
            text.removeFirst(lead.count)
        }
        text = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return checkCommands.contains(text)
    }

    // MARK: - Output

    /// Full report shown on Home for "check my note".
    static func report(for item: PracticeCase) -> String {
        report(for: PracticeNoteRubricInput(case: item))
    }

    static func report(for note: PracticeNoteRubricInput) -> String {
        let results = evaluate(note)
        let missing = results.filter { $0.status == .missing }
        let review = results.filter { $0.status == .review }
        let notChecked = results.filter { $0.status == .notChecked }
        let met = results.filter { $0.status == .met }
        let title = note.title.trimmingCharacters(in: .whitespacesAndNewlines)

        var lines = [
            "Template check for “\(title.isEmpty ? "this note" : title)”: \(missing.count) missing, \(review.count) to review."
        ]
        if !missing.isEmpty {
            lines.append("")
            lines.append("Missing")
            lines += missing.map { "• \($0.section): \($0.message)" }
        }
        if !review.isEmpty {
            lines.append("")
            lines.append("To review")
            lines += review.map { "• \($0.section): \($0.message)" }
        }
        if !notChecked.isEmpty {
            lines.append("")
            lines.append("Not checked")
            lines += notChecked.map { "• \($0.section): \($0.message)" }
        }
        if !met.isEmpty {
            lines.append("")
            lines.append("Looks done")
            lines += met.map { "• \($0.message)" }
        }
        lines.append("")
        lines.append("Most checks look for keywords, so they can miss things written another way. This compares the writing with the student template. It is not a clinical review. The note was not changed.")
        return lines.joined(separator: "\n")
    }

    /// Short list of gaps for the on-device model's prompt, most important first.
    static func aiSummary(for item: PracticeCase) -> String {
        aiSummary(for: PracticeNoteRubricInput(case: item))
    }

    static func aiSummary(for note: PracticeNoteRubricInput) -> String {
        let gaps = evaluate(note)
            .enumerated()
            .filter { $0.element.status != .met }
            .sorted { ($0.element.status, $0.offset) < ($1.element.status, $1.offset) }
            .map { $0.element }
        guard !gaps.isEmpty else {
            return "The app's checks found no gaps."
        }
        let shown = gaps.prefix(aiItemLimit).map { gap -> String in
            let tag: String
            switch gap.status {
            case .missing: tag = "MISSING"
            case .review: tag = "REVIEW"
            case .notChecked: tag = "NOT CHECKED"
            case .met: tag = "DONE"
            }
            return "\(tag) \(gap.section): \(gap.message)"
        }
        let more = gaps.count > aiItemLimit ? "\n(\(gaps.count - aiItemLimit) more. Say “check my note” for the full list.)" : ""
        return shown.joined(separator: "\n") + more
    }

    // MARK: - Checks

    static func evaluate(_ note: PracticeNoteRubricInput) -> [PracticeRubricItem] {
        let plan = planWithoutCPTBlock(note.plan)
        let allText = [
            note.reasonForVisit,
            note.hpi,
            note.pastHistory,
            note.familyHistory,
            note.socialHistory,
            note.vitals.summary,
            note.diagnosticResults,
            PracticeTemplateStore.exportText(from: note.ros),
            PracticeTemplateStore.exportText(from: note.pe),
            note.assessment,
            plan
        ].joined(separator: "\n")

        var results: [PracticeRubricItem] = []
        results += visitTypeCheck(note.visitType)
        results += chiefComplaint(note.reasonForVisit)
        results += presentIllness(note.hpi, visitType: note.visitType)
        results += history(allText, familyHistory: note.familyHistory)
        results += reviewOfSystems(note.ros, hpi: note.hpi)
        results += exam(note.pe, hpi: note.hpi, vitals: note.vitals)
        results += assessment(note.assessment, plan: plan, icdCodes: note.icdCodes, visitType: note.visitType)
        results += planChecks(plan, visitType: note.visitType)
        results += phraseFlags(allText)
        results += draftText(note, plan: plan)
        return results
    }

    private static func visitTypeCheck(_ type: PracticeVisitType) -> [PracticeRubricItem] {
        if type == .notSet {
            return [item("visit", "Visit type", .missing, "Choose a visit type: episodic, well, or chronic follow-up. The template grades each one differently. Until then, the episodic rules are used.")]
        }
        return [item("visit", "Visit type", .met, "Visit type: \(type.title).")]
    }

    private static func chiefComplaint(_ text: String) -> [PracticeRubricItem] {
        let complaint = clean(text)
        if complaint.isEmpty || has(complaint, #"^not stated"#) {
            return [item("cc", "Chief complaint", .missing, "Chief complaint is empty. Add a few words, such as “cough for 5 days”.")]
        }
        let words = complaint.split(whereSeparator: \.isWhitespace).count
        if words > 8 {
            return [item("cc", "Chief complaint", .review, "Chief complaint is \(words) words. The template wants only a few words; move the details into the HPI.")]
        }
        return [item("cc", "Chief complaint", .met, "Chief complaint is short.")]
    }

    private static func presentIllness(_ text: String, visitType: PracticeVisitType) -> [PracticeRubricItem] {
        let story = clean(text)
        guard !story.isEmpty else {
            return [item("hpi", "HPI", .missing, "HPI is empty. Tell the story of the chief complaint in a paragraph.")]
        }
        var results: [PracticeRubricItem] = []
        let words = story.split(whereSeparator: \.isWhitespace).count
        if words < 40 {
            results.append(item("hpi.length", "HPI", .review, "HPI is \(words) words. The template expects a paragraph that tells the story."))
        }
        let elements: [(name: String, pattern: String)] = [
            ("onset", #"\b(start(ed|s)?|began|begun|onset|since|ago)\b"#),
            ("what makes it better or worse", #"\b(better|worse|reliev|aggravat|alleviat|tried|helps?\b|improv)"#),
            ("quality", #"\b(sharp|dull|ach(e|es|ing|y)|burning|throbbing|stabbing|cramp|pressure|productive|dry|describe[sd]?|quality)\b"#),
            ("region or radiation", #"\b(radiat|located|location|left|right|bilateral|lower|upper|region|spread)"#),
            ("severity", #"(\b\d{1,2}\s*/\s*10\b|out of 10|\bseverity\b|\bmild\b|\bmoderate\b|\bsevere\b)"#),
            ("timing", #"\b(constant|intermittent|comes and goes|daily|nightly|at night|morning|evening|episodes?|hours?|days?|weeks?|months?)\b"#)
        ]
        guard visitType == .episodic || visitType == .notSet else { return results }
        let absent = elements.filter { !has(story, $0.pattern) }.map { $0.name }
        if absent.isEmpty {
            results.append(item("hpi.opqrst", "HPI", .met, "HPI mentions onset, modifying factors, quality, region, severity, and timing."))
        } else {
            results.append(item("hpi.opqrst", "HPI", .review, "HPI may not cover: \(absent.joined(separator: ", ")). Write them into the story, not as an OPQRST list."))
        }
        return results
    }

    private static func history(_ allText: String, familyHistory: String) -> [PracticeRubricItem] {
        let past: [(name: String, pattern: String)] = [
            ("past medical history", #"(\bpmh\b|past medical|history of|\bhx of\b|\bh/o\b|no known medical|denies (any )?medical)"#),
            ("medications", #"(\bmedications?\b|\bmeds\b|\btak(es|ing)\b|no current med|\botc\b|supplement|\b\d+(\.\d+)?\s*mg\b)"#),
            ("allergies and reactions", #"(allerg|\bnkda\b|\bnka\b)"#),
            ("surgical history", #"(\bsurg|\bpsh\b|ectomy\b|\bprocedures?\b)"#),
            ("immunizations with dates", #"(vaccin|immuniz|\btdap\b|influenza|flu shot|covid|\bmmr\b|\bhpv\b|hep(atitis)? b\b)"#)
        ]
        let familyPattern = #"(\bfamily\b|\bfhx?\b|\bmother\b|\bfather\b|maternal|paternal|\bsibling|\bbrother\b|\bsister\b)"#
        let social: [(name: String, pattern: String)] = [
            ("alcohol", #"(alcohol|\betoh\b|\bbeer\b|\bwine\b|liquor)"#),
            ("tobacco or vaping", #"(tobacco|\bsmok|\bvap(e|es|ing)\b|cigar|nicotine)"#),
            ("illicit or recreational drugs", #"(illicit|recreational|marijuana|cannabis|drug use|substance use)"#)
        ]
        var results: [PracticeRubricItem] = []
        let pastMissing = past.filter { !has(allText, $0.pattern) }.map { $0.name }
        let pastFound = past.filter { has(allText, $0.pattern) }.map { $0.name }
        if !pastMissing.isEmpty {
            results.append(item("history.past", "Past history", .missing, "Not found: \(pastMissing.joined(separator: ", ")). Add them under Past Medical History."))
        }
        if !pastFound.isEmpty {
            results.append(item("history.past.found", "Past history", .met, "Mentions \(pastFound.joined(separator: ", "))."))
        }
        if !clean(familyHistory).isEmpty || has(allText, familyPattern) {
            results.append(item("history.family", "Family history", .met, "Family history is entered."))
        } else {
            results.append(item("history.family", "Family history", .missing, "Family history is empty. Cover three generations and name each person."))
        }
        let socialMissing = social.filter { !has(allText, $0.pattern) }.map { $0.name }
        if socialMissing.isEmpty {
            results.append(item("history.social", "Social history", .met, "Mentions alcohol, tobacco or vaping, and drugs."))
        } else {
            results.append(item("history.social", "Social history", .missing, "Required for every visit but not found: \(socialMissing.joined(separator: ", "))."))
        }
        return results
    }

    private static func reviewOfSystems(_ stored: String, hpi: String) -> [PracticeRubricItem] {
        guard !clean(stored).isEmpty else {
            return [item("ros", "ROS", .missing, "ROS is empty. The template needs at least \(rosMinimumSystems) systems with 2–3 pertinent positives or negatives each.")]
        }
        guard let document = PracticeTemplateStore.decode(stored) else {
            return [item("ros", "ROS", .notChecked, "ROS is typed text, so systems could not be counted. Use the ROS buttons to get a count.")]
        }
        let selected = selectedFindings(document, kind: .ros)
        let allSystems = PracticeTemplateLibrary.systems(.ros)
        let covered = Set(selected.map { $0.finding.system })
        let needed = min(rosMinimumSystems, allSystems.count)
        var results: [PracticeRubricItem] = []

        if covered.count < needed {
            let notCovered = allSystems.filter { !covered.contains($0) }
            results.append(item("ros.count", "ROS", .missing, "Covers \(covered.count) of \(allSystems.count) systems; at least \(needed) are needed. Not covered: \(notCovered.joined(separator: ", "))."))
        } else {
            results.append(item("ros.count", "ROS", .met, "ROS covers \(covered.count) systems."))
        }

        let thin = allSystems.filter { system in
            selected.filter { $0.finding.system == system }.count == 1
        }
        if !thin.isEmpty {
            results.append(item("ros.depth", "ROS", .review, "Only 1 item in: \(thin.joined(separator: ", ")). Aim for 2–3 per system."))
        }

        let unaddressed = selected.filter { pair in
            !pair.finding.isNormal
                && clean(pair.selection.detail).isEmpty
                && !mentioned(pair.finding, in: hpi)
        }.map { $0.finding.label }
        if !unaddressed.isEmpty {
            results.append(item("ros.positives", "ROS", .review, "Positive symptoms not addressed in the HPI: \(unaddressed.joined(separator: ", ")). Address each one in the HPI, or add a detail to its button."))
        }
        return results
    }

    private static func exam(_ stored: String, hpi: String, vitals: PracticeVitals) -> [PracticeRubricItem] {
        var results: [PracticeRubricItem] = []
        let examText = PracticeTemplateStore.exportText(from: stored)
        let vitalsPattern = #"(\b\d{2,3}\s*/\s*\d{2,3}\b|\bbp\b|blood pressure|vital signs|\bvitals\b|\bspo2\b|o2 sat|\btemp(erature)?\b|\bbmi\b)"#
        if !vitals.isEmpty {
            let absent = vitals.missingRequired
            if absent.isEmpty {
                results.append(item("pe.vitals", "Vital signs", .met, "Vital signs are entered, with BMI calculated."))
            } else {
                results.append(item("pe.vitals", "Vital signs", .review, "Still empty: \(absent.joined(separator: ", ")). BMI needs both height and weight."))
            }
        } else if has(examText + "\n" + hpi, vitalsPattern) {
            results.append(item("pe.vitals", "Vital signs", .review, "Vital signs are typed in the text. Move them into the Vital Signs fields so BMI is calculated."))
        } else {
            results.append(item("pe.vitals", "Vital signs", .missing, "Vital signs are required for every patient. Enter them in the Vital Signs fields, including height and weight for BMI."))
        }

        guard !clean(stored).isEmpty else {
            results.append(item("pe", "Exam", .missing, "Physical exam is empty. General, Respiratory, Cardiovascular, and Psychiatric are required for every patient, with 2–3 findings each."))
            return results
        }
        guard let document = PracticeTemplateStore.decode(stored) else {
            results.append(item("pe", "Exam", .notChecked, "Exam is typed text, so systems could not be counted. Use the exam buttons to get a count."))
            return results
        }
        let selected = selectedFindings(document, kind: .pe)
        let covered = Set(selected.map { $0.finding.system })
        let absentRequired = requiredExamSystems.filter { !covered.contains($0) }
        if absentRequired.isEmpty {
            results.append(item("pe.required", "Exam", .met, "Exam includes General, Respiratory, Cardiovascular, and Psychiatric."))
        } else {
            results.append(item("pe.required", "Exam", .missing, "Required systems missing: \(absentRequired.map(displayName).joined(separator: ", "))."))
        }
        let thin = PracticeTemplateLibrary.systems(.pe).filter { system in
            selected.filter { $0.finding.system == system }.count == 1
        }
        if !thin.isEmpty {
            results.append(item("pe.depth", "Exam", .review, "Only 1 finding in: \(thin.map(displayName).joined(separator: ", ")). The template wants 2–3 per system."))
        }
        return results
    }

    private static func assessment(
        _ text: String,
        plan: String,
        icdCodes: [String],
        visitType: PracticeVisitType
    ) -> [PracticeRubricItem] {
        var results: [PracticeRubricItem] = []
        if clean(text).isEmpty {
            results.append(item("assessment", "Assessment", .missing, "Assessment is empty. Give the working diagnosis with rationale."))
        }
        if icdCodes.isEmpty {
            results.append(item("assessment.icd", "Assessment", .missing, "No ICD-10-CM code is attached for the working diagnosis."))
        } else {
            results.append(item("assessment.icd", "Assessment", .met, "ICD-10-CM attached: \(icdCodes.joined(separator: ", "))."))
        }
        switch visitType {
        case .well:
            results.append(item("assessment.ddx", "Assessment", .met, "Well visit: differential diagnoses are not needed. If a problem was found, code it as a well visit with abnormal findings."))
        case .chronic:
            if has(text, #"(\bstable\b|controlled|uncontrolled|improv|worsen|unchanged|at goal|not at goal|well managed|poorly managed)"#) {
                results.append(item("assessment.chronic", "Assessment", .met, "Chronic conditions include a status."))
            } else {
                results.append(item("assessment.chronic", "Assessment", .review, "For each chronic condition addressed today, give its ICD-10 code and current status, such as controlled or not at goal. Do not use the acute differential format."))
            }
        case .episodic, .notSet:
            if has(text, #"(differential|\bddx\b|rule[sd]? out|\br/o\b)"#) {
                results.append(item("assessment.ddx", "Assessment", .met, "Differential diagnoses are mentioned."))
            } else {
                results.append(item("assessment.ddx", "Assessment", .missing, "No differential diagnoses found. Episodic visits need at least 2, each with rationale and why it was ruled out, without ICD codes."))
            }
        }
        if has(text + "\n" + plan, #"(\([^)]*\b(19|20)\d{2}[a-z]?\b[^)]*\)|\bet al\b|\bdoi:|https?://)"#) {
            results.append(item("citations", "Assessment and plan", .met, "In-text citations found."))
        } else {
            results.append(item("citations", "Assessment and plan", .missing, "No in-text citations found. The template wants evidence-based rationale with citations from your sources. The assistant will not make citations up."))
        }
        return results
    }

    private static func planChecks(_ plan: String, visitType: PracticeVisitType) -> [PracticeRubricItem] {
        guard !clean(plan).isEmpty else {
            return [item("plan", "Plan", .missing, "Plan is empty. Cover medications, tests, non-drug care, referrals, education, and follow-up for each problem.")]
        }
        var results: [PracticeRubricItem] = []

        let followUp = has(plan, #"(follow[- ]?up|\bf/u\b|return to (the )?(clinic|office)|recheck|re-?evaluat|\brtc\b)"#)
        let interval = has(plan, #"(\b\d+\s*(-|to)?\s*\d*\s*(days?|weeks?|wks?|months?|mos?|hours?|hrs?)\b|\btomorrow\b|\bnext week\b|\bin (one|two|three|four|six) (days?|weeks?|months?)\b)"#)
        if followUp && interval {
            results.append(item("plan.followup", "Plan", .met, "Follow-up includes a time."))
        } else if followUp {
            results.append(item("plan.followup", "Plan", .review, "Follow-up has no exact time. Say when (for example, in 2 weeks) and with whom."))
        } else {
            results.append(item("plan.followup", "Plan", .missing, "No follow-up found. Say exactly when, with whom, and why."))
        }

        if has(plan, #"(return (sooner|if|to (the )?(er|ed|clinic) if)|seek (care|medical|immediate|urgent|emergency)|emergency|\ber\b|urgent care|\b911\b|red flags?|worsen)"#) {
            results.append(item("plan.precautions", "Plan", .met, "Return precautions are included."))
        } else {
            results.append(item("plan.precautions", "Plan", .missing, "No return precautions found. Say when and where to seek urgent care."))
        }

        if has(plan, #"(educat|counsel|instruct|discussed|advised|explained|handout)"#) {
            results.append(item("plan.education", "Plan", .met, "Patient education is mentioned."))
        } else {
            results.append(item("plan.education", "Plan", .missing, "No patient education found. Say exactly what was taught."))
        }

        if visitType == .well {
            if has(plan, #"(anticipatory|guidance|screening|immuniz|vaccin|next year|coming year)"#) {
                results.append(item("plan.anticipatory", "Plan", .met, "Anticipatory guidance is mentioned."))
            } else {
                results.append(item("plan.anticipatory", "Plan", .missing, "Well visits need life-stage education and anticipatory guidance for the coming year: development, screenings, and vaccines due."))
            }
        }

        if has(plan, #"\b\d+(\.\d+)?\s*(mg|mcg|g|ml|units?)\b"#) {
            let frequency = has(plan, #"(\bdaily\b|\bbid\b|\btid\b|\bqid\b|\bq\s?\d+\s?h|\bevery\b|\bonce\b|\btwice\b|\bnightly\b|\bprn\b|times a day|per day)"#)
            let duration = has(plan, #"(\bfor\s+\d+\s*(days?|weeks?|months?)|\bx\s*\d+\s*(days?|weeks?|d)\b|\b\d+[- ]day course\b|\buntil\b)"#)
            if frequency && duration {
                results.append(item("plan.medication", "Plan", .met, "Medication has dose, frequency, and duration."))
            } else {
                let absent = [frequency ? nil : "frequency", duration ? nil : "duration"].compactMap { $0 }
                results.append(item("plan.medication", "Plan", .review, "A medication dose was found, but no clear \(absent.joined(separator: " or ")). Include dose, frequency, and duration."))
            }
        }
        return results
    }

    private static func phraseFlags(_ allText: String) -> [PracticeRubricItem] {
        var results: [PracticeRubricItem] = []
        if has(allText, #"(up to date|up-to-date|\butd\b)"#) {
            results.append(item("flag.utd", "Immunizations", .review, "“Up to date” is not accepted. List each vaccine with its date."))
        }
        if has(allText, #"(education (was |has been )?(given|provided|done|completed)|\b(patient|pt) (was )?educated(?!\s+(on|about|regarding)))"#) {
            results.append(item("flag.education", "Plan", .review, "Avoid “education was given.” Say exactly what was taught."))
        }
        if has(allText, #"(follow[- ]?up with (the |your )?(provider|pcp|doctor)|as scheduled|\bf/u prn\b|follow[- ]?up (as needed|prn))"#) {
            results.append(item("flag.followup", "Plan", .review, "Vague follow-up wording found. You are the provider: say exactly when to return."))
        }
        if has(allText, #"\b(grandparents|kids)\b"#) {
            results.append(item("flag.family", "Family history", .review, "Name each person, such as maternal grandmother, instead of “grandparents” or “kids”."))
        }
        return results
    }

    private static func draftText(_ note: PracticeNoteRubricInput, plan: String) -> [PracticeRubricItem] {
        let markers = [
            "draft for practice editing", "draft from chat", "this is not a diagnosis",
            "this is not a treatment plan", "keep only facts that belong",
            "write the assessment you would submit", "not stated", "chat summary:",
            "request stated in chat"
        ]
        let fields: [(String, String)] = [
            ("Chief complaint", note.reasonForVisit),
            ("HPI", note.hpi),
            ("Assessment", note.assessment),
            ("Plan", plan)
        ]
        let withDraft = fields.filter { field in
            let lowered = field.1.lowercased()
            return markers.contains { lowered.contains($0) }
        }.map { $0.0 }
        guard !withDraft.isEmpty else { return [] }
        return [item("draft", "Whole note", .review, "App draft text is still in: \(withDraft.joined(separator: ", ")). The template says not to include instructions; replace it with your own writing.")]
    }

    // MARK: - Helpers

    private static func item(
        _ id: String,
        _ section: String,
        _ status: PracticeRubricStatus,
        _ message: String
    ) -> PracticeRubricItem {
        PracticeRubricItem(id: id, section: section, status: status, message: message)
    }

    private static func clean(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func has(_ text: String, _ pattern: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func mentioned(_ finding: PracticeFinding, in text: String) -> Bool {
        let lowered = text.lowercased()
        return ([finding.label] + finding.triggers).contains { phrase in
            let needle = phrase.lowercased()
            return needle.count >= 3 && lowered.contains(needle)
        }
    }

    private static func selectedFindings(
        _ document: PracticeTemplateDocument,
        kind: PracticeTemplateKind
    ) -> [(finding: PracticeFinding, selection: PracticeSelection)] {
        document.selections.compactMap { selection in
            guard let finding = PracticeTemplateLibrary.finding(id: selection.id), finding.kind == kind else {
                return nil
            }
            return (finding: finding, selection: selection)
        }
    }

    /// The app adds a CPT draft block to the plan. CPT codes are listed on
    /// their own, so the block is left out of plan checks and the PDF plan.
    static func planWithoutCPTBlock(_ plan: String) -> String {
        guard let start = plan.range(of: CPTDraftText.header),
              let end = plan.range(of: CPTDraftText.footer),
              start.lowerBound <= end.lowerBound else {
            return plan
        }
        var copy = plan
        copy.removeSubrange(start.lowerBound..<end.upperBound)
        return copy.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Template wording for exam systems whose button label differs.
    static func displayName(_ system: String) -> String {
        system == "Lungs" ? "Respiratory" : system
    }
}
