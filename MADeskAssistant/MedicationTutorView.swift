import SwiftUI
import FoundationModels
import AVFoundation

struct MedicationTutorView: View {
    @Binding var selectedDrug: DeskDrug?
    @State private var session = RecallSession()
    @State private var filter = ""
    @State private var topic: RecallTopic?
    @State private var count = 10
    @State private var quiz = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if session.finished {
                Text("Set complete").font(.title2.bold())
                Text("\(session.correct) of \(session.cards.count) " + (session.quiz ? "correct" : "marked known"))
                if !session.missed.isEmpty {
                    Button("Quiz me on \(session.missed.count) to review") { session.review() }
                        .buttonStyle(.borderedProminent)
                    ForEach(session.missed) { item in
                        Text(item.prompt).bold()
                        Text(item.answer)
                    }
                }
                Button("Build another set") { session = RecallSession() }
            } else if let card = session.current {
                ProgressView(value: Double(session.index), total: Double(session.cards.count))
                Text("Card \(session.index + 1) of \(session.cards.count) • \(session.correct) " + (session.quiz ? "correct" : "known"))
                RecallTurn(card: card, session: $session, selectedDrug: $selectedDrug).id(card.id)
                Button("End set and clear progress") { session = RecallSession() }
            } else {
                Picker("Study mode", selection: $quiz) {
                    Text("Flashcards").tag(false)
                    Text("Quiz").tag(true)
                }.pickerStyle(.segmented)
                TextField("Filter by name, class or use", text: $filter).textFieldStyle(.roundedBorder)
                Picker("Focus", selection: $topic) {
                    Text("Mixed recall").tag(RecallTopic?.none)
                    ForEach(RecallTopic.allCases, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
                }.pickerStyle(.menu)
                Picker("Set size", selection: $count) {
                    ForEach([5,10,20,100], id: \.self) { Text($0 == 100 ? "All" : String($0)).tag($0) }
                }.pickerStyle(.menu)
                let pool = DeskDrug.search(filter)
                Text("\(pool.count) matching medications. Review missed cards at the end. Progress lasts until you leave this tool.").font(.callout)
                Button("Start • \(min(count, pool.count)) cards") {
                    session.start(pool: pool, count: count, topic: topic, quiz: quiz)
                }.buttonStyle(.borderedProminent).disabled(pool.isEmpty)
            }
        }
    }
}

private struct RecallTurn: View {
    let card: RecallCard
    @Binding var session: RecallSession
    @Binding var selectedDrug: DeskDrug?
    @State private var speech = HomeSpeech()
    @State private var reader = AVSpeechSynthesizer()
    @State private var choice = ""
    @State private var heard = ""
    @State private var micUsed = false
    @State private var coaching = ""
    @State private var request: UUID?
    @Environment(\.scenePhase) private var phase

    private var listening: Bool { speech.isStarting || speech.isListening || speech.isFinalizing }
    private var spokenPrompt: String {
        guard session.quiz else { return card.prompt }
        return card.prompt + " " + card.choices.enumerated().map { "\($0.offset + 1). \($0.element)." }.joined(separator: " ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(card.prompt).font(.title3.bold())
            Button("Read question", systemImage: "speaker.wave.2") { read(spokenPrompt) }
            if session.revealed {
                answer
            } else if session.quiz {
                choices
            } else {
                Button("Reveal answer") { stop(); session.reveal() }.buttonStyle(.borderedProminent)
            }
            Button("Stop audio", systemImage: "stop.fill") { stop() }
        }
        .onDisappear { stop(); request = nil }
        .onChange(of: phase) { if phase == .background || (phase == .inactive && !speech.isStarting) { stop(); request = nil } }
        .task(id: request) {
            guard let token = request else { return }
            let fallback = session.selected == card.answer ? "connect" : "contrast"
            var key = fallback
            var origin = "Offline coaching"
            if SystemLanguageModel.default.isAvailable {
                do {
                    let model = LanguageModelSession(instructions: "Choose one study strategy: contrast for confused pairs, connect for class and use, recall for memorization. Reply with only contrast, connect or recall.")
                    let input = "Prompt: \(card.prompt) Answer: \(card.answer) Learner choice: \(session.selected ?? "self study") Previous misses: \(session.missed.count)"
                    let result = try await model.respond(to: input).content.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                    if ["contrast","connect","recall"].contains(result) {
                        key = result
                        origin = "On-device AI • " + result
                    }
                } catch { /* The catalog exercise remains available offline. */ }
            }
            guard !Task.isCancelled, request == token, session.current?.id == card.id else { return }
            coaching = origin + "\n" + card.coaching(key, previous: session.selected)
            request = nil
        }
    }

    private var choices: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(card.choices.indices, id: \.self) { i in
                let option = card.choices[i]
                Button {
                    stop()
                    choice = option
                    heard = ""
                } label: {
                    Label("\(i + 1). \(option)", systemImage: choice == option ? "checkmark.circle.fill" : "circle")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }.buttonStyle(.bordered)
            }
            Button(listening ? "Cancel listening" : "Speak a choice", systemImage: "mic") {
                if listening { stop(); return }
                reader.stopSpeaking(at: .immediate)
                micUsed = true
                choice = ""
                heard = ""
                // Interim speech may change or be canceled. Only accept a completed turn.
                speech.toggle(onText: { _ in }, onUtterance: { text in
                    guard session.current?.id == card.id, !session.revealed else { return false }
                    choice = card.recognized(text) ?? ""
                    heard = choice.isEmpty ? "No exact match. Tap a choice or try again." : "Heard: " + choice + ". Check before submitting."
                    speech.stop(reason: "Microphone off.")
                    return false
                })
            }
            Text("Say one, two, three or four. Recognition runs on device when supported.").font(.caption)
            if micUsed {
                Text(speech.status).font(.caption)
                if !listening && !heard.isEmpty { Text(heard).font(.callout) }
            }
            Button("Submit answer") { stop(); session.submit(choice) }
                .buttonStyle(.borderedProminent).disabled(choice.isEmpty || listening)
        }
    }

    private var answer: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let selected = session.selected {
                Text(selected == card.answer ? "Correct" : "You chose " + selected).bold()
            }
            Text(card.answer).font(.title2.bold())
            Text(card.recap).padding().frame(maxWidth: .infinity, alignment: .leading)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
            Button("Read answer", systemImage: "speaker.wave.2") { read(card.recap) }
            if DrugLabel.catalog[card.drug.id] != nil {
                Button("Medication details") { stop(); selectedDrug = card.drug }
            }
            Button(request == nil ? "Coach me" : "Choosing a strategy…") { request = UUID() }
                .disabled(request != nil)
            if !coaching.isEmpty { Text(coaching) }
            if session.quiz {
                Button("Continue") { stop(); session.advance() }.buttonStyle(.borderedProminent)
            } else {
                Button("Review again") { stop(); session.advance(remembered: false) }
                Button("I knew it") { stop(); session.advance(remembered: true) }.buttonStyle(.borderedProminent)
            }
        }
    }

    private func stop() {
        if micUsed { speech.stop(reason: "Microphone off.") }
        reader.stopSpeaking(at: .immediate)
    }

    private func read(_ text: String) {
        stop()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        reader.speak(utterance)
    }
}
