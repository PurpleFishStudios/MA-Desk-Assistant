//
//  PracticeCodeSuggester.swift
//  MADeskAssistant
//
//  Rules engine for coding suggestions on fictional practice cases.
//  Pure logic: it reads nothing from the database and saves nothing.
//  The suggestion sheet (next step) shows the open questions, checks every
//  ICD-10-CM code against the local ICD10Store, and saves only the lines
//  the user accepts.
//
//  This is a teaching aid. It is not a final billing choice.
//

import Foundation

// MARK: - Facts (what the note and the user's answers say)

struct PracticeCodingFacts: Equatable {
    enum PatientStatus: String, CaseIterable, Identifiable {
        case new, established
        var id: String { rawValue }
        var title: String { self == .new ? "New patient" : "Established patient" }
    }

    enum AgeBand: String, CaseIterable, Identifiable {
        case age18to39, age40to64, age65plus
        var id: String { rawValue }
        var title: String {
            switch self {
            case .age18to39: return "18–39"
            case .age40to64: return "40–64"
            case .age65plus: return "65+"
            }
        }
    }

    enum ExamResult: String, CaseIterable, Identifiable {
        case normal, abnormal
        var id: String { rawValue }
        var title: String { self == .normal ? "Normal exam" : "Abnormal findings" }
    }

    enum BloodDraw: String, CaseIterable, Identifiable {
        case inOffice, outsideLab, noDraw
        var id: String { rawValue }
        var title: String {
            switch self {
            case .inOffice: return "Drawn here (tested here or sent out)"
            case .outsideLab: return "Patient goes to an outside lab for the draw"
            case .noDraw: return "No blood draw"
            }
        }
    }

    enum VaccineProduct: String, CaseIterable, Identifiable {
        case abrysvo, arexvy, mresvia
        var id: String { rawValue }
        var cptCode: String {
            switch self {
            case .abrysvo: return "90678"
            case .arexvy: return "90679"
            case .mresvia: return "90683"
            }
        }
        var title: String {
            switch self {
            case .abrysvo: return "RSV — Abrysvo"
            case .arexvy: return "RSV — Arexvy"
            case .mresvia: return "RSV — mResvia"
            }
        }
    }

    enum Screening: String, CaseIterable, Identifiable {
        case lipid, diabetes
        var id: String { rawValue }
        var icdCode: String { self == .lipid ? "Z13.220" : "Z13.1" }
        var icdDescription: String {
            self == .lipid
                ? "Encounter for screening for lipoid disorders"
                : "Encounter for screening for diabetes mellitus"
        }
    }

    /// An ICD-10-CM code already attached to the case.
    struct ExistingCode: Equatable {
        var code: String
        var descriptionText: String
    }

    var visitType: PracticeVisitType = .notSet
    var patientStatus: PatientStatus?
    var ageBand: AgeBand?
    var examResult: ExamResult?
    /// nil = not answered yet.
    var vaccineGiven: Bool?
    /// Products given. Empty while vaccineGiven is true means the product is still unknown.
    var vaccineProducts: [VaccineProduct] = []
    var bloodDraw: BloodDraw?
    /// Screenings the labs are for.
    var screenings: [Screening] = []
    /// Existing case codes the labs are for (for example, I10).
    var labConditionCodes: [String] = []
    /// Was a problem on the case separately managed today? nil = not answered.
    var problemSeparatelyManaged: Bool?
    var existingCodes: [ExistingCode] = []
}

// MARK: - Result

struct PracticeCodingSuggestion: Equatable {
    struct ICDLine: Equatable, Identifiable {
        var code: String
        var descriptionText: String
        /// Already a reference on the case, so saving won't add it again.
        var alreadyOnCase: Bool
        var id: String { code }
    }

    struct CPTLine: Equatable, Identifiable {
        var code: String
        var descriptionText: String
        var linkedICDCodes: [String]
        var id: String { code }
    }

    enum Question: String, CaseIterable, Identifiable {
        case visitType
        case patientStatus
        case ageBand
        case examResult
        case vaccineGiven
        case vaccineProduct
        case bloodDraw
        case labReasons
        case problemManaged

        var id: String { rawValue }

        var prompt: String {
            switch self {
            case .visitType: return "What kind of visit was this?"
            case .patientStatus: return "New or established patient?"
            case .ageBand: return "Which age band?"
            case .examResult: return "Was the exam normal?"
            case .vaccineGiven: return "Was a vaccine given today?"
            case .vaccineProduct: return "Which vaccine product was given?"
            case .bloodDraw: return "Was blood drawn, and where?"
            case .labReasons: return "What are the labs for?"
            case .problemManaged: return "Was a problem on this case separately managed today?"
            }
        }
    }

    var icd: [ICDLine] = []
    var cpt: [CPTLine] = []
    var openQuestions: [Question] = []
    var reviewFlags: [String] = []
}

// MARK: - Rules

enum PracticeCodeSuggester {
    static func suggest(_ facts: PracticeCodingFacts) -> PracticeCodingSuggestion {
        var result = PracticeCodingSuggestion()
        let existing = Set(facts.existingCodes.map { normalized($0.code) })

        func addICD(_ code: String, _ description: String) {
            guard !result.icd.contains(where: { normalized($0.code) == normalized(code) }) else { return }
            result.icd.append(.init(code: code,
                                    descriptionText: description,
                                    alreadyOnCase: existing.contains(normalized(code))))
        }

        func addCPT(_ code: String, links: [String]) {
            guard let libraryCode = PracticeCPTLibrary.code(code) else {
                result.reviewFlags.append("\(code) is not in the practice CPT library, so it was left out.")
                return
            }
            guard !result.cpt.contains(where: { $0.code == code }) else { return }
            result.cpt.append(.init(code: code,
                                    descriptionText: libraryCode.label,
                                    linkedICDCodes: links))
        }

        // 1. Visit type and the preventive visit.
        var preventiveDiagnosis: String?
        switch facts.visitType {
        case .notSet:
            result.openQuestions.append(.visitType)
        case .well:
            if let exam = facts.examResult {
                let code = exam == .normal ? "Z00.00" : "Z00.01"
                let description = exam == .normal
                    ? "Encounter for general adult medical examination without abnormal findings"
                    : "Encounter for general adult medical examination with abnormal findings"
                addICD(code, description)
                preventiveDiagnosis = code
                if exam == .abnormal {
                    result.reviewFlags.append("Z00.01: also code the abnormal findings themselves.")
                }
            } else {
                result.openQuestions.append(.examResult)
            }
        case .episodic, .chronic:
            result.reviewFlags.append("Problem-visit level (99202–99215) depends on medical decision making or time. Choose it in the CPT picker.")
        }

        // 2. Codes already on the case stay as added diagnoses.
        for item in facts.existingCodes {
            addICD(item.code, item.descriptionText)
        }

        // 3. Preventive CPT code, linked to Z00.0x.
        if facts.visitType == .well {
            if facts.patientStatus == nil { result.openQuestions.append(.patientStatus) }
            if facts.ageBand == nil { result.openQuestions.append(.ageBand) }
            if let status = facts.patientStatus, let band = facts.ageBand {
                addCPT(preventiveCode(status: status, band: band),
                       links: preventiveDiagnosis.map { [$0] } ?? [])
                if band == .age65plus {
                    result.reviewFlags.append("Age 65+: Medicare doesn't cover 99387/99397. Check the payer; an Annual Wellness Visit (G0438/G0439) or Welcome to Medicare visit (G0402) may apply instead. Medicare usually covers RSV vaccines under Part D.")
                }
            }
            if !facts.existingCodes.isEmpty {
                switch facts.problemSeparatelyManaged {
                case nil:
                    result.openQuestions.append(.problemManaged)
                case true?:
                    result.reviewFlags.append("A problem was separately managed. A separate problem-oriented visit code with modifier 25 may also apply. Coding review required.")
                case false?:
                    break
                }
            }
        }

        // 4. Vaccines: Z23, admin codes, one product code per vaccine.
        switch facts.vaccineGiven {
        case nil:
            result.openQuestions.append(.vaccineGiven)
        case false?:
            break
        case true?:
            addICD("Z23", "Encounter for immunization")
            let products = unique(facts.vaccineProducts)
            addCPT("90471", links: ["Z23"])
            if products.count > 1 {
                addCPT("90472", links: ["Z23"])
                result.reviewFlags.append("90472 is billed once per additional vaccine: \(products.count - 1) unit(s).")
            }
            if products.isEmpty {
                result.openQuestions.append(.vaccineProduct)
            }
            for product in products {
                addCPT(product.cptCode, links: ["Z23"])
            }
        }

        // 5. Blood draw and the screenings or conditions it is for.
        for screening in unique(facts.screenings) {
            addICD(screening.icdCode, screening.icdDescription)
        }
        switch facts.bloodDraw {
        case nil:
            result.openQuestions.append(.bloodDraw)
        case .noDraw?, .outsideLab?:
            break
        case .inOffice?:
            let conditionLinks = facts.labConditionCodes.filter { existing.contains(normalized($0)) }
            let dropped = facts.labConditionCodes.filter { !existing.contains(normalized($0)) }
            if !dropped.isEmpty {
                result.reviewFlags.append("Not linked to 36415 because they aren't on this case: \(dropped.joined(separator: ", ")).")
            }
            let links = unique(facts.screenings).map(\.icdCode) + unique(conditionLinks)
            if links.isEmpty {
                result.openQuestions.append(.labReasons)
            }
            addCPT("36415", links: links)
        }
        if !facts.screenings.isEmpty || facts.bloodDraw == .inOffice || facts.bloodDraw == .outsideLab {
            result.reviewFlags.append("Lab test codes are billed by whoever runs the test and are not suggested here.")
        }

        return result
    }

    static func preventiveCode(status: PracticeCodingFacts.PatientStatus,
                               band: PracticeCodingFacts.AgeBand) -> String {
        switch (status, band) {
        case (.new, .age18to39): return "99385"
        case (.new, .age40to64): return "99386"
        case (.new, .age65plus): return "99387"
        case (.established, .age18to39): return "99395"
        case (.established, .age40to64): return "99396"
        case (.established, .age65plus): return "99397"
        }
    }

    private static func normalized(_ code: String) -> String {
        code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private static func unique<T: Hashable>(_ items: [T]) -> [T] {
        var seen = Set<T>()
        return items.filter { seen.insert($0).inserted }
    }
}
