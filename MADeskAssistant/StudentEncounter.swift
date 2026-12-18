import Foundation

import Observation

@Observable
final class StudentEncounter: Identifiable {
    let id = UUID()
    let source: String
    var summary: String = ""
    var instructions: String = ""
    var discussion: String = ""
    var terms: [String] = []
    var diagnoses: [String] = []
    var services: [String] = []
    var review: [String] = []
    var usedAI = false

    static func split(_ text: String, batch: Bool) -> [String] {
        let lines = batch ? text.components(separatedBy: .newlines) : [text]
        return lines.compactMap {
            let clean = $0.trimmingCharacters(in: .whitespacesAndNewlines)
            let result = batch ? clean.replacingOccurrences(
                of: #"^(?:[•◦▪*-]|\d+[.)])\s*"#, with: "", options: .regularExpression
            ) : clean
            return result.isEmpty ? nil : result
        }
    }

    init(_ source: String) {
        self.source = source
        let sentences = source.replacingOccurrences(
            of: #"(?<=[.!?;])\s+|[\r\n]+"#, with: "\n", options: .regularExpression
        ).components(separatedBy: "\n").filter { !$0.isEmpty }
        func matches(_ text: String, _ pattern: String) -> Bool {
            text.range(of: "\\b(?:\(pattern))\\b", options: [.regularExpression, .caseInsensitive]) != nil
        }
        summary = sentences.prefix(4).joined(separator: " ")
        instructions = sentences.filter {
            matches($0, "advised|instructed|told|taught|instructions|counseled|recommended")
        }.joined(separator: " ")
        discussion = sentences.filter {
            matches($0, "discussed|reviewed|explained|counseled|discussion|educated")
        }.joined(separator: " ")
        if sentences.count > 4 { review.append("Source excerpt includes the first four sentences.") }

        // Only suggest reference searches for unambiguous mentions.
        let uncertain = #"no|not|never|doesn['’]t|don['’]t|didn['’]t|hasn['’]t|isn['’]t|denies|denied|without|negative|resolved|absent|family|mother|father|hx|history|possible|possibly|maybe|suspected|rule out|r/o|vs|versus|declined|pending|planned|ordered|if"#
        func affirmed(_ pattern: String) -> Bool {
            let hits = sentences.map {
                $0.replacingOccurrences(of: "without abnormal findings", with: "normal exam", options: .caseInsensitive)
                    .replacingOccurrences(of: #"(?i)\b(labs?|tests?|x-ray|ultrasound) (?:were |was )?ordered\b"#,
                                          with: "", options: .regularExpression)
            }.filter { matches($0, pattern) }
            return !hits.isEmpty && hits.allSatisfy { !$0.contains("?") && !matches($0, uncertain) }
        }
        let references = [
            ("hypertension|htn|high blood pressure", "I10"),
            ("cough", "R05.9"), ("wheezing", "R06.2"), ("headache", "R51.9"),
            ("nasal congestion", "R09.81"), ("fever", "R50.9"),
            ("fatigue", "R53.83"),
            ("swollen left foot|left foot swelling", "R22.42"),
            ("swollen right foot|right foot swelling", "R22.41"),
            ("right leg pain", "M79.604"), ("left leg pain", "M79.605"),
            ("hyperlipidemia|hld", "E78.5"), ("hypothyroidism", "E03.9")
        ]
        for (pattern, code) in references where affirmed(pattern) {
            terms.append(code)
        }
        if affirmed("medicare annual wellness|medicare awv") {
            services.append("G0438 — Only for an initial Medicare annual wellness visit")
            services.append("G0439 — Only for a subsequent Medicare annual wellness visit")
            review.append("Confirm visit history before choosing one wellness code.")
        } else if affirmed("annual physical|complete physical|preventive exam") {
            if !matches(source, "abnormal exam|exam abnormal|exam was abnormal"), affirmed("normal exam|exam was normal|exam normal") {
                terms.insert("Z00.00", at: 0)
            }
            if let age = source.firstMatch(of: /(?i)\b(\d{1,3})[ -]*(?:years? old|year-old|y\/o|yo)\b/),
               let years = Int(age.1), (18...120).contains(years) {
                for status in PracticeCodingFacts.PatientStatus.allCases {
                    let code = PracticeCodeSuggester.preventiveCode(status: status,
                        band: years < 40 ? .age18to39 : years < 65 ? .age40to64 : .age65plus)
                    if let item = PracticeCPTLibrary.code(code) {
                        services.append("\(code) — Only if applicable: \(item.label)")
                    }
                }
                review.append("Verify age and choose only the applicable patient status.")
            } else { review.append("Confirm adult age and patient status for preventive coding.") }
        }
        if affirmed("venipuncture performed|performed venipuncture"), let item = PracticeCPTLibrary.code("36415") {
            services.append("\(item.code) — \(item.label)")
        }
        if matches(source, "vaccine|vaccination|immunization") {
            review.append("Verify administration and product before coding a vaccine.")
        }
        if matches(source, "labs?|x-ray|xray|ultrasound") {
            review.append("Check exact tests and completion status before coding.")
        }
    }
}
