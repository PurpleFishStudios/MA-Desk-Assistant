import SwiftUI
import SwiftData

@main
struct MADeskAssistantApp: App {
    var body: some Scene {
        WindowGroup {
            AppShellView()
                .background { PrivacyCover().frame(width: 0, height: 0) }
                #if os(macOS)
                .frame(minWidth: 720, minHeight: 540)
                #endif
        }
        #if os(macOS)
        .defaultSize(width: 1_000, height: 740)
        .windowResizability(.contentMinSize)
        #endif
        .modelContainer(for: [PracticeCase.self, PracticeCodeReference.self])
    }
}
