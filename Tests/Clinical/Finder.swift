import Foundation

@main
struct FinderChecks {
    static func main() async throws {
        var checks = Checks()
        for (term, code) in [("EKG","93000"), ("blood draw","36415"), ("rapid strep","87880"),
                             ("99213","99213"), ("ecg","93000"), ("ear wax","69210")] {
            checks.expect(term, PracticeCPTLibrary.matches(term).map(\.code), [code])
        }
        checks.expect("reordered", PracticeCPTLibrary.matches("established office visit").count, 5)
        checks.expect("unrelated", PracticeCPTLibrary.matches("blood draw knee").count, 0)
        checks.expect("prefix", PracticeCPTLibrary.matches("9921").count, 5)
        checks.expect("profile separation", FinderRules.key("A", favorites: true) == FinderRules.key("B", favorites: true), false)
        checks.expect("recent order", FinderRules.recent("99213", in: ["E11.9", "99213"]), ["99213", "E11.9"])
        checks.expect("grounding", FinderRules.phrases("left ear pain\nheadache\n99213\nEKG\nEKG", from: "Left ear pain. EKG performed."), ["left ear pain", "ekg"])
        checks.expect("word boundary", FinderRules.phrases("ache", from: "headache"), [])
        checks.expect("IM injection", PracticeCPTLibrary.matches("IM injection").map(\.code), ["96372"])
        checks.expect("number", FinderRules.phrases("type diabetes", from: "Type 2 diabetes"), [])
        checks.expect("sentence", FinderRules.phrases("ear pain", from: "Ear. Pain"), [])
        checks.expect("negative", FinderRules.phrases("fever", from: "Denies fever"), [])
        checks.expect("laterality", FinderRules.phrases("ear pain", from: "Left ear pain"), [])
        let library = try HCPCSLibrary(url: URL(fileURLWithPath: "MADeskAssistant/HCPCS-2026-10.tsv"))
        checks.expect("CMS count", library.entries.count, 7448)
        checks.expect("CMS unique", library.byID.count, 7448)
        let exact = try await library.search("j 3490")
        checks.expect("HCPCS exact", exact.map(\.id), ["HCPCS/J3490"])
        checks.expect("HCPCS clipboard", HCPCSLibrary.display("HCPCS/J3490"), "J3490")
        checks.expect("ICD unchanged", HCPCSLibrary.display("J34.90"), "J34.90")
        let multiline = try await library.search("handgrips crutches")
        checks.expect("HCPCS continuation", multiline.contains { $0.code == "E0114" }, true)
        checks.expect("HCPCS only", library.entries.allSatisfy {
            $0.code.range(of: #"^[A-CE-Z][0-9]{4}$"#, options: .regularExpression) != nil
        }, true)
        let prefix = try await library.search("J34")
        checks.expect("HCPCS prefix", prefix.first?.code.hasPrefix("J34"), true)
        let dotted = try await library.search("J34.90")
        checks.expect("ICD punctuation does not select HCPCS", dotted.isEmpty, true)
        checks.expect("retired HCPCS", library.byID["HCPCS/A4397"] == nil, true)
        let decimal = try await library.search("givosiran 0.5 mg")
        let whole = try await library.search("givosiran 5 mg")
        checks.expect("decimal amount", decimal.contains { $0.code == "J0223" }, true)
        checks.expect("whole amount", whole.contains { $0.code == "J0223" }, false)
        checks.finish(expected: 30)
    }
}
