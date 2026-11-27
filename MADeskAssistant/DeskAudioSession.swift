//
//  DeskAudioSession.swift
//  MADeskAssistant
//
//  iPhone and iPad must turn on an audio session before the microphone can
//  record. macOS has no audio session, so these calls do nothing there.
//

import AVFoundation

enum DeskAudioSession {
    /// Call before reading `AVAudioEngine.inputNode` or starting the engine.
    static func activateForRecording() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playAndRecord, mode: .measurement, options: [.duckOthers, .defaultToSpeaker])
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        #endif
    }

    /// Call when the microphone is turned off so other audio can resume.
    static func deactivate() {
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}
