import AVFoundation
import Foundation
import Observation
import Speech

@MainActor
@Observable
final class DeskVoiceCapture {
    enum Mode { case off, armed, dictating }
    private(set) var mode: Mode = .off
    private(set) var status = "Microphone off."
    private(set) var isStarting = false
    private(set) var isFinalizing = false
    private(set) var heard = ""
    private(set) var inputLevel = 0.0
    private(set) var completedChunks = 0

    // Conservative prototype defaults; these are not a trained VAD model.
    var commandPause = 1.2
    var dictationPause = 3.0
    var soundThresholdDB = -42.0

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var recognition: SFSpeechRecognitionTask?
    @ObservationIgnored private var watchdog: Task<Void, Never>?
    @ObservationIgnored private var finishTimeout: Task<Void, Never>?
    @ObservationIgnored private var token = UUID()
    @ObservationIgnored private var startupID = UUID()
    @ObservationIgnored private var tap = false
    @ObservationIgnored private var onDraft: ((String) -> Void)?
    @ObservationIgnored private var onSummary: (() -> Void)?
    @ObservationIgnored private var onInterrupt: (() -> Void)?
    @ObservationIgnored private var base = ""
    @ObservationIgnored private var latest = ""
    @ObservationIgnored private var sessionStarted = 0.0
    @ObservationIgnored private var lastSound = 0.0
    @ObservationIgnored private var lastTextChange = 0.0

    func start(armed: Bool, initialText: String,
               allowPermissionPrompt: Bool = true,
               onDraft: @escaping (String) -> Void,
               onSummary: @escaping () -> Void,
               onInterrupt: @escaping () -> Void = {}) async {
        stop()
        let id = UUID()
        startupID = id
        isStarting = true
        defer { if startupID == id { isStarting = false } }
        guard Bundle.main.object(forInfoDictionaryKey: "NSMicrophoneUsageDescription") != nil,
              Bundle.main.object(forInfoDictionaryKey: "NSSpeechRecognitionUsageDescription") != nil else {
            status = "Missing microphone or speech privacy description. Nothing started."
            return
        }
        var microphone = AVCaptureDevice.authorizationStatus(for: .audio)
        if microphone == .notDetermined {
            guard allowPermissionPrompt else {
                status = "Automatic start skipped. Click Enable Hey Computer once to grant microphone access."
                return
            }
            let allowed = await AVCaptureDevice.requestAccess(for: .audio)
            guard startupID == id, !Task.isCancelled else { return }
            microphone = allowed ? .authorized : .denied
        }
        guard microphone == .authorized else {
            status = "Microphone access is blocked. Enable MADeskAssistant in System Settings > Privacy & Security > Microphone."
            return
        }
        var speech = SFSpeechRecognizer.authorizationStatus()
        if speech == .notDetermined {
            guard allowPermissionPrompt else {
                status = "Automatic start skipped. Click Enable Hey Computer once to grant speech recognition access."
                return
            }
            speech = await withCheckedContinuation { continuation in
                SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0) }
            }
        }
        guard startupID == id, !Task.isCancelled else { return }
        guard speech == .authorized else {
            status = "Speech recognition is denied or restricted. Check System Settings > Privacy & Security > Speech Recognition."
            return
        }
        guard let recognizer, recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            status = "Local English recognition is unavailable. No network fallback started. Use typing or audio-file import."
            return
        }
        self.onDraft = onDraft
        self.onSummary = onSummary
        self.onInterrupt = onInterrupt
        base = initialText
        completedChunks = 0
        mode = armed ? .armed : .dictating
        isStarting = false
        beginSession()
    }

    func stop() {
        startupID = UUID()
        token = UUID()
        tearDown()
        DeskAudioSession.deactivate()
        mode = .off
        isStarting = false
        isFinalizing = false
        inputLevel = 0
        onDraft = nil
        onSummary = nil
        onInterrupt = nil
        status = "Microphone off. Visible draft retained for review."
    }

    func finishCurrentTurn() {
        guard mode != .off, !latest.isEmpty else { return }
        finalizeAudio()
    }

    private func beginSession() {
        let id = UUID()
        token = id
        tearDown()
        guard mode != .off, let recognizer,
              recognizer.isAvailable, recognizer.supportsOnDeviceRecognition else {
            stop(); status = "Local recognizer unavailable. Listening stopped."; return
        }
        latest = ""
        isFinalizing = false
        inputLevel = 0
        sessionStarted = ProcessInfo.processInfo.systemUptime
        lastSound = sessionStarted
        lastTextChange = sessionStarted
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.requiresOnDeviceRecognition = true
        request.shouldReportPartialResults = true
        request.contextualStrings = ["hey computer", "start dictation", "stop dictation", "summarize my notes", "add more", "continue dictation", "stop listening", "cough", "fever", "muscle aches"]
        self.request = request
        do {
            try DeskAudioSession.activateForRecording()
        } catch {
            stop(); status = "Microphone could not start: \(error.localizedDescription)"; return
        }
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        guard format.sampleRate > 0, format.channelCount > 0 else {
            stop(); status = "No usable microphone input."; return
        }
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
            request.append(buffer)
            let db = Self.decibels(buffer)
            Task { @MainActor [weak self] in
                guard let self, self.token == id, !self.isFinalizing else { return }
                self.inputLevel = min(1, max(0, (db + 65) / 50))
                if db > self.soundThresholdDB {
                    self.lastSound = ProcessInfo.processInfo.systemUptime
                }
            }
        }
        tap = true
        do {
            engine.prepare()
            try engine.start()
        } catch {
            stop(); status = "Microphone start failed: \(error.localizedDescription)"; return
        }
        status = mode == .armed
            ? "MIC ON — waiting for Hey Computer. Pause after a command."
            : "MIC ON — dictating. Pauses retain chunks; keep talking to append more."
        recognition = recognizer.recognitionTask(with: request) { [weak self] result, error in
            let text = result?.bestTranscription.formattedString
            let final = result?.isFinal ?? false
            let failure = error?.localizedDescription
            Task { @MainActor [weak self] in
                guard let self, self.token == id, self.mode != .off else { return }
                if let text {
                    self.heard = text
                    if text != self.latest {
                        self.lastTextChange = ProcessInfo.processInfo.systemUptime
                    }
                    self.latest = text
                    if self.mode == .dictating {
                        self.onDraft?(self.join(self.base, self.splitCommand(text).content))
                    }
                }
                if final {
                    self.finishUtterance(id: id)
                } else if let failure {
                    if self.isFinalizing {
                        // Keep the last visible partial, but never execute a command on error.
                        self.finishUtterance(id: id, executeCommand: false)
                    } else {
                        self.stop()
                        self.status = "Speech stopped: \(failure). Visible draft retained; restart explicitly."
                    }
                }
            }
        }
        watchdog = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
                guard let self, self.token == id else { return }
                if self.isFinalizing { continue }
                let now = ProcessInfo.processInfo.systemUptime
                let hasText = !self.latest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                let isCommand = self.splitCommand(self.latest).command != nil
                let pause = (self.mode == .armed || isCommand) ? self.commandPause : self.dictationPause
                let quietFor = now - max(self.lastSound, self.lastTextChange)
                if hasText && quietFor >= pause {
                    self.finalizeAudio()
                } else if now - self.sessionStarted >= 45 {
                    self.finalizeAudio()
                }
            }
        }
    }

    private func finalizeAudio() {
        guard mode != .off, !isFinalizing else { return }
        isFinalizing = true
        inputLevel = 0
        let id = token
        status = "Finishing this turn… listening resumes after recognition settles."
        if engine.isRunning { engine.stop() }
        request?.endAudio()
        finishTimeout = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            guard let self, self.token == id, self.isFinalizing else { return }
            // A timeout retains partial dictation but never executes an unfinalized command.
            self.finishUtterance(id: id, executeCommand: false)
        }
    }

    private func finishUtterance(id: UUID, executeCommand: Bool = true) {
        guard token == id, mode != .off else { return }
        token = UUID()
        tearDown()
        isFinalizing = false
        let parsed = splitCommand(latest)
        let hasUnfinishedWake = parsed.command == nil && latest.range(of: #"(?i)\bhey\s+computer\b"#, options: .regularExpression) != nil
        if mode == .dictating {
            let content = parsed.content.trimmingCharacters(in: .whitespacesAndNewlines)
            if !content.isEmpty {
                base = join(base, content)
                completedChunks += 1
            }
            onDraft?(base)
        }
        let incompleteCommand = (!executeCommand && parsed.command != nil) || hasUnfinishedWake
        if executeCommand {
            switch parsed.command {
            case "start dictation", "continue dictation", "add more":
                onInterrupt?()
                mode = .dictating
            case "stop dictation": mode = .armed
            case "summarize my notes", "summarize notes":
                mode = .armed
                onSummary?()
            case "stop listening": stop(); return
            default: break
            }
        }
        beginSession()
        if incompleteCommand && mode != .off {
            status += " Command was not finalized or recognized; repeat it, then pause."
        }
    }

    private func splitCommand(_ text: String) -> (content: String, command: String?) {
        let commands = ["start dictation", "stop dictation", "summarize my notes", "summarize notes", "continue dictation", "add more", "stop listening"]
        let pattern = #"(?i)\bhey\s+computer\b[\s,.:;!?]*(start dictation|stop dictation|summarize my notes|summarize notes|continue dictation|add more|stop listening)[\s,.:;!?]*$"#
        guard let range = text.range(of: pattern, options: .regularExpression) else {
            if let wake = text.range(of: #"(?i)\bhey\s+computer\b"#, options: .regularExpression) {
                return (String(text[..<wake.lowerBound]), nil)
            }
            return (text, nil)
        }
        let commandText = String(text[range]).lowercased()
        return (String(text[..<range.lowerBound]), commands.first { commandText.contains($0) })
    }

    private func join(_ a: String, _ b: String) -> String {
        [a, b].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }.joined(separator: " ")
    }

    nonisolated private static func decibels(_ buffer: AVAudioPCMBuffer) -> Double {
        guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else { return -100 }
        var sum = 0.0
        for index in 0..<Int(buffer.frameLength) {
            let value = Double(channel[index])
            sum += value * value
        }
        return 20 * log10(max(sqrt(sum / Double(buffer.frameLength)), 0.00001))
    }

    private func tearDown() {
        watchdog?.cancel(); watchdog = nil
        finishTimeout?.cancel(); finishTimeout = nil
        recognition?.cancel(); recognition = nil
        if engine.isRunning { engine.stop() }
        if tap { engine.inputNode.removeTap(onBus: 0); tap = false }
        request = nil
    }
}
