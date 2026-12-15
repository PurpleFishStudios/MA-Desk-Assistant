import AVFoundation
import SwiftUI

@MainActor
final class DeskPerformer {
    private let synth = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?

    func stop() {
        synth.stopSpeaking(at: .immediate)
        player?.stop()
    }

    func speak(_ text: String) {
        stop()
        let line = AVSpeechUtterance(string: text)
        let voices = AVSpeechSynthesisVoice.speechVoices()
        let miku = voices.first { $0.name.localizedCaseInsensitiveContains("Hatsune Miku") }
        line.voice = miku ?? voices.first { $0.language == "en-US" && $0.gender == .female }
            ?? AVSpeechSynthesisVoice(language: "en-US")
        line.pitchMultiplier = miku == nil ? 1.38 : 1
        line.rate = 0.49
        synth.speak(line)
    }

    func hum(_ song: DeskSong) {
        stop()
        guard let url = Bundle.main.url(forResource: song.rawValue, withExtension: "wav") else { return }
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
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
