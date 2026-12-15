//
//  DeskTheme.swift
//  MADeskAssistant
//
//  Shared visual style based on the Home screen: an "Abyss navy" background,
//  liquid-glass cards, cyan accents, and light text on dark.
//  Values match the "MA Desk Assistant — Theme & Guides" Figma file
//  (Theme and Metrics variables).
//  Uses only SwiftUI so the same file works on macOS, iPadOS, and iOS.
//

import SwiftUI

// MARK: - Tokens

enum DeskTheme {
    /// Abyss navy: near-black with a cool blue cast so glass and glow have
    /// something to refract. Figma: color/bg/top, color/bg/mid, color/bg/bottom.
    static let backgroundColors: [Color] = [
        Color(red: 0.012, green: 0.024, blue: 0.051),   // #03060D
        Color(red: 0.039, green: 0.086, blue: 0.188),   // #0A1630
        Color(red: 0.008, green: 0.016, blue: 0.039)    // #02040A
    ]

    /// Where the middle (brightest) background color sits, from top (0) to bottom (1).
    static let backgroundMidLocation: CGFloat = 0.55

    /// Figma: color/accent (#22D3EE).
    static let accent = Color(red: 0.133, green: 0.827, blue: 0.933)
    /// Figma: color/warning (#FB923C).
    static let warning = Color(red: 0.984, green: 0.573, blue: 0.235)
    /// Light blue used for code numbers (CPT/ICD) so they read as data, not buttons.
    /// Figma: color/text/code (#73CCFF).
    static let codeText = Color(red: 0.45, green: 0.80, blue: 1.0)
    static let secondaryText = Color(red: 143 / 255, green: 178 / 255, blue: 198 / 255)
    /// Quiet captions and metadata. Figma: color/text/muted (#6F8EA6).
    static let mutedText = Color(red: 0.435, green: 0.557, blue: 0.651)

    /// Liquid-glass surfaces. Figma: color/glass/fill, color/glass/stroke,
    /// color/glass/highlight, color/selected/fill.
    static let cardFill = Color.white.opacity(0.10)
    static let raisedFill = Color.white.opacity(0.13)
    static let cardStroke = Color.white.opacity(0.18)
    static let glassHighlight = Color.white.opacity(0.32)
    static let selectedFill = accent.opacity(0.16)

    /// Soft drop shadow under glass cards.
    static let glassShadow = Color.black.opacity(0.35)
    static let glassShadowRadius: CGFloat = 18
    static let glassShadowY: CGFloat = 6

    /// Figma: radius/card, radius/inner, spacing/screen, size/content-max-width.
    static let cardRadius: CGFloat = 18
    static let innerRadius: CGFloat = 12
    static let screenPadding: CGFloat = 28
    static let contentMaxWidth: CGFloat = 1_100
}

// MARK: - Background

struct DeskBackground: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: DeskTheme.backgroundColors[0], location: 0),
                .init(color: DeskTheme.backgroundColors[1], location: DeskTheme.backgroundMidLocation),
                .init(color: DeskTheme.backgroundColors[2], location: 1)
            ],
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
            .background {
                shape
                    .fill(fill)
                    // Glass sheen: brighter at the top-leading edge, fading out.
                    .overlay(
                        shape.fill(
                            LinearGradient(
                                colors: [Color.white.opacity(0.06), .clear],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    )
                    .shadow(
                        color: DeskTheme.glassShadow,
                        radius: DeskTheme.glassShadowRadius,
                        x: 0,
                        y: DeskTheme.glassShadowY
                    )
            }
            .overlay(shape.strokeBorder(DeskTheme.cardStroke))
            // Thin bright rim along the top edge, like light catching glass.
            .overlay(
                shape.strokeBorder(
                    LinearGradient(
                        colors: [DeskTheme.glassHighlight, .clear],
                        startPoint: .top,
                        endPoint: .center
                    ),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
            )
    }
}

extension View {
    /// Abyss navy background, hidden list/editor backgrounds, card-style
    /// group boxes, and the cyan tint. Apply once to a whole screen.
    func deskScreen() -> some View {
        modifier(DeskScreenModifier())
    }

    /// Liquid-glass rounded card matching the Home screen panels.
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
    /// iPhone (compact width) uses 20-point padding so content gets more room.
    func deskColumn(maxWidth: CGFloat = DeskTheme.contentMaxWidth) -> some View {
        modifier(DeskColumnModifier(maxWidth: maxWidth))
    }
}

private struct DeskColumnModifier: ViewModifier {
    var maxWidth: CGFloat
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    private var padding: CGFloat {
        #if os(iOS)
        return horizontalSizeClass == .compact ? 20 : DeskTheme.screenPadding
        #else
        return DeskTheme.screenPadding
        #endif
    }

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: maxWidth, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .top)
    }
}

// MARK: - Components

/// Screen title row: large rounded title, optional subtitle, glowing icon.
/// On iPhone (Figma) the icon is hidden so long titles keep their room;
/// the tab bar already shows which section is open.
struct DeskScreenHeader: View {
    let title: String
    var subtitle: String? = nil
    var systemImage: String? = nil
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    private var isCompact: Bool {
        #if os(iOS)
        return horizontalSizeClass == .compact
        #else
        return false
        #endif
    }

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

            if let systemImage, !isCompact {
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
/// Softer tinted box: 10% orange fill with a 35% orange border.
struct DeskNotice: View {
    let text: String
    var systemImage: String = "exclamationmark.triangle.fill"

    init(_ text: String, systemImage: String = "exclamationmark.triangle.fill") {
        self.text = text
        self.systemImage = systemImage
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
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
        .padding(14)
        .background(DeskTheme.warning.opacity(0.10), in: shape)
        .overlay(shape.strokeBorder(DeskTheme.warning.opacity(0.35)))
    }
}

/// Small glass capsule button (Figma: secondary actions such as
/// "Select Multiple"). Pass a tint for warnings, e.g. DeskTheme.warning.
/// `prominent: true` makes the solid cyan main action of a screen.
struct DeskCapsuleButtonStyle: ButtonStyle {
    var tint: Color = .white
    var prominent: Bool = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.callout.weight(prominent ? .semibold : .medium))
            .foregroundStyle(labelColor.opacity(isEnabled ? 0.95 : 0.45))
            .padding(.horizontal, 14)
            .frame(height: 32)
            .background(background(pressed: configuration.isPressed), in: Capsule())
            .overlay(Capsule().strokeBorder(border(pressed: configuration.isPressed)))
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }

    private var labelColor: Color {
        prominent && isEnabled ? Color.black.opacity(0.85) : tint
    }

    private func background(pressed: Bool) -> Color {
        if prominent && isEnabled { return DeskTheme.accent.opacity(pressed ? 0.8 : 1) }
        return pressed ? DeskTheme.selectedFill : DeskTheme.cardFill
    }

    private func border(pressed: Bool) -> Color {
        if prominent && isEnabled { return .clear }
        return pressed ? DeskTheme.accent.opacity(0.6) : DeskTheme.cardStroke
    }
}

/// Glass text field (rounded rectangle) for forms such as Practice Cases.
/// Works for single-line and vertical (multi-line) fields.
struct DeskGlassTextFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .textFieldStyle(.plain)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(DeskTheme.cardFill, in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous)
                    .strokeBorder(DeskTheme.cardStroke)
            )
    }
}

/// Glass search capsule (Figma input style) used by the ICD-10 and CPT pages.
struct DeskSearchField: View {
    let prompt: String
    @Binding var text: String
    var accessibilityLabel: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(DeskTheme.accent)
                .accessibilityHidden(true)
            TextField(prompt, text: $text)
                .textFieldStyle(.plain)
                .font(.system(size: 16))
                .accessibilityLabel(accessibilityLabel ?? prompt)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .background(DeskTheme.cardFill, in: Capsule())
        .overlay(Capsule().strokeBorder(DeskTheme.cardStroke))
    }
}

/// Lays out buttons left to right and wraps them onto the next line when
/// they do not fit (for example, button rows on iPhone). Children keep
/// their natural size, so use it for buttons and badges, not Spacers.
struct DeskWrapStack: Layout {
    var spacing: CGFloat = 10
    var lineSpacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let needed = x == 0 ? size.width : x + spacing + size.width
            if x > 0 && needed > maxWidth {
                y += rowHeight + lineSpacing
                x = size.width
                rowHeight = size.height
            } else {
                x = needed
                rowHeight = max(rowHeight, size.height)
            }
            widest = max(widest, x)
        }

        let width = maxWidth.isFinite ? min(widest, maxWidth) : widest
        return CGSize(width: width, height: subviews.isEmpty ? 0 : y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            let needed = x == 0 ? size.width : x + spacing + size.width
            if x > 0 && needed > bounds.width {
                y += rowHeight + lineSpacing
                x = 0
                rowHeight = 0
            }
            let originX = x == 0 ? 0 : x + spacing
            subview.place(
                at: CGPoint(x: bounds.minX + originX, y: bounds.minY + y),
                anchor: .topLeading,
                proposal: ProposedViewSize(size)
            )
            x = originX + size.width
            rowHeight = max(rowHeight, size.height)
        }
    }
}

/// GroupBox drawn as a Home-style glass card with a headline label.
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
