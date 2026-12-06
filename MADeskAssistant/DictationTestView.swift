import SwiftUI
import UniformTypeIdentifiers

struct DictationTestView: View {
    @Environment(DeskDictationModule.self) private var dictation
    @State private var voice = DeskVoiceCapture()
    @State private var soap = DeskSOAPPreview()
    @State private var showImporter = false
    @State private var importError: String?
    @State private var rosDraft = ""
    @State private var screenActive = false
    @State private var startTask: Task<Void, Never>?
    @State private var summaryTask: Task<Void, Never>?
    @State private var summaryRequestID = UUID()
    @State private var showListeningHelp = false
    @AppStorage("desk.voice.resumeInWorkshop.v1") private var resumeListening = false
    let profileName: String

    private var capturing: Bool { voice.mode != .off || voice.isStarting }
    private var locked: Bool { capturing || dictation.isBusy }

    var body: some View {
        @Bindable var dictation = dictation
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                DeskScreenHeader(
                    title: "Dictation Workshop",
                    subtitle: "Profile: \(profileName)",
                    systemImage: "waveform"
                )
                DeskNotice("Fictional data only. Draft workspace: no case saving, chart submission, or external AI service. Listening starts manually, or on entering this screen if you explicitly enable automatic resume. Previously granted system permissions are reused.", systemImage: "info.circle.fill")

                GroupBox("Microphone — local English recognition") {
                    VStack(alignment: .leading, spacing: 12) {
                        // Wraps onto a second line on iPhone instead of running off-screen.
                        DeskWrapStack(spacing: 10) {
                            Button("Enable Hey Computer") { startVoice(armed: true) }
                                .buttonStyle(DeskCapsuleButtonStyle(prominent: true))
                                .disabled(locked)
                            Button("Dictate Now") { startVoice(armed: false) }
                                .buttonStyle(DeskCapsuleButtonStyle())
                                .disabled(locked)
                            Button("Stop Microphone") { stopVoice() }
                                .buttonStyle(DeskCapsuleButtonStyle(tint: DeskTheme.warning))
                                .disabled(!capturing)
                        }

                        // Live status and input level.
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(capturing ? DeskTheme.accent : Color.white.opacity(0.3))
                                    .frame(width: 9, height: 9)
                                Text(voice.status)
                                    .font(.callout)
                                    .textSelection(.enabled)
                            }
                            ProgressView(value: voice.inputLevel, total: 1)
                                .tint(DeskTheme.accent)
                                .help("Approximate input sound level; not proof of speech recognition.")
                            HStack {
                                Text("Completed dictation chunks: \(voice.completedChunks)")
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("Finish Turn Now") { voice.finishCurrentTurn() }
                                    .buttonStyle(DeskCapsuleButtonStyle())
                                    .disabled(!capturing || voice.isStarting || voice.isFinalizing)
                            }
                            if !voice.heard.isEmpty {
                                Text("Recognizer: \(voice.heard)").font(.caption).textSelection(.enabled)
                            }
                        }
                        .padding(12)
                        .background(DeskTheme.cardFill, in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous).strokeBorder(DeskTheme.cardStroke))

                        Toggle("Resume Hey Computer listening when this screen opens", isOn: $resumeListening)
                            .tint(DeskTheme.accent)

                        DisclosureGroup("Pause detection settings") {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Command pause: \(voice.commandPause, specifier: "%.1f") seconds")
                                Slider(value: Binding(get: { voice.commandPause }, set: { voice.commandPause = $0 }), in: 0.8...3, step: 0.1)
                                Text("Dictation pause: \(voice.dictationPause, specifier: "%.1f") seconds")
                                Slider(value: Binding(get: { voice.dictationPause }, set: { voice.dictationPause = $0 }), in: 1.5...6, step: 0.5)
                                Text("Sound threshold: \(voice.soundThresholdDB, specifier: "%.0f") dBFS")
                                Slider(value: Binding(get: { voice.soundThresholdDB }, set: { voice.soundThresholdDB = $0 }), in: -60 ... -25, step: 1)
                                Text("A less-negative threshold ignores more quiet sound but can miss quiet speech. A more-negative threshold hears quieter sound but background noise can delay turn completion. These settings are temporary for this screen instance.")
                                    .font(.caption).foregroundStyle(.secondary)
                            }.padding(.top, 8)
                        }

                        // The longer explanations, folded away by default.
                        DisclosureGroup("How listening works", isExpanded: $showListeningHelp) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Automatic resume is off by default. It applies only to this workshop, not the Home screen or a closed app. Automatic resume never opens a permission prompt; grant access using a listening button first.")
                                Text("Say a command, then pause: ‘hey computer start dictation’, ‘hey computer stop dictation’, ‘hey computer summarize my notes’, ‘hey computer add more’, or ‘hey computer stop listening’. Silence finalizes a turn; it does not switch off wake listening or automatically summarize notes. Wait for finalization to finish before speaking again.")
                                Text("Listening works only while this screen is open and the Mac/app are running. This is a speech-recognition wake-phrase prototype, not a dedicated low-power wake-word engine or a system-wide assistant.")
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 8)
                        }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }

                GroupBox("Existing WhisperKit audio-file test") {
                    VStack(alignment: .leading, spacing: 10) {
                        DeskWrapStack(spacing: 10) {
                            Button("Prepare English Test Model") {
                                Task { await dictation.prepare() }
                            }
                            .buttonStyle(DeskCapsuleButtonStyle())
                            .disabled(locked || dictation.isReady)
                            Button("Choose Audio File") { showImporter = true }
                                .buttonStyle(DeskCapsuleButtonStyle())
                                .disabled(locked || !dictation.isReady || soap.isBusy)
                            if dictation.isBusy { ProgressView().controlSize(.small) }
                        }
                        Text(dictation.status).font(.callout).textSelection(.enabled)
                        Text("Import replaces the temporary transcript. First model preparation may download model files; transcription uses the existing local WhisperKit module.")
                            .font(.caption).foregroundStyle(.secondary)
                        if let importError { Text(importError).foregroundStyle(.red) }
                    }.frame(maxWidth: .infinity, alignment: .leading)
                }

                Text("Source draft — review transcription before summarizing").font(.headline)
                TextEditor(text: $dictation.transcript)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .frame(height: 200)
                    .background(DeskTheme.cardFill, in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous).strokeBorder(DeskTheme.cardStroke))
                    .disabled(locked)
                Text("Editing is locked while listening so partial recognition cannot overwrite your typing. Stop the microphone before correcting text.")
                    .font(.caption).foregroundStyle(.secondary)
                DeskWrapStack(spacing: 10) {
                    Button("Generate SOAP Preview") { summarize() }
                        .buttonStyle(DeskCapsuleButtonStyle(prominent: true))
                        .disabled(locked || soap.isBusy || dictation.transcript.isEmpty)
                    Button("Cancel Summary / Keep Source") { invalidateSummary() }
                        .buttonStyle(DeskCapsuleButtonStyle())
                        .disabled(!soap.isBusy)
                    Button("Discard Workspace") { discard() }
                        .buttonStyle(DeskCapsuleButtonStyle(tint: DeskTheme.warning))
                        .disabled(dictation.isBusy)
                    if soap.isBusy { ProgressView().controlSize(.small) }
                }
                Text(soap.status).font(.callout).textSelection(.enabled)
                if !soap.text.isEmpty {
                    if soap.source != dictation.transcript.trimmingCharacters(in: .whitespacesAndNewlines) {
                        Text("Source has changed. This summary is stale; generate it again.").foregroundStyle(DeskTheme.warning)
                    }
                    Text("Unverified SOAP preview").font(.headline)
                    Text(soap.text).textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .deskCard()
                }
                Divider()
                Text("Automatic ROS draft").font(.headline)
                Text("Recomputed from the source whenever text changes. This is not your saved case ROS. Manual changes here last only until the source changes. Simple phrase/negation rules can miss context; review every selection. No unmentioned systems are set to normal.")
                    .font(.caption).foregroundStyle(.secondary)
                PracticeTemplateEditor(title: "Review of systems — temporary", kind: .ros, stored: $rosDraft)
            }
            .deskColumn(maxWidth: 900)
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url):
                importError = nil
                Task { await dictation.transcribe(url) }
            case .failure(let error): importError = error.localizedDescription
            }
        }
        .onAppear {
            screenActive = true
            rosDraft = DeskDraftROS.make(from: dictation.transcript)
            if resumeListening { startVoice(armed: true, allowPermissionPrompt: false) }
        }
        .onChange(of: dictation.transcript) { _, text in
            rosDraft = DeskDraftROS.make(from: text)
            if soap.isBusy && soap.source != text.trimmingCharacters(in: .whitespacesAndNewlines) {
                invalidateSummary()
            }
        }
        .onChange(of: profileName) { _, _ in discard() }
        .onDisappear {
            screenActive = false
            discard()
        }
    }

    private func startVoice(armed: Bool, allowPermissionPrompt: Bool = true) {
        startTask?.cancel()
        startTask = Task { @MainActor in
            guard screenActive, !Task.isCancelled else { return }
            await voice.start(armed: armed, initialText: dictation.transcript,
                allowPermissionPrompt: allowPermissionPrompt,
                onDraft: { text in
                    if text != dictation.transcript {
                        if soap.isBusy { invalidateSummary() }
                        dictation.transcript = text
                    }
                },
                onSummary: { summarize() },
                onInterrupt: { if soap.isBusy { invalidateSummary() } })
        }
    }

    private func stopVoice() {
        startTask?.cancel()
        startTask = nil
        voice.stop()
    }

    private func summarize() {
        guard screenActive, !soap.isBusy else { return }
        let source = dictation.transcript
        let id = UUID()
        summaryRequestID = id
        summaryTask?.cancel()
        summaryTask = Task { @MainActor in
            guard screenActive, summaryRequestID == id, !Task.isCancelled else { return }
            await soap.summarize(source)
        }
    }

    private func invalidateSummary() {
        summaryRequestID = UUID()
        summaryTask?.cancel()
        summaryTask = nil
        soap.clear()
    }

    private func discard() {
        stopVoice()
        invalidateSummary()
        dictation.discard()
        rosDraft = ""
        importError = nil
    }
}
