import Foundation

enum IVTopic: String, CaseIterable {
    case rate = "Volume over minutes", gravity = "Gravity from hourly rate"
    case delivered = "Volume delivered", remaining = "Time remaining"
    case strength = "Bag concentration", massRate = "Mass per hour"

    var fields: [String] {
        switch self {
        case .rate: ["Volume (mL)", "Elapsed time (min)"]
        case .gravity: ["Rate (mL/hr)", "Tubing factor (drops/mL)"]
        case .delivered: ["Rate (mL/hr)", "Elapsed time (min)"]
        case .remaining: ["Remaining volume (mL)", "Rate (mL/hr)"]
        case .strength: ["Total mass (mg)", "Final bag volume (mL)"]
        case .massRate: ["Total mass (mg)", "Final bag volume (mL)", "Rate (mL/hr)"]
        }
    }

    func solve(_ raw: [String]) -> DoseWork? {
        let values = raw.prefix(fields.count).compactMap(StudyMath.positive)
        guard values.count == fields.count else { return nil }
        let a = values[0], b = values[1]
        switch self {
        case .rate:
            return DoseWork(setup: "(\(a) mL / \(b) min) × (60 min / hr)", units: "Minutes cancel, leaving mL per hour.", arithmetic: "\(a) × 60 ÷ \(b)", value: a * 60 / b, unit: "mL/hr")
        case .gravity:
            return DoseWork(setup: "\(a) mL/hr × \(b) drops/mL × (1 hr / 60 min)", units: "Cancel mL and hours. Keep drops per minute.", arithmetic: "\(a) × \(b) ÷ 60", value: a * b / 60, unit: "drops/min")
        case .delivered:
            return DoseWork(setup: "\(a) mL/hr × \(b) min × (1 hr / 60 min)", units: "Cancel hours and minutes. Assume a constant rate.", arithmetic: "\(a) × \(b) ÷ 60", value: a * b / 60, unit: "mL")
        case .remaining:
            return DoseWork(setup: "\(a) mL × (1 hr / \(b) mL) × (60 min / hr)", units: "Cancel mL and hours. Assume a constant rate.", arithmetic: "\(a) × 60 ÷ \(b)", value: a * 60 / b, unit: "min")
        case .strength:
            return StudyMath.dilution.work(raw)
        case .massRate:
            let c = values[2]
            return DoseWork(setup: "(\(a) mg / \(b) mL) × \(c) mL/hr", units: "Cancel mL. Mass per hour remains.", arithmetic: "\(a) × \(c) ÷ \(b)", value: a * c / b, unit: "mg/hr")
        }
    }

    var examples: [[String]] {
        switch self {
        case .rate: [["150","90"],["50","20"],["240","120"]]
        case .gravity: [["120","15"],["90","20"],["75","60"]]
        case .delivered: [["80","45"],["125","90"],["60","25"]]
        case .remaining: [["150","100"],["75","50"],["250","200"]]
        case .strength: [["250","500"],["90","60"],["125","50"]]
        case .massRate: [["250","500","60"],["100","250","75"],["60","120","25"]]
        }
    }

    var question: String {
        switch self {
        case .rate: "What is the equivalent hourly volume rate?"
        case .gravity: "How many drops per minute does this represent?"
        case .delivered: "How much volume has passed?"
        case .remaining: "How many minutes remain?"
        case .strength: "What is the concentration in mg/mL?"
        case .massRate: "What mass passes in one hour at this constant rate?"
        }
    }
}

enum BagComparison: Equatable {
    case incomplete, same, higher, lower

    static func compare(mg: String, mL: String, reference: String) -> Self {
        guard let mass = StudyMath.positive(mg), let volume = StudyMath.positive(mL),
              let expected = StudyMath.positive(reference) else { return .incomplete }
        // Compare before division so a rounded display cannot imply equality.
        let target = volume * expected
        return mass == target ? .same : (mass > target ? .higher : .lower)
    }

    var message: String {
        switch self {
        case .incomplete: "Enter all three positive values to compare concentrations."
        case .same: "Equal concentration only. This does not verify a product, dose or order."
        case .higher: "Mismatch • The bag concentration is higher than the reference. Stop and clarify."
        case .lower: "Mismatch • The bag concentration is lower than the reference. Stop and clarify."
        }
    }
}

enum InsulinFinding: String, CaseIterable {
    case product = "Product or ingredient differs", strength = "Strength differs"
    case device = "Device differs", missing = "Strength unreadable"
    case transfer = "Pen-to-syringe transfer proposed"
}

struct InsulinLabel {
    let product: String
    let strength: Int?
    let device: String
    var text: String {
        let concentration = strength.map { "U-\($0) • \($0) units/mL" } ?? "Strength unreadable"
        return product + "\n" + concentration + "\n" + device
    }

    static let lispro = InsulinLabel(product: "Humalog • insulin lispro", strength: 100, device: "KwikPen")
    static let concentrated = InsulinLabel(product: "Humalog • insulin lispro", strength: 200, device: "KwikPen")
    static let glargine = InsulinLabel(product: "Toujeo • insulin glargine", strength: 300, device: "SoloStar pen")
    static let regular = InsulinLabel(product: "Humulin R • insulin human", strength: 500, device: "KwikPen")
    static let vial = InsulinLabel(product: "Humulin R • insulin human", strength: 500, device: "Vial")
}

struct InsulinScenario {
    let reference: InsulinLabel
    let presented: InsulinLabel
    var transfer = false
    var findings: Set<InsulinFinding> {
        var result = Set<InsulinFinding>()
        if reference.product != presented.product { result.insert(.product) }
        if reference.device != presented.device { result.insert(.device) }
        if reference.strength == nil || presented.strength == nil { result.insert(.missing) }
        else if reference.strength != presented.strength { result.insert(.strength) }
        if transfer { result.insert(.transfer) }
        return result
    }

    static let cases: [Self] = [
        .init(reference: .lispro, presented: .concentrated),
        .init(reference: .vial, presented: .regular),
        .init(reference: .glargine, presented: .glargine),
        .init(reference: .regular, presented: .regular, transfer: true),
        .init(reference: .lispro, presented: .init(product: InsulinLabel.lispro.product, strength: nil, device: "KwikPen")),
        .init(reference: .concentrated, presented: .glargine),
        .init(reference: .regular, presented: .lispro),
        .init(reference: .lispro, presented: .concentrated, transfer: true)
    ]
}

struct IVAttempt {
    var answer = "" { didSet { feedback = "" } }
    var unit = "" { didSet { feedback = "" } }
    private(set) var feedback = ""
    private(set) var revealed = false
    private(set) var hint = false
    private(set) var tried = false

    mutating func showHint() { if !revealed { hint = true } }
    mutating func reveal() {
        guard !revealed else { return }
        feedback = "Unscored example"
        revealed = true
    }

    mutating func check(_ work: DoseWork) -> Bool {
        guard !revealed else { return false }
        guard let n = StudyMath.positive(answer), !unit.isEmpty else {
            feedback = "Enter a positive answer and select its unit."
            return false
        }
        let eligible = !tried && !hint
        tried = true
        guard unit == work.unit else {
            feedback = "Check which units should remain."
            return false
        }
        guard n == work.value else {
            feedback = "Correct unit. Check your arithmetic."
            return false
        }
        feedback = "Correct!"
        revealed = true
        return eligible
    }
}

struct LabelAttempt {
    private(set) var selected = Set<InsulinFinding>()
    private(set) var noIssue = false
    private(set) var reviewed = false
    var ready: Bool { !selected.isEmpty || noIssue }

    mutating func toggle(_ finding: InsulinFinding?, on: Bool) {
        guard !reviewed else { return }
        if let finding {
            if on { selected.insert(finding); noIssue = false }
            else { selected.remove(finding) }
        } else {
            noIssue = on
            if on { selected.removeAll() }
        }
    }

    mutating func check(_ scenario: InsulinScenario) -> Bool {
        guard ready && !reviewed else { return false }
        reviewed = true
        return selected == scenario.findings
    }
}
