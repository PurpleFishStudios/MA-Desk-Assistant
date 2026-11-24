import SwiftUI

struct AppShellView: View {
    @State private var dictation = DeskDictationModule()
    @State private var selectedSection: AppSection? = .home
    @State private var assistant = AssistantViewModel()
    @State private var localAI = LocalAIService()



    var body: some View {
        NavigationSplitView {
            List(AppSection.allCases, selection: $selectedSection) { section in
                Label(section.title, systemImage: section.systemImage)
                    .tag(section)
            }
            .navigationTitle("MA Desk Assistant")
            .listStyle(.sidebar)
            .scrollContentBackground(.hidden)
            .background(DeskBackground())
        } detail: {
            detailView
        }
        .tint(DeskTheme.accent)
        .preferredColorScheme(.dark)
        // Fixed minimum size stays for now; adaptive iPhone/iPad layout is a later step.
        .frame(minWidth: 1_000, minHeight: 740)
        .environment(dictation)
        .task {
            await localAI.prepareIfNeeded()
        }
        .onChange(of: assistant.activeProfileID) { _, _ in
            dictation.discard()
        }

    }

    @ViewBuilder
    private var detailView: some View {
        switch selectedSection ?? .home {
        case .home:
            // Home already draws its own background and styling.
            ContentView(assistant: assistant, ai: localAI)

        default:
            themedSectionView
                .deskScreen()
        }
    }

    @ViewBuilder
    private var themedSectionView: some View {
        switch selectedSection ?? .home {
        case .home:
            EmptyView()

        case .practiceCases:
            PracticeCasesView(
                activeProfileID: assistant.activeProfileID,
                activeProfileName: assistant.selectedUser
            )

        case .tasks:
            TasksView(assistant: assistant)

        case .timers:
            PlaceholderScreen(
                title: "Timers",
                systemImage: "timer",
                message: "Your timer history and controls will go here next."
            )

        case .plants:
            // Temporary: the Plants slot hosts the Face Lab for testing expressions.
            ExpressionLabView(savedEyeColorName: assistant.eyeColorName)

        case .icd10:
            ICD10ReferenceView()

        case .cpt:
            CPTReferenceView()

        case .dictation:
            DictationTestView(profileName: assistant.selectedUser)

        case .localAI:
            LocalAITestView(ai: localAI)


        case .settings:
            SettingsClinicView(assistant: assistant)
        }
    }
}

struct PlaceholderScreen: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        VStack(spacing: 18) {
            Image(systemName: systemImage)
                .font(.system(size: 52))
                .foregroundStyle(DeskTheme.accent)
                .shadow(color: DeskTheme.accent.opacity(0.45), radius: 16)
                .accessibilityHidden(true)

            Text(title)
                .font(.largeTitle.weight(.bold))
                .fontDesign(.rounded)

            Text(message)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
        }
        .padding(32)
        .deskCard(padding: 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(40)
        .navigationTitle(title)
    }
}

#Preview {
    AppShellView()
}

