//
//  PracticeVitals.swift
//  MADeskAssistant
//
//  Visit type and vital signs for fictional practice notes, added for the
//  student SOAP template. Values are typed by the student; BMI is calculated
//  from height and weight and never stored on its own.
//

import Foundation

/// The student template grades episodic, well, and chronic visits differently.
enum PracticeVisitType: String, CaseIterable, Identifiable {
    case notSet = ""
    case episodic
    case well
    case chronic

    var id: String { rawValue }

    var title: String {
        switch self {
        case .notSet: return "Not chosen"
        case .episodic: return "Episodic (acute)"
        case .well: return "Well visit"
        case .chronic: return "Chronic follow-up"
        }
    }

    init(stored: String) {
        let key = stored.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        self = PracticeVisitType(rawValue: key) ?? .notSet
    }
}

/// Vital signs as typed. Strings, so "128/82" or "98.6" are kept exactly as entered.
struct PracticeVitals: Codable, Equatable {
    var bloodPressure = ""
    var heartRate = ""
    var respiratoryRate = ""
    var temperature = ""
    var oxygenSaturation = ""
    var heightInches = ""
    var weightPounds = ""
    /// Only for patients 0–24 months old.
    var headCircumference = ""

    static let empty = PracticeVitals()

    init() {}

    /// Missing keys load as empty, so adding a vital later never erases saved ones.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        bloodPressure = try container.decodeIfPresent(String.self, forKey: .bloodPressure) ?? ""
        heartRate = try container.decodeIfPresent(String.self, forKey: .heartRate) ?? ""
        respiratoryRate = try container.decodeIfPresent(String.self, forKey: .respiratoryRate) ?? ""
        temperature = try container.decodeIfPresent(String.self, forKey: .temperature) ?? ""
        oxygenSaturation = try container.decodeIfPresent(String.self, forKey: .oxygenSaturation) ?? ""
        heightInches = try container.decodeIfPresent(String.self, forKey: .heightInches) ?? ""
        weightPounds = try container.decodeIfPresent(String.self, forKey: .weightPounds) ?? ""
        headCircumference = try container.decodeIfPresent(String.self, forKey: .headCircumference) ?? ""
    }

    var isEmpty: Bool {
        allValues.allSatisfy { $0.value.isEmpty }
    }

    /// BMI from pounds and inches (703 × lb ÷ in²), rounded to one decimal.
    var bmi: Double? {
        guard let pounds = Self.number(weightPounds), let inches = Self.number(heightInches),
              pounds > 0, inches > 0 else { return nil }
        let value = 703 * pounds / (inches * inches)
        return (value * 10).rounded() / 10
    }

    /// Required vitals that are still empty, in template words.
    var missingRequired: [String] {
        allValues.filter { $0.required && $0.value.isEmpty }.map { $0.name }
    }

    /// Entered values with units, such as "BP 128/82 mmHg".
    var lines: [String] {
        var result: [String] = []
        for entry in allValues where !entry.value.isEmpty {
            result.append("\(entry.short) \(entry.value)\(entry.unit)")
        }
        if let bmi {
            result.append("BMI \(String(format: "%.1f", bmi))")
        }
        return result
    }

    /// One line for previews, the PDF, and the AI context.
    var summary: String {
        lines.joined(separator: "; ")
    }

    private var allValues: [(name: String, short: String, unit: String, value: String, required: Bool)] {
        [
            ("blood pressure", "BP", " mmHg", clean(bloodPressure), true),
            ("heart rate", "HR", " bpm", clean(heartRate), true),
            ("respiratory rate", "RR", " breaths/min", clean(respiratoryRate), true),
            ("temperature", "Temp", " °F", clean(temperature), true),
            ("oxygen saturation", "SpO2", "%", clean(oxygenSaturation), true),
            ("height", "Ht", " in", clean(heightInches), true),
            ("weight", "Wt", " lb", clean(weightPounds), true),
            ("head circumference", "Head circ.", " cm", clean(headCircumference), false)
        ]
    }

    private func clean(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func number(_ text: String) -> Double? {
        Double(text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: "."))
    }
}

/// Saves vitals in `PracticeCase.vitalsData` as JSON. Empty vitals save as "".
enum PracticeVitalsStore {
    static func load(_ stored: String) -> PracticeVitals {
        let trimmed = stored.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let data = trimmed.data(using: .utf8),
              let vitals = try? JSONDecoder().decode(PracticeVitals.self, from: data) else {
            return .empty
        }
        return vitals
    }

    static func save(_ vitals: PracticeVitals) -> String {
        guard !vitals.isEmpty, let data = try? JSONEncoder().encode(vitals) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }
}
