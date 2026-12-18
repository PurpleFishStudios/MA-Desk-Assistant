import SwiftUI

struct ClinicalToolsView: View {
    @State private var query = ""
    @State private var flag: DeskTerm.Flag?

    @State private var tool = StudyTool.terms
    var body: some View {
        VStack {
            Picker("Clinical Tools", selection: $tool) {
                ForEach(StudyTool.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.menu).padding(.top)
            if tool == .terms { termsView } else { ClinicalStudyView(tool: tool).id(tool) }
        }
    }

    private var termsView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Medical abbreviations", systemImage: "book.closed").font(.title2.bold())
            Text("Study reference only. Follow your facility’s policy and clarify ambiguous terms before use.").font(.callout)
            TextField("Find an abbreviation or meaning", text: $query).textFieldStyle(.roundedBorder)
            Picker("Show", selection: $flag) {
                Text("All terms").tag(DeskTerm.Flag?.none)
                ForEach(DeskTerm.Flag.allCases, id: \.self) { item in
                    Text(item.rawValue).tag(Optional(item))
                }
            }.pickerStyle(.menu)
            let terms = DeskTerm.search(query, flag: flag)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    if terms.isEmpty {
                        ContentUnavailableView.search(text: query)
                        Button("Reset search") { query = ""; flag = nil }
                    }
                    ForEach(terms) { term in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(term.id).font(.headline)
                            if term.flag != .common {
                                Label(term.flag.rawValue, systemImage: "exclamationmark.triangle.fill")
                                    .font(.subheadline.bold()).foregroundStyle(.orange)
                            }
                            Text(term.meaning)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding().background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                        .accessibilityElement(children: .combine)
                    }
                }.padding(.bottom, 90)
            }.id(query + (flag?.rawValue ?? ""))
        }.padding().frame(maxWidth: 780)
    }
}
