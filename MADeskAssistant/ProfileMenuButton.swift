//
//  ProfileMenuButton.swift
//  MADeskAssistant
//
//  Round profile button for the top-right corner of Home. It shows the
//  active profile's initials and a small status dot; tapping it opens a
//  menu to switch profiles. Replaces the profile picker and status pill
//  that used to sit above the eyes.
//

import SwiftUI

struct ProfileMenuButton: View {
    @Bindable var assistant: AssistantViewModel
    /// Opens Settings, where profiles are added, renamed, and removed.
    var onManageProfiles: () -> Void = {}

    var body: some View {
        Menu {
            Section("Active: \(assistant.selectedUser) · \(assistant.statusTitle)") {
                Picker("Profile", selection: $assistant.selectedUser) {
                    ForEach(assistant.profiles) { profile in
                        Text(profile.displayName)
                            .tag(profile.displayName)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }

            Divider()

            Button {
                onManageProfiles()
            } label: {
                Label("Manage Profiles…", systemImage: "person.2")
            }
        } label: {
            ProfileAvatar(
                name: assistant.selectedUser,
                colorSeed: assistant.activeProfileID,
                statusColor: assistant.statusColor
            )
        }
        .menuIndicator(.hidden)
        .accessibilityIdentifier("home.profile")
        .help("Profile: \(assistant.selectedUser)")
        .accessibilityLabel("Profile: \(assistant.selectedUser), \(assistant.statusTitle)")
        .accessibilityHint("Opens the profile menu to switch profiles.")
    }
}

/// Initials in a softly lit circle, with a status dot at the lower right.
/// The circle's color comes from the profile ID, so each profile keeps the
/// same color without saving anything new.
struct ProfileAvatar: View {
    let name: String
    let colorSeed: String
    let statusColor: Color
    var size: CGFloat = 32

    private var initials: String {
        let words = name
            .split(whereSeparator: { $0 == " " || $0 == "-" })
            .prefix(2)
        let letters = words.compactMap(\.first).map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    private var color: Color {
        ProfileAvatar.palette[ProfileAvatar.stableIndex(colorSeed, count: ProfileAvatar.palette.count)]
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [color.opacity(0.55), color.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(Circle().strokeBorder(color.opacity(0.8), lineWidth: 1))
                .overlay(
                    Text(initials)
                        .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .minimumScaleFactor(0.6)
                )
                .shadow(color: color.opacity(0.45), radius: 6)
                .frame(width: size, height: size)

            Circle()
                .fill(statusColor)
                .frame(width: size * 0.3, height: size * 0.3)
                .overlay(Circle().strokeBorder(DeskTheme.backgroundColors[0], lineWidth: 2))
                .offset(x: 1, y: 1)
        }
        .frame(width: size + 2, height: size + 2)
        .contentShape(Circle())
        .accessibilityHidden(true)
    }

    /// Cool colors that sit well on the navy background.
    static let palette: [Color] = [
        Color(red: 0.13, green: 0.83, blue: 0.93), // cyan
        Color(red: 0.25, green: 0.55, blue: 1.00), // blue
        Color(red: 0.20, green: 0.85, blue: 0.70), // mint
        Color(red: 0.69, green: 0.32, blue: 0.87), // purple
        Color(red: 0.98, green: 0.57, blue: 0.24), // orange
        Color(red: 0.93, green: 0.36, blue: 0.60)  // pink
    ]

    /// Same answer on every launch (Swift's hashValue changes per launch).
    static func stableIndex(_ text: String, count: Int) -> Int {
        let sum = text.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7fff_ffff }
        return sum % max(count, 1)
    }
}

#Preview {
    HStack(spacing: 16) {
        ProfileAvatar(name: "Sebastian", colorSeed: "sebastian", statusColor: .green)
        ProfileAvatar(name: "Front Desk", colorSeed: "front-desk", statusColor: .green)
        ProfileAvatar(name: "Medical Assistant", colorSeed: "medical-assistant", statusColor: .indigo)
    }
    .padding()
    .background(DeskBackground())
}
