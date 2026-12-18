import Foundation

struct CareTopic: Decodable, Identifiable {
    let title, area, group, body: String
    let aliases: [String]
    let control: String?
    let url: URL
    var id: String { title }
    var schedule: String { control.map { "US federal Schedule " + $0 } ?? "" }

    static let library: [CareTopic] = {
        guard let url = Bundle.main.url(forResource: "CareTopics", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let rows = try? JSONDecoder().decode([CareTopic].self, from: data) else { return [] }
        return rows
    }()

    static func key(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: "×", with: "x")
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber }).joined(separator: " ")
    }

    static func reply(_ input: String, topics: [CareTopic] = library) -> String? {
        let text = key(input)
        let study = text.hasPrefix("study ")
        var query = study ? String(text.dropFirst(6)) : text
        if query.hasPrefix("what is ") { query = String(query.dropFirst(8)) }
        else if !study { return nil }
        if query.hasSuffix(" used for") { query = String(query.dropLast(9)) }
        let matches = topics.filter { topic in
            ([topic.title] + topic.aliases).contains { key($0) == query }
        }
        if !matches.isEmpty {
            return matches.map { item in
                [item.title + " • " + item.group, item.schedule, item.body, "Source • " + (item.url.host ?? "Reference")].filter { !$0.isEmpty }.joined(separator: "\n")
            }.joined(separator: "\n\n") + "\nOpen Primary care for the source links."
        }
        if let drug = DeskDrug.catalog.first(where: { key($0.id) == query || key($0.brand) == query }) {
            return "\(drug.id) • \(drug.group)\nExample use: \(drug.use). See Medications for product-specific label details."
        }
        if study && ["controlled","controlled substances"].contains(query) {
            return "Selected US federal examples only.\n" + topics.filter { $0.control != nil }.map { $0.title + " • " + $0.schedule }.joined(separator: "\n") + "\nNo listing is not proof of noncontrolled status."
        }
        return study ? "Use Study followed by a single topic, such as Study Kenalog or Study five vital signs. This lookup cannot advise on dosing, mixing, procedures or coding." : nil
    }
}

enum CareMath: String, CaseIterable {
    case kenalog = "Kenalog label math", lidocaine = "Lidocaine dilution math"
    case perKg = "Mass to mg/kg", weight = "Ordered mg/kg to mass", convert = "Unit converter"

    var fields: [String] {
        switch self {
        case .kenalog: ["Measured volume (mL)"]
        case .lidocaine: ["Lidocaine strength (% w/v)", "Lidocaine volume (mL)", "Total final volume (mL)"]
        case .perKg: ["Total mass (mg)", "Weight"]
        case .weight: ["Supplied order (mg/kg per dose)", "Weight"]
        case .convert: []
        }
    }

    func calculate(_ raw: [String], product: String = "", pounds: Bool = false) -> String? {
        let values = raw.prefix(fields.count).compactMap(StudyMath.positive)
        guard !values.isEmpty, values.count == fields.count else { return nil }
        let a = values[0]
        switch self {
        case .kenalog:
            guard ["Kenalog-10","Kenalog-40"].contains(product) else { return nil }
            let strength: Decimal = product == "Kenalog-10" ? 10 : 40
            return "\(a) mL × \(strength) mg/mL " + DeskMeasure.display(a * strength) + " mg in measured volume"
        case .lidocaine:
            let volume = values[1], total = values[2]
            guard total >= volume, [Decimal(1),Decimal(2)].contains(a) else { return nil }
            let mass = a * 10 * volume
            return "Starting strength \(a * 10) mg/mL\nTotal lidocaine \(mass) mg\nFinal concentration " + DeskMeasure.display(mass / total) + " mg/mL"
        case .perKg, .weight:
            let kg = pounds ? values[1] * 45359237 / 100000000 : values[1]
            return "Weight \(kg) kg\n" + (self == .perKg ? "\(a) mg ÷ \(kg) kg " + DeskMeasure.display(a / kg) + " mg/kg" : "\(a) mg/kg × \(kg) kg " + DeskMeasure.display(a * kg) + " mg per dose")
        case .convert: return nil
        }
    }
}
