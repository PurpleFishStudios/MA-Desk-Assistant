//
//  DeskTabBar.swift
//  MADeskAssistant
//
//  Floating glass tab bar for iPhone and iPad (Figma: "Nav / Tab bar").
//  Cases, Tasks, ICD-10, CPT, and "Ask" (the eyes), which returns Home.
//  The Mac keeps its Home dock and top toolbar instead.
//

import SwiftUI

struct DeskTabBar: View {
    @Binding var selection: AppSection?

    var body: some View {
        #if os(iOS)
        NativeDeskTabs(selection: $selection)
            .frame(maxWidth: 480)
            .frame(height: 74)
            .frame(maxWidth: .infinity)
        #else
        EmptyView()
        #endif
    }

    static func shortTitle(for section: AppSection) -> String {
        switch section {
        case .home: return "Ask"
        case .practiceCases: return "Cases"
        case .icd10: return "ICD-10"
        case .cpt: return "CPT"
        default: return section.title
        }
    }
}

#if os(iOS)
import UIKit

/// Keep the existing navigation and let UIKit own the moving selection lens.
private struct NativeDeskTabs: UIViewRepresentable {
    @Binding var selection: AppSection?
    static let sections: [AppSection] = [.practiceCases, .tasks, .icd10, .cpt, .home]

    class Coordinator: NSObject, UITabBarDelegate {
        var selection: Binding<AppSection?>

        init(selection: Binding<AppSection?>) {
            self.selection = selection
        }

        func tabBar(_ tabBar: UITabBar, didSelect item: UITabBarItem) {
            selection.wrappedValue = NativeDeskTabs.sections[item.tag]
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(selection: $selection)
    }

    func makeUIView(context: Context) -> UITabBar {
        let bar = UITabBar()
        bar.delegate = context.coordinator
        bar.tintColor = UIColor(DeskTheme.accent)
        bar.unselectedItemTintColor = .label
        bar.itemPositioning = .fill
        bar.items = Self.sections.enumerated().map { index, section in
            let icon = section == .home ? UIImage(systemName: "eyes") : UIImage(named: "Tab-\(section.rawValue)")
            let item = UITabBarItem(title: DeskTabBar.shortTitle(for: section),
                                    image: icon?.withRenderingMode(.alwaysTemplate), tag: index)
            if section == .practiceCases {
                item.selectedImage = UIImage(named: "Selected-practiceCases")?.withRenderingMode(.alwaysTemplate)
            }
            if section == .home { item.accessibilityLabel = "Ask, Home" }
            return item
        }
        return bar
    }

    func updateUIView(_ bar: UITabBar, context: Context) {
        context.coordinator.selection = $selection
        let item = Self.sections.firstIndex(of: selection ?? .home).flatMap { bar.items?[$0] }
        if bar.selectedItem !== item { bar.selectedItem = item }
    }
}
#endif

/// Two small white eyes with the pink/blue fringe. Used as the Home button
/// in the top bar (Figma: "Mini eyes").
struct DeskMiniEyes: View {
    var size: CGFloat = 11
    var glow: Bool = true

    var body: some View {
        HStack(spacing: size * 0.45) {
            eye
            eye
        }
        .accessibilityHidden(true)
    }

    private var eye: some View {
        ZStack {
            Circle()
                .fill(Color(red: 1, green: 0.42, blue: 0.66))
                .offset(x: -1)
            Circle()
                .fill(Color(red: 0.13, green: 0.75, blue: 1))
                .offset(x: 1)
            Circle()
                .fill(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: DeskTheme.accent.opacity(glow ? 0.6 : 0.25), radius: 4)
    }
}

#Preview {
    VStack {
        Spacer()
        DeskTabBar(selection: .constant(.practiceCases))
    }
    .background { DeskBackground() }
    .preferredColorScheme(.dark)
}
