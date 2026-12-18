import Foundation

// From the repository root, compile with MADeskAssistant/DeskClip.swift.
@main
struct ClipChecks {
    @MainActor static func main() throws {
        precondition(DeskClip.spokenRequest("Hello, Teto!") == .greeting)
        precondition(DeskClip.spokenRequest("hi teto") == .greeting)
        precondition(DeskClip.spokenRequest("YAY TETO!") == .reaction)
        precondition(DeskClip.spokenRequest("She said hello Teto") == nil)
        precondition(DeskClip.spokenRequest("I'm thinking Miku") == nil)
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let source = URL(fileURLWithPath: "MADeskAssistant/MikuHum.wav")
        let expected = try Data(contentsOf: source)
        for slot in DeskClip.allCases {
            try slot.install(from: source, in: folder)
            let saved = try Data(contentsOf: slot.url(in: folder))
            precondition(saved == expected)
        }
        let bad = folder.appendingPathComponent("invalid.wav")
        try Data("RIFF0000WAVE".utf8).write(to: bad)
        do {
            try DeskClip.greeting.install(from: bad, in: folder)
            fatalError("Invalid replacement accepted")
        } catch {}
        let retained = try Data(contentsOf: DeskClip.greeting.url(in: folder))
        precondition(retained == expected)
        print("PASS voice triggers, three imports, rejected replacement and retained audio")
    }
}
