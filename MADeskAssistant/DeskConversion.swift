import Foundation

enum DeskMeasure: String, CaseIterable {
    case mass = "Medication mass", volume = "Metric volume", strength = "Concentration"
    case weight = "Body weight", length = "Height & length", temperature = "Temperature"
    case time = "Time", rate = "Flow rate", household = "US household volume"

    // Exact decimal factors per unit, relative to a common base within each category.
    var units: [(name: String, factor: Decimal)] {
        switch self {
        case .mass: [("mg", 1000000), ("mcg", 1000), ("g", 1000000000), ("ng", 1)]
        case .volume: [("mL", 1000), ("L", 1000000), ("µL", 1)]
        case .strength: [("mg/5 mL", 200), ("mg/mL", 1000), ("mcg/mL", 1), ("g/L", 1000), ("mg/L", 1), ("% w/v", 10000)]
        case .weight: [("lb", 453592370000), ("kg", 1000000000000), ("oz (mass)", 28349523125), ("g", 1000000000)]
        case .length: [("in", 254), ("cm", 100), ("ft", 3048), ("m", 10000), ("mm", 10)]
        case .temperature: [("°F", 1), ("°C", 1)]
        case .time: [("hr", 3600), ("min", 60), ("sec", 1), ("days", 86400)]
        case .rate: [("mL/hr", 1), ("mL/min", 60), ("L/hr", 1000), ("L/min", 60000)]
        case .household: [("US tsp", 492892159375), ("mL", 100000000000), ("US tbsp", 1478676478125), ("US fl oz", 2957352956250), ("US cup", 23658823650000)]
        }
    }

    var sample: String {
        switch self {
        case .mass: "0.25"
        case .volume: "750"
        case .strength: "250"
        case .weight: "150"
        case .length: "66"
        case .temperature: "98.6"
        case .time: "1.5"
        case .rate: "120"
        case .household: "1"
        }
    }

    var hint: String {
        switch self {
        case .strength: "Use only mass per volume. 1% w/v means 1 g per 100 mL. Never assume a percentage is w/v."
        case .household: "US customary measures for study only. Never measure medicine with household spoons. Use a calibrated mL device."
        case .rate: "Volume per time only. No drop factors, insulin or pump settings."
        case .length: "Enter decimal lengths. For example, 5 ft 6 in is 5.5 ft."
        case .time: "Use decimal time. For example, 1 hour 30 minutes is 1.5 hr."
        case .weight: "Ounces here measure mass. Fluid ounces are in US household volume."
        case .mass: "Mass alone cannot determine liquid volume. No insulin units or drug-specific equivalences."
        case .volume: "µL means microliters. 1 mL equals 1,000 µL."
        case .temperature: "Enter temperatures at or above absolute zero."
        }
    }

    func parse(_ input: String) -> Decimal? {
        let raw = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard raw.wholeMatch(of: #/-?[0-9]{1,9}(\.[0-9]{1,9})?/#) != nil,
              let number = Decimal(string: raw, locale: Locale(identifier: "en_US_POSIX")),
              self == .temperature || !raw.hasPrefix("-") else { return nil }
        return number
    }

    func convert(_ value: Decimal, from: String, to: String) -> Decimal? {
        guard let a = units.first(where: { $0.name == from }),
              let b = units.first(where: { $0.name == to }) else { return nil }
        if self == .temperature {
            guard value * 100 >= (from == "°F" ? -45967 : -27315) else { return nil }
            if from == to { return value }
            return from == "°F" ? (value - 32) * 5 / 9 : value * 9 / 5 + 32
        }
        guard value >= 0 else { return nil }
        return value * a.factor / b.factor
    }

    func formula(from: String, to: String) -> String {
        if self == .temperature { return from == "°F" ? "(°F − 32) × 5 ÷ 9" : "(°C × 9 ÷ 5) + 32" }
        guard let factor = convert(1, from: from, to: to) else { return "" }
        return "1 " + from + " " + Self.display(factor) + " " + to
    }

    static func display(_ value: Decimal) -> String {
        var original = value, rounded = Decimal()
        NSDecimalRound(&rounded, &original, abs(value) < 1 ? 18 : 9, .plain)
        if value != 0 && rounded == 0 { return "= " + value.description }
        return (rounded == value ? "= " : "≈ ") + rounded.description
    }
}
