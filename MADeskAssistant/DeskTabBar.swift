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

    /// Daily-work sections. Timers and the tools stay in the sidebar and
    /// the ••• menu on iPhone and iPad.
    private let tabs: [AppSection] = [.practiceCases, .tasks, .icd10, .cpt]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                tabButton(for: tab) {
                    let selectedCase = tab == .practiceCases && selection == tab
                    Image(selectedCase ? "Selected-practiceCases" : "Tab-\(tab.rawValue)")
                        .renderingMode(.template)
                }
            }

            tabButton(for: .home) {
                HStack(spacing: 5) {
                    tabEye
                    tabEye
                }
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 70)
        .background {
            Capsule().fill(.ultraThinMaterial).opacity(0.45)
            Capsule()
                .fill(DeskTheme.cardFill)
                .shadow(color: .black.opacity(0.4), radius: 12, x: 0, y: 8)
        }
        .overlay(Capsule().strokeBorder(DeskTheme.cardStroke))
        .frame(maxWidth: 460)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }

    private var tabEye: some View {
        ZStack {
            Image("TabEllipse").offset(x: -1.2).blendMode(.screen)
            Image("TabEllipse1").offset(x: 1.2).blendMode(.screen)
            Image("TabEllipse2")
                .shadow(color: DeskTheme.accent.opacity(0.55), radius: 2)
        }
        .frame(width: 11, height: 11)
        .accessibilityHidden(true)
    }

    private func tabButton<Icon: View>(
        for section: AppSection,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        let isSelected = (selection ?? .home) == section
        return Button {
            selection = section
        } label: {
            VStack(spacing: 5) {
                icon()
                Text(Self.shortTitle(for: section))
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? DeskTheme.accent : DeskTheme.secondaryText)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(section == .home ? "Ask, Home" : section.title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
    .background(DeskBackground())
    .preferredColorScheme(.dark)
}
