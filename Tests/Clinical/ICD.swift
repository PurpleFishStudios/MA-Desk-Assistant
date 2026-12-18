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
        checks.expect("ICD-substring", HomeICDLookup.describes("Headache", allOf: ["ache"]), false)
        checks.expect("ICD-side", HomeICDLookup.describes("Right ear pain", allOf: ["left", "ear", "pain"]), false)
        let lookup = HomeICDLookup()
        let complete = try await lookup.referenceMatches(for: "E11.9")
        checks.expect("ICD-exact", complete.matches.map(\.code), ["E11.9"])
        let partial = try await lookup.referenceMatches(for: "S72.001")
        checks.expect("ICD-incomplete", partial.matches.map(\.code), [])
        checks.expect("ICD-warning", partial.note?.contains("needs a more specific code"), true)
        let spaced = try await lookup.search("e 11.9")
        checks.expect("spaced ICD", spaced.contains("1. E11.9 "), true)
        let left = try await lookup.search("left ear pain")
        checks.expect("left ear", left.contains("H92.02"), true)
        checks.expect("exclude right", left.contains("H92.01 "), false)
        let sided = try await lookup.search("right-sided ear pain")
        checks.expect("right-sided", sided.contains("H92.01"), true)
        let punctuated = try await lookup.search("ear pain, left")
        checks.expect("punctuated side", punctuated.contains("H92.02"), true)
        checks.finish(expected: 17)
    }
}
