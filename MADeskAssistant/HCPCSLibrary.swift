import Foundation

nonisolated struct HCPCSLibrary: Sendable {
    struct Entry: Identifiable, Sendable {
        let code: String
        let short: String
        let description: String
        let words: [Substring]
        var id: String { "HCPCS/" + code }
    }

    let entries: [Entry]
    let byID: [String: Entry]

    static func display(_ id: String) -> String {
        id.hasPrefix("HCPCS/") ? String(id.dropFirst(6)) : id
    }

    @concurrent static func bundled() async throws -> Self {
        guard let url = Bundle.main.url(forResource: "HCPCS-2026-10", withExtension: "tsv") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Self(url: url)
    }

    init(url: URL) throws {
        let data = try String(contentsOf: url, encoding: .utf8)
        var records = [Entry]()
        var index = [String: Entry]()
        for line in data.split(separator: "\n") {
            let fields = line.split(separator: "\t")
            guard fields.count == 3 else { throw CocoaError(.fileReadCorruptFile) }
            let entry = Entry(code: String(fields[0]), short: String(fields[1]), description: String(fields[2]),
                              words: Self.tokens(String(fields[1]) + " " + fields[2]))
            guard index[entry.id] == nil else { throw CocoaError(.fileReadCorruptFile) }
            index[entry.id] = entry
            records.append(entry)
        }
        guard records.count == 7448 else { throw CocoaError(.fileReadCorruptFile) }
        entries = records
        byID = index
    }

    private static func tokens(_ text: String) -> [Substring] {
        // Preserve numeric quantities as units, including decimal points.
        text.lowercased().matches(of: #/[0-9]+(?:\.[0-9]+)?|[a-z]+/#).map { $0.output }
    }

    @concurrent func search(_ query: String) async throws -> [Entry] {
        let terms = Self.tokens(query)
        guard !terms.isEmpty else { return [] }
        let compact = query.filter { !$0.isWhitespace }.uppercased()
        if compact.range(of: #"^[A-Z][0-9][A-Z0-9]\."#, options: .regularExpression) != nil { return [] }
        if let exact = byID["HCPCS/" + compact] { return [exact] }
        if compact.range(of: #"^[A-Z][0-9]+$"#, options: .regularExpression) != nil {
            return Array(entries.lazy.filter { $0.code.hasPrefix(compact) }.prefix(50))
        }
        var matches = [(Entry, Int)]()
        for entry in entries {
            try Task.checkCancellation()
            if entry.code.hasPrefix(compact) {
                matches.append((entry, 100))
            } else if terms.allSatisfy({ term in
                entry.words.contains { term.first?.isNumber == true ? $0 == term : $0.hasPrefix(term) }
            }) {
                matches.append((entry, terms.filter(entry.words.contains).count))
            }
        }
        return matches.sorted { $0.1 > $1.1 }.prefix(50).map(\.0)
    }
}
