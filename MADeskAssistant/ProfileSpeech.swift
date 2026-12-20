import Foundation
import Observation

/// Observe changes across windows. Never inherit the old device-wide opt-in.
@Observable
final class ProfileSpeech {
    static let shared = ProfileSpeech()
    private var choices: [String: Bool] = [:]

    subscript(owner: String) -> Bool {
        get {
            guard !owner.isEmpty else { return false }
            return choices[owner] ?? UserDefaults.standard.bool(forKey: "deskReadReplies.profile." + owner)
        }
        set {
            guard !owner.isEmpty else { return }
            UserDefaults.standard.set(newValue, forKey: "deskReadReplies.profile." + owner)
            choices[owner] = newValue
        }
    }
}
