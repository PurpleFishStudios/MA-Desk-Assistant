import SwiftUI

struct DoseLessonView: View {
    @State private var practicing = false
    @State private var topic = StudyMath.tablets
    @State private var inputs = ["", "", ""]
    @State private var focus: StudyMath?
    @State private var session = DosePractice()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Activity", selection: $practicing) {
                Text("Calculator").tag(false)
                Text("Practice").tag(true)
            }.pickerStyle(.segmented)
            Text("Fictional arithmetic only. No insulin, dose selection, tablet splitting or device-setting guidance.").font(.callout)
            if practicing { practice } else { calculator }
        }
    }

    private var calculator: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Calculation", selection: Binding(get: { topic }, set: { next in
                inputs = ["", "", ""]
                topic = next
            })) {
                ForEach(StudyMath.doseTopics, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.menu)
            HStack {
                Button("Try example") {
                    if let example = DoseQuestion.bank.first(where: { $0.topic == topic }) {
                        inputs = example.inputs + Array(repeating: "", count: 3 - example.inputs.count)
                    }
                }
                Button("Clear") { inputs = ["", "", ""] }
            }
            ForEach(topic.fields.indices, id: \.self) { i in
                Text(topic.fields[i]).font(.headline)
                TextField(topic.fields[i], text: $inputs[i]).textFieldStyle(.roundedBorder)
                    .accessibilityLabel(topic.fields[i])
            }
            if let work = topic.work(inputs) {
                worked(work)
            } else {
                Text("Use positive numbers with a leading digit, up to nine whole digits and six decimal places.").font(.callout)
            }
        }
    }

    private var practice: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("New set", selection: Binding(get: { focus }, set: { choice in
                focus = choice
                session = DosePractice(topic: choice)
            })) {
                Text("Mixed practice").tag(StudyMath?.none)
                ForEach(StudyMath.doseTopics, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
            }.pickerStyle(.menu)
            ProgressView(value: Double(session.index + (session.revealed ? 1 : 0)), total: Double(session.questions.count))
            Text("Question \(session.index + 1) of \(session.questions.count)  •  \(session.score) correct on first try")
                .font(.subheadline.bold())
            Text("Hints and revealed solutions are unscored. Changing the set resets progress.").font(.caption)
            Text(session.current.prompt).font(.title3.weight(.medium))
            if !session.revealed {
                TextField("Numeric answer", text: $session.answer).textFieldStyle(.roundedBorder)
                Picker("Answer unit", selection: $session.unit) {
                    Text("Choose unit").tag("")
                    ForEach(["tablets","mL","mg per dose","mg/mL","mL/hr","drops/min","hours"], id: \.self) { Text($0).tag($0) }
                }.pickerStyle(.menu)
                Button("Check answer") { session.check() }.buttonStyle(.borderedProminent)
                Button("Show hint") { session.showHint() }.disabled(session.hint)
                if session.hint { Text(session.current.solution.units).font(.callout) }
                Button("Reveal solution") { session.showSolution() }
            }
            if !session.feedback.isEmpty { Text(session.feedback).bold() }
            if session.revealed {
                if session.last {
                    Text("Set complete • \(session.score) of \(session.questions.count) correct without help on the first try.")
                    Button("Practice again") { session = DosePractice(topic: focus) }.buttonStyle(.borderedProminent)
                } else {
                    Button("Next question") { session.next() }.buttonStyle(.borderedProminent)
                }
                worked(session.current.solution)
            }
        }
    }

    private func worked(_ work: DoseWork) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Worked solution").font(.title3.bold())
            Text("1. Set up the factors").font(.headline)
            Text(work.setup).monospacedDigit()
            Text("2. Track the units").font(.headline)
            Text(work.units)
            Text("3. Calculate").font(.headline)
            Text(work.arithmetic).monospacedDigit()
            Divider()
            Text(work.result).font(.title2.bold()).monospacedDigit()
            Text("≈ indicates a display approximation. No clinical rounding rules applied.").font(.caption)
        }.padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
