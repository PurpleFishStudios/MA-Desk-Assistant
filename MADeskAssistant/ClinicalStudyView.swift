import SwiftUI
import AVFoundation
import FoundationModels

enum StudyTool: String, CaseIterable {
    case care = "Primary care", derm = "Derm & weight math", vitals = "Five vital signs"
    case terms = "Abbreviations", drugs = "Medications", convert = "Converters", math = "Dosage math"
    case iv = "IV study", insulin = "Insulin study", quiz = "Flashcards & quizzes", pairs = "Interaction study"
}

struct ClinicalStudyView: View {
    let tool: StudyTool
    @State private var query = ""
    @State private var speaker = AVSpeechSynthesizer()
    @State private var prompt: String?
    @State private var notice = ""
    @State private var selectedDrug: DeskDrug?
    @State private var stars = Set<String>()

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(tool.rawValue).font(.title.bold())
                    Text("Study only • Use fictional examples. These summaries and results have not been clinically validated.").font(.callout)
                    switch tool {
                    case .care: CareStudyView()
                    case .derm: CareMathView()
                    case .vitals: FiveVitalsView()
                    case .terms: EmptyView()
                    case .drugs: medications
                    case .convert: DeskConverterView()
                    case .math: DoseLessonView()
                    case .iv: IVStudyView()
                    case .insulin: InsulinStudyView()
                    case .quiz: MedicationTutorView(selectedDrug: $selectedDrug)
                    case .pairs:
                        InteractionStudyView {
                            withAnimation { proxy.scrollTo("interaction-results", anchor: .top) }
                        }
                    }
                }.frame(maxWidth: 720, alignment: .leading).padding().padding(.bottom, 90)
            }
        }
        .sheet(item: $selectedDrug) { drug in
            if let label = DrugLabel.catalog[drug.id] {
                DrugLabelView(name: drug.id, label: label)
            }
        }
        .onDisappear { speaker.stopSpeaking(at: .immediate) }
        .task(id: prompt) {
            guard let request = prompt else { return }
            do {
                let session = LanguageModelSession(instructions: "Extract one medication name, class or condition from this search. Output only that term. Never answer a question.")
                let key = try await session.respond(to: String(request.prefix(180))).content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !Task.isCancelled, query == request else { return }
                if key.count >= 3 && !DeskDrug.search(key).isEmpty && request.localizedCaseInsensitiveContains(key) {
                    query = key
                } else { notice = "Try a drug name or class." }
            } catch { if !Task.isCancelled { notice = "On-device search unavailable. Use a keyword." } }
            if !Task.isCancelled { prompt = nil }
        }
    }

    private var medications: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Name, brand, class or use", text: $query).textFieldStyle(.roundedBorder)
                .onChange(of: query) { notice = ""; prompt = nil }
            Button(prompt == nil ? "Extract keyword on device" : "Searching…") { prompt = query }
                .disabled(query.isEmpty || prompt != nil)
            if !notice.isEmpty { Text(notice) }
            Text("100 study cards • Example brands may be historical. Stars last until you leave this tool.").font(.caption)
            let matches = DeskDrug.search(query)
            if matches.isEmpty { ContentUnavailableView.search(text: query) }
            LazyVStack(spacing: 12) {
                ForEach(matches.sorted { stars.contains($0.id) && !stars.contains($1.id) }) { drug in
                    drugCard(drug)
                }
            }
        }
    }

    private func drugCard(_ drug: DeskDrug) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(drug.id).font(.title3.bold())
            Text("Example brand: " + drug.brand + " • " + drug.group)
            Text("Example use: " + drug.use).bold()
            HStack {
                Button("Speak name", systemImage: "speaker.wave.2") {
                    speaker.stopSpeaking(at: .immediate)
                    speaker.speak(AVSpeechUtterance(string: drug.id))
                }
                if tool == .drugs {
                    Button(stars.contains(drug.id) ? "Unstar" : "Star", systemImage: stars.contains(drug.id) ? "star.fill" : "star") {
                        if !stars.insert(drug.id).inserted { stars.remove(drug.id) }
                    }
                }
            }
            if let label = DrugLabel.catalog[drug.id] {
                Text("Selected label • " + label.route)
                    .font(.caption.bold())
                Text(String(label.title.prefix { $0 != "[" }))
                    .font(.caption).foregroundStyle(.secondary)
                if !label.warning.isEmpty {
                    Label("Boxed warning in selected label", systemImage: "exclamationmark.triangle.fill")
                        .font(.callout).foregroundStyle(.orange)
                }
                Button("Medication details", systemImage: "doc.text.magnifyingglass") {
                    selectedDrug = drug
                }.buttonStyle(.bordered)
            } else {
                Text("Offline label unavailable")
                Link("Search DailyMed online by drug name", destination: URL(string: "https://dailymed.nlm.nih.gov/dailymed/search.cfm?query=" + drug.id)!)
            }
        }.padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
