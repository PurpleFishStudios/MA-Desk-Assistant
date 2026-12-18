//
//  SettingsClinicView.swift
//  MADeskAssistant
//

import SwiftUI

struct DeskEyeColor: Identifiable, Hashable {
    let name: String
    let color: Color
    var id: String { name }

    static let choices: [DeskEyeColor] = [
        DeskEyeColor(name: "Cyan", color: .cyan),
        DeskEyeColor(name: "Blue", color: Color(red: 0.25, green: 0.55, blue: 1)),
        DeskEyeColor(name: "Mint", color: .mint),
        DeskEyeColor(name: "Teal", color: .teal),
        DeskEyeColor(name: "Purple", color: .purple),
        DeskEyeColor(name: "White", color: .white)
    ]

    static func color(named name: String) -> Color {
        choices.first { $0.name == name }?.color ?? .cyan
    }
}

struct SettingsClinicView: View {
    @Bindable var assistant: AssistantViewModel
    @AppStorage("deskReadReplies") private var readReplies = false
    @State private var newName = ""
    @State private var rename = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                DeskScreenHeader(
                    title: "Settings",
                    subtitle: "Clinic profiles keep fictional practice notes separate. The glow color is only for the Home assistant.",
                    systemImage: "gearshape.fill"
                )

                Toggle("Read Home replies aloud when the mic is off", isOn: $readReplies)
                DeskVoiceSettings()
                GroupBox("Resting glow color") {
                    VStack(alignment: .leading, spacing: 10) {
                        // Glass color chips. Selection is still stored in
                        // assistant.eyeColorName, the same saved setting as before.
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 10)], spacing: 10) {
                            ForEach(DeskEyeColor.choices) { choice in
                                colorChip(choice)
                            }
                        }
                        Text("The eyes stay white. This colors the soft fringe around them while the assistant is resting; other moods use their own colors.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                GroupBox("Clinic profiles") {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(assistant.profiles) { profile in
                            profileRow(profile)
                        }

                        Divider()
                            .overlay(DeskTheme.cardStroke)
                            .padding(.vertical, 4)

                        glassField(
                            "New profile name",
                            text: $newName,
                            buttonTitle: "Add profile",
                            systemImage: "person.crop.circle.badge.plus"
                        ) {
                            assistant.addProfile(named: newName)
                            newName = ""
                        }

                        glassField(
                            "Rename the active profile",
                            text: $rename,
                            buttonTitle: "Rename",
                            systemImage: "pencil"
                        ) {
                            assistant.renameActiveProfile(to: rename)
                            rename = ""
                        }
                    }
                    .padding(.vertical, 6)
                }
            }
            .deskColumn(maxWidth: 760)
        }
        .navigationTitle("Settings")
    }

    // MARK: Glow color chip

    private func colorChip(_ choice: DeskEyeColor) -> some View {
        let isSelected = assistant.eyeColorName == choice.name
        return Button {
            assistant.eyeColorName = choice.name
            assistant.saveSettings()
        } label: {
            HStack(spacing: 8) {
                // White core with the chosen color as its glow, like the eyes.
                Circle()
                    .fill(Color.white)
                    .frame(width: 14, height: 14)
                    .shadow(color: choice.color.opacity(0.9), radius: 5)
                Text(choice.name)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.white.opacity(isSelected ? 1 : 0.8))
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 38)
            .background(isSelected ? DeskTheme.selectedFill : DeskTheme.cardFill, in: Capsule())
            .overlay(Capsule().strokeBorder(isSelected ? DeskTheme.accent.opacity(0.7) : DeskTheme.cardStroke))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(choice.name) glow")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: Profile row

    /// Figma: each profile shows the same initials avatar as the top-right
    /// profile button. The active profile shows its status dot and an
    /// "Active" badge instead of a Use button.
    private func profileRow(_ profile: DeskProfile) -> some View {
        let isActive = profile.displayName == assistant.selectedUser
        return HStack(spacing: 10) {
            ProfileAvatar(
                name: profile.displayName,
                colorSeed: profile.id,
                // Only the active profile has a live status; others show none.
                statusColor: isActive ? assistant.statusColor : .clear
            )
            Text(profile.displayName)
                .lineLimit(1)
            if isActive {
                Text("Active")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(DeskTheme.accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(DeskTheme.selectedFill, in: Capsule())
            }
            Spacer(minLength: 8)
            if !isActive {
                Button("Use") { assistant.selectedUser = profile.displayName }
                    .buttonStyle(DeskCapsuleButtonStyle())
            }
            Button("Remove", role: .destructive) {
                assistant.removeProfile(profile)
            }
            .buttonStyle(DeskCapsuleButtonStyle(tint: DeskTheme.warning))
            .disabled(assistant.profiles.count < 2)
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 12)
        .background(DeskTheme.cardFill.opacity(0.6), in: RoundedRectangle(cornerRadius: DeskTheme.innerRadius, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(isActive ? "\(profile.displayName), active profile" : profile.displayName)
    }

    // MARK: Glass text field with its action inside

    private func glassField(
        _ prompt: String,
        text: Binding<String>,
        buttonTitle: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        let isEmpty = text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        return HStack(spacing: 8) {
            TextField(prompt, text: text)
                .textFieldStyle(.plain)
                .onSubmit { if !isEmpty { action() } }
            Button(action: action) {
                Label(buttonTitle, systemImage: systemImage)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(isEmpty ? .white.opacity(0.45) : Color.black.opacity(0.8))
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(isEmpty ? DeskTheme.raisedFill : DeskTheme.accent, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .disabled(isEmpty)
        }
        .padding(.leading, 16)
        .padding(.trailing, 6)
        .frame(height: 42)
        .background(DeskTheme.cardFill, in: Capsule())
        .overlay(Capsule().strokeBorder(DeskTheme.cardStroke))
    }
}
