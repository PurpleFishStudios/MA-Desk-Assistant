import SwiftUI

struct IVStudyView: View {
    @State private var topic = IVTopic.rate
    @State private var practice = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Use fictional values only. No insulin, pump programming, clinical rounding or administration advice.").font(.callout)
            Picker("Activity", selection: $practice) {
                Text("Calculator").tag(false)
                Text("Practice").tag(true)
            }.pickerStyle(.segmented)
            Picker("Calculation", selection: $topic) {
                ForEach(IVTopic.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.menu)
            IVProblem(topic: topic, practice: practice).id(topic).id(practice)
        }
    }
}

private struct IVProblem: View {
    let topic: IVTopic
    let practice: Bool
    @State private var values = ["","",""]
    @State private var reference = ""
    @State private var index = 0
    @State private var attempt = IVAttempt()
    @State private var score = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if practice {
                Text("Problem \(index + 1) of 3 • \(score) correct on first try").font(.headline)
                Text("Hints and reveals are unscored. Changing topics or activities resets this set.").font(.caption)
            } else {
                HStack {
                    Button("Try example") {
                        values = topic.examples[0] + ["", ""]
                        reference = topic == .strength ? "0.5" : ""
                    }
                    Button("Clear") { values = ["","",""]; reference = "" }
                }
            }
            ForEach(topic.fields.indices, id: \.self) { i in
                if practice {
                    Text(topic.fields[i] + " • " + topic.examples[index][i]).bold()
                } else {
                    Text(topic.fields[i]).font(.headline)
                    TextField(topic.fields[i], text: $values[i]).textFieldStyle(.roundedBorder)
                }
            }
            if topic == .strength && !practice {
                Text("Reference concentration (mg/mL)").font(.headline)
                TextField("Optional comparison", text: $reference).textFieldStyle(.roundedBorder)
                let outcome = BagComparison.compare(mg: values[0], mL: values[1], reference: reference)
                Label(outcome.message, systemImage: outcome == .higher || outcome == .lower ? "exclamationmark.triangle.fill" : "info.circle")
                    .foregroundStyle(outcome == .higher || outcome == .lower ? Color.orange : Color.primary)
            }
            if let work = topic.solve(practice ? topic.examples[index] : values) {
                if practice { exercise(work) }
                if !practice || attempt.revealed {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Worked solution").font(.headline)
                        Text(work.setup).monospacedDigit()
                        Text(work.units)
                        Text(work.arithmetic).monospacedDigit()
                        Text(work.result).font(.title2.bold())
                        Text("≈ indicates a display approximation only.").font(.caption)
                    }.padding().frame(maxWidth: .infinity, alignment: .leading)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                }
            } else {
                Text("Enter positive numbers, up to nine whole digits and six decimal places. Use 0.5 for a half.")
            }
        }
    }

    @ViewBuilder private func exercise(_ work: DoseWork) -> some View {
        Text(topic.question).font(.headline)
        if !attempt.revealed {
            TextField("Answer", text: $attempt.answer).textFieldStyle(.roundedBorder)
            Picker("Unit", selection: $attempt.unit) {
                Text("Choose unit").tag("")
                ForEach(["mL/hr","drops/min","mL","min","mg/mL","mg/hr"], id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.menu)
            Button("Check answer") {
                if attempt.check(work) { score += 1 }
            }.buttonStyle(.borderedProminent)
            Button("Hint") { attempt.showHint() }
            if attempt.hint { Text(work.setup) }
            Button("Reveal solution") { attempt.reveal() }
        }
        if !attempt.feedback.isEmpty { Text(attempt.feedback).bold() }
        if attempt.revealed {
            Button(index == 2 ? "Restart set" : "Next problem") {
                if index == 2 { score = 0 }
                index = (index + 1) % 3
                attempt = IVAttempt()
            }
        }
    }
}

struct InsulinStudyView: View {
    @State private var index = 0
    @State private var attempt = LabelAttempt()
    @State private var score = 0
    private var scenario: InsulinScenario { InsulinScenario.cases[index] }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("U-100, U-200, U-300 and U-500 describe units per mL. Strength alone cannot tell you a dose. Never transfer insulin from a pen to a syringe or recalculate a pen setting.").font(.callout)
            Text("Label check \(index + 1) of \(InsulinScenario.cases.count) • \(score) correct").font(.headline)
            label("Fictional reference", scenario.reference)
            label("Presented label", scenario.presented)
            if scenario.transfer {
                Text("A learner proposes withdrawing insulin from the pen with a syringe.").bold()
            }
            Text("Select every concern.").font(.headline)
            ForEach(InsulinFinding.allCases, id: \.self) { item in
                Toggle(item.rawValue, isOn: Binding(get: { attempt.selected.contains(item) }, set: { on in
                    attempt.toggle(item, on: on)
                })).disabled(attempt.reviewed)
            }
            Toggle("No listed concern", isOn: Binding(get: { attempt.noIssue }, set: { on in
                attempt.toggle(nil, on: on)
            })).disabled(attempt.reviewed)
            if attempt.reviewed {
                Text(attempt.selected == scenario.findings ? "Correct identification" : "Review the comparison").bold()
                if scenario.findings.isEmpty {
                    Text("The displayed fields match. This does not verify a dose or authorize use.")
                } else {
                    Text("Stop and clarify with a pharmacist or prescriber.").foregroundStyle(.orange)
                    ForEach(InsulinFinding.allCases.filter { scenario.findings.contains($0) }, id: \.self) { finding in
                        Label(finding.rawValue, systemImage: "exclamationmark.triangle")
                    }
                }
                Button(index + 1 == InsulinScenario.cases.count ? "Restart exercises" : "Next comparison") {
                    index = (index + 1) % InsulinScenario.cases.count
                    if index == 0 { score = 0 }
                    attempt = LabelAttempt()
                }.buttonStyle(.borderedProminent)
            } else {
                Button("Check selection") {
                    if attempt.check(scenario) { score += 1 }
                }.buttonStyle(.borderedProminent).disabled(!attempt.ready)
            }
            DisclosureGroup("Product labels and safety resources") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("The Humulin R U-500 vial requires a dedicated U-500 insulin syringe. Its pen and vial are distinct presentations.")
                    Link("DailyMed • Humalog", destination: URL(string: "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=c8ecbd7a-0e22-4fc7-a503-faa58c1b6f3f")!)
                    Link("DailyMed • Toujeo", destination: URL(string: "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=c9561d96-124d-48ca-982f-0aa1575bff36")!)
                    Link("DailyMed • Humulin R U-500", destination: URL(string: "https://dailymed.nlm.nih.gov/dailymed/drugInfo.cfm?setid=b60e8dd0-1d48-4dc9-87fd-e14675255e8c")!)
                    Link("FDA • Insulin safety", destination: URL(string: "https://www.fda.gov/media/168391/download")!)
                }.padding(.top, 10)
            }
        }
    }

    private func label(_ title: String, _ item: InsulinLabel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.bold()).foregroundStyle(.secondary)
            Text(item.text).font(.headline)
        }.padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
