import Foundation

struct DrugLabel: Decodable, Identifiable {
    let title, route, ingredient, setID, published: String
    let version: Int
    let uses, mechanism, effects, avoid, warning, supplement: String
    var id: String { setID }

    var source: URL? {
        guard UUID(uuidString: setID) != nil else { return nil }
        return URL(string: "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=" + setID)
    }

    static func load(_ url: URL) throws -> [String: DrugLabel] {
        try JSONDecoder().decode([String: DrugLabel].self, from: Data(contentsOf: url))
    }

    static let catalog: [String: DrugLabel] = {
        guard let url = Bundle.main.url(forResource: "DrugLabels", withExtension: "json"),
              let labels = try? load(url) else { return [:] }
        return labels
    }()
}
