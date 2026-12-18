import AVFoundation
import Foundation
import Observation
import Speech

// A single input tap owns this gate. A short release time preserves
// softer syllables without letting a single noise open the entire turn.
nonisolated final class HomeTurnGate {
    private var remaining = 0.0
    private let threshold: Double

    init(threshold: Double) { self.threshold = threshold }

    func accepts(_ db: Double, duration: Double) -> Bool {
        if db > threshold { remaining = 0.6 }
        defer { remaining = max(0, remaining - duration) }
        return remaining > 0
    }
}

@MainActor
@Observable
final class HomeSpeech {
    private(set) var isListening = false
    private(set) var isStarting = false
    private(set) var isFinalizing = false
    private(set) var status = "Voice is off."
    private(set) var liveText = ""
    private(set) var inputLevel = 0.0
    var pauseSeconds = 1.5
    var soundThresholdDB = -42.0

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var recognition: SFSpeechRecognitionTask?
    @ObservationIgnored private var preparation: Task<Void, Never>?
    @ObservationIgnored private var monitor: Task<Void, Never>?
    @ObservationIgnored private var deadline: Task<Void, Never>?
    @ObservationIgnored private var sessionID = UUID()
    @ObservationIgnored private var startID = UUID()
    @ObservationIgnored private var tapInstalled = false
    @ObservationIgnored private var textHandler: ((String) -> Void)?
    @ObservationIgnored private var turnHandler: ((String) -> Bool)?
    @ObservationIgnored private var stoppedHandler: (() -> Void)?
    @ObservationIgnored private var latest = ""
    @ObservationIgnored private var startedAt = 0.0
    @ObservationIgnored private var lastSoundAt = 0.0
    @ObservationIgnored private var lastTextAt = 0.0
    @ObservationIgnored private var controlsOnly = false
    @ObservationIgnored private var turnOverlappedProcessing = false

    // Match a whole utterance, not a substring inside dictated content.
    static func isStopCommand(_ input: String) -> Bool {
        var words = input.lowercased()
            .replacingOccurrences(of: #"[^\p{L}\p{N}\s]"#, with: " ", options: .regularExpression)
            .split(whereSeparator: { $0.isWhitespace }).map(String.init)
        if words.starts(with: ["hey", "computer"]) { words.removeFirst(2) }
        if words.first == "please" { words.removeFirst() }
        if words.last == "please" { words.removeLast() }
        let phrase = words.joined(separator: " ")
        return [
            "stop listening", "stop listening now", "you can stop now",
            "you can stop listening", "you can stop listening now",
            "stop the microphone", "turn off the microphone", "turn off microphone",
            "microphone off", "stop recording"
        ].contains(phrase)
    }

    static func removingWakePrefix(_ text: String) -> String {
        text.replacingOccurrences(of: #"(?i)^\s*hey\s+computer\b[\s,.:;!?]*"#,
                                  with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func toggle(onText: @escaping (String) -> Void,
                onUtterance: ((String) -> Bool)? = nil,
                onStoppedByVoice: (() -> Void)? = nil) {
        if isListening || isStarting { stop(); return }
        stop()
        let id = UUID()
        startID = id
        textHandler = onText
        turnHandler = onUtterance
        stoppedHandler = onStoppedByVoice
        liveText = ""
        isStarting = true
        status = "Checking microphone and speech access…"
        preparation = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { if self.startID == id { self.isStarting = false; self.preparation = nil } }
            guard Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil,
                  Bundle.main.object(forInfoDictionaryKey: "NSSpeechRecognitionUsageDescription") != nil else {
                self.status = "Missing microphone or speech privacy description."
                return
            }
            var microphone = AVCaptureDevice.authorizationStatus(for: .audio)
            if microphone == .notDetermined {
                let granted = await AVCaptureDevice.requestAccess(for: .audio)
                guard self.startID == id, !Task.isCancelled else { return }
                microphone = granted ? .authorized : .denied
            }
            guard microphone == .authorized else {
                self.status = "Allow MADeskAssistant in System Settings > Privacy & Security > Microphone."
                return
            }
            var authorization = SFSpeechRecognizer.authorizationStatus()
            if authorization == .notDetermined {
                authorization = await withCheckedContinuation { continuation in
                    SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
                }
            }
            guard self.startID == id, !Task.isCancelled else { return }
            guard authorization == .authorized else {
                self.status = "Speech recognition is denied or restricted. Check Privacy & Security > Speech Recognition."
                return
            }
            self.isStarting = false
            self.isListening = true
            self.beginSession()
        }
    }

    func setControlsOnly(_ value: Bool) {
        controlsOnly = value
        if value && !latest.isEmpty { turnOverlappedProcessing = true }
        if isListening && !isFinalizing {
            status = value
                ? "MIC ON — processing a reply; listening only for a stop-listening command."
                : "MIC ON — speak, then pause. Say ‘stop listening’ to turn the microphone off."
        }
    }

    func stop(reason: String = "Microphone off. Unsent text remains for review.") {
        startID = UUID()
        sessionID = UUID()
        preparation?.cancel(); preparation = nil
        closeSession()
        DeskAudioSession.deactivate()
        isStarting = false
        isListening = false
        isFinalizing = false
        inputLevel = 0
        controlsOnly = false
        textHandler = nil
        turnHandler = nil
        stoppedHandler = nil
        status = reason
    }

    func discardForProfileSwitch() {
        stop(reason: "Voice is off.")
        latest = ""
        liveText = ""
    }

    private func beginSession() {
        let id = UUID()
        sessionID = id
        closeSession()
        guard isListening, let recognizer, recognizer.isAvailable,
              recognizer.supportsOnDeviceRecognition else {
            stop(reason: "Local English speech recognition is unavailable. No network fallback started. You can still type.")
            return
        }
        latest = ""
        liveText = ""
        turnOverlappedProcessing = false
        isFinalizing = false
        inputLevel = 0
        startedAt = ProcessInfo.processInfo.systemUptime
        lastSoundAt = startedAt
        lastTextAt = startedAt
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.contextualStrings = ["hey computer", "stop listening", "you can stop now", "turn off the microphone"]
        self.request = request
        do {
            try DeskAudioSession.activateForRecording()
        } catch {
            stop(reason: "Microphone could not start: \(error.localizedDescription)"); return
        }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            stop(reason: "No usable microphone input."); return
        }
        let gate = HomeTurnGate(threshold: soundThresholdDB)
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
            let db = Self.decibels(buffer)
            let duration = Double(buffer.frameLength) / buffer.format.sampleRate
            if gate.accepts(db, duration: duration) { request.append(buffer) }
            Task { @MainActor [weak self] in
                guard let self, self.sessionID == id, !self.isFinalizing else { return }
                self.inputLevel = min(1, max(0, pow(10, db / 20) * 14))
                if db > self.soundThresholdDB {
                    self.lastSoundAt = ProcessInfo.processInfo.systemUptime
                }
            }
        }
        tapInstalled = true
        do {
            engine.prepare()
            try engine.start()
        } catch {
            stop(reason: "Microphone failed to start: \(error.localizedDescription)"); return
        }
        setControlsOnly(controlsOnly)
        recognition = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            let failure = error?.localizedDescription
            Task { @MainActor [weak self] in
                guard let self, self.isListening, self.sessionID == id else { return }
                if let text, !text.isEmpty {
                    if text != self.latest { self.lastTextAt = ProcessInfo.processInfo.systemUptime }
                    self.latest = text
                    self.liveText = text
                    if self.controlsOnly { self.turnOverlappedProcessing = true }
                    if !self.controlsOnly && !self.turnOverlappedProcessing && !Self.isStopCommand(text) {
                        self.textHandler?(text)
                    }
                }
                if final {
                    self.finishTurn(id: id)
                } else if let failure {
                    self.stop(reason: "Recognition stopped: \(failure). Unsent text retained; press Ask after reviewing it.")
                }
            }
        }
        monitor = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
                guard let self, self.sessionID == id, self.isListening else { return }
                guard !self.isFinalizing else { continue }
                let now = ProcessInfo.processInfo.systemUptime
                let hasText = !self.latest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                if (hasText && now - max(self.lastSoundAt, self.lastTextAt) >= self.pauseSeconds)
                    || now - self.startedAt >= 45 {
                    self.finalizeAudio()
                }
            }
        }
    }

    private func finalizeAudio() {
        guard isListening, !isFinalizing else { return }
        isFinalizing = true
        inputLevel = 0
        status = "Finishing your spoken turn…"
        let id = sessionID
        if engine.isRunning { engine.stop() }
        request?.endAudio()
        deadline = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            guard let self, self.isListening, self.sessionID == id else { return }
            // A stop request is allowed to fail safe; unfinalized questions are never auto-sent.
            if Self.isStopCommand(self.latest) {
                self.stopByVoice()
            } else {
                self.stop(reason: "Recognition did not finalize. Microphone off; review the text and press Ask. Nothing was auto-sent.")
            }
        }
    }

    private func finishTurn(id: UUID) {
        guard isListening, sessionID == id else { return }
        let text = latest.trimmingCharacters(in: .whitespacesAndNewlines)
        let skipQuestion = controlsOnly || turnOverlappedProcessing
        sessionID = UUID()
        closeSession()
        isFinalizing = false
        if Self.isStopCommand(text) { stopByVoice(); return }
        if text.isEmpty || skipQuestion {
            beginSession()
            return
        }
        textHandler?(text)
        let keepListening = turnHandler?(text) ?? false
        if keepListening && isListening {
            beginSession()
        } else if isListening {
            stop(reason: "Microphone off. Review the recognized text, then press Ask.")
        }
    }

    private func stopByVoice() {
        let callback = stoppedHandler
        stop(reason: "Microphone off by voice command. Click the microphone to listen again.")
        callback?()
    }

    private func closeSession() {
        monitor?.cancel(); monitor = nil
        deadline?.cancel(); deadline = nil
        recognition?.cancel(); recognition = nil
        if engine.isRunning { engine.stop() }
        if tapInstalled { engine.inputNode.removeTap(onBus: 0); tapInstalled = false }
        request = nil
    }

    nonisolated private static func decibels(_ buffer: AVAudioPCMBuffer) -> Double {
        guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return -100 }
        var sum = 0.0
        for index in 0..<Int(buffer.frameLength) {
            let sample = Double(channel[index])
            sum += sample * sample
        }
        return 20 * log10(max(sqrt(sum / Double(buffer.frameLength)), 0.00001))
    }
}
