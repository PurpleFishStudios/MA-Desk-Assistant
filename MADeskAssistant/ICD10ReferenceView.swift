import SwiftUI
import ICD10CM

struct ICD10ReferenceView: View {
    @State private var store: ICD10Store?
    @State private var query = ""
    @State private var hits: [SearchHit] = []
    @State private var selectedCode: String?
    @State private var detail: CodeDetail?
    @State private var status: String?
    @State private var isSearching = false

    private let searchOptions = SearchOptions(useSynonyms: false)

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            DeskScreenHeader(
                title: "ICD-10-CM Reference",
                subtitle: "FY2027 • Effective October 1, 2026 – September 30, 2027",
                systemImage: "cross.case.fill"
            )

            DeskNotice("For fictional practice cases only. Search results are reference candidates, not diagnoses or final billing codes. Verify the Index, Tabular List, documentation, and applicable guidelines.")

            DeskSearchField(
                prompt: "Search a code or term, e.g. E11.9 or hypertension",
                text: $query,
                accessibilityLabel: "Search ICD-10-CM FY2027"
            )

            if let status {
                Text(status)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            HStack(alignment: .top, spacing: 16) {
                resultsPanel
                    .frame(minWidth: 290, idealWidth: 370, maxWidth: 440)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .deskCard(padding: 12)
                detailPanel
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .deskCard()
            }
        }
        .deskColumn()
        .frame(maxHeight: .infinity, alignment: .top)
        .navigationTitle("ICD-10-CM Reference")
        .task {
            guard store == nil else { return }
            do {
                store = try ICD10Store()
            } catch {
                status = "Could not open the bundled ICD-10-CM database: \(error.localizedDescription)"
            }
        }
        .task(id: query) {
            guard let store else { return }
            let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else {
                store.cancelInFlightSearches()
                hits = []
                selectedCode = nil
                detail = nil
                isSearching = false
                status = "Type a fictional-case code or term to begin."
                return
            }

            // Reset results so a previous query cannot be mistaken for the current query.
            hits = []
            selectedCode = nil
            detail = nil
            isSearching = true
            status = nil

            do {
                try await Task.sleep(nanoseconds: 120_000_000)
                try Task.checkCancellation()
                let found = try await store.searchAsync(text, limit: 25, options: searchOptions)
                try Task.checkCancellation()
                hits = found
                status = found.isEmpty ? "No matches. Try a different term or code." : nil
                isSearching = false
            } catch is CancellationError {
                // A newer query replaces this one.
            } catch {
                guard !Task.isCancelled else { return }
                isSearching = false
                status = "Search failed: \(error.localizedDescription)"
            }
        }
        .task(id: selectedCode) {
            guard let store, let selectedCode else {
                detail = nil
                return
            }
            detail = nil
            do {
                let found = try store.lookup(selectedCode)
                try Task.checkCancellation()
                detail = found
                if found == nil { status = "No detail found for \(selectedCode)." }
            } catch is CancellationError {
                // Selection changed before detail was shown.
            } catch {
                guard !Task.isCancelled else { return }
                status = "Could not load \(selectedCode): \(error.localizedDescription)"
            }
        }
    }

    private var resultsPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Results").font(.headline)
                Spacer()
                if isSearching { ProgressView().controlSize(.small) }
            }
            List {
                ForEach(hits, id: \.code.code) { hit in
                    let isSelected = selectedCode == hit.code.code
                    Button {
                        selectedCode = hit.code.code
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(hit.code.code)
                                .font(.headline)
                                .foregroundStyle(DeskTheme.codeText)
                            Text(hit.code.longDescription)
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                            if hit.code.requiresMoreCharacters || hit.isIncomplete {
                                Label("More specificity required", systemImage: "exclamationmark.triangle")
                                    .font(.caption)
                                    .foregroundStyle(DeskTheme.warning)
                            } else {
                                Text("Billable code • verify before use")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    // Rounded glass highlight for the selected result.
                    .listRowBackground(
                        RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                            .fill(isSelected ? DeskTheme.selectedFill : Color.clear)
                            .overlay(
                                RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                                    .strokeBorder(isSelected ? DeskTheme.accent.opacity(0.5) : Color.clear)
                            )
                            .padding(.vertical, 2)
                    )
                    .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
    }

    private var detailPanel: some View {
        ScrollView {
            if let detail {
                VStack(alignment: .leading, spacing: 14) {
                    Text(detail.code.code)
                        .font(.largeTitle.weight(.bold))
                        .fontDesign(.rounded)
                        .foregroundStyle(DeskTheme.codeText)
                    Text(detail.code.longDescription)
                        .font(.title3)
                        .textSelection(.enabled)

                    if detail.requiresMoreCharacters {
                        Label("Header code: more characters required; do not treat as a final code.",
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(DeskTheme.warning)
                    } else {
                        Text("Billable code; still requires documentation and coding review.")
                            .foregroundStyle(.secondary)
                    }

                    if let chapter = detail.code.chapter {
                        Text("Chapter \(chapter.number): \(chapter.title)")
                            .font(.caption)
                    }
                    if let section = detail.code.section {
                        Text("Section \(section.label): \(section.title)")
                            .font(.caption)
                    }

                    Divider()
                    Text("Instructional notes").font(.headline)
                    if detail.notes.isEmpty {
                        Text("No instructional notes returned for this code.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(detail.notes.enumerated()), id: \.offset) { _, note in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(noteLabel(note.kind))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(note.kind == .excludes1 ? DeskTheme.warning : .primary)
                                Text(note.text)
                                    .textSelection(.enabled)
                                Text("Source: \(sourceLabel(note.source))\(note.isInherited ? " (inherited)" : "")")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(10)
                            .background(DeskTheme.raisedFill, in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                                    .strokeBorder(DeskTheme.cardStroke)
                            )
                        }
                    }

                    if !detail.seventhCharacters.isEmpty {
                        Divider()
                        Text("7th-character definitions").font(.headline)
                        ForEach(detail.seventhCharacters, id: \.character) { option in
                            Text("\(option.character): \(option.meaning)")
                        }
                    }

                    if !detail.children.isEmpty {
                        Divider()
                        Text("More specific child codes").font(.headline)
                        ForEach(detail.children, id: \.code) { child in
                            Button {
                                selectedCode = child.code
                            } label: {
                                HStack(alignment: .firstTextBaseline, spacing: 8) {
                                    Text(child.code)
                                        .font(.callout.weight(.semibold))
                                        .foregroundStyle(DeskTheme.codeText)
                                    Text(child.longDescription)
                                        .font(.callout)
                                        .foregroundStyle(.primary)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .padding(.vertical, 8)
                                .padding(.horizontal, 12)
                                .background(DeskTheme.cardFill, in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous))
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .accessibilityLabel("\(child.code) — \(child.longDescription)")
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ContentUnavailableView("Choose a code", systemImage: "text.book.closed",
                                       description: Text("Select a search result to review its details and notes."))
                    .frame(maxWidth: .infinity, minHeight: 300)
            }
        }
    }

    private func noteLabel(_ kind: NoteKind) -> String {
        switch kind {
        case .excludes1: return "Excludes1 — review carefully"
        case .excludes2: return "Excludes2"
        case .includes: return "Includes"
        case .inclusionTerm: return "Inclusion term"
        case .codeFirst: return "Code first"
        case .useAdditionalCode: return "Use additional code"
        case .codeAlso: return "Code also"
        case .note: return "Note"
        }
    }

    private func sourceLabel(_ source: NoteSource) -> String {
        switch source {
        case .code(let code): return "code \(code)"
        case .section(let section): return "section \(section)"
        case .chapter(let chapter): return "chapter \(chapter)"
        }
    }
}
