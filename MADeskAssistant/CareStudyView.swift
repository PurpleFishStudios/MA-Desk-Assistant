import SwiftUI

struct CareStudyView: View {
    @State private var area = "All"
    @State private var search = ""
    @State private var group = "All classes"
    @State private var selectedDrug: DeskDrug?
    private var classes: [String] {
        Set(DeskDrug.catalog.map(\.group) + CareTopic.library.map(\.group)).sorted()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ask in Home or Chat • Study Kenalog, Study five vital signs, or What is Prolia used for?")
            TextField("Medication, class, use or topic", text: $search).textFieldStyle(.roundedBorder)
            Picker("Section", selection: $area) {
                ForEach(["All","Dermatology","Primary care","Assessment","Prevention","Controlled"], id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.menu).onChange(of: area) { group = "All classes" }
            Picker("Class or topic", selection: $group) {
                Text("All classes").tag("All classes")
                ForEach(classes, id: \.self) { Text($0).tag($0) }
            }.pickerStyle(.menu)
            Text("Controlled shows selected US federal examples only. An absent flag does not establish status. Check local rules.").font(.caption)
            let key = CareTopic.key(search)
            let topics = CareTopic.library.filter { item in
                (area == "All" || area == item.area || (area == "Controlled" && item.control != nil)) &&
                (group == "All classes" || group == item.group) &&
                (key.isEmpty || CareTopic.key(([item.title,item.group,item.body,item.schedule] + item.aliases).joined(separator: " ")).contains(key))
            }
            let drugs = DeskDrug.search(search).filter { area == "All" && (group == "All classes" || group == $0.group) }
            if CareTopic.library.isEmpty { Text("Primary care reference unavailable.") }
            if topics.isEmpty && drugs.isEmpty { ContentUnavailableView.search(text: search) }
            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(topics) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.title).font(.headline)
                        Text(item.group).font(.subheadline)
                        if item.control != nil { Text(item.schedule).bold().foregroundStyle(.orange) }
                        Text(item.body)
                        Link("Source • " + (item.url.host ?? "Online reference"), destination: item.url)
                    }.padding().frame(maxWidth: .infinity, alignment: .leading)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
                ForEach(drugs) { drug in
                    VStack(alignment: .leading) {
                        Text(drug.id + " • " + drug.brand).bold()
                        Text(drug.group + " • " + drug.use)
                        if DrugLabel.catalog[drug.id] != nil {
                            Button("Medication details") { selectedDrug = drug }
                        }
                    }.padding(.vertical, 6)
                }
            }
        }.sheet(item: $selectedDrug) { drug in
            if let label = DrugLabel.catalog[drug.id] { DrugLabelView(name: drug.id, label: label) }
        }
    }
}

struct CareMathView: View {
    @State private var mode = CareMath.kenalog
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Exercise", selection: $mode) {
                ForEach(CareMath.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.menu)
            if mode == .convert { DeskConverterView() }
            else { CareCalculation(mode: mode).id(mode) }
        }
    }
}

private struct CareCalculation: View {
    let mode: CareMath
    @State private var product = ""
    @State private var pounds = false
    @State private var input = ["","",""]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Fictional arithmetic only. No dose selection, maximum dose, compatibility check or injection instructions.").font(.callout)
            if mode == .kenalog {
                Picker("Printed product", selection: Binding(get: { product }, set: { input = ["","",""]; product = $0 })) {
                    Text("Choose label").tag("")
                    Text("Kenalog-10 • 10 mg/mL").tag("Kenalog-10")
                    Text("Kenalog-40 • 40 mg/mL").tag("Kenalog-40")
                }.pickerStyle(.menu)
                Text("Check the original undiluted label. Kenalog-40 is not labeled for intradermal or intralesional use.").bold()
            } else if mode == .lidocaine {
                Text("Single-agent concentration exercise • 1% or 2% w/v only. Enter the known final volume, not the added volume. This does not establish a buffering recipe.")
                Text("Do not use injectable diphenhydramine as a local anesthetic. Bupivacaine labeling advises against mixing local anesthetics. Toxicity is additive.").bold()
            } else {
                Picker("Weight unit", selection: Binding(get: { pounds }, set: { input = ["","",""]; pounds = $0 })) {
                    Text("kg").tag(false)
                    Text("lb").tag(true)
                }.pickerStyle(.segmented)
            }
            ForEach(mode.fields.indices, id: \.self) { i in
                let label = mode.fields[i] == "Weight" ? (pounds ? "Weight (lb)" : "Weight (kg)") : mode.fields[i]
                Text(label).font(.headline)
                TextField(label, text: $input[i]).textFieldStyle(.roundedBorder)
            }
            if let result = mode.calculate(input, product: product, pounds: pounds) {
                Text(result).monospacedDigit().padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
            } else {
                Text("Complete the fields with positive values. Use a decimal point. Final volume cannot be smaller than starting volume.").font(.caption)
            }
            Button("Clear") { input = ["","",""]; product = "" }
        }
    }
}

struct FiveVitalsView: View {
    @State private var vitals = PracticeVitals()
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Practice scribe • Fictional values only. Temporary entry with no diagnosis or automatic charting.")
            field("Blood pressure (mmHg, systolic/diastolic)", $vitals.bloodPressure)
            field("Heart rate (beats/min)", $vitals.heartRate)
            field("Respiratory rate (breaths/min)", $vitals.respiratoryRate)
            field("Temperature (°F)", $vitals.temperature)
            field("Oxygen saturation (SpO₂, %)", $vitals.oxygenSaturation)
            if !vitals.isEmpty {
                Text("Draft • verify entries").font(.headline)
                Text(vitals.summary).textSelection(.enabled)
            }
            Button("Clear vitals") { vitals = .empty }
        }
    }

    private func field(_ title: String, _ value: Binding<String>) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.headline)
            TextField("Value only", text: value).textFieldStyle(.roundedBorder).accessibilityLabel(title)
        }
    }
}
