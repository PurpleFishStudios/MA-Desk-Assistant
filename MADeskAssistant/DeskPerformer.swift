import AVFoundation
import FluidAudio
import SwiftUI

enum DeskVoice: String, CaseIterable {
    case system, bella = "af_bella", heart = "af_heart"

    static let defaultVoice: DeskVoice = .heart

    static func selected(in defaults: UserDefaults) -> DeskVoice {
        guard let saved = defaults.string(forKey: "deskVoice") else { return defaultVoice }
        return DeskVoice(rawValue: saved) ?? defaultVoice
    }

    var title: String {
        switch self {
        case .system: "System"
        case .bella: "Bella · Miku-inspired"
        case .heart: "Heart · Natural"
        }
    }

    static var supported: Bool {
        #if targetEnvironment(simulator) || !arch(arm64)
        return false
        #else
        // Avoid the Core ML crashes reported on 26.4–26.5.
        if #available(macOS 26.6, iOS 26.6, *) { return true }
        return false
        #endif
    }
}

@MainActor @Observable
final class DeskVoiceBank {
    static let shared = DeskVoiceBank()
    private let manager: KokoroAneManager

    private init() {
        // The English phonemizer can include unknown words in its warnings.
        AppLogger.mirrorsToConsole = false
        AppLogger.minimumLevel = .fault
        manager = KokoroAneManager(computeUnits: .aneTailCpu, version: .v3, foldedGenerator: false)
    }

    private var loading: Task<Void, Error>?
    private var ready = false
    var status = "First use downloads English voice files (about 240 MB on disk). Replies are synthesized on this device."

    func render(_ text: String, voice: DeskVoice, speed: Float) async throws -> KokoroAneSynthesisResult {
        if !ready {
            if loading == nil {
                status = "Preparing voices… The first reply may take longer."
                loading = Task { [manager] in
                    try await manager.initialize(preloadVoices: ["af_bella", "af_heart"])
                }
            }
            defer { loading = nil }
            do {
                try await loading?.value
                ready = true
                status = "Voices ready on this device."
            } catch {
                status = "Couldn’t load voices. Check your connection and try again."
                throw error
            }
        }
        try Task.checkCancellation()
        status = "Voices ready on this device."
        return try await manager.synthesizeDetailed(text: text, voice: voice.rawValue, speed: speed)
    }
}

struct DeskVoiceSettings: View {
    @AppStorage("deskVoice") private var voice = DeskVoice.defaultVoice
    @AppStorage("deskBellaPitch") private var pitch = 2.0
    @AppStorage("deskVoiceSpeed") private var speed = 1.0

    var body: some View {
        VStack(alignment: .leading) {
            if DeskVoice.supported {
                Picker("Reply voice", selection: $voice) {
                    ForEach(DeskVoice.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                if voice != .system {
                    if voice == .bella {
                        Text("Pitch · +\(Int(pitch)) semitones")
                        Slider(value: $pitch, in: 0...6, step: 1).accessibilityLabel("Bella pitch")
                    }
                    Text("Speed · \(speed, specifier: "%.2f")×")
                    Slider(value: $speed, in: 0.8...1.2, step: 0.05).accessibilityLabel("Reply speed")
                    Text(DeskVoiceBank.shared.status)
                }
            } else {
                Text("System voice only. Bella and Heart require an Apple silicon device running 26.6 or later.")
            }
            DeskClipSettings()
        }
        .font(.caption)
    }
}

@MainActor
final class DeskPerformer {
    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?

    private var speechTask: Task<Void, Never>?
    private var engine: AVAudioEngine?

    func stop() {
        speechTask?.cancel()
        speechTask = nil
        engine?.stop()
        engine = nil
        synth.stopSpeaking(at: .immediate)
        player?.stop()
    }

    private func playImported(_ clip: DeskClip) -> Double? {
        guard UserDefaults.standard.object(forKey: "deskUseVoiceClips") as? Bool != false,
              let sound = try? AVAudioPlayer(contentsOf: clip.url(in: DeskClip.folder)),
              sound.play() else { return nil }
        player = sound
        return sound.duration
    }

    func speak(_ text: String, clip: DeskClip? = nil) {
        stop()
        if let clip, playImported(clip) != nil { return }
        let defaults = UserDefaults.standard
        let voice = DeskVoice.selected(in: defaults)
        guard DeskVoice.supported, voice != .system else {
            speakSystem(text)
            return
        }
        let pitch = voice == .bella ? (defaults.object(forKey: "deskBellaPitch") as? Double ?? 2) : 0
        let speed = defaults.object(forKey: "deskVoiceSpeed") as? Double ?? 1
        speechTask = Task { [weak self] in
            do {
                let audio = try await DeskVoiceBank.shared.render(text, voice: voice, speed: Float(speed))
                try Task.checkCancellation()
                try self?.play(audio, pitch: Float(pitch * 100))
            } catch {
                guard !Task.isCancelled else { return }
                DeskVoiceBank.shared.status = "Voice unavailable. Using System for this reply. Will retry next time."
                self?.speakSystem(text)
            }
        }
    }

    private func play(_ audio: KokoroAneSynthesisResult, pitch: Float) throws {
        guard !audio.samples.isEmpty,
              let format = AVAudioFormat(standardFormatWithSampleRate: Double(audio.sampleRate), channels: 1),
              let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(audio.samples.count)),
              let channel = buffer.floatChannelData?[0] else { throw CocoaError(.fileReadCorruptFile) }
        buffer.frameLength = buffer.frameCapacity
        channel.update(from: audio.samples, count: audio.samples.count)
        let engine = AVAudioEngine()
        let source = AVAudioPlayerNode()
        let effect = AVAudioUnitTimePitch()
        effect.pitch = pitch
        engine.attach(source)
        engine.attach(effect)
        engine.connect(source, to: effect, format: format)
        engine.connect(effect, to: engine.mainMixerNode, format: format)
        try engine.start()
        self.engine = engine
        let finish: @MainActor @Sendable () -> Void = { [weak self, weak engine] in
            guard let self, self.engine === engine else { return }
            self.engine?.stop()
            self.engine = nil
        }
        source.scheduleBuffer(buffer, completionCallbackType: .dataPlayedBack) { _ in
            Task { @MainActor in finish() }
        }
        source.play()
    }

    private func speakSystem(_ text: String) {
        let line = AVSpeechUtterance(string: text)
        let voices = AVSpeechSynthesisVoice.speechVoices()
        let miku = voices.first { $0.name.localizedCaseInsensitiveContains("Hatsune Miku") }
        line.voice = miku ?? voices.first { $0.language == "en-US" && $0.gender == .female }
            ?? AVSpeechSynthesisVoice(language: "en-US")
        line.pitchMultiplier = miku == nil ? 1.38 : 1
        line.rate = 0.49
        synth.speak(line)
    }

    func hum(_ song: DeskSong) -> Double {
        stop()
        if song == .miku, let duration = playImported(.miku) { return duration }
        guard let url = Bundle.main.url(forResource: song.rawValue, withExtension: "wav") else { return song.duration }
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
        return player?.duration ?? song.duration
    }
}

struct EyeRally: View {
    let elapsed: Double
    let tint: Color

    var body: some View {
        let beat = elapsed / 0.68
        let phase = beat.truncatingRemainder(dividingBy: 2)
        let x = (1 - abs(phase - 1)) * 148 - 74
        let y = (1 - abs((beat * 1.35 + 0.35).truncatingRemainder(dividingBy: 2) - 1)) * 100 - 50
        ZStack {
            ForEach([-1, 1], id: \.self) { side in
                Capsule().fill(.white)
                    .frame(width: 15, height: 56)
                    .offset(x: Double(side) * 90, y: y * (0.58 + Double(side) * x / 176))
            }
            Circle().fill(tint).frame(width: 17, height: 17).offset(x: x, y: y)
        }
        .shadow(color: tint, radius: 9)
    }
}
