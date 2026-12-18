import SwiftUI
import ICD10CM

struct ICD10ReferenceView: View {
    @State private var store: ICD10Store?
    @State private var query = ""
    @State private var hits: [ICDBrowseHit] = []
    @State private var selectedCode: String?
    @State private var detail: CodeDetail?
    @State private var status: String?
    @State private var isSearching = false
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif


    /// iPhone (compact width): search and results fill the screen, and a
    /// code opens full-screen with "‹ Results". iPad and Mac keep the
    /// results and the detail side by side.
    private var isCompact: Bool {
        #if os(iOS)
        return horizontalSizeClass == .compact
        #else
        return false
        #endif
    }

    var body: some View {
        content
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
                let found = try await ICDBrowseHit.search(text, in: store)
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

    @ViewBuilder
    private var content: some View {
        if isCompact {
            if selectedCode != nil {
                compactDetail
            } else {
                compactSearch
            }
        } else {
            VStack(alignment: .leading, spacing: 16) {
                DeskScreenHeader(
                    title: "ICD-10-CM Reference",
                    subtitle: "FY2027 • Effective October 1, 2026 – September 30, 2027",
                    systemImage: "cross.case.fill"
                )

                DeskNotice("For fictional practice cases only. Search results are reference candidates, not diagnoses or final billing codes. Verify the Index, Tabular List, documentation, and applicable guidelines.")

                searchField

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
        }
    }

    private var searchField: some View {
        DeskSearchField(
            prompt: "Search a code or term, e.g. E11.9 or hypertension",
            text: $query,
            accessibilityLabel: "Search ICD-10-CM FY2027"
        )
    }

    // MARK: iPhone

    private var compactSearch: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("ICD-10-CM")
                    .font(.largeTitle.weight(.bold))
                    .fontDesign(.rounded)
                Text("FY2027 • Oct 1, 2026 – Sep 30, 2027")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            DeskNotice("Fictional practice only. Results are reference candidates, not diagnoses or final billing codes. Verify before use.")

            searchField

            if let status {
                Text(status)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            if isSearching {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text("Searching…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            resultsList(compact: true)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var compactDetail: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button {
                    selectedCode = nil
                } label: {
                    Label("Results", systemImage: "chevron.left")
                        .font(.body.weight(.medium))
                        .foregroundStyle(DeskTheme.accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back to results")

                if detail == nil, let status {
                    Text(status)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else {
                    detailContent
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: Shared pieces

    private var resultsPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Results").font(.headline)
                Spacer()
                if isSearching { ProgressView().controlSize(.small) }
            }
            resultsList(compact: false)
        }
    }

    private func resultsList(compact: Bool) -> some View {
        List {
            ForEach(hits, id: \.code.code) { hit in
                let isSelected = selectedCode == hit.code.code
                Button {
                    selectedCode = hit.code.code
                } label: {
                    HStack(alignment: .center, spacing: 8) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(hit.code.code)
                                .font(.headline)
                                .foregroundStyle(DeskTheme.codeText)
                            Text(hit.code.longDescription)
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(hit.reason).font(.caption).foregroundStyle(.secondary)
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

                        if compact {
                            Image(systemName: "chevron.right")
                                .font(.callout.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.vertical, compact ? 10 : 4)
                    .padding(.horizontal, compact ? 12 : 0)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // Rounded glass highlight for the selected result; on iPhone
                // every result is a glass card (Figma).
                .listRowBackground(
                    RoundedRectangle(
                        cornerRadius: compact ? DeskTheme.cardRadius : DeskTheme.innerRadius,
                        style: .continuous
                    )
                    .fill(isSelected ? DeskTheme.selectedFill : (compact ? DeskTheme.cardFill : Color.clear))
                    .overlay(
                        RoundedRectangle(
                            cornerRadius: compact ? DeskTheme.cardRadius : DeskTheme.innerRadius,
                            style: .continuous
                        )
                        .strokeBorder(
                            isSelected
                            ? DeskTheme.accent.opacity(0.5)
                            : (compact ? DeskTheme.cardStroke : Color.clear)
                        )
                    )
                    .padding(.vertical, compact ? 4 : 2)
                )
                .listRowSeparator(.hidden)
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
    }

    private var detailPanel: some View {
        ScrollView {
            if detail != nil {
                detailContent
            } else {
                ContentUnavailableView("Choose a code", systemImage: "text.book.closed",
                                       description: Text("Select a search result to review its details and notes."))
                    .frame(maxWidth: .infinity, minHeight: 300)
            }
        }
    }

    private var detailContent: some View {
        ICDCodeDetail(detail: detail, selectedCode: $selectedCode)
    }
}

struct ICDCodeDetail: View {
    let detail: CodeDetail?
    @Binding var selectedCode: String?

    @ViewBuilder var body: some View {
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
            HStack(spacing: 10) {
                ProgressView().controlSize(.small)
                Text("Loading code…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 200)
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
