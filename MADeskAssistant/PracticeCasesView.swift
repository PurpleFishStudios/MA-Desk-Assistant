import SwiftUI
import SwiftData
import ICD10CM
import UniformTypeIdentifiers

// Fictional practice cases only; never enter real patient information.
@Model
final class PracticeCase {
    var identifier: String
    var title: String
    var reasonForVisit: String
    var hpi: String
    var ros: String
    var pe: String
    var assessment: String
    var plan: String
    var createdAt: Date
    var updatedAt: Date
    var ownerProfileID: String? = "guest"
    var cptDraftData: String = ""
    /// Added for the student SOAP template. The default values let SwiftData
    /// add these fields to existing saved cases without losing data.
    var visitType: String = ""
    var pastHistory: String = ""
    var familyHistory: String = ""
    var socialHistory: String = ""
    /// JSON from PracticeVitalsStore. Empty when no vitals were entered.
    var vitalsData: String = ""
    var diagnosticResults: String = ""
    @Relationship(deleteRule: .cascade) var codeReferences: [PracticeCodeReference] = []

    init(identifier: String, title: String, ownerProfileID: String = "guest") {
        self.identifier = identifier
        self.title = title
        self.ownerProfileID = ownerProfileID
        self.reasonForVisit = ""
        self.hpi = ""
        self.ros = ""
        self.pe = ""
        self.assessment = ""
        self.plan = ""
        self.createdAt = .now
        self.updatedAt = .now
        self.codeReferences = []
    }
}

@Model
final class PracticeCodeReference {
    var code: String
    var descriptionText: String
    var fiscalYear: String
    var addedAt: Date
    /// Practice plan text for this one code. The default value lets SwiftData
    /// add the field to existing saved references without losing data.
    var planNote: String = ""

    init(code: String, descriptionText: String, fiscalYear: String = "FY2027") {
        self.code = code
        self.descriptionText = descriptionText
        self.fiscalYear = fiscalYear
        self.addedAt = .now
    }
}

private struct PracticeCaseDraft: Equatable {
    var identifier: String
    var title: String
    var reasonForVisit: String
    var hpi: String
    var ros: String
    var pe: String
    var assessment: String
    var plan: String
    var visitType: String
    var pastHistory: String
    var familyHistory: String
    var socialHistory: String
    var vitals: PracticeVitals
    var diagnosticResults: String
    /// Per-code plan text keyed by ICD-10-CM code. Empty plans are left out
    /// so an untouched code never counts as an unsaved change.
    var codePlans: [String: String]

    init(_ item: PracticeCase) {
        identifier = item.identifier
        title = item.title
        reasonForVisit = item.reasonForVisit
        hpi = item.hpi
        ros = item.ros
        pe = item.pe
        assessment = item.assessment
        plan = item.plan
        visitType = item.visitType
        pastHistory = item.pastHistory
        familyHistory = item.familyHistory
        socialHistory = item.socialHistory
        vitals = PracticeVitalsStore.load(item.vitalsData)
        diagnosticResults = item.diagnosticResults
        var plans: [String: String] = [:]
        for reference in item.codeReferences where !reference.planNote.isEmpty {
            plans[reference.code] = reference.planNote
        }
        codePlans = plans
    }

    func apply(to item: PracticeCase) {
        item.identifier = identifier
        item.title = title
        item.reasonForVisit = reasonForVisit
        item.hpi = hpi
        item.ros = ros
        item.pe = pe
        item.assessment = assessment
        item.plan = plan
        item.visitType = visitType
        item.pastHistory = pastHistory
        item.familyHistory = familyHistory
        item.socialHistory = socialHistory
        // Only rewrite saved vitals when they changed, so opening and saving a
        // case never reformats what is already stored.
        if vitals != PracticeVitalsStore.load(item.vitalsData) {
            item.vitalsData = PracticeVitalsStore.save(vitals)
        }
        item.diagnosticResults = diagnosticResults
        for reference in item.codeReferences {
            reference.planNote = codePlans[reference.code] ?? ""
        }
    }
}

struct PracticeCasesView: View {
    let activeProfileID: String
    let activeProfileName: String
    @Binding var requestedNoteID: PersistentIdentifier?
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \PracticeCase.updatedAt, order: .reverse) private var cases: [PracticeCase]
    @State private var searchText = ""
    @State private var selectedCaseID: PersistentIdentifier?
    @State private var selectedForDeletion = Set<PersistentIdentifier>()
    @State private var isSelecting = false
    @State private var pendingDeletionIDs = Set<PersistentIdentifier>()
    @State private var showDeleteConfirmation = false
    @State private var errorMessage: String?
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    /// iPhone (compact width): the list fills the screen and a case opens
    /// full-screen with a "‹ Cases" link. iPad and Mac keep both side by side.
    private var usesSinglePane: Bool {
        #if os(iOS)
        return horizontalSizeClass == .compact
        #else
        return false
        #endif
    }

    private var normalizedProfileID: String {
        activeProfileID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var profileCases: [PracticeCase] {
        guard !normalizedProfileID.isEmpty else { return [] }
        return cases.filter {
            guard let owner = $0.ownerProfileID else { return false }
            return owner.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == normalizedProfileID
        }
    }

    private var filteredCases: [PracticeCase] {
        let query = searchText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !query.isEmpty else {
            return profileCases
        }

        return profileCases.filter { item in
            [
                item.identifier,
                item.title,
                item.reasonForVisit,
                item.hpi,
                PracticeTemplateStore.exportText(from: item.ros),
                PracticeTemplateStore.exportText(from: item.pe),
                item.cptDraftData,
                item.assessment,
                item.plan,
                item.pastHistory,
                item.familyHistory,
                item.socialHistory,
                item.diagnosticResults
            ]
            .contains {
                $0.localizedCaseInsensitiveContains(query)
            }
        }
    }

    private var selectedCase: PracticeCase? {
        profileCases.first { $0.persistentModelID == selectedCaseID }
    }

    var body: some View {
        Group {
            if usesSinglePane {
                if let item = selectedCase {
                    caseEditor(for: item) {
                        selectedCaseID = nil
                    }
                } else {
                    casesList
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                }
            } else {
                HStack(spacing: 0) {
                    casesList
                        .frame(minWidth: 230, idealWidth: 280, maxWidth: 320)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .background(DeskTheme.cardFill.opacity(0.5))

                    Divider()

                    if let item = selectedCase {
                        caseEditor(for: item, onClose: nil)
                    } else {
                        ContentUnavailableView(
                            "No Case Selected",
                            systemImage: "note.text",
                            description: Text(
                                "Choose a fictional case or create one with +."
                            )
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .onChange(of: requestedNoteID, initial: true) { _, requested in
            guard let requested else { return }
            requestedNoteID = nil
            guard profileCases.contains(where: { $0.persistentModelID == requested }) else {
                errorMessage = "This note is no longer available in this profile."
                return
            }
            searchText = ""
            isSelecting = false
            selectedForDeletion.removeAll()
            selectedCaseID = requested
        }
        .confirmationDialog(
            "Permanently delete \(pendingDeletionIDs.count) fictional case\(pendingDeletionIDs.count == 1 ? "" : "s")?",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button(
                "Delete \(pendingDeletionIDs.count) Case\(pendingDeletionIDs.count == 1 ? "" : "s")",
                role: .destructive
            ) {
                deletePendingCases()
            }

            Button("Cancel", role: .cancel) {
                pendingDeletionIDs.removeAll()
            }
        } message: {
            Text(
                "This deletes the chosen fictional SOAP note\(pendingDeletionIDs.count == 1 ? "" : "s") and cannot be undone."
            )
        }
        .alert(
            "Could Not Save",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {
                errorMessage = nil
            }
        } message: {
            Text(errorMessage ?? "Unknown storage error")
        }
    }

    private func caseEditor(
        for item: PracticeCase,
        onClose: (() -> Void)?
    ) -> some View {
        PracticeCaseEditor(
            item: item,
            onSave: { draft in
                saveCase(item, draft: draft)
            },
            onDelete: {
                requestDeletion([item.persistentModelID])
            },
            onClose: onClose
        )
        .id(item.persistentModelID)
    }

    /// Header, search, selection controls, and the case list. Shown as the
    /// left column on iPad and Mac, and as the whole screen on iPhone.
    @State private var showingEncounter = false

    private var casesList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Practice Cases")
                        .font(usesSinglePane ? .largeTitle.weight(.bold) : .title2.weight(.bold))
                        .fontDesign(.rounded)
                    Text("Profile: \(activeProfileName)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    addCase()
                } label: {
                    Label("New", systemImage: "plus")
                }
                .buttonStyle(DeskCapsuleButtonStyle(prominent: true))
                .help("New fictional case")
            }

            Button {
                showingEncounter = true
            } label: {
                Label("Student Encounter", systemImage: "text.badge.plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(DeskCapsuleButtonStyle(prominent: false))
            .sheet(isPresented: $showingEncounter) {
                StudentEncounterView().id(normalizedProfileID)
            }
            .onChange(of: normalizedProfileID) { showingEncounter = false }

            TextField("Search fake ID or note text", text: $searchText)
                .textFieldStyle(DeskGlassTextFieldStyle())

            if !profileCases.isEmpty {
                HStack {
                    Button(isSelecting ? "Done Selecting" : "Select Multiple") {
                        isSelecting.toggle()

                        if !isSelecting {
                            selectedForDeletion.removeAll()
                        }
                    }

                    if isSelecting {
                        Spacer()

                        Button("Select All Shown") {
                            selectedForDeletion.formUnion(
                                filteredCases.map(\.persistentModelID)
                            )
                        }
                    }
                }

                if isSelecting {
                    HStack {
                        Button(
                            "Delete Selected (\(selectedForDeletion.count))",
                            role: .destructive
                        ) {
                            requestDeletion(selectedForDeletion)
                        }
                        .disabled(selectedForDeletion.isEmpty)

                        Spacer()

                        Button("Clear Selection") {
                            selectedForDeletion.removeAll()
                        }
                        .disabled(selectedForDeletion.isEmpty)
                    }
                }
            }

            List {
                ForEach(filteredCases) { item in
                    HStack(spacing: 10) {
                        if isSelecting {
                            Button {
                                toggleSelection(item.persistentModelID)
                            } label: {
                                Image(
                                    systemName: selectedForDeletion.contains(
                                        item.persistentModelID
                                    )
                                    ? "checkmark.circle.fill"
                                    : "circle"
                                )
                                .foregroundStyle(
                                    selectedForDeletion.contains(
                                        item.persistentModelID
                                    )
                                    ? DeskTheme.accent
                                    : .secondary
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(
                                "Select \(item.title) for deletion"
                            )
                        }

                        Button {
                            if isSelecting {
                                toggleSelection(item.persistentModelID)
                            } else {
                                selectedCaseID = item.persistentModelID
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(
                                    item.title.isEmpty
                                    ? "Untitled case"
                                    : item.title
                                )
                                .font(.headline)
                                .lineLimit(2)

                                Text(
                                    item.identifier.isEmpty
                                    ? "No fake ID"
                                    : item.identifier
                                )
                                .font(.caption.monospaced())
                                .foregroundStyle(DeskTheme.codeText)

                                Text(item.updatedAt, style: .date)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, usesSinglePane ? 10 : 6)
                            .padding(.horizontal, usesSinglePane ? 12 : 4)
                            .frame(
                                maxWidth: .infinity,
                                alignment: .leading
                            )
                            // iPhone: a chevron shows the row opens a full-screen case.
                            .overlay(alignment: .trailing) {
                                if usesSinglePane && !isSelecting {
                                    Image(systemName: "chevron.right")
                                        .font(.callout.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.trailing, 12)
                                        .accessibilityHidden(true)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .listRowBackground(
                        caseRowBackground(
                            selected: item.persistentModelID == selectedCaseID
                        )
                    )
                    .listRowSeparator(usesSinglePane ? .hidden : .automatic)
                    .contextMenu {
                        Button(
                            "Delete Fictional Case",
                            role: .destructive
                        ) {
                            requestDeletion([item.persistentModelID])
                        }
                    }
                    .swipeActions(
                        edge: .trailing,
                        allowsFullSwipe: false
                    ) {
                        Button("Delete", role: .destructive) {
                            requestDeletion([item.persistentModelID])
                        }
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        .red.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 8)
                    )
            }
            if profileCases.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(activeProfileName) has no fictional cases yet.")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Button("Create Fictional Case") {
                        addCase()
                    }
                    .buttonStyle(DeskCapsuleButtonStyle(prominent: true))
                }
            }
            Text(
                "Fictional cases only. No real patient identifiers or notes."
            )
            .font(.caption)
            .foregroundStyle(DeskTheme.warning)
        }
        .padding(16)
    }

    private func caseRowBackground(selected: Bool) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: usesSinglePane ? DeskTheme.cardRadius : DeskTheme.innerRadius,
            style: .continuous
        )
        // iPhone rows are glass cards (Figma); iPad and Mac keep the
        // highlight-only style in the narrow left column.
        return shape
            .fill(selected ? DeskTheme.selectedFill : (usesSinglePane ? DeskTheme.cardFill : Color.clear))
            .overlay(shape.strokeBorder(usesSinglePane ? DeskTheme.cardStroke : Color.clear))
            .padding(.horizontal, 2)
            .padding(.vertical, usesSinglePane ? 4 : 1)
    }

    private func addCase() {
        guard !normalizedProfileID.isEmpty else {
            errorMessage = "Select a profile with a unique name before adding a case."
            return
        }
        let item = PracticeCase(
            identifier: "DEMO-\(UUID().uuidString.prefix(8))",
            title: "\(PracticeCaseCode.make(age: nil, sex: nil)) — New case",
            ownerProfileID: normalizedProfileID
        )
        modelContext.insert(item)
        do {
            try modelContext.save()
            selectedCaseID = item.persistentModelID
            searchText = ""
            isSelecting = false
            selectedForDeletion.removeAll()
            errorMessage = nil
        } catch {
            modelContext.rollback()
            errorMessage = "Save error: \(error.localizedDescription)"
        }
    }
    
    private func saveCase(
        _ item: PracticeCase,
        draft: PracticeCaseDraft
    ) -> Bool {
        draft.apply(to: item)
        item.updatedAt = .now

        do {
            try modelContext.save()
            return true
        } catch {
            modelContext.rollback()
            errorMessage = "Draft was not saved: \(error.localizedDescription)"
            return false
        }
    }

    private func toggleSelection(_ id: PersistentIdentifier) {
        if !selectedForDeletion.insert(id).inserted {
            selectedForDeletion.remove(id)
        }
    }

    private func requestDeletion(_ ids: Set<PersistentIdentifier>) {
        let matching = ids.intersection(
            Set(profileCases.map(\.persistentModelID))
        )

        guard !matching.isEmpty else { return }

        pendingDeletionIDs = matching
        showDeleteConfirmation = true
    }

    private func deletePendingCases() {
        let ids = pendingDeletionIDs

        guard !ids.isEmpty else { return }

        let owned = profileCases
        let items = owned.filter { ids.contains($0.persistentModelID) }

        guard !items.isEmpty else {
            pendingDeletionIDs.removeAll()
            return
        }

        for item in items {
            modelContext.delete(item)
        }

        do {
            try modelContext.save()

            if let selectedCaseID, ids.contains(selectedCaseID) {
                self.selectedCaseID = nil
            }

            selectedForDeletion.subtract(ids)
            pendingDeletionIDs.removeAll()

            if owned.count == items.count {
                isSelecting = false
                selectedForDeletion.removeAll()
            }
        } catch {
            modelContext.rollback()
            pendingDeletionIDs.removeAll()
            errorMessage = "Could not delete fictional cases: \(error.localizedDescription)"
        }
    }
}

private struct PracticeCaseEditor: View {
    @Environment(\.modelContext) private var modelContext

    let item: PracticeCase
    let onSave: (PracticeCaseDraft) -> Bool
    let onDelete: () -> Void
    /// iPhone only: returns to the case list. nil on iPad and Mac, where the
    /// list stays visible beside the editor.
    let onClose: (() -> Void)?

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
    @State private var showLeaveConfirmation = false

    @State private var draft: PracticeCaseDraft
    @State private var savedDraft: PracticeCaseDraft
    @State private var showPreview = false
    @State private var showDiscardConfirmation = false
    @State private var showCodePicker = false
    @State private var showCPTPicker = false
    @State private var codeError: String?
    @State private var pendingRemovalID: PersistentIdentifier?
    @State private var showRemoveConfirmation = false
    @State private var pdfDocument: PracticeNotePDFDocument?
    @State private var showingPDFExporter = false
    @State private var showingUnsavedPDFWarning = false
    @State private var pdfExportError: String?

    // Case assistant state
    @State private var assistantQuestion = ""
    @State private var assistantAnswer = ""
    @State private var showAssistantAnswer = false

    init(
        item: PracticeCase,
        onSave: @escaping (PracticeCaseDraft) -> Bool,
        onDelete: @escaping () -> Void,
        onClose: (() -> Void)? = nil
    ) {
        self.item = item
        self.onSave = onSave
        self.onDelete = onDelete
        self.onClose = onClose

        let initialDraft = PracticeCaseDraft(item)
        _draft = State(initialValue: initialDraft)
        _savedDraft = State(initialValue: initialDraft)
    }

    private var hasUnsavedChanges: Bool {
        draft != savedDraft
    }

    private var isCompact: Bool {
        #if os(iOS)
        return horizontalSizeClass == .compact
        #else
        return false
        #endif
    }

    /// "‹ Cases" on iPhone. Asks first when there are unsaved edits, so
    /// leaving the case never drops work silently.
    private func requestClose() {
        if hasUnsavedChanges {
            showLeaveConfirmation = true
        } else {
            onClose?()
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                editorHeader

                GroupBox {
                    VStack(alignment: .leading, spacing: 14) {
                        labeledField(
                            "Case title",
                            text: $draft.title
                        )

                        labeledField(
                            "Fake case identifier",
                            text: $draft.identifier
                        )

                        labeledField(
                            "Chief complaint (reason for visit)",
                            text: $draft.reasonForVisit
                        )

                        visitTypePicker
                    }
                } label: {
                    sectionLabel("Case details", systemImage: "person.text.rectangle")
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 18) {
                        editor(
                            "HPI — History of Present Illness",
                            text: $draft.hpi
                        )

                        editor(
                            "Past Medical History",
                            hint: "Conditions with year diagnosed; medications with dose and adherence (prescription, OTC, supplements); allergies with reactions; surgeries with dates; hospital or ER visits in the past 12 months; immunizations with dates.",
                            text: $draft.pastHistory
                        )

                        editor(
                            "Family History",
                            hint: "Three generations. Name each person, such as maternal grandmother, not “grandparents” or “kids”.",
                            text: $draft.familyHistory
                        )

                        editor(
                            "Social History",
                            hint: "Every visit: alcohol, tobacco or vaping, drugs. As relevant: work or school and insurance, living situation, stress, sleep, nutrition, exercise, safety, exposures.",
                            text: $draft.socialHistory
                        )

                        PracticeTemplateEditor(
                            title: "ROS — Review of Systems",
                            kind: .ros,
                            stored: $draft.ros
                        )
                    }
                } label: {
                    sectionLabel("Subjective", systemImage: "text.bubble")
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 18) {
                        vitalsEditor

                        PracticeTemplateEditor(
                            title: "PE — Physical Examination",
                            kind: .pe,
                            stored: $draft.pe
                        )

                        editor(
                            "Diagnostic Results",
                            hint: "Labs, imaging, or point-of-care tests with values. Leave empty if none were done.",
                            text: $draft.diagnosticResults
                        )
                    }
                } label: {
                    sectionLabel("Objective", systemImage: "stethoscope")
                }

                GroupBox {
                    VStack(alignment: .leading, spacing: 18) {
                        editor(
                            "Assessment",
                            text: $draft.assessment
                        )

                        codeReferencesSection

                        editor(
                            "Plan",
                            text: $draft.plan
                        )
                    }
                } label: {
                    sectionLabel("Assessment & Plan", systemImage: "list.clipboard")
                }

                GroupBox {
                    cptReferencesSection
                } label: {
                    sectionLabel("CPT practice codes", systemImage: "list.bullet.rectangle")
                }

                caseAssistant

                reviewChecklist

                if showPreview {
                    previewSection
                }
            }
            .deskColumn(maxWidth: 900)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            actionBar
        }
        .sheet(isPresented: $showCodePicker) {
            PracticeCodePicker(
                existingCodes: Set(item.codeReferences.map(\.code))
            ) { code in
                attachCode(code)
            }
            .deskScreen()
            .desktopMinSize(width: 900, height: 680)
        }
        .sheet(isPresented: $showCPTPicker) {
            PracticeCPTPicker(
                existingCodes: Set(PracticeCPTStore.load(item.cptDraftData).map(\.code))
            ) { code in
                attachCPT(code)
            }
            .deskScreen()
            .desktopMinSize(width: 760, height: 560)
        }
        .alert(
            "Case Assistant",
            isPresented: $showAssistantAnswer
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(assistantAnswer)
        }
        .confirmationDialog(
            "Save your edits before leaving?",
            isPresented: $showLeaveConfirmation,
            titleVisibility: .visible
        ) {
            Button("Save Draft and Close") {
                if onSave(draft) {
                    savedDraft = draft
                    onClose?()
                }
            }

            Button("Discard Edits and Close", role: .destructive) {
                draft = savedDraft
                onClose?()
            }

            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text("This fictional case has unsaved changes.")
        }
        .confirmationDialog(
            "Discard unsaved edits?",
            isPresented: $showDiscardConfirmation,
            titleVisibility: .visible
        ) {
            Button("Discard Changes", role: .destructive) {
                draft = savedDraft
            }

            Button("Keep Editing", role: .cancel) {}
        } message: {
            Text(
                "The last saved version of this fictional note will remain unchanged."
            )
        }
        .confirmationDialog(
            "Remove this code reference?",
            isPresented: $showRemoveConfirmation,
            titleVisibility: .visible
        ) {
            Button("Remove Reference", role: .destructive) {
                removePendingReference()
            }

            Button("Cancel", role: .cancel) {
                pendingRemovalID = nil
            }
        } message: {
            Text("This removes the reference from this fictional case only.")
        }
        .alert(
            "Could Not Update References",
            isPresented: Binding(
                get: { codeError != nil },
                set: { if !$0 { codeError = nil } }
            )
        ) {
            Button("OK") {
                codeError = nil
            }
        } message: {
            Text(codeError ?? "Unknown error")
        }
        .confirmationDialog(
            "Export the last saved version?",
            isPresented: $showingUnsavedPDFWarning,
            titleVisibility: .visible
        ) {
            Button("Export Last Saved Version") {
                preparePDFExport()
            }

            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "You have unsaved edits. The PDF will contain the last saved SOAP text, not the edits currently on screen."
            )
        }
        .fileExporter(
            isPresented: $showingPDFExporter,
            document: pdfDocument,
            contentType: .pdf,
            defaultFilename: "Fictional_Practice_SOAP_Note"
        ) { result in
            if case .failure(let error) = result {
                pdfExportError = error.localizedDescription
            }

            pdfDocument = nil
        }
        .alert(
            "Could Not Export PDF",
            isPresented: Binding(
                get: { pdfExportError != nil },
                set: { if !$0 { pdfExportError = nil } }
            )
        ) {
            Button("OK") {
                pdfExportError = nil
            }
        } message: {
            Text(pdfExportError ?? "Unknown export error")
        }
    }

    private var editorHeader: some View {
        VStack(alignment: .leading, spacing: 12) {
            if onClose != nil {
                Button {
                    requestClose()
                } label: {
                    Label("Cases", systemImage: "chevron.left")
                        .font(.body.weight(.medium))
                        .foregroundStyle(DeskTheme.accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back to cases")
            }

            if isCompact {
                // iPhone: title on its own lines, status pill underneath.
                VStack(alignment: .leading, spacing: 6) {
                    editorTitle
                    saveStatusPill
                }
            } else {
                HStack(alignment: .top, spacing: 12) {
                    editorTitle

                    Spacer(minLength: 12)

                    saveStatusPill
                }
            }

            DeskNotice("Do not enter real patient names, MRNs, dates of birth, or clinical notes.")
        }
    }

    private var editorTitle: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(draft.title.isEmpty ? "Untitled case" : draft.title)
                .font(isCompact ? .title.weight(.bold) : .largeTitle.weight(.bold))
                .fontDesign(.rounded)
                .lineLimit(2)

            Text("Fictional encounter • \(draft.identifier.isEmpty ? "No fake ID" : draft.identifier)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private var saveStatusPill: some View {
        Label(
            hasUnsavedChanges ? "Unsaved changes" : "All changes saved",
            systemImage: hasUnsavedChanges ? "circle.fill" : "checkmark.circle.fill"
        )
        .font(.caption.weight(.semibold))
        .foregroundStyle(hasUnsavedChanges ? DeskTheme.warning : .green)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(DeskTheme.raisedFill, in: Capsule())
    }

    private func sectionLabel(_ title: String, systemImage: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: systemImage)
                .foregroundStyle(DeskTheme.accent)
        }
    }

    /// Pinned to the bottom of the editor so Save is always reachable without scrolling.
    /// One row on iPad and Mac; two rows on iPhone so every button fits.
    private var actionBar: some View {
        Group {
            if isCompact {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        saveDraftButton
                        discardButton
                        Spacer(minLength: 0)
                    }
                    HStack(spacing: 8) {
                        previewButton
                        exportButton
                        Spacer(minLength: 0)
                        deleteButton
                    }
                }
            } else {
                HStack(spacing: 10) {
                    saveDraftButton
                    discardButton
                    Spacer(minLength: 8)
                    previewButton
                    exportButton
                    deleteButton
                }
            }
        }
        .buttonStyle(DeskCapsuleButtonStyle())
        .padding(.horizontal, isCompact ? 16 : 24)
        .padding(.vertical, isCompact ? 10 : 12)
        .frame(maxWidth: .infinity)
        // Nearly opaque so the form never shows through behind the buttons.
        .background(DeskTheme.backgroundColors[2].opacity(isCompact ? 0.97 : 0.85))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(DeskTheme.cardStroke)
                .frame(height: 1)
        }
    }

    private var saveDraftButton: some View {
        Button("Save Draft") {
            if onSave(draft) {
                savedDraft = draft
            }
        }
        .buttonStyle(DeskCapsuleButtonStyle(prominent: true))
        .keyboardShortcut("s", modifiers: .command)
        .disabled(!hasUnsavedChanges)
    }

    private var discardButton: some View {
        Button("Discard Changes") {
            showDiscardConfirmation = true
        }
        .disabled(!hasUnsavedChanges)
    }

    private var previewButton: some View {
        Button(
            showPreview
            ? (isCompact ? "Hide" : "Hide Preview")
            : (isCompact ? "Preview" : "Preview Note")
        ) {
            showPreview.toggle()
        }
    }

    private var exportButton: some View {
        Button("Export PDF") {
            if hasUnsavedChanges {
                showingUnsavedPDFWarning = true
            } else {
                preparePDFExport()
            }
        }
    }

    private var deleteButton: some View {
        Button("Delete Note", role: .destructive) {
            onDelete()
        }
        .buttonStyle(DeskCapsuleButtonStyle(tint: DeskTheme.warning))
    }

    private var caseAssistant: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    "Case Assistant",
                    systemImage: "sparkles"
                )
                .font(.headline)

                Spacer()

                Text("Saved fictional note only")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text(
                "Recall or summarize only information saved in this fictional practice case. This tool does not diagnose, assign codes, prescribe, or create clinical facts."
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            if hasUnsavedChanges {
                Text(
                    "Save Draft first to ask about the most recent changes. Answers use the last saved note."
                )
                .font(.caption)
                .foregroundStyle(DeskTheme.warning)
            }

            TextField(
                "Ask: What diagnosis did I document? What is the plan?",
                text: $assistantQuestion
            )
            .textFieldStyle(DeskGlassTextFieldStyle())
            .onSubmit {
                answerCaseQuestion()
            }

            HStack {
                Button("Ask This Case") {
                    answerCaseQuestion()
                }
                .buttonStyle(DeskCapsuleButtonStyle(prominent: true))

                Button("What diagnosis did I document?") {
                    assistantQuestion = "What diagnosis did I document?"
                    answerCaseQuestion()
                }

                Button("What is the plan?") {
                    assistantQuestion = "What is the plan?"
                    answerCaseQuestion()
                }

                Button("Summarize Case") {
                    assistantQuestion = "Summarize this case"
                    answerCaseQuestion()
                }

                Button("Review Documentation") {
                    assistantAnswer = documentationReview()
                    showAssistantAnswer = true
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard()
    }

    private var codeReferencesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("ICD-10-CM references (FY2027)")
                    .font(.headline)

                Spacer()

                Button {
                    showCodePicker = true
                } label: {
                    Label("Add ICD-10 Code", systemImage: "plus.magnifyingglass")
                }
                .buttonStyle(DeskCapsuleButtonStyle())
            }

            Text(
                "References attached from chat or the lookup, for a fictional case. Not an assigned diagnosis or billing code. Review each one before you submit."
            )
            .font(.caption)
            .foregroundStyle(.secondary)

            if item.codeReferences.isEmpty {
                Text("No references attached.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(
                        DeskTheme.raisedFill,
                        in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                    )
            }

            ForEach(
                item.codeReferences.sorted { $0.addedAt < $1.addedAt }
            ) { reference in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(reference.code)
                                .font(.headline.monospaced())
                                .foregroundStyle(DeskTheme.codeText)

                            Text(reference.descriptionText)

                            Text(reference.fiscalYear)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Spacer()

                        Button("Remove", role: .destructive) {
                            pendingRemovalID = reference.persistentModelID
                            showRemoveConfirmation = true
                        }
                        .buttonStyle(.borderless)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Plan for \(reference.code)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        TextField(
                            "Practice plan for this code, e.g. labs, referral, follow-up",
                            text: codePlanBinding(for: reference.code),
                            axis: .vertical
                        )
                        .lineLimit(1...5)
                        .textFieldStyle(DeskGlassTextFieldStyle())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(
                    DeskTheme.raisedFill,
                    in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                )
            }

            Text("Per-code plans are saved with Save Draft. The overall Plan box below stays for everything else.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func codePlanBinding(for code: String) -> Binding<String> {
        Binding(
            get: { draft.codePlans[code] ?? "" },
            set: { newValue in
                if newValue.isEmpty {
                    draft.codePlans[code] = nil
                } else {
                    draft.codePlans[code] = newValue
                }
            }
        )
    }

    private var cptReferencesSection: some View {
        let entries = PracticeCPTStore.load(item.cptDraftData)
        let icdCodes = item.codeReferences.map(\.code)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Practice subset")
                    .font(.headline)
                Spacer()
                Button {
                    showCPTPicker = true
                } label: {
                    Label("Add CPT Code", systemImage: "plus.magnifyingglass")
                }
                .buttonStyle(DeskCapsuleButtonStyle())
            }

            Text("Teaching subset only. Link each CPT code to the ICD-10-CM references already on this fictional case. This is not a final code pair.")
                .font(.caption)
                .foregroundStyle(.secondary)

            if entries.isEmpty {
                Text("No CPT codes attached.")
                    .foregroundStyle(.secondary)
            }

            ForEach(entries) { entry in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .top) {
                        Text(PracticeCPTStore.displayLine(entry))
                            .textSelection(.enabled)
                        Spacer()
                        Button("Remove", role: .destructive) {
                            removeCPT(entry.id)
                        }
                        .buttonStyle(.borderless)
                    }

                    if icdCodes.isEmpty {
                        Text("Attach an ICD-10-CM reference above, then you can link it here.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Linked ICD-10-CM")
                            .font(.caption.weight(.semibold))
                        FlowCPTLinks(
                            codes: icdCodes,
                            selected: Set(entry.linkedICDCodes)
                        ) { code in
                            toggleCPTLink(code, entryID: entry.id)
                        }
                    }
                }
                .padding(12)
                .background(
                    DeskTheme.raisedFill,
                    in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                )
            }
        }
    }

    private var previewSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Fictional Practice SOAP Note")
                .font(.title.weight(.bold))
                .fontDesign(.rounded)

            Text("Practice draft only — not a patient record")
                .font(.callout)
                .foregroundStyle(DeskTheme.warning)

            Divider()

            VStack(alignment: .leading, spacing: 5) {
                Text("Case title")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(previewValue(draft.title))
                    .font(.title3.weight(.semibold))

                Text(
                    "Fake case identifier: \(previewValue(draft.identifier))"
                )
                .font(.callout)

                Text(
                    "Last saved: \(item.updatedAt.formatted(date: .abbreviated, time: .shortened))"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            if hasUnsavedChanges {
                Text(
                    "Unsaved edits are shown in this preview. Save Draft before relying on the saved version."
                )
                .font(.callout)
                .foregroundStyle(DeskTheme.warning)
            }

            Divider()

            preview("Visit Type", PracticeVisitType(stored: draft.visitType) == .notSet ? "" : PracticeVisitType(stored: draft.visitType).title)
            preview("Chief Complaint", draft.reasonForVisit)
            preview("HPI — History of Present Illness", draft.hpi)
            preview("Past Medical History", draft.pastHistory)
            preview("Family History", draft.familyHistory)
            preview("Social History", draft.socialHistory)
            preview("ROS — Review of Systems", PracticeTemplateStore.exportText(from: draft.ros))
            preview("Vital Signs", draft.vitals.summary)
            preview("PE — Physical Examination", PracticeTemplateStore.exportText(from: draft.pe))
            preview("Diagnostic Results", draft.diagnosticResults)
            preview("Assessment", draft.assessment)
            preview("Plan", draft.plan)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text("ICD-10-CM References for Review")
                    .font(.headline)

                if item.codeReferences.isEmpty {
                    Text("None selected")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(
                        item.codeReferences.sorted {
                            $0.addedAt < $1.addedAt
                        }
                    ) { reference in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(
                                "\(reference.code) — \(reference.descriptionText) (\(reference.fiscalYear))"
                            )
                            if let codePlan = draft.codePlans[reference.code] {
                                Text("Plan: \(codePlan)")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .textSelection(.enabled)
                    }
                }

                Text(
                    "References are for review. They are not assigned diagnoses or final billing codes."
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                Text("CPT practice codes")
                    .font(.headline)
                    .padding(.top, 8)

                let cptEntries = PracticeCPTStore.load(item.cptDraftData)
                if cptEntries.isEmpty {
                    Text("None selected")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(cptEntries) { entry in
                        Text(PracticeCPTStore.displayLine(entry))
                            .textSelection(.enabled)
                    }
                }
            }

            Divider()

            Text(
                "Fictional practice case only — not a patient record, diagnosis, or billing document."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard(padding: 24, fill: DeskTheme.raisedFill)
    }

    private func answerCaseQuestion() {
        let question = assistantQuestion
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard !question.isEmpty else {
            assistantAnswer = "Type a question about this saved fictional practice case."
            showAssistantAnswer = true
            return
        }

        let sourceNote = """
        Source: \(savedValue(item.title, fallback: "Untitled fictional case")) → saved fictional SOAP note.
        This is recall from the saved practice note, not a new diagnosis, code assignment, or treatment recommendation.
        """

        if containsAny(
            question,
            words: [
                "diagnosis",
                "diagnoses",
                "assessment",
                "assess"
            ]
        ) {
            assistantAnswer = """
            Documented assessment:
            \(savedValue(item.assessment, fallback: "No assessment was entered in the saved note."))

            \(sourceNote)
            """
        } else if containsAny(
            question,
            words: [
                "plan",
                "treatment",
                "next step",
                "next steps"
            ]
        ) {
            assistantAnswer = """
            Documented plan:
            \(savedValue(item.plan, fallback: "No plan was entered in the saved note."))
            \(savedCodePlansText())
            \(sourceNote)
            """
        } else if containsAny(
            question,
            words: [
                "summary",
                "summarize",
                "summarise",
                "overview"
            ]
        ) {
            assistantAnswer = caseSummary()
        } else if containsAny(
            question,
            words: [
                "hpi",
                "history",
                "present illness"
            ]
        ) {
            assistantAnswer = """
            Saved HPI:
            \(savedValue(item.hpi, fallback: "No HPI was entered in the saved note."))

            \(sourceNote)
            """
        } else if containsAny(
            question,
            words: [
                "ros",
                "review of systems",
                "systems"
            ]
        ) {
            assistantAnswer = """
            Saved ROS:
            \(savedValue(PracticeTemplateStore.exportText(from: item.ros), fallback: "No ROS findings are selected."))

            \(sourceNote)
            """
        } else if containsAny(
            question,
            words: [
                "physical",
                "exam",
                "pe",
                "examination"
            ]
        ) {
            assistantAnswer = """
            Saved physical exam:
            \(savedValue(PracticeTemplateStore.exportText(from: item.pe), fallback: "No physical-exam findings are selected."))

            \(sourceNote)
            """
        } else if containsAny(
            question,
            words: [
                "reason",
                "visit",
                "chief complaint"
            ]
        ) {
            assistantAnswer = """
            Saved reason for visit:
            \(savedValue(item.reasonForVisit, fallback: "No reason for visit was entered in the saved note."))

            \(sourceNote)
            """
        } else if containsAny(
            question,
            words: [
                "code",
                "icd",
                "icd-10"
            ]
        ) {
            assistantAnswer = codeReferenceAnswer(sourceNote: sourceNote)
        } else {
            assistantAnswer = """
            I can recall only saved information from this fictional case.

            Try:
            • What diagnosis did I document?
            • What is the plan?
            • Summarize this case.
            • What did I write in the HPI?
            • Which ICD-10-CM references did I attach?

            \(sourceNote)
            """
        }

        showAssistantAnswer = true
    }

    private func caseSummary() -> String {
        """
        Saved fictional case summary

        Reason for visit:
        \(savedValue(item.reasonForVisit, fallback: "Not entered"))

        HPI:
        \(savedValue(item.hpi, fallback: "Not entered"))

        Past medical history:
        \(savedValue(item.pastHistory, fallback: "Not entered"))

        Family history:
        \(savedValue(item.familyHistory, fallback: "Not entered"))

        Social history:
        \(savedValue(item.socialHistory, fallback: "Not entered"))

        ROS:
        \(savedValue(PracticeTemplateStore.exportText(from: item.ros), fallback: "Not entered"))

        Vital signs:
        \(savedValue(PracticeVitalsStore.load(item.vitalsData).summary, fallback: "Not entered"))

        Physical exam:
        \(savedValue(PracticeTemplateStore.exportText(from: item.pe), fallback: "Not entered"))

        Diagnostic results:
        \(savedValue(item.diagnosticResults, fallback: "Not entered"))

        Assessment:
        \(savedValue(item.assessment, fallback: "Not entered"))

        Plan:
        \(savedValue(item.plan, fallback: "Not entered"))

        Source: \(savedValue(item.title, fallback: "Untitled fictional case")) → saved fictional SOAP note.
        This summary only combines text saved by the student. It does not add clinical facts, diagnose, assign codes, or recommend treatment.
        """
    }

    private func codeReferenceAnswer(sourceNote: String) -> String {
        guard !item.codeReferences.isEmpty else {
            return """
            No ICD-10-CM references are attached to this saved fictional case.

            \(sourceNote)
            """
        }

        let references = item.codeReferences
            .sorted { $0.addedAt < $1.addedAt }
            .map {
                "• \($0.code) — \($0.descriptionText) (\($0.fiscalYear))"
            }
            .joined(separator: "\n")

        return """
        Attached ICD-10-CM references:

        \(references)

        \(sourceNote)
        These are references for review only—not assigned diagnoses or final billing codes.
        """
    }

    private func containsAny(
        _ text: String,
        words: [String]
    ) -> Bool {
        words.contains { text.contains($0) }
    }

    /// Saved per-code plans only (not unsaved edits), for the Case Assistant.
    private func savedCodePlansText() -> String {
        let lines = item.codeReferences
            .sorted { $0.addedAt < $1.addedAt }
            .filter { !$0.planNote.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
            .map { "• \($0.code): \($0.planNote)" }
        guard !lines.isEmpty else { return "" }
        return "\nPlan by ICD-10-CM reference:\n" + lines.joined(separator: "\n") + "\n"
    }

    private func savedValue(
        _ value: String,
        fallback: String
    ) -> String {
        let trimmed = value.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return trimmed.isEmpty ? fallback : trimmed
    }
    private func documentationReview() -> String {
        let sections: [(String, String)] = [
            ("Visit type", item.visitType),
            ("Reason for visit", item.reasonForVisit),
            ("HPI", item.hpi),
            ("Past medical history", item.pastHistory),
            ("Family history", item.familyHistory),
            ("Social history", item.socialHistory),
            ("ROS", item.ros),
            ("Vital signs", item.vitalsData),
            ("PE", item.pe),
            ("Assessment", item.assessment),
            ("Plan", item.plan)
        ]

        let statusLines = sections.map { label, value in
            let isEmpty = value
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .isEmpty

            return "• \(label): \(isEmpty ? "Not entered" : "Entered")"
        }
        .joined(separator: "\n")

        var prompts: [String] = []

        if item.reasonForVisit
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty {
            prompts.append("Add the fictional reason for visit.")
        }

        if item.hpi
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty {
            prompts.append("Add only assignment-supported HPI details, such as onset, duration, location, or associated symptoms.")
        }

        if PracticeTemplateStore.isBlank(item.ros) {
            prompts.append("Select the ROS findings supported by this fictional assignment.")
        }

        if PracticeTemplateStore.isBlank(item.pe) {
            prompts.append("Select only physical-exam findings the fictional assignment supports.")
        }

        if item.assessment
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty {
            prompts.append("Add the assessment documented for this fictional practice case.")
        }

        if item.plan
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty {
            prompts.append("Add the fictional plan required by the assignment, if applicable.")
        }

        if !item.hpi
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty {
            prompts.append("For practice, check whether the HPI includes onset/duration, location or distribution, appearance, and relevant associated symptoms.")
        }

        if !PracticeTemplateStore.isBlank(item.pe) {
            prompts.append("For practice, check whether the selected PE findings are only the ones the fictional assignment supports.")
        }

        let promptText = prompts.isEmpty
            ? "• All six SOAP sections are entered. Review wording for accuracy, specificity, and support from the fictional assignment."
            : prompts.map { "• \($0)" }.joined(separator: "\n")

        return """
        Documentation review — saved fictional case

        \(statusLines)

        Practice prompts:
        \(promptText)

        Source: \(savedValue(item.title, fallback: "Untitled fictional case")) → saved fictional SOAP note.
        This checklist does not diagnose, assign codes, recommend treatment, or create ROS/PE findings. Enter only information supported by the fictional assignment.
        """
    }
    private func preparePDFExport() {
        do {
            let snapshot = PracticeNotePDFSnapshot(case: item)
            pdfDocument = try PracticeNotePDFExporter.makeDocument(
                from: snapshot
            )
            showingPDFExporter = true
        } catch {
            pdfExportError = error.localizedDescription
        }
    }

    private func attachCode(_ code: ICD10Code) {
        guard code.isBillable else { return }

        guard !item.codeReferences.contains(
            where: {
                $0.code == code.code && $0.fiscalYear == "FY2027"
            }
        ) else {
            showCodePicker = false
            return
        }

        let reference = PracticeCodeReference(
            code: code.code,
            descriptionText: code.longDescription
        )

        item.codeReferences.append(reference)

        do {
            try modelContext.save()
            showCodePicker = false
        } catch {
            modelContext.rollback()
            codeError = "Reference was not attached: \(error.localizedDescription)"
        }
    }

    private func attachCPT(_ code: PracticeCPTCode) {
        var entries = PracticeCPTStore.load(item.cptDraftData)
        guard !entries.contains(where: { $0.code == code.code }) else {
            showCPTPicker = false
            return
        }
        entries.append(PracticeCPTEntry(code: code.code, descriptionText: code.label))
        item.cptDraftData = PracticeCPTStore.save(entries)
        item.updatedAt = .now
        do {
            try modelContext.save()
            showCPTPicker = false
        } catch {
            modelContext.rollback()
            codeError = "CPT code was not attached: \(error.localizedDescription)"
        }
    }

    private func removeCPT(_ id: UUID) {
        var entries = PracticeCPTStore.load(item.cptDraftData)
        entries.removeAll { $0.id == id }
        item.cptDraftData = PracticeCPTStore.save(entries)
        item.updatedAt = .now
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            codeError = "CPT code was not removed: \(error.localizedDescription)"
        }
    }

    private func toggleCPTLink(_ code: String, entryID: UUID) {
        var entries = PracticeCPTStore.load(item.cptDraftData)
        guard let index = entries.firstIndex(where: { $0.id == entryID }) else { return }
        if let linkIndex = entries[index].linkedICDCodes.firstIndex(of: code) {
            entries[index].linkedICDCodes.remove(at: linkIndex)
        } else {
            entries[index].linkedICDCodes.append(code)
        }
        item.cptDraftData = PracticeCPTStore.save(entries)
        item.updatedAt = .now
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            codeError = "The ICD-10 link was not saved: \(error.localizedDescription)"
        }
    }

    private func removePendingReference() {
        guard let pendingRemovalID,
              let reference = item.codeReferences.first(
                where: {
                    $0.persistentModelID == pendingRemovalID
                }
              ) else {
            self.pendingRemovalID = nil
            return
        }

        let removedCode = reference.code
        modelContext.delete(reference)
        var cptEntries = PracticeCPTStore.load(item.cptDraftData)
        for index in cptEntries.indices {
            cptEntries[index].linkedICDCodes.removeAll { $0 == removedCode }
        }
        item.cptDraftData = PracticeCPTStore.save(cptEntries)

        do {
            try modelContext.save()
            self.pendingRemovalID = nil
            draft.codePlans[removedCode] = nil
            savedDraft.codePlans[removedCode] = nil
        } catch {
            modelContext.rollback()
            self.pendingRemovalID = nil
            codeError = "Reference was not removed: \(error.localizedDescription)"
        }
    }

    private var reviewChecklist: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Draft review")
                .font(.headline)

            Text(
                hasUnsavedChanges
                ? "Unsaved edits: save the draft before relying on the saved note."
                : "The displayed SOAP text matches the last saved draft."
            )
            .font(.callout)
            .foregroundStyle(
                hasUnsavedChanges
                ? DeskTheme.warning
                : .secondary
            )

            reviewRow("Visit type", draft.visitType)
            reviewRow("Chief complaint", draft.reasonForVisit)
            reviewRow("HPI", draft.hpi)
            reviewRow("Past medical history", draft.pastHistory)
            reviewRow("Family history", draft.familyHistory)
            reviewRow("Social history", draft.socialHistory)
            reviewRow("ROS", PracticeTemplateStore.exportText(from: draft.ros))
            reviewRow("Vital signs", draft.vitals.summary)
            reviewRow("PE", PracticeTemplateStore.exportText(from: draft.pe))
            reviewRow("Assessment", draft.assessment)
            reviewRow("Plan", draft.plan)

            Text(
                "ICD-10-CM entries are references for review, not assigned diagnoses."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard()
    }

    private func reviewRow(
        _ label: String,
        _ value: String
    ) -> some View {
        let isEmpty = value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .isEmpty

        return HStack {
            Image(
                systemName: isEmpty
                ? "circle.dashed"
                : "checkmark.circle.fill"
            )
            .foregroundStyle(isEmpty ? DeskTheme.warning : .green)

            Text(label)

            Spacer()

            Text(isEmpty ? "Not entered" : "Entered")
                .foregroundStyle(isEmpty ? DeskTheme.warning : .secondary)
        }
    }

    /// Episodic, well, or chronic. The template grades each differently.
    private var visitTypePicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Visit type")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Picker("Visit type", selection: $draft.visitType) {
                ForEach(PracticeVisitType.allCases) { type in
                    Text(type.title).tag(type.rawValue)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
    }

    /// Vital signs typed by the student. BMI is calculated, not typed.
    private var vitalsEditor: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Vital Signs")
                .font(.headline)

            Text("Required for every patient. Head circumference only for ages 0–24 months.")
                .font(.caption)
                .foregroundStyle(.secondary)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .topLeading)],
                alignment: .leading,
                spacing: 12
            ) {
                labeledField("BP (mmHg)", text: $draft.vitals.bloodPressure)
                labeledField("Heart rate (bpm)", text: $draft.vitals.heartRate)
                labeledField("Resp. rate (/min)", text: $draft.vitals.respiratoryRate)
                labeledField("Temp (°F)", text: $draft.vitals.temperature)
                labeledField("SpO2 (%)", text: $draft.vitals.oxygenSaturation)
                labeledField("Height (in)", text: $draft.vitals.heightInches)
                labeledField("Weight (lb)", text: $draft.vitals.weightPounds)
                labeledField("Head circ. (cm)", text: $draft.vitals.headCircumference)
            }

            if let bmi = draft.vitals.bmi {
                Text("BMI \(String(format: "%.1f", bmi)), calculated from height and weight.")
                    .font(.callout)
            } else {
                Text("BMI appears when height and weight are entered as numbers.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func labeledField(
        _ title: String,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            TextField(title, text: text)
                .textFieldStyle(DeskGlassTextFieldStyle())
        }
    }

    private func editor(
        _ title: String,
        hint: String? = nil,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)

            if let hint {
                Text(hint)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            TextEditor(text: text)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 105)
                .padding(8)
                .background(
                    DeskTheme.raisedFill,
                    in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                        .strokeBorder(DeskTheme.cardStroke)
                )
        }
    }

    private func preview(
        _ title: String,
        _ text: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.headline)

            Text(previewValue(text))
                .textSelection(.enabled)
        }
    }

    private func previewValue(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        return trimmed.isEmpty ? "Not entered" : trimmed
    }
}

private struct PracticeCodePicker: View {
    @Environment(\.dismiss) private var dismiss

    let existingCodes: Set<String>
    let onAttach: (ICD10Code) -> Void

    @State private var store: ICD10Store?
    @State private var query = ""
    @State private var hits: [SearchHit] = []
    @State private var selectedCode: String?
    @State private var detail: CodeDetail?
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Add an ICD-10-CM reference")
                    .font(.title2.bold())
                    .fontDesign(.rounded)

                Spacer()

                Button("Close") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }

            DeskNotice(
                "FY2027. Fictional cases only. Select a billable result after reviewing its notes. This does not assign a diagnosis."
            )

            TextField("Search code or term", text: $query)
                .textFieldStyle(DeskGlassTextFieldStyle())

            if let errorMessage {
                Text(errorMessage)
                    .foregroundStyle(DeskTheme.warning)
            }

            HStack(alignment: .top, spacing: 16) {
                List {
                    ForEach(hits, id: \.code.code) { hit in
                        Button {
                            selectedCode = hit.code.code
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(hit.code.code)
                                        .font(.headline)
                                        .foregroundStyle(DeskTheme.codeText)
                                    Spacer()
                                    if existingCodes.contains(hit.code.code) {
                                        Label("On case", systemImage: "checkmark")
                                            .font(.caption)
                                            .foregroundStyle(.green)
                                    }
                                }

                                Text(hit.code.longDescription)
                                    .fixedSize(
                                        horizontal: false,
                                        vertical: true
                                    )

                                if hit.code.requiresMoreCharacters
                                    || hit.isIncomplete {
                                    Text("More specificity required")
                                        .font(.caption)
                                        .foregroundStyle(DeskTheme.warning)
                                }
                            }
                            .frame(
                                maxWidth: .infinity,
                                alignment: .leading
                            )
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(
                            selectedCode == hit.code.code
                            ? DeskTheme.selectedFill
                            : Color.clear
                        )
                    }
                }
                .scrollContentBackground(.hidden)
                .frame(minWidth: 300, idealWidth: 360)
                .frame(maxHeight: .infinity)
                .deskCard(padding: 8)

                VStack(alignment: .leading, spacing: 12) {
                    if let detail {
                        addBar(for: detail)

                        ScrollView {
                            VStack(alignment: .leading, spacing: 12) {
                                if !detail.children.isEmpty {
                                    Text("More specific children")
                                        .font(.headline)

                                    ForEach(
                                        detail.children,
                                        id: \.code
                                    ) { child in
                                        Button {
                                            selectedCode = child.code
                                        } label: {
                                            HStack(alignment: .firstTextBaseline, spacing: 8) {
                                                Text(child.code)
                                                    .font(.callout.weight(.semibold).monospaced())
                                                    .foregroundStyle(DeskTheme.codeText)
                                                Text(child.longDescription)
                                                    .foregroundStyle(.primary)
                                                Spacer(minLength: 0)
                                            }
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .contentShape(Rectangle())
                                        }
                                        .buttonStyle(.plain)
                                    }

                                    Divider()
                                }

                                Text("Instructional notes")
                                    .font(.headline)

                                if detail.notes.isEmpty {
                                    Text("No notes returned.")
                                        .foregroundStyle(.secondary)
                                } else {
                                    ForEach(
                                        Array(detail.notes.enumerated()),
                                        id: \.offset
                                    ) { _, note in
                                        VStack(
                                            alignment: .leading,
                                            spacing: 3
                                        ) {
                                            Text(note.kind.rawValue)
                                                .font(.headline)
                                                .foregroundStyle(
                                                    note.kind == .excludes1
                                                    ? DeskTheme.warning
                                                    : .primary
                                                )

                                            Text(note.text)

                                            Text(
                                                "Source: \(noteSource(note.source))\(note.isInherited ? " (inherited)" : "")"
                                            )
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                        }
                                        .frame(
                                            maxWidth: .infinity,
                                            alignment: .leading
                                        )
                                        .padding(10)
                                        .background(
                                            DeskTheme.raisedFill,
                                            in: RoundedRectangle(
                                                cornerRadius: DeskTheme.innerRadius,
                                                style: .continuous
                                            )
                                        )
                                    }
                                }
                            }
                            .frame(
                                maxWidth: .infinity,
                                alignment: .leading
                            )
                        }
                    } else {
                        Text(
                            "Select a result to inspect its notes before adding."
                        )
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            }
        }
        .padding(24)
        .task {
            guard store == nil else { return }

            do {
                store = try ICD10Store()
            } catch {
                errorMessage = "Database could not open: \(error.localizedDescription)"
            }
        }
        .task(id: query) {
            guard let store else { return }

            let text = query.trimmingCharacters(
                in: .whitespacesAndNewlines
            )

            guard !text.isEmpty else {
                store.cancelInFlightSearches()
                hits = []
                selectedCode = nil
                detail = nil
                return
            }

            hits = []
            detail = nil
            selectedCode = nil

            do {
                try await Task.sleep(nanoseconds: 120_000_000)
                try Task.checkCancellation()

                let found = try await store.searchAsync(
                    text,
                    limit: 25,
                    options: SearchOptions(useSynonyms: false)
                )

                try Task.checkCancellation()

                hits = found
                errorMessage = found.isEmpty
                    ? "No results for this term or code."
                    : nil
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled {
                    errorMessage = error.localizedDescription
                }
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
            } catch is CancellationError {
            } catch {
                if !Task.isCancelled {
                    errorMessage = error.localizedDescription
                }
            }
        }
    }

    /// Pinned above the notes so adding a code never requires scrolling.
    private func addBar(for detail: CodeDetail) -> some View {
        let alreadyAdded = existingCodes.contains(detail.code.code)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(detail.code.code)
                    .font(.title3.bold().monospaced())
                    .foregroundStyle(DeskTheme.codeText)
                Text(detail.code.longDescription)
                    .font(.title3.bold())
            }

            HStack(spacing: 12) {
                Button {
                    onAttach(detail.code)
                } label: {
                    Label(
                        alreadyAdded ? "Already on This Case" : "Add to This Case",
                        systemImage: alreadyAdded ? "checkmark.circle.fill" : "plus.circle.fill"
                    )
                }
                .buttonStyle(DeskCapsuleButtonStyle(prominent: true))
                .controlSize(.large)
                .disabled(detail.requiresMoreCharacters || alreadyAdded)

                if detail.requiresMoreCharacters {
                    Label(
                        "Header code: choose a more specific code below.",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.callout)
                    .foregroundStyle(DeskTheme.warning)
                } else {
                    Text("Billable; still requires coding review.")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard(padding: 14, fill: DeskTheme.raisedFill)
    }

    private func noteSource(_ source: NoteSource) -> String {
        switch source {
        case .code(let value):
            return "code \(value)"
        case .section(let value):
            return "section \(value)"
        case .chapter(let value):
            return "chapter \(value)"
        }
    }
}
