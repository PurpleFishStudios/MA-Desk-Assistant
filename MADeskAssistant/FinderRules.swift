import Foundation

enum FinderRules {
    static func key(_ profile: String, favorites: Bool) -> String {
        "codeFinder.\(favorites ? "favorites" : "recent").\(profile)"
    }

    static func recent(_ code: String, in list: [String]) -> [String] {
        [code] + list.filter { $0 != code }.prefix(9)
    }

    // Model output can only select whole phrases from the original fictional encounter.
    static func phrases(_ output: String, from source: String) -> [String] {
        let sentences = source.lowercased().replacingOccurrences(of: "’", with: "'").split { ".!;\n".contains($0) }
        let caution: Set<Substring> = [
            "no", "not", "never", "denies", "denied", "without", "doesn't", "didn't",
            "possible", "possibly", "suspected", "uncertain", "rule", "history", "planned", "pending"
        ]
        let sides: Set<Substring> = ["left", "right", "bilateral"]
        // Reject ambiguous contexts conservatively. Review against the source is still required.
        func supported(_ phrase: String) -> Bool {
            let requested = Set(phrase.split(separator: " "))
            let pattern = #"\b"# + NSRegularExpression.escapedPattern(for: phrase) + #"\b"#
            var found = false
            for sentence in sentences where sentence.range(of: pattern, options: .regularExpression) != nil {
                let words = Set(sentence.split { !$0.isLetter && $0 != "'" })
                guard words.isDisjoint(with: caution), words.intersection(sides).isSubset(of: requested),
                      !sentence.contains("?") else { return false }
                found = true
            }
            return found
        }
        var result = [String]()
        for line in output.split(whereSeparator: \.isNewline) {
            let phrase = line.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
            guard (3...60).contains(phrase.count), phrase.allSatisfy({ $0.isLetter || $0 == " " }),
                  supported(phrase), !result.contains(phrase) else { continue }
            result.append(phrase)
            if result.count == 5 { break }
        }
        return result
    }
}
