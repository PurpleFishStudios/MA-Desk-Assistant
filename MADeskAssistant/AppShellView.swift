import SwiftUI
import SwiftData

struct AppShellView: View {
    @State private var requestedNoteID: PersistentIdentifier?
    @State private var showingChat = false
    @State private var returnSection: AppSection = .home
    @State private var dictation = DeskDictationModule()
    @State private var selectedSection: AppSection? = .home
    @State private var assistant = AssistantViewModel()
    @State private var localAI = LocalAIService()

    /// Figma guide: the sidebar stays tucked away until opened, so Home can
    /// keep the eyes centered. The toolbar button still opens it.
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly

    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    /// Tools that live in the top toolbar (Figma: Local AI, Dictation,
    /// Face Lab, Settings). Daily-work sections live in the Home dock instead.
    private let toolbarSections: [AppSection] = [.localAI, .dictation, .plants, .settings]

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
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
                .toolbar { shellToolbar }
                #if os(iOS)
                // iPhone and iPad (Figma): floating tab bar for Cases, Tasks,
                // ICD-10, CPT, and Ask (Home). Screens scroll and pin their
                // bottom bars above it automatically.
                .navigationBarBackButtonHidden(isHome && horizontalSizeClass == .compact)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    DeskTabBar(selection: $selectedSection)
                }
                #endif
        }
        .tint(DeskTheme.accent)
        .preferredColorScheme(.dark)
        // Mac window minimum only; iPad uses the full screen.
        .desktopMinSize(width: 1_000, height: 740)
        .environment(dictation)
        .task {
            await localAI.prepareIfNeeded()
        }
        .onChange(of: assistant.activeProfileID) { _, _ in
            assistant.returnNoteID = nil
            requestedNoteID = nil
            dictation.discard()
        }

    }

    // MARK: Toolbar

    private var isHome: Bool {
        (selectedSection ?? .home) == .home
    }

    @ToolbarContentBuilder
    private var shellToolbar: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button {
                if selectedSection == .chat {
                    selectedSection = returnSection
                } else if isHome {
                    selectedSection = .chat
                } else {
                    showingChat.toggle()
                }
            } label: {
                Label(selectedSection == .chat || showingChat ? "Close chat" : "AI Chat",
                      systemImage: selectedSection == .chat || showingChat ? "xmark" : AppSection.chat.systemImage)
            }
            .help(selectedSection == .chat || showingChat ? "Close chat" : "AI Chat")
        }
        // Mac only: on iPhone and iPad the "Ask" tab in the tab bar is the
        // way back Home, so a second Home button would be redundant.
        #if os(macOS)
        if !isHome {
            ToolbarItem(placement: .navigation) {
                Button {
                    selectedSection = .home
                } label: {
                    // Figma: the mini eyes are the Home button.
                    Label {
                        Text("Home")
                    } icon: {
                        DeskMiniEyes(size: 12)
                    }
                    .labelStyle(.titleAndIcon)
                }
                .help("Back to Home")
                .accessibilityLabel("Home")
            }
        }
        #endif

        #if os(macOS)
        // Mac (Figma): separate glass capsules with cyan icons, then the
        // profile avatar, in one item so they share spacing and alignment.
        // The system's shared toolbar background is hidden so the capsules
        // are not wrapped in one big pill.
        ToolbarItem(placement: .primaryAction) {
            HStack(spacing: 8) {
                ForEach(toolbarSections) { section in
                    Button {
                        selectedSection = section
                    } label: {
                        Label(Self.toolTitle(for: section), systemImage: section.systemImage)
                    }
                    .buttonStyle(DeskToolButtonStyle(isSelected: selectedSection == section))
                    .help(section.title)
                }

                if isHome || selectedSection == .chat {
                    ProfileMenuButton(assistant: assistant, onManageProfiles: {
                        selectedSection = .settings
                    })
                    .padding(.leading, 4)
                }
            }
        }
        .sharedBackgroundVisibility(.hidden)
        #else
        if horizontalSizeClass == .compact && isHome {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    ForEach(AppSection.allCases.filter { $0 != .home }) { section in
                        Button(section.title, systemImage: section.systemImage) {
                            selectedSection = section
                        }
                    }
                } label: {
                    Label("Sections", systemImage: "sidebar.left")
                }
            }
        } else {
            ToolbarItemGroup(placement: .primaryAction) {
                if horizontalSizeClass == .compact {
                    Menu { toolButtons } label: {
                        Label("More", systemImage: "ellipsis.circle")
                    }
                } else {
                    toolButtons
                }
            }
        }

        // Home only: the active profile, shown as initials in the top-right
        // corner. Tap it to see who is active and switch profiles.
        if isHome || selectedSection == .chat {
            ToolbarItem(placement: .primaryAction) {
                ProfileMenuButton(assistant: assistant, onManageProfiles: {
                    selectedSection = .settings
                })
            }
        }
        #endif
    }

    /// Short toolbar labels (Figma): "Dictation" rather than "Dictation Test".
    private static func toolTitle(for section: AppSection) -> String {
        section == .dictation ? "Dictation" : section.title
    }

    @ViewBuilder
    private var toolButtons: some View {
        ForEach(toolbarSections) { section in
            Button {
                selectedSection = section
            } label: {
                Label(section.title, systemImage: section.systemImage)
                    .labelStyle(.titleAndIcon)
            }
            .help(section.title)
        }
    }

    // MARK: Detail

    @ViewBuilder
    private var detailView: some View {
        let full = selectedSection == .chat
        let panel = showingChat && !isHome && !full
        ZStack(alignment: .trailing) {
            if !isHome && !full {
                themedSectionView.deskScreen()
            }
            // Keep the same view identity while expanding a running conversation.
            if isHome || full || panel {
                ContentView(assistant: assistant, ai: localAI, onOpen: { section in
                    showingChat = false
                    selectedSection = section
                }, onOpenNote: { id in
                    assistant.returnNoteID = id
                    requestedNoteID = id
                    showingChat = false
                    selectedSection = .practiceCases
                }, chatOnly: full || panel, isPanel: panel, resizeChat: {
                    showingChat = full
                    selectedSection = full ? returnSection : .chat
                })
                .frame(maxWidth: panel ? 420 : .infinity)
                .background(DeskTheme.backgroundColors[0])
                .overlay(alignment: .leading) {
                    if panel { Divider() }
                }
                .shadow(color: .black.opacity(panel ? 0.32 : 0), radius: 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
        .onChange(of: selectedSection) { old, new in
            if new == .chat {
                returnSection = old ?? .home
                showingChat = false
            } else if new == nil || new == .home {
                showingChat = false
            }
        }
    }

    @ViewBuilder
    private var themedSectionView: some View {
        switch selectedSection ?? .home {
        case .home, .chat:
            EmptyView()

        case .practiceCases:
            PracticeCasesView(
                activeProfileID: assistant.activeProfileID,
                activeProfileName: assistant.selectedUser,
                requestedNoteID: $requestedNoteID
            )

        case .tasks:
            TasksView(assistant: assistant)

        case .timers:
            TimersView(assistant: assistant)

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

/// Mac toolbar tool button (Figma "Button / Tool"): glass capsule, cyan
/// icon, white label. Highlighted while that section is open.
private struct DeskToolButtonStyle: ButtonStyle {
    var isSelected: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        let active = isSelected || configuration.isPressed
        configuration.label
            .labelStyle(DeskWidgetLabelStyle())
            .font(.callout.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background(active ? DeskTheme.selectedFill : DeskTheme.cardFill, in: Capsule())
            .overlay(Capsule().strokeBorder(active ? DeskTheme.accent.opacity(0.6) : DeskTheme.cardStroke))
            .contentShape(Capsule())
    }
}
