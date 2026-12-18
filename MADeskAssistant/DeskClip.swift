import AVFoundation
import SwiftUI
import UniformTypeIdentifiers

enum DeskClip: String, CaseIterable {
    case greeting, reaction, miku

    var prompt: String {
        switch self {
        case .greeting: "Hello Teto"
        case .reaction: "Yay Teto"
        case .miku: "I’m thinking Miku"
        }
    }

    var caption: String {
        switch self {
        case .greeting: "Hi! Your desk is ready."
        case .reaction: "Yay!"
        case .miku: "♫ Miku · Anamanaguchi feat. Hatsune Miku ♫"
        }
    }

    static func spokenRequest(_ text: String) -> Self? {
        let words = text.lowercased().split { $0.isWhitespace || $0.isPunctuation }
        switch words {
        case ["hello", "teto"], ["hi", "teto"]: return .greeting
        case ["yay", "teto"]: return .reaction
        default: return nil
        }
    }

    static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "DeskVoiceClips", directoryHint: .isDirectory)
    }

    func url(in folder: URL) -> URL { folder.appendingPathComponent(rawValue + ".wav") }

    func install(from source: URL, in folder: URL) throws {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let limit = 12 * 1024 * 1024
        let file = try FileHandle(forReadingFrom: source)
        defer { try? file.close() }
        guard let data = try file.read(upToCount: limit + 1), data.count <= limit,
              data.starts(with: "RIFF".utf8), data.dropFirst(8).starts(with: "WAVE".utf8),
              let sound = try? AVAudioPlayer(data: data), (0.1...12).contains(sound.duration),
              (1...2).contains(sound.numberOfChannels) else { throw CocoaError(.fileReadCorruptFile) }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: url(in: folder), options: .atomic)
    }
}

struct DeskClipSettings: View {
    @AppStorage("deskUseVoiceClips") private var enabled = true
    @State private var slot = DeskClip.greeting
    @State private var importing = false
    @State private var message = ""

    var body: some View {
        DisclosureGroup("Teto · local recordings") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Import your own Synthesizer V exports. Clips are shared by all profiles on this device. Use fictional audio only.")
                Toggle("Use imported clips", isOn: $enabled)
                Picker("Trigger", selection: $slot) {
                    ForEach(DeskClip.allCases, id: \.self) { Text($0.prompt).tag($0) }
                }
                .onChange(of: slot) { _, _ in message = "" }
                Text(slot == .miku ? "Falls back to the built-in hum." : "With read-aloud on, the reply is “\(slot.caption)”")
                Button(FileManager.default.fileExists(atPath: slot.url(in: DeskClip.folder).path)
                       ? "Replace WAV…" : "Import WAV…") { importing = true }
                Text(message.isEmpty ? "Mono or stereo WAV, up to 12 seconds and 12 MB." : message)
            }
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.wav]) { result in
            do {
                try slot.install(from: result.get(), in: DeskClip.folder)
                message = "Saved for “\(slot.prompt)”."
            } catch {
                message = "Clip unchanged. Choose a readable WAV up to 12 seconds and 12 MB."
            }
        }
    }
}
