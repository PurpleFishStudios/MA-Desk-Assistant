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
                    Image(systemName: tab.systemImage)
                        .font(.system(size: 19))
                        .frame(height: 24)
                }
            }

            tabButton(for: .home) {
                DeskMiniEyes(size: 11, glow: (selection ?? .home) == .home)
                    .frame(height: 24)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 64)
        .background(.ultraThinMaterial, in: Capsule())
        .background(DeskTheme.cardFill, in: Capsule())
        .overlay(Capsule().strokeBorder(DeskTheme.cardStroke))
        .shadow(color: .black.opacity(0.4), radius: 20, x: 0, y: 8)
        .frame(maxWidth: 460)
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }

    private func tabButton<Icon: View>(
        for section: AppSection,
        @ViewBuilder icon: () -> Icon
    ) -> some View {
        let isSelected = (selection ?? .home) == section
        return Button {
            selection = section
        } label: {
            VStack(spacing: 4) {
                icon()
                Text(Self.shortTitle(for: section))
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? DeskTheme.accent : DeskTheme.mutedText)
            .frame(maxWidth: .infinity, minHeight: 52)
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
/// in the tab bar and the top bar (Figma: "Mini eyes").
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
