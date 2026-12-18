import SwiftUI

struct InteractionStudyView: View {
    let scrollToResults: () -> Void
    @State private var selected = ["Clarithromycin", "Simvastatin"]
    @State private var query = ""
    @State private var browsing = false
    @State private var category = InteractionExample.Category.contraindicated
    @State private var browseQuery = ""
    @State private var jumpToResult = false
    @State private var practice = false
    @State private var drill = InteractionDrill()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Limited study library", systemImage: "book.closed").font(.headline)
            Text("\(InteractionLibrary.rules.count) selected pairs across a \(DeskDrug.catalog.count)-drug catalog. No result establishes safety or IV compatibility. Ask a pharmacist before changing medication.").font(.callout)
            Picker("Activity", selection: $practice) {
                Text("Compare").tag(false)
                Text("Practice").tag(true)
            }.pickerStyle(.segmented)
            if practice { exercise } else { compare }
        }
    }

    private var compare: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button("Browse all examples", systemImage: "books.vertical") {
                browseQuery = ""
                browsing = true
            }
            HStack {
                Text("Study list • \(selected.count)/5").bold()
                Spacer()
                Button("Clear") { selected = []; query = "" }
            }
            ForEach(selected, id: \.self) { name in
                HStack {
                    Text(name)
                    Spacer()
                    Button("Remove " + name, systemImage: "minus.circle") {
                        selected.removeAll { $0 == name }
                    }.labelStyle(.iconOnly)
                }
            }
            if selected.count < 5 {
                TextField("Add by generic or brand name", text: $query).textFieldStyle(.roundedBorder)
                let key = query.trimmingCharacters(in: .whitespacesAndNewlines)
                if !key.isEmpty {
                    let matches = DeskDrug.catalog.filter {
                        $0.id.localizedCaseInsensitiveContains(key) || $0.brand.localizedCaseInsensitiveContains(key)
                    }
                    if matches.isEmpty { Text("Outside this catalog. No interaction assessment available.") }
                    ForEach(matches.prefix(6)) { drug in
                        Button {
                            guard !selected.contains(drug.id), selected.count < 5 else { return }
                            selected.append(drug.id)
                            query = ""
                        } label: {
                            Label(drug.id + " • " + drug.brand, systemImage: selected.contains(drug.id) ? "checkmark" : "plus.circle")
                        }.disabled(selected.contains(drug.id))
                    }
                    if matches.count > 6 { Text("Showing six matches. Type more to narrow the list.").font(.caption) }
                }
            }
            let pairs = InteractionLibrary.pairs(selected)
            if pairs.isEmpty {
                Text("Add at least two different medications.")
            } else {
                let count = pairs.filter { InteractionLibrary.rules[$0] != nil }.count
                Text("\(count) with examples • \(pairs.count - count) unchecked").font(.headline).id("interaction-results")
                Text("Only the selected names are compared. Dose, timing, patient factors and other products are not evaluated.").font(.caption)
                ForEach(pairs, id: \.self) { pair in
                    finding(pair)
                }
            }
        }
        .sheet(isPresented: $browsing, onDismiss: {
            if jumpToResult {
                jumpToResult = false
                scrollToResults()
            }
        }) {
            NavigationStack {
                VStack {
                    Picker("Warning type", selection: $category) {
                        ForEach(InteractionExample.Category.allCases, id: \.self) { Text($0.title).tag($0) }
                    }.pickerStyle(.menu)
                    Text("Choose a pair to replace your study list.").font(.caption)
                    List(browseItems) { item in
                        Button(item.id.first + " + " + item.id.second) {
                            selected = [item.id.first, item.id.second]
                            query = ""
                            jumpToResult = true
                            browsing = false
                        }
                    }.overlay {
                        if browseItems.isEmpty { ContentUnavailableView.search(text: browseQuery) }
                    }
                }
                .navigationTitle("Study examples")
                .searchable(text: $browseQuery, prompt: "Generic name in this category")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { browsing = false }
                    }
                }
            }
            #if os(macOS)
            .frame(minWidth: 470, minHeight: 420)
            #endif
        }
    }

    private var browseItems: [InteractionExample] {
        InteractionLibrary.rules.values.filter { item in
            item.category == category && (browseQuery.isEmpty ||
                item.id.first.localizedCaseInsensitiveContains(browseQuery) ||
                item.id.second.localizedCaseInsensitiveContains(browseQuery))
        }.sorted { ($0.id.first, $0.id.second) < ($1.id.first, $1.id.second) }
    }

    private var exercise: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Question \(drill.index + 1) of \(drill.pairs.count) • \(drill.score) correct").font(.headline)
            Text(drill.current.first + " + " + drill.current.second).font(.title3.bold())
            Text("How does this study library describe the pair?")
            if let answer = drill.choice {
                Text(answer == drill.expected ? "Correct" : "You selected " + answer).bold()
                finding(drill.current)
                Button(drill.last ? "Practice again" : "Next question") { drill.advance() }
                    .buttonStyle(.borderedProminent)
            } else {
                ForEach(drill.options, id: \.self) { option in
                    Button(option) { drill.submit(option) }.buttonStyle(.bordered)
                }
            }
        }
    }

    private func finding(_ pair: InteractionPair) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(pair.first + " + " + pair.second).font(.headline)
            if let item = InteractionLibrary.rules[pair] {
                Label(item.category.title, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange).font(.subheadline.bold())
                Text(item.reason)
                Text(item.classBased ? "Based on a class warning" : "Named in product labeling").font(.caption.bold())
                if let source = DrugLabel.catalog[item.source], let url = source.source {
                    Text(item.source + " • " + item.section).font(.subheadline)
                    Text(source.title + " • " + source.route).font(.caption)
                    Text("Snapshot v\(source.version) • \(source.published)").font(.caption)
                    Link("Current DailyMed label ↗", destination: url)
                } else {
                    Text("Source unavailable. Verify the original label before relying on this example.")
                }
            } else {
                Label("Unchecked in this library", systemImage: "questionmark.circle").bold()
                Text("This pair has no study entry. An interaction may still exist.")
            }
        }.padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
