import Foundation

struct DoseWork {
    let setup: String
    let units: String
    let arithmetic: String
    let value: Decimal
    let unit: String

    var result: String { DeskMeasure.display(value) + " " + unit }
}

extension StudyMath {
    static let doseTopics: [StudyMath] = [.tablets, .liquid, .labelVolume, .gramsVolume, .weightDose, .dilution, .pump, .drip, .duration]

    nonisolated static func positive(_ raw: String) -> Decimal? {
        guard raw.wholeMatch(of: #/[0-9]{1,9}(\.[0-9]{1,6})?/#) != nil,
              let n = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")), n > 0 else { return nil }
        return n
    }

    func work(_ input: [String]) -> DoseWork? {
        guard Self.doseTopics.contains(self) else { return nil }
        let numbers = input.prefix(fields.count).compactMap(Self.positive)
        guard numbers.count == fields.count else { return nil }
        let a = numbers[0], b = numbers[1], c = numbers.count == 3 ? numbers[2] : 1
        func solution(_ setup: String, _ units: String, _ math: String, _ value: Decimal, _ unit: String) -> DoseWork {
            DoseWork(setup: setup, units: units, arithmetic: math, value: value, unit: unit)
        }
        switch self {
        case .tablets:
            return solution("\(a) mg × (1 tablet / \(b) mg)", "Cancel mg. Tablets remain.", "\(a) ÷ \(b)", a / b, "tablets")
        case .liquid, .labelVolume:
            return solution("\(a) mg × (\(c) mL / \(b) mg)", "Cancel mg. The label volume belongs on top so mL remains.", "\(a) × \(c) ÷ \(b)", a * c / b, "mL")
        case .gramsVolume:
            let mg = a * 1000
            return solution("\(a) g × (1000 mg / 1 g) × (\(c) mL / \(b) mg)", "Cancel g first, then mg. Only mL remains.", "\(a) × 1000 = \(mg) mg\n\(mg) × \(c) ÷ \(b)", mg * c / b, "mL")
        case .weightDose:
            return solution("\(a) mg / (kg × dose) × \(b) kg", "Cancel kg. Keep mg per dose.", "\(a) × \(b)", a * b, "mg per dose")
        case .dilution:
            return solution("\(a) mg / \(b) mL", "Keep both units. Divide by the final volume, including the dissolved drug.", "\(a) ÷ \(b)", a / b, "mg/mL")
        case .pump:
            return solution("\(a) mL / \(b) hr", "Keep mL in the numerator and hours in the denominator.", "\(a) ÷ \(b)", a / b, "mL/hr")
        case .drip:
            return solution("(\(a) mL / \(b) min) × (\(c) drops / 1 mL)", "Cancel mL. Drops per minute remain.", "\(a) × \(c) ÷ \(b)", a * c / b, "drops/min")
        case .duration:
            return solution("\(a) mL × (1 hr / \(b) mL)", "Invert the rate so mL cancels. Hours remain.", "\(a) ÷ \(b)", a / b, "hours")
        default: return nil
        }
    }
}

struct DoseQuestion {
    let topic: StudyMath
    let inputs: [String]
    let prompt: String
    var solution: DoseWork { topic.work(inputs)! }

    // Each row is a fictional exercise with an exact terminating answer.
    static let bank: [DoseQuestion] = {
        let rows: [(StudyMath, [[String]])] = [
            (.tablets, [["50","25"],["75","25"],["100","25"]]),
            (.liquid, [["60","20"],["25","10"],["45","30"]]),
            (.labelVolume, [["125","250","5"],["300","200","4"],["90","60","5"]]),
            (.gramsVolume, [["0.5","250","5"],["0.125","50","2"],["0.06","80","4"]]),
            (.weightDose, [["2","35"],["0.5","64"],["1.25","20"]]),
            (.dilution, [["500","10"],["240","8"],["150","12"]]),
            (.pump, [["500","4"],["750","10"],["250","2.5"]]),
            (.drip, [["100","60","15"],["240","120","20"],["150","90","12"]]),
            (.duration, [["300","100"],["450","60"],["1000","125"]])
        ]
        return (0..<3).flatMap { round in
            rows.map { topic, sets in
                let values = sets[round]
                let a = values[0], b = values[1], c = values.last!
                let prompt: String
                switch topic {
                case .tablets: prompt = "A practice order lists \(a) mg. Each tablet contains \(b) mg. How many tablets match the order?"
                case .liquid: prompt = "A solution contains \(b) mg per mL. What volume contains \(a) mg?"
                case .labelVolume, .gramsVolume: prompt = "The label reads \(b) mg in \(c) mL. What volume contains \(a) \(topic == .gramsVolume ? "g" : "mg")?"
                case .weightDose: prompt = "A fictional order specifies \(a) mg/kg per dose for a weight of \(b) kg. Find the mass per dose."
                case .dilution: prompt = "A vial contains \(a) mg in a final volume of \(b) mL. Find its concentration."
                case .pump: prompt = "A practice infusion totals \(a) mL over \(b) hours. Find the hourly volume rate."
                case .drip: prompt = "A practice set delivers \(c) drops/mL. Find the drops per minute for \(a) mL over \(b) minutes."
                default: prompt = "At \(b) mL per hour, how many hours correspond to \(a) mL?"
                }
                return DoseQuestion(topic: topic, inputs: values, prompt: prompt)
            }
        }
    }()
}

struct DosePractice {
    let questions: [DoseQuestion]
    private(set) var index = 0
    private(set) var score = 0
    private(set) var attempts = 0
    private(set) var feedback = ""
    private(set) var revealed = false
    private(set) var hint = false
    var answer = "" { didSet { feedback = "" } }
    var unit = "" { didSet { feedback = "" } }
    var current: DoseQuestion { questions[index] }
    var last: Bool { index == questions.count - 1 }

    init(topic: StudyMath? = nil) {
        let selected = DoseQuestion.bank.filter { topic == nil || topic == $0.topic }
        questions = (selected.isEmpty ? DoseQuestion.bank : selected).shuffled()
    }

    mutating func check() {
        guard !revealed else { return }
        guard let value = StudyMath.positive(answer), !unit.isEmpty else {
            feedback = "Enter a positive number and choose a unit."
            return
        }
        let work = current.solution
        attempts += 1
        if unit != work.unit {
            feedback = "Check the unit. Which units should remain after cancellation?"
        } else if value != work.value {
            feedback = "The unit is right. Recheck the factors and try again."
        } else {
            if attempts == 1 && !hint { score += 1 }
            feedback = "Correct! " + work.result
            revealed = true
        }
    }

    mutating func showHint() { hint = true }
    mutating func showSolution() {
        guard !revealed else { return }
        feedback = "Worked example • unscored"
        revealed = true
    }
    mutating func next() {
        guard revealed && !last else { return }
        index += 1
        attempts = 0
        answer = ""
        unit = ""
        revealed = false
        hint = false
    }
}
