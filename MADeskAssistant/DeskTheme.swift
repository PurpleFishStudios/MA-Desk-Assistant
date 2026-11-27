//
//  DeskTheme.swift
//  MADeskAssistant
//
//  Shared visual style based on the Home screen: a black-to-navy background,
//  translucent cards, cyan accents, and light text on dark.
//  Uses only SwiftUI so the same file works on macOS, iPadOS, and iOS.
//

import SwiftUI

// MARK: - Tokens

enum DeskTheme {
    /// Same gradient the Home screen uses.
    static let backgroundColors: [Color] = [
        .black,
        Color(red: 0.015, green: 0.035, blue: 0.09),
        .black
    ]

    static let accent = Color.cyan
    static let warning = Color.orange
    /// Light blue used for code numbers (CPT/ICD) so they read as data, not buttons.
    static let codeText = Color(red: 0.45, green: 0.80, blue: 1.0)

    static let cardFill = Color.white.opacity(0.07)
    static let raisedFill = Color.white.opacity(0.10)
    static let cardStroke = Color.white.opacity(0.08)
    static let selectedFill = Color.cyan.opacity(0.16)

    static let cardRadius: CGFloat = 18
    static let innerRadius: CGFloat = 12
    static let screenPadding: CGFloat = 28
    static let contentMaxWidth: CGFloat = 1_100
}

// MARK: - Background

struct DeskBackground: View {
    var body: some View {
        LinearGradient(
            colors: DeskTheme.backgroundColors,
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }
}

// MARK: - Screen and card modifiers

private struct DeskScreenModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .scrollContentBackground(.hidden)
            .groupBoxStyle(DeskGroupBoxStyle())
            .tint(DeskTheme.accent)
            .background(DeskBackground())
    }
}

private struct DeskCardModifier: ViewModifier {
    var padding: CGFloat
    var fill: Color

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: DeskTheme.cardRadius, style: .continuous)
        content
            .padding(padding)
            .background(fill, in: shape)
            .overlay(shape.strokeBorder(DeskTheme.cardStroke))
    }
}

extension View {
    /// Dark gradient background, hidden list/editor backgrounds, card-style
    /// group boxes, and the cyan tint. Apply once to a whole screen.
    func deskScreen() -> some View {
        modifier(DeskScreenModifier())
    }

    /// Translucent rounded card matching the Home screen panels.
    func deskCard(padding: CGFloat = 18, fill: Color = DeskTheme.cardFill) -> some View {
        modifier(DeskCardModifier(padding: padding, fill: fill))
    }

    /// Minimum window/sheet size on the Mac only. iPad and iPhone screens
    /// are smaller than these sizes, so they get no minimum.
    @ViewBuilder
    func desktopMinSize(width: CGFloat, height: CGFloat) -> some View {
        #if os(macOS)
        self.frame(minWidth: width, minHeight: height)
        #else
        self
        #endif
    }

    /// Centered content column with the same width and padding as Home.
    func deskColumn(maxWidth: CGFloat = DeskTheme.contentMaxWidth) -> some View {
        self
            .padding(DeskTheme.screenPadding)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .top)
    }
}

// MARK: - Components

/// Screen title row: large rounded title, optional subtitle, glowing icon.
struct DeskScreenHeader: View {
    let title: String
    var subtitle: String? = nil
    var systemImage: String? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.largeTitle.weight(.bold))
                    .fontDesign(.rounded)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 12)

            if let systemImage {
                Image(systemName: systemImage)
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(DeskTheme.accent)
                    .shadow(color: DeskTheme.accent.opacity(0.45), radius: 12)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Orange safety/disclaimer callout used on reference and draft screens.
struct DeskNotice: View {
    let text: String
    var systemImage: String = "exclamationmark.triangle.fill"

    init(_ text: String, systemImage: String = "exclamationmark.triangle.fill") {
        self.text = text
        self.systemImage = systemImage
    }

    var body: some View {
        Label {
            // No fixedSize here: on macOS it makes the window's minimum height
            // enormous (text measured at near-zero width), which locks the window.
            Text(text)
        } icon: {
            Image(systemName: systemImage)
        }
        .font(.callout)
        .foregroundStyle(DeskTheme.warning)
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard(padding: 14, fill: DeskTheme.warning.opacity(0.10))
    }
}

/// GroupBox drawn as a Home-style card with a headline label.
struct DeskGroupBoxStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            configuration.label
                .font(.headline)
            configuration.content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard()
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 18) {
        DeskScreenHeader(title: "Preview", subtitle: "Shared desk style", systemImage: "sparkles")
        DeskNotice("Fictional data only.")
        GroupBox("Card") {
            Text("Group boxes use the card style.")
        }
    }
    .deskColumn()
    .deskScreen()
    .preferredColorScheme(.dark)
}
