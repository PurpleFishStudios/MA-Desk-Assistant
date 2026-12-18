//
//  PracticeNoteChatDraft.swift
//  MADeskAssistant
//
//  Turns a chat sentence into an editable fictional practice note.
//  The ROS and physical exam are an original general-adult teaching
//  template. They are not copied from an EHR macro, and they are not
//  an observed exam or a finished clinical note.
//

import Foundation

enum PracticeNoteSection: Equatable {
    case ros
    case pe
}

struct StatedCPT: Equatable {
    var code: String
    var description: String
}

enum PracticeNoteChatAction: Equatable {
    case start(PracticeNoteNarrative)
    case removeFinding(PracticeNoteSection, String)
    case addFinding(PracticeNoteSection, String)
    case setFinding(id: String, detail: String)
    case addICD(String)
    case removeICD(String)
    case addCPT(StatedCPT)
    case removeCPT(String)
    case explainCPT
    case lookupCPT(String)
    case explainICD
}

struct PracticeNoteNarrative: Equatable {
    var ageYears: Int?
    var sex: String?
    var history: String
    var concern: String
    var request: String
    var statedExam: String
    var raw: String
    var procedures: [StatedCPT] = []
    var diagnoses: [String] = []
    var unclearCodes: [String] = []
    var holdForReview = false
    var needsCodingReview: Bool { holdForReview || !unclearCodes.isEmpty }
    var statedCPT: StatedCPT? { procedures.first }
    var requestedICD: String? { diagnoses.first }
    /// Vital signs typed in the chat, such as "BP 128/82, HR 88".
    var vitals: PracticeVitals = .empty
    /// A guess from words such as "annual physical" or "f/u". The student can change it.
    var visitType: PracticeVisitType = .notSet

    var codingTerms: [String] {
        var seen = Set<String>()
        var terms: [String] = []
        for source in [concern, history] {
            for term in Self.codingTerms(in: source) where seen.insert(term.lowercased()).inserted {
                terms.append(term)
                if terms.count == 3 { return terms }
            }
        }
        return terms
    }

    fileprivate static func codingTerms(in text: String) -> [String] {
        let pieces = text
            .replacingOccurrences(of: " and ", with: ",", options: .caseInsensitive)
            .replacingOccurrences(of: " but ", with: ",", options: .caseInsensitive)
            .split(whereSeparator: { ",;/".contains($0) })
            .map { String($0) }

        let skip: Set<String> = [
            "etc", "unspecified", "unknown", "none", "na", "n/a", "patient", "pt",
            "mild", "severe", "acute", "chronic", "left", "right", "bilateral",
            "a", "an", "the", "with", "of", "and", "or", "this", "that", "these",
            "those", "something", "anything"
        ]
        var terms: [String] = []
        for piece in pieces {
            let lowered = " \(piece.lowercased()) "
            if lowered.contains(" no ") || lowered.contains(" denies ") || lowered.contains(" without ") {
                continue
            }
            var cleaned = piece.lowercased()
            cleaned = cleaned.replacingOccurrences(
                of: #"\b(for|over|since|x)\b.*$"#,
                with: "",
                options: .regularExpression
            )
            cleaned = cleaned.replacingOccurrences(
                of: #"\b\d+\s*(day|days|week|weeks|month|months|year|years|hour|hours)\b"#,
                with: "",
                options: .regularExpression
            )
            cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            guard cleaned.count >= 3, cleaned.count <= 40, !skip.contains(cleaned) else { continue }
            if cleaned.contains("cpt") || cleaned.contains("code") || cleaned.contains("add ") { continue }
            terms.append(cleaned)
        }
        return terms
    }
}

struct PracticeNoteFields: Equatable {
    var title: String
    var reasonForVisit: String
    var hpi: String
    var ros: String
    var pe: String
    var assessment: String
    var plan: String
}

enum PracticeNoteChatRouter {
    static let cptHelp = """
    CPT is the procedure and visit-code set used on a practice note. This assistant does not choose an E/M level.

    Office-visit families to review, not to copy as a final answer:
    • New patient: 99202–99205
    • Established patient: 99212–99215
    The level depends on new versus established status and on documented decision making or time.

    To put a code on the current fictional note, type the code yourself. Example: “Add CPT 99213 established office visit”. Remove it with “Remove CPT 99213”.
    """

    static let icdHelp = """
    ICD-10-CM is the diagnosis-code reference. A search result is not a final code.

    Ask a lookup question, for example “What is the code for cough?”
    To attach a reference to the current fictional note, say “Add ICD cough” or “Add ICD R05.9”.
    Remove one with “Remove ICD R05.9”.
    Codes that need more characters are not attached.
    """

    static func action(for input: String) -> PracticeNoteChatAction? {
        let original = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !original.isEmpty else { return nil }
        let lowered = original.lowercased()
        guard lowered.count == original.count else { return nil }
        let text = stripLead(lowered)
        let source = String(original.dropFirst(lowered.count - text.count))

        if let remainder = remainder(after: startPrefixes, in: text, source: source) {
            return .start(narrative(from: remainder))
        }
        if containsCodingRequest(source), source.range(of: visitCue, options: .regularExpression) != nil {
            return .start(narrative(from: source))
        }
        if let code = firstCapture(#"^(?:please\s+)?(?:remove|delete)\s+(?:the\s+)?cpt(?:\s+code)?\s+#?([0-9]{5})\b"#, in: text), !code.isEmpty {
            return .removeCPT(code)
        }
        if let stated = statedCPT(in: text, pattern: #"^(?:please\s+)?(?:add|attach)\s+(?:a\s+)?cpt(?:\s+code)?\s+#?([0-9]{5})(?![0-9])(?:[- ]([0-9]{2}))?(?:\s*[-—:]\s*|\s+)?(.*)$"#) {
            if containsCodingRequest(stated.description) { return .explainCPT }
            return .addCPT(stated)
        }
        if text.range(of: #"^(?:please\s+)?(?:add|attach)\s+(?:a\s+)?cpt\b"#, options: .regularExpression) != nil {
            return .explainCPT
        }
        if let code = firstCapture(
            #"^(?:please\s+)?(?:remove|delete)\s+(?:the\s+)?icd[- ]?10(?:-cm)?(?:\s+code)?\s+([a-z][0-9][0-9a-z.]*)"#,
            in: text
        ) {
            return .removeICD(code.uppercased())
        }
        if let term = firstCapture(
            #"^(?:please\s+)?(?:add|attach)\s+(?:an?\s+)?icd[- ]?10(?:-cm)?(?:\s+code)?\s*(?:for\s+)?(.+)$"#,
            in: text,
            source: source
        ) {
            let cleaned = term
                .replacingOccurrences(of: #"^([a-zA-Z])\s+(?=[0-9])"#, with: "$1", options: .regularExpression)
                .replacingOccurrences(of: #"\s+to\s+(?:the\s+)?(?:note|case|chart)$"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            if cleaned.isEmpty || ["code", "a code"].contains(cleaned.lowercased()) ||
                containsCodingRequest(cleaned) ||
                (cleaned.contains(where: { $0.isNumber }) &&
                 cleaned.range(of: #"^[A-Za-z][0-9][A-Za-z0-9](?:\.?[A-Za-z0-9]{1,4})?$"#, options: .regularExpression) == nil) {
                return .explainICD
            }
            return .addICD(cleaned)
        }
        if text.range(of: #"^(?:please\s+)?(?:add|attach)\s+(?:an?\s+)?icd[- ]?10\b"#, options: .regularExpression) != nil {
            return .explainICD
        }
        // An uncertain symptom is neither a new finding nor a request to erase one.
        if PracticeNoteTemplate.hasUncertainty(text) { return nil }
        if let edit = findingEdit(text, source: source) {
            return edit
        }
        if let term = cptLookupTerm(in: text, source: source) {
            return .lookupCPT(term)
        }
        if text.contains("cpt"), text.hasPrefix("what") || text.hasPrefix("explain") || text.contains("what is") || text.contains("what's") {
            return .explainCPT
        }
        if text.range(of: #"^what(?:'s| is| does)\s+icd[- ]?10(?:-cm)?\b"#, options: .regularExpression) != nil,
           !text.contains(" for ") {
            return .explainICD
        }
        if let plain = plainFindingEdit(in: text, source: source) {
            return plain
        }
        return nil
    }

    /// "Start a note" with no visit yet. The next message should become the note.
    static func isWaitingStart(_ input: String) -> Bool {
        if requestsNewCase(input) { return true }
        guard case .start(let narrative)? = action(for: input) else { return false }
        let raw = narrative.raw.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        return raw.isEmpty && !narrative.needsCodingReview
    }

    /// A sentence that already tells the visit, so it can open a note instead of editing one.
    static func looksLikeVisit(_ input: String) -> Bool {
        let text = " \(input.lowercased()) "
        guard input.trimmingCharacters(in: .whitespacesAndNewlines).count >= 40 else { return false }
        let cues = [
            "year old", "year-old", " y/o", " yo ", "h/o", "hx of", " c/o",
            "here for", "pt is", "patient is", "f/u", "follow up", "follow-up"
        ]
        return cues.filter { text.contains($0) }.count >= 2
    }

    static func needsOpenNote(_ action: PracticeNoteChatAction) -> Bool {
        switch action {
        case .removeFinding, .addFinding, .setFinding, .addICD, .removeICD, .addCPT, .removeCPT:
            return true
        default:
            return false
        }
    }

    private static func plainFindingEdit(in text: String, source: String) -> PracticeNoteChatAction? {
        if text.contains("?") || text.hasPrefix("what") || text.hasPrefix("why") || text.hasPrefix("how") || text.hasPrefix("when") || text.hasPrefix("who") {
            return nil
        }
        let removing = text.range(of: #"\b(remove|delete|take off|take out|scratch|drop)\b"#, options: .regularExpression) != nil
        let editing = removing || text.range(of: #"\b(add|has|have|had|having|complains|complaining|complained|reports|reporting|reported|shows|showing|noticed|c/o)\b"#, options: .regularExpression) != nil
        guard editing else { return nil }

        let preferPE = text.range(of: #"\b(exam|examination|physical|lungs)\b"#, options: .regularExpression) != nil
            && text.range(of: #"\bros\b|review of systems"#, options: .regularExpression) == nil
        guard let best = bestFinding(in: text, preferPE: preferPE) else { return nil }

        let section: PracticeNoteSection = best.finding.kind == .pe ? .pe : .ros
        if removing {
            return .removeFinding(section, best.finding.label)
        }

        let triggers = best.finding.triggers.isEmpty ? [best.finding.label] : best.finding.triggers
        let denied = !best.finding.isNormal && !PracticeNoteTemplate.isAffirmed(triggers, in: text)
        if denied, let normal = PracticeTemplateLibrary.finding(id: best.finding.id + ".normal") {
            return .setFinding(id: normal.id, detail: "")
        }
        if denied {
            return .removeFinding(section, best.finding.label)
        }
        let detailSource = source.count == text.count ? source : text
        return .setFinding(id: best.finding.id, detail: siteDetail(after: best.range, in: detailSource))
    }

    private struct FindingHit {
        var finding: PracticeFinding
        var range: Range<String.Index>
        var length: Int
    }

    private static func bestFinding(in text: String, preferPE: Bool) -> FindingHit? {
        let pool = PracticeTemplateLibrary.findings.filter { preferPE ? $0.kind == .pe : true }
        var hits: [FindingHit] = []
        for finding in pool {
            let phrases = ([finding.label] + finding.triggers).sorted { $0.count > $1.count }
            for phrase in phrases where phrase.count >= 3 {
                let pattern = "\\b\(NSRegularExpression.escapedPattern(for: phrase))\\b"
                guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                      let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)),
                      let range = Range(match.range, in: text) else { continue }
                hits.append(FindingHit(finding: finding, range: range, length: phrase.count))
                break
            }
        }
        return hits.max { $0.length < $1.length }
    }

    private static func siteDetail(after range: Range<String.Index>, in text: String) -> String {
        var rest = String(text[range.upperBound...])
        if let stop = rest.range(of: " and ") ?? rest.range(of: ".") ?? rest.range(of: ",") {
            rest = String(rest[..<stop.lowerBound])
        }
        rest = rest.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        for prefix in ["in the ", "on the ", "to the ", "in ", "on ", "at the ", "at "] where rest.hasPrefix(prefix) {
            rest = String(rest.dropFirst(prefix.count))
        }
        rest = rest.trimmingCharacters(in: .whitespacesAndNewlines)
        if rest.count < 2 || rest.count > 40 { return "" }
        return rest
    }

    static func containsCodingRequest(_ input: String) -> Bool {
        input.range(of: #"(?i)\b(?:icd(?:[- ]?10)?|cpt)\b"#, options: .regularExpression) != nil
    }

    private static let visitCue = #"(?i)\b(?:(?:patient|pt)\s+(?:has|is|reports|with)|complaining of|complains of|chief complaint|here for|present(?:s|ing) with|year[- ]old|y/o)\s+\w+"#

    private struct Dictation {
        var text = ""
        var procedures: [StatedCPT] = []
        var diagnoses: [String] = []
        var unclear: [String] = []
        var hold = false
    }

    // Consume only the labelled value. Text between two commands belongs
    // to the encounter, including words after the last code.
    private static func splitDictation(_ input: String) -> Dictation {
        let marker = #"(?i)\b(?:and\s+)?(?:please\s+)?(?:(?:add|attach|at)\s+)?(?:an?\s+)?(icd(?:[- ]?10(?:[- ]cm)?)?|cpt)\b(?:\s+code\b)?[\s:#]*"#
        guard let regex = try? NSRegularExpression(pattern: marker) else {
            return Dictation(text: input, hold: true)
        }
        let matches = regex.matches(in: input, range: NSRange(input.startIndex..., in: input))
        guard !matches.isEmpty else {
            let bare = #"(?i)^\s*(?:add\s+)?(?:[a-z]\s*[0-9][a-z0-9](?:\.?[a-z0-9]{1,4})?|[0-9]{5})[.?!]?$"#
            return Dictation(text: input, hold: input.range(of: bare, options: .regularExpression) != nil)
        }

        var result = Dictation()
        var cursor = input.startIndex
        var parts: [String] = []
        for (index, match) in matches.enumerated() {
            guard let label = Range(match.range, in: input), let kind = Range(match.range(at: 1), in: input) else {
                return Dictation(text: input, hold: true)
            }
            let before = String(input[cursor..<label.lowerBound])
            parts.append(before)
            let end = matches.dropFirst(index + 1).first.flatMap { Range($0.range, in: input)?.lowerBound } ?? input.endIndex
            let rest = input[label.upperBound..<end]
            let isCPT = input[kind].lowercased() == "cpt"
            let pattern = isCPT
                ? #"^[0-9]{5}(?:-[0-9]{2})?(?![\w-]|\.\d)"#
                : #"(?i)^[a-z]\s*[0-9][a-z0-9](?:\.?[a-z0-9]{1,4})?(?![\w-]|\.\d)"#
            if let range = rest.range(of: pattern, options: .regularExpression) {
                let code = rest[range].filter { !$0.isWhitespace }.uppercased()
                if isCPT {
                    let entry = StatedCPT(code: code, description: "")
                    if !result.procedures.contains(entry) { result.procedures.append(entry) }
                } else if !result.diagnoses.contains(code) {
                    result.diagnoses.append(code)
                }
                cursor = range.upperBound
            } else {
                // Never guess an O/zero substitution. Only discard tokens
                // clearly shaped like a code. Keep ambiguous prose editable.
                let malformed = #"(?i)^(?:[a-z]{1,2}\s*)?[0-9]+(?:\.[0-9]+)?\b"#
                cursor = rest.range(of: malformed, options: .regularExpression)?.upperBound ?? label.upperBound
                result.unclear.append(isCPT ? "CPT" : "ICD-10")
                if cursor == label.upperBound && !rest.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)).isEmpty {
                    result.hold = true
                }
            }
            let trailing = input[cursor..<end]
            // A split number may be a continuation of the code. Never file
            // the rest of its digits as part of the patient's complaint.
            if trailing.range(of: #"^\s*\.?\s*\d"#, options: .regularExpression) != nil,
               trailing.range(of: #"(?i)^\s*\.?\s*\d{1,3}[- ]+years?[- ]old\b"#, options: .regularExpression) == nil {
                result.hold = true
            }
            let ambiguous = #"(?i)^[\s,;.]*(?:(?:and|or)\s+)?(?:[0-9]{5}\b|[a-z]\s*\d[0-9a-z](?:\.?[0-9a-z]{1,4})?\b|cancel\b|scratch that\b|instead\b|do not add\b|don't add\b)"#
            if trailing.range(of: ambiguous, options: .regularExpression) != nil { result.hold = true }
            let unsafe = #"(?i)\b(?:remove|delete|without|skip|not|never|avoid|don['’]?t|what|which|should|maybe|possibly|cancel|instead|exclude|omit)\b|\b(?:no|deny|denies)\s*$"#
            if before.range(of: unsafe, options: .regularExpression) != nil { result.hold = true }
        }
        parts.append(String(input[cursor...]))
        result.text = parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .joined(separator: " ")
            .replacingOccurrences(of: #"\s+([.,;])"#, with: "$1", options: .regularExpression)
            .replacingOccurrences(of: #"[.,;]{2,}"#, with: ".", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,;")))
        if result.text.range(of: visitCue, options: .regularExpression) == nil || input.contains("?") {
            result.hold = true
        }
        return result
    }

    static func narrative(from remainder: String) -> PracticeNoteNarrative {
        let split = splitDictation(remainder.trimmingCharacters(in: .whitespacesAndNewlines))
        let original = split.text
        let lowered = original.lowercased()
        var history = ""
        var concern = ""
        var request = ""
        var statedExam = ""

        let markers = markerRanges(in: lowered)
        if markers.isEmpty {
            concern = trimClause(original)
        } else {
            // An exam marker can follow a plain-language complaint. Preserve
            // that opening clause instead of falling back to the entire exam.
            if let first = markers.first, first.kind == .exam {
                concern = trimClause(String(original[..<first.markerStart]))
            }
            for index in markers.indices {
                let start = markers[index].valueStart
                let end = index + 1 < markers.count ? markers[index + 1].markerStart : lowered.endIndex
                guard start <= end else { continue }
                let slice = trimClause(String(original[start..<end]))
                switch markers[index].kind {
                case .history: history = slice
                case .concern: concern = [concern, slice].filter { !$0.isEmpty }.joined(separator: ". ")
                case .request: request = slice
                case .exam: statedExam = slice
                }
            }
            if concern.isEmpty && history.isEmpty && request.isEmpty && statedExam.isEmpty {
                concern = trimClause(original)
            }
        }

        // Vital signs go to the Vital Signs fields, so they are taken out of
        // the complaint and exam text instead of appearing twice.
        let vitals = PracticeChatVitalsParser.extract(from: original).vitals
        concern = trimClause(PracticeChatVitalsParser.extract(from: concern).remainder)
        statedExam = trimClause(PracticeChatVitalsParser.extract(from: statedExam).remainder)
        request = trimClause(PracticeChatVitalsParser.extract(from: request).remainder)
        let cleanConcern = clinicalConcern(concern)

        return PracticeNoteNarrative(
            ageYears: age(in: lowered),
            sex: sex(in: lowered),
            history: history,
            concern: cleanConcern,
            request: request,
            statedExam: statedExam,
            raw: original,
            procedures: split.procedures,
            diagnoses: split.diagnoses,
            unclearCodes: split.unclear,
            holdForReview: split.hold,
            vitals: vitals,
            visitType: visitType(in: lowered, hasConcern: !cleanConcern.isEmpty)
        )
    }

    /// Best guess at the visit type from the chat wording. Shown to the student as a guess.
    static func visitType(in lowered: String, hasConcern: Bool) -> PracticeVisitType {
        let wellCues = [
            "annual physical", "routine physical", "sports physical", "school physical",
            "annual exam", "well visit", "well-visit", "well child", "well-child", "wellness",
            "preventive visit", "preventive exam", "check up", "checkup", "check-up"
        ]
        if wellCues.contains(where: { lowered.contains($0) }) {
            return .well
        }
        let chronicPattern = #"(\bf/u\b|follow[- ]?up|\brefill|\brecheck|\bmanagement of\b|\bchronic\b)"#
        if lowered.range(of: chronicPattern, options: .regularExpression) != nil {
            return .chronic
        }
        return hasConcern ? .episodic : .notSet
    }

    private static func clinicalConcern(_ text: String) -> String {
        var value = text
        if let command = value.range(of: #"\badd\s+cpt\b.*"#, options: [.regularExpression, .caseInsensitive]) {
            value.removeSubrange(command)
        }
        value = value.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",.;")))
        for prefix in ["he has a ", "he has ", "she has a ", "she has ", "patient has a ", "patient has ", "pt has a ", "pt has "]
        where value.lowercased().hasPrefix(prefix) {
            value = String(value.dropFirst(prefix.count))
        }
        // Age and sex are kept separately, so a leading "60 year old male" or
        // "pt is a 45 y/o woman with" is removed from the complaint.
        if let lead = value.range(of: demographicLead, options: [.regularExpression, .caseInsensitive]) {
            value.removeSubrange(lead)
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",.;")))
    }

    private static let demographicLead = #"^(?:(?:the\s+)?(?:pt|patient)\s+(?:is\s+)?)?(?:an?\s+)?\d{1,3}\s*[- ]?\s*(?:years?[- ]old|yrs?[- ]old|y/o|yo|y\.o\.)\s*(?:(?:male|female|man|woman|boy|girl)\b)?\s*(?:,\s*)?(?:(?:with|who has|w/|presenting with|presents with|here with|has)\s+)?"#

    private static let startPrefixes = [
        "start a soap note",
        "start soap note",
        "start a practice note",
        "start practice note",
        "start a new note",
        "draft a soap note",
        "draft a practice note",
        "draft a note",
        "start a note",
        "start note",
        "new soap note",
        "new practice note",
        "begin a note",
        "begin note",
        "open a practice note",
        "start a not"
    ]

    private enum MarkerKind {
        case history, concern, request, exam
    }

    private struct Marker {
        var kind: MarkerKind
        var markerStart: String.Index
        var valueStart: String.Index
    }

    private static func markerRanges(in lowered: String) -> [Marker] {
        let patterns: [(String, MarkerKind)] = [
            (#"(?<![a-z])history of\b"#, .history),
            (#"(?<![a-z])h/o\b"#, .history),
            (#"(?<![a-z])hx of\b"#, .history),
            (#"(?<![a-z])hx\b"#, .history),
            (#"(?<![a-z])pmh\b"#, .history),
            (#"(?<![a-z])(?<!not )(?<!never )present(?:s|ing) with\b"#, .concern),
            (#"(?<![a-z])complaining of\b"#, .concern),
            (#"(?<![a-z])complains of\b"#, .concern),
            (#"(?<![a-z])complaint of\b"#, .concern),
            (#"(?<![a-z])chief complaint\b"#, .concern),
            (#"(?<![a-z])c/o\b"#, .concern),
            (#"(?<![a-z])here for\b"#, .request),
            (#"(?<![a-z])would like\b"#, .request),
            (#"(?<![a-z])requesting\b"#, .request),
            (#"(?<![a-z])requests\b"#, .request),
            (#"(?<![a-z])wants\b"#, .request),
            (#"(?<![a-z])on exam\b"#, .exam),
            (#"(?<![a-z])exam shows\b"#, .exam),
            (#"(?<![a-z])physical exam\b"#, .exam),
            (#"(?<![a-z])exam:"#, .exam),
            (#"(?<![a-z])pe:"#, .exam)
        ]
        var found: [Marker] = []
        for (pattern, kind) in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern) else { continue }
            let range = NSRange(lowered.startIndex..<lowered.endIndex, in: lowered)
            regex.enumerateMatches(in: lowered, range: range) { match, _, _ in
                guard let match, let hit = Range(match.range, in: lowered) else { return }
                found.append(Marker(kind: kind, markerStart: hit.lowerBound, valueStart: hit.upperBound))
            }
        }
        found.sort { $0.markerStart < $1.markerStart }
        var kept: [Marker] = []
        var cursor = lowered.startIndex
        for marker in found where marker.markerStart >= cursor {
            kept.append(marker)
            cursor = marker.valueStart
        }
        return kept
    }

    private static func cptLookupTerm(in text: String, source: String) -> String? {
        let patterns = [
            #"^(?:what(?:'s| is)|find|search|look up)\s+(?:the\s+)?cpt(?:\s+code)?\s+(?:for\s+)?(.+)$"#,
            #"^cpt(?:\s+code)?\s+(?:for\s+)?(.+)$"#
        ]
        for pattern in patterns {
            guard let term = firstCapture(pattern, in: text, source: source) else { continue }
            let cleaned = term.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
            if cleaned.isEmpty || ["code", "a code"].contains(cleaned.lowercased()) ||
                containsCodingRequest(cleaned) ||
                (cleaned.contains(where: { $0.isNumber }) &&
                 cleaned.range(of: #"^[A-Za-z][0-9][A-Za-z0-9](?:\.?[A-Za-z0-9]{1,4})?$"#, options: .regularExpression) == nil) { return nil }
            return cleaned
        }
        return nil
    }

    private static func requestsNewCase(_ input: String) -> Bool {
        // Only a standalone request enters intake. Named cases still use lookup.
        let request = stripLead(input.lowercased()
            .replacingOccurrences(of: "’", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)))
        return ["add a note", "start a case", "start a new case", "let's start a case", "let's start a new case",
            "lets start a case", "lets start a new case"].contains(request)
    }

    private static func stripLead(_ text: String) -> String {
        var value = text
        let leads = ["hey ", "hi ", "ok ", "okay ", "please ", "can you ", "could you ", "would you "]
        var didStrip = true
        while didStrip {
            didStrip = false
            for lead in leads where value.hasPrefix(lead) {
                value.removeFirst(lead.count)
                didStrip = true
            }
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func remainder(after prefixes: [String], in text: String, source: String) -> String? {
        for prefix in prefixes where text.hasPrefix(prefix) {
            let rest = text.dropFirst(prefix.count)
            if prefix == "start a not", let next = rest.first, next.isLetter {
                continue
            }
            var slice = String(source.dropFirst(prefix.count))
            slice = slice.trimmingCharacters(in: .whitespacesAndNewlines)
            if slice.hasPrefix(",") || slice.hasPrefix(":") || slice.hasPrefix("-") {
                slice = String(slice.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
            }
            return slice
        }
        return nil
    }

    private static func findingEdit(_ text: String, source: String) -> PracticeNoteChatAction? {
        let remove = #"^(?:please\s+)?(?:remove|take out|delete|clear)\s+(.+?)\s+from\s+(?:the\s+)?(ros|review of systems|pe|physical exam|physical examination)$"#
        if let pair = phraseAndSection(remove, text: text, source: source) {
            return .removeFinding(pair.1, pair.0)
        }
        let add = #"^(?:please\s+)?(?:add|put)\s+(.+?)\s+(?:to|in|into)\s+(?:the\s+)?(ros|review of systems|pe|physical exam|physical examination)$"#
        if let pair = phraseAndSection(add, text: text, source: source) {
            return .addFinding(pair.1, pair.0)
        }
        return nil
    }

    private static func phraseAndSection(_ pattern: String, text: String, source: String) -> (String, PracticeNoteSection)? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let phraseRange = Range(match.range(at: 1), in: source),
              let sectionRange = Range(match.range(at: 2), in: text) else { return nil }
        var phrase = source[phraseRange].trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if phrase.lowercased().hasPrefix("the ") { phrase = String(phrase.dropFirst(4)) }
        guard phrase.count >= 3 else { return nil }
        let section = text[sectionRange]
        if section == "ros" || section == "review of systems" { return (phrase, .ros) }
        return (phrase, .pe)
    }

    private static func age(in text: String) -> Int? {
        guard let regex = try? NSRegularExpression(pattern: #"\b(\d{1,3})[- ]*(?:year[- ]old|years[- ]old|yo|y/o|y\.o\.)\b"#),
              let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..<text.endIndex, in: text)),
              let range = Range(match.range(at: 1), in: text),
              let years = Int(text[range]),
              (0...120).contains(years) else { return nil }
        return years
    }

    private static func sex(in text: String) -> String? {
        if text.range(of: #"\b(female|woman)\b"#, options: .regularExpression) != nil { return "female" }
        if text.range(of: #"\b(male|man)\b"#, options: .regularExpression) != nil { return "male" }
        return nil
    }

    private static func statedCPT(in text: String, pattern: String) -> StatedCPT? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let codeRange = Range(match.range(at: 1), in: text) else { return nil }
        var code = String(text[codeRange])
        if match.numberOfRanges > 2, match.range(at: 2).location != NSNotFound, let modifierRange = Range(match.range(at: 2), in: text) {
            let modifier = String(text[modifierRange])
            if !modifier.isEmpty { code += "-\(modifier)" }
        }
        let description: String
        if match.numberOfRanges > 3, match.range(at: 3).location != NSNotFound, let descriptionRange = Range(match.range(at: 3), in: text) {
            description = text[descriptionRange].trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        } else {
            description = ""
        }
        return StatedCPT(code: code, description: description)
    }

    private static func trimClause(_ text: String) -> String {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",.;:")))
        for prefix in ["and ", "with "] where value.lowercased().hasPrefix(prefix) {
            value = String(value.dropFirst(prefix.count))
        }
        for suffix in [" and", " with"] where value.lowercased().hasSuffix(suffix) {
            value = String(value.dropLast(suffix.count))
        }
        return value.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",.;:")))
    }

    private static func firstCapture(_ pattern: String, in text: String, source: String? = nil) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let captured = Range(match.range(at: 1), in: source ?? text) else { return nil }
        return String((source ?? text)[captured]).trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum PracticeNoteTemplate {
    static func make(from narrative: PracticeNoteNarrative) -> PracticeNoteFields {
        // The student template says the final note must not contain
        // instructions, so the draft holds only what the chat stated.
        // Fictional-case and "not a diagnosis" notices stay in the app UI and
        // on every PDF page footer.
        var plan = CPTDraftText.initialBlock
        for cpt in narrative.procedures {
            plan = CPTDraftText.add(cpt, to: plan).text
        }
        return PracticeNoteFields(
            title: title(for: narrative),
            reasonForVisit: capitalizedFirst(clip(narrative.concern.isEmpty ? narrative.request : narrative.concern, 180)),
            hpi: openingHPI(for: narrative),
            ros: ros(for: narrative),
            pe: pe(for: narrative),
            // Left empty: the student writes the assessment. The template
            // check lists it as missing until they do.
            assessment: "",
            plan: plan
        )
    }

    /// First sentences of the HPI, built only from what the chat stated.
    /// Stated past history is saved to Past Medical History instead.
    private static func openingHPI(for narrative: PracticeNoteNarrative) -> String {
        let trim = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,;"))
        let concern = narrative.concern.trimmingCharacters(in: trim)
        let request = narrative.request.trimmingCharacters(in: trim)
        var sentences: [String] = []
        if !concern.isEmpty {
            if let age = narrative.ageYears, concern.contains(String(age)) {
                // The concern still says who the patient is, so it is kept as written.
                sentences.append(capitalizedFirst(concern) + ".")
            } else {
                // "f/u diabetes" or "annual physical" is a reason to come in, not a symptom.
                let visitWords = #"^(?:f/u|follow[- ]?up|refill|med(?:ication)? refill|recheck|annual|routine|well|wellness|check[- ]?up|physical)\b"#
                let verb = concern.range(of: visitWords, options: [.regularExpression, .caseInsensitive]) != nil
                    ? "presents for"
                    : "presents with"
                sentences.append("\(demographicPhrase(narrative)) \(verb) \(concern).")
            }
        }
        if !request.isEmpty {
            // With no complaint, the request is the reason for the visit.
            sentences.append(concern.isEmpty
                ? "\(demographicPhrase(narrative)) presents for \(request)."
                : "Requests \(request).")
        }
        return sentences.joined(separator: " ")
    }

    static func remove(phrase: String, from section: String) -> (text: String, removed: Bool) {
        let needle = phrase.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard needle.count >= 3 else { return (section, false) }
        var removed = false
        var output: [String] = []
        for line in section.components(separatedBy: "\n") {
            if isProtectedLine(line) {
                output.append(line)
                continue
            }
            guard let colon = line.firstIndex(of: ":") else {
                if line.lowercased().contains(needle) {
                    removed = true
                } else if !line.isEmpty {
                    output.append(line)
                }
                continue
            }
            let label = String(line[..<colon]).trimmingCharacters(in: .whitespaces)
            let rest = String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
            if label.lowercased() == needle {
                removed = true
                continue
            }
            let clauses = rest.components(separatedBy: "; ")
            let kept = clauses.filter { clause in
                if clause.lowercased().contains(needle) {
                    removed = true
                    return false
                }
                return true
            }
            if !kept.isEmpty {
                output.append("\(label): \(kept.joined(separator: "; "))")
            }
        }
        return (output.joined(separator: "\n"), removed)
    }

    static func add(phrase: String, to section: String) -> String {
        let line = "Added in chat: \(phrase.trimmingCharacters(in: .whitespacesAndNewlines))"
        if section.localizedCaseInsensitiveContains(line) { return section }
        return section.trimmingCharacters(in: .whitespacesAndNewlines) + "\n" + line
    }

    private static func ros(for narrative: PracticeNoteNarrative) -> String {
        let source = narrative.concern.isEmpty ? narrative.request : narrative.concern
        return PracticeTemplateStore.encoded(.ros, matching: source)
    }

    private static func pe(for narrative: PracticeNoteNarrative) -> String {
        return PracticeTemplateStore.encoded(.pe, matching: narrative.statedExam)
    }

    static func isAffirmed(_ triggers: [String], in text: String) -> Bool {
        let haystack = " \(text.lowercased()) "
        for trigger in triggers.sorted(by: { $0.count > $1.count }) {
            var search = haystack.startIndex
            let needle = trigger.lowercased()
            while let found = haystack.range(of: needle, range: search..<haystack.endIndex) {
                let beforeIsBoundary = found.lowerBound == haystack.startIndex || !haystack[haystack.index(before: found.lowerBound)].isLetter
                let afterIsBoundary = found.upperBound == haystack.endIndex || !haystack[found.upperBound].isLetter
                if beforeIsBoundary && afterIsBoundary && !isDenied(endingAt: found.lowerBound, in: haystack) {
                    return true
                }
                search = found.upperBound
            }
        }
        return false
    }

    static func hasUncertainty(_ text: String) -> Bool {
        text.range(of: #"\b(?:possible|possibly|suspected|maybe|rule\s+out|r/o)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    private static func isDenied(endingAt index: String.Index, in text: String) -> Bool {
        let before = String(text[..<index])
        let sentence = before.components(separatedBy: CharacterSet(charactersIn: ".!?")).last ?? before
        let window: String
        if let contrast = sentence.range(of: " but ", options: .backwards) ?? sentence.range(of: " except ", options: .backwards) {
            window = " " + sentence[contrast.upperBound...] + " "
        } else {
            window = " " + sentence + " "
        }
        return hasUncertainty(window) ||
            window.range(of: #"\b(?:no|not|never|denies|denied|without|negative|(?:doesn|don|didn|hasn|isn)['’]t)\b"#, options: .regularExpression) != nil
    }

    private static func isProtectedLine(_ line: String) -> Bool {
        let lowered = line.lowercased()
        return lowered.hasPrefix("general adult") || lowered.hasPrefix("a negative") || lowered.hasPrefix("lines the chat")
    }

    private static func title(for narrative: PracticeNoteNarrative) -> String {
        let code = PracticeCaseCode.make(age: narrative.ageYears, sex: narrative.sex)
        let concern = clip(narrative.concern.isEmpty ? narrative.request : narrative.concern, 48)
        if !concern.isEmpty {
            let shown = concern.prefix(1).uppercased() + String(concern.dropFirst())
            return clip("\(code) — \(shown)", 80)
        }
        return "\(code) — Practice note"
    }

    /// "60-year-old male", "45-year-old patient", "Female patient", or "Patient".
    private static func demographicPhrase(_ narrative: PracticeNoteNarrative) -> String {
        switch (narrative.ageYears, narrative.sex) {
        case let (age?, sex?):
            return "\(age)-year-old \(sex)"
        case let (age?, nil):
            return "\(age)-year-old patient"
        case let (nil, sex?):
            return "\(sex.capitalized) patient"
        case (nil, nil):
            return "Patient"
        }
    }

    private static func capitalizedFirst(_ text: String) -> String {
        text.prefix(1).uppercased() + String(text.dropFirst())
    }

    private static func clip(_ text: String, _ limit: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else { return trimmed }
        return String(trimmed.prefix(limit - 1)).trimmingCharacters(in: .whitespaces) + "…"
    }
}

/// Short fictional case code in the "MB46F" style: two random letters,
/// then age, then F or M. The letters are random on purpose, never taken
/// from names or initials in the chat. Unknown age or sex is left out.
enum PracticeCaseCode {
    // Excludes I and O so letters are not confused with 1 and 0.
    private static let letters = Array("ABCDEFGHJKLMNPQRSTUVWXYZ")

    static func make(age: Int?, sex: String?) -> String {
        let prefix = String((0..<2).map { _ in letters.randomElement() ?? "X" })
        let ageText = age.map(String.init) ?? ""
        let sexText: String
        if sex == "female" {
            sexText = "F"
        } else if sex == "male" {
            sexText = "M"
        } else {
            sexText = ""
        }
        return prefix + ageText + sexText
    }
}

enum CPTDraftText {
    static let header = "CPT drafts for review (not final billing codes):"
    static let footer = "End CPT drafts."

    static var initialBlock: String {
        """
        \(header)
        - None selected yet.
        - Review only, if this is an office visit: new patient 99202–99205, or established patient 99212–99215. The level depends on documented status, decision making, or time. No level was chosen.
        - Say “add CPT 99213 established office visit” to attach a code you want to review.
        \(footer)
        """
    }

    static func add(_ stated: StatedCPT, to plan: String) -> (text: String, added: Bool) {
        let code = stated.code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.range(of: #"^[0-9]{5}(?:-[0-9]{2})?$"#, options: .regularExpression) != nil else {
            return (plan, false)
        }
        var lines = blockLines(in: plan)
        if lines.contains(where: { isCodeLine($0, code: code) }) {
            return (plan, false)
        }
        lines.removeAll { $0.localizedCaseInsensitiveContains("None selected yet") }
        let detail = stated.description.trimmingCharacters(in: .whitespacesAndNewlines)
        let suffix = detail.isEmpty ? "entered in chat" : detail
        lines.append("- \(code) — \(suffix). Not a final billing code.")
        return (replacingBlock(with: lines, in: plan), true)
    }

    static func remove(code: String, from plan: String) -> (text: String, removed: Bool) {
        let cleanCode = code.trimmingCharacters(in: .whitespacesAndNewlines)
        var lines = blockLines(in: plan)
        let before = lines.count
        lines.removeAll { isCodeLine($0, code: cleanCode) }
        guard lines.count != before else { return (plan, false) }
        let hasCode = lines.contains { $0.range(of: #"^- [0-9]{5}\b"#, options: .regularExpression) != nil }
        if !hasCode && !lines.contains(where: { $0.localizedCaseInsensitiveContains("None selected yet") }) {
            lines.insert("- None selected yet.", at: 0)
        }
        return (replacingBlock(with: lines, in: plan), true)
    }

    private static func isCodeLine(_ line: String, code: String) -> Bool {
        line.range(of: "^- \(NSRegularExpression.escapedPattern(for: code))\\b", options: .regularExpression) != nil
    }

    private static func blockLines(in plan: String) -> [String] {
        guard let start = plan.range(of: header), let end = plan.range(of: footer), start.upperBound <= end.lowerBound else {
            return ["- None selected yet."]
        }
        return plan[start.upperBound..<end.lowerBound]
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func replacingBlock(with lines: [String], in plan: String) -> String {
        let block = ([header] + lines + [footer]).joined(separator: "\n")
        guard let start = plan.range(of: header), let end = plan.range(of: footer), start.lowerBound <= end.upperBound else {
            return plan.trimmingCharacters(in: .whitespacesAndNewlines) + "\n\n" + block
        }
        return plan.replacingCharacters(in: start.lowerBound..<end.upperBound, with: block)
    }
}

/// Finds vital signs typed in a chat sentence, such as "BP 128/82, HR 88, temp 99.1".
/// Values outside believable adult and child ranges are skipped, not guessed.
enum PracticeChatVitalsParser {
    static func extract(from text: String) -> (vitals: PracticeVitals, remainder: String) {
        var vitals = PracticeVitals()
        guard !text.isEmpty else { return (vitals, text) }
        let source = text as NSString
        let whole = NSRange(location: 0, length: source.length)
        var found: [NSRange] = []
        let lead = #"\s*(?:of|is|was|at|:|=)?\s*"#

        func match(_ pattern: String) -> NSTextCheckingResult? {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let result = regex.firstMatch(in: text, range: whole),
                  !found.contains(where: { NSIntersectionRange($0, result.range).length > 0 }) else { return nil }
            return result
        }
        func group(_ result: NSTextCheckingResult, _ index: Int) -> String? {
            let range = result.range(at: index)
            guard range.location != NSNotFound else { return nil }
            return source.substring(with: range)
        }
        func number(_ value: Double) -> String {
            value == value.rounded() ? String(Int(value)) : String(format: "%.1f", value)
        }

        if let m = match(#"\b(?:bp|blood pressure)"# + lead + #"(\d{2,3})\s*/\s*(\d{2,3})\b"#),
           let systolic = group(m, 1).flatMap(Int.init), let diastolic = group(m, 2).flatMap(Int.init),
           (60...260).contains(systolic), (30...160).contains(diastolic) {
            vitals.bloodPressure = "\(systolic)/\(diastolic)"
            found.append(m.range)
        }
        if let m = match(#"\b(?:hr|heart rate|pulse)"# + lead + #"(\d{2,3})\b(?:\s*bpm\b)?"#),
           let value = group(m, 1).flatMap(Int.init), (20...250).contains(value) {
            vitals.heartRate = String(value)
            found.append(m.range)
        }
        if let m = match(#"\b(?:rr|resp(?:iratory)? rate|respirations?)"# + lead + #"(\d{1,2})\b"#),
           let value = group(m, 1).flatMap(Int.init), (4...80).contains(value) {
            vitals.respiratoryRate = String(value)
            found.append(m.range)
        }
        if let m = match(#"\b(?:temp|temperature)"# + lead + #"(\d{2,3}(?:\.\d{1,2})?)\s*(?:°\s*)?([cf])?\b"#),
           let value = group(m, 1).flatMap(Double.init) {
            let unit = group(m, 2)?.lowercased()
            var fahrenheit: Double?
            if unit == "c" || (unit == nil && (30...45).contains(value)) {
                fahrenheit = (value * 9 / 5 + 32)
            } else if (85...110).contains(value) {
                fahrenheit = value
            }
            if let fahrenheit, (85...110).contains(fahrenheit) {
                vitals.temperature = number((fahrenheit * 10).rounded() / 10)
                found.append(m.range)
            }
        }
        if let m = match(#"\b(?:spo2|sp02|o2 sat(?:uration)?|sats?|saturation|pulse ox(?:imetry)?)"# + lead + #"(\d{2,3})\s*%?"#),
           let value = group(m, 1).flatMap(Int.init), (50...100).contains(value) {
            vitals.oxygenSaturation = String(value)
            found.append(m.range)
        }
        if let m = match(#"\b(?:ht|height)"# + lead + #"(\d)\s*(?:'|ft|feet|foot)\s*(?:(\d{1,2})\s*(?:"|in\b|inches\b)?)?"#),
           let feet = group(m, 1).flatMap(Int.init) {
            let inches = group(m, 2).flatMap(Int.init) ?? 0
            if (1...8).contains(feet), inches < 12 {
                vitals.heightInches = String(feet * 12 + inches)
                found.append(m.range)
            }
        } else if let m = match(#"\b(?:ht|height)"# + lead + #"(\d{2,3}(?:\.\d)?)\s*(in\b|inches\b|"|cm\b)?"#),
                  let value = group(m, 1).flatMap(Double.init) {
            let inches = group(m, 2)?.lowercased() == "cm" ? value / 2.54 : value
            if (10...96).contains(inches) {
                vitals.heightInches = number((inches * 10).rounded() / 10)
                found.append(m.range)
            }
        }
        if let m = match(#"\b(?:wt|weight)"# + lead + #"(\d{1,3}(?:\.\d{1,2})?)\s*(lbs?\b|pounds\b|kg\b|kilograms\b)?"#),
           let value = group(m, 1).flatMap(Double.init) {
            let unit = group(m, 2)?.lowercased() ?? ""
            let pounds = unit.hasPrefix("k") ? value * 2.20462 : value
            if (2...700).contains(pounds) {
                vitals.weightPounds = number((pounds * 10).rounded() / 10)
                found.append(m.range)
            }
        }

        let remaining = NSMutableString(string: text)
        for range in found.sorted(by: { $0.location > $1.location }) {
            remaining.deleteCharacters(in: range)
        }
        var remainder = remaining as String
        remainder = remainder.replacingOccurrences(of: #"\s*([,;.])(?:\s*[,;.])+"#, with: "$1", options: .regularExpression)
        remainder = remainder.replacingOccurrences(of: #"\s{2,}"#, with: " ", options: .regularExpression)
        remainder = remainder.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ",;.")))
        return (vitals, remainder)
    }
}
