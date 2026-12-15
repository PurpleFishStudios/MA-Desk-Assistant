import Foundation

@main
struct ReferenceChecks {
    @MainActor static func main() async throws {
        var checks = Checks()
        for site in ["ear", "arm", "eye", "hip", "leg"] {
            let words = HomeICDLookup.meaningfulWords(in: "\(site) pain")
            checks.expect("ICD-site-\(site)", words, [site, "pain"])
        }
        let ear = HomeICDLookup.meaningfulWords(in: "ear pain")
        checks.expect("ICD-unrelated pain", HomeICDLookup.describes("Pain in left knee", allOf: ear), false)
        checks.expect("ICD-positive control", HomeICDLookup.describes("Right ear pain", allOf: ear), true)
        let lookup = HomeICDLookup()
        let complete = try await lookup.referenceMatches(for: "E11.9")
        checks.expect("ICD-exact", complete.matches.map(\.code), ["E11.9"])
        let partial = try await lookup.referenceMatches(for: "S72.001")
        checks.expect("ICD-incomplete", partial.matches.map(\.code), [])
        checks.expect("ICD-warning", partial.note?.contains("needs a more specific code"), true)
        checks.finish(expected: 10)
    }
}
