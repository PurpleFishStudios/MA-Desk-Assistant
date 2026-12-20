//
//  ExpressionLabView.swift
//  MADeskAssistant
//
//  Temporary test page (shown in place of Plants) for checking every face
//  expression. The stage shows the face at the exact size used on Home.
//

import SwiftUI

struct ExpressionLabView: View {
    /// Eye color saved in Settings; the lab starts with it.
    let savedEyeColorName: String

    @State private var selected: CharacterState = .idle
    @State private var eyeColorName: String
    @State private var voiceLevel: Double = 0.3
    @State private var replayToken = UUID()

    init(savedEyeColorName: String) {
        self.savedEyeColorName = savedEyeColorName
        _eyeColorName = State(initialValue: savedEyeColorName)
    }

    private struct Entry: Identifiable {
        let state: CharacterState
        let name: String
        let kaomoji: String
        let trigger: String
        var id: String { state.rawValue }
    }

    private let entries: [Entry] = [
        Entry(state: .idle, name: "Resting", kaomoji: "(◕ ◕)", trigger: "Default; blinks and glances"),
        Entry(state: .hearts, name: "Heart eyes", kaomoji: "♥ ♥", trigger: "“Heart eyes” or 😍"),
        Entry(state: .refusal, name: "Refusal", kaomoji: "● ●", trigger: "“Open the pod bay doors”"),
        Entry(state: .humming, name: "Humming", kaomoji: "♫", trigger: "“I thinking Miku”, “Hum Daisy Bell” or “Hum Ievan Polkka”"),
        Entry(state: .happy, name: "Joy", kaomoji: "(^‿^) ヽ(^▽^)/", trigger: "“happy face”, “^^”, “^o^”"),
        Entry(state: .curious, name: "Curious", kaomoji: "(◕ o)", trigger: "“curious face”"),
        Entry(state: .excited, name: "Excited", kaomoji: "(✦▽✦)", trigger: "“excited face”"),
        Entry(state: .embarrassed, name: "Embarrassed", kaomoji: "(>‿<)", trigger: "“embarrassed face”"),
        Entry(state: .concerned, name: "Concerned", kaomoji: "(U U)", trigger: "“concerned face”"),
        Entry(state: .hyperfocused, name: "Hyperfocused", kaomoji: "(••)", trigger: "“hyperfocused face”"),
        Entry(state: .cute, name: "Cute", kaomoji: "(UωU)", trigger: "“uwu”, “cute face”"),
        Entry(state: .thinking, name: "Thinking", kaomoji: "(• •)", trigger: "While the AI works, “thinking face”"),
        Entry(state: .listening, name: "Listening", kaomoji: "(◕ ◕)", trigger: "Mic on; eyes grow with your voice"),
        Entry(state: .speaking, name: "Talking", kaomoji: "(◕o◕)", trigger: "For spoken replies (coming in step 4)"),
        Entry(state: .angry, name: "Angry", kaomoji: "(> <)", trigger: "“angry face”, “>_<”"),
        Entry(state: .alert, name: "Wary", kaomoji: "(・ ・)", trigger: "Warnings"),
        Entry(state: .confused, name: "Confused", kaomoji: "(o O)", trigger: "Unknown command, “o_0”"),
        Entry(state: .shocked, name: "Shocked", kaomoji: "(°□°)", trigger: "“shocked face”, “o_o”"),
        Entry(state: .error, name: "Error", kaomoji: "(°□°) → (o O)", trigger: "Something failed"),
        Entry(state: .sleeping, name: "Sleepy", kaomoji: "(- -)", trigger: "Sleep mode, “-_-”"),
        Entry(state: .quiet, name: "Quiet", kaomoji: "(- -)", trigger: "Quiet mode")
    ]

    private var tint: Color { DeskEyeColor.color(named: eyeColorName) }

    private var selectedEntry: Entry? {
        entries.first { $0.state == selected }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                DeskScreenHeader(
                    title: "Face Lab",
                    subtitle: "Test page for the assistant's expressions. Plants will come back later.",
                    systemImage: "face.smiling"
                )

                stage

                Text("Expression library")
                    .font(.title3.weight(.semibold))

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 220), spacing: 14)], spacing: 14) {
                    ForEach(entries) { entry in
                        tile(entry)
                    }
                }
            }
            .deskColumn()
        }
        .navigationTitle("Face Lab")
    }

    // MARK: Stage

    private var stage: some View {
        VStack(spacing: 16) {
            // Exact Home size: no scaling, same 150-point frame.
            CharacterView(state: selected, tint: tint, voiceLevel: selected == .listening ? voiceLevel : 0) {}
                .frame(height: 150)
                .padding(.vertical, 24)
                .id(replayToken)

            if let entry = selectedEntry {
                VStack(spacing: 4) {
                    Text("\(entry.name)  \(entry.kaomoji)")
                        .font(.title3.weight(.semibold))
                    Text(entry.trigger)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
            }

            HStack(spacing: 12) {
                Button {
                    replayToken = UUID()
                } label: {
                    Label("Replay", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(.borderedProminent)
                .help("Restart the animation. Joy picks a new variant each time.")

                Picker("Eye color", selection: $eyeColorName) {
                    ForEach(DeskEyeColor.choices) { choice in
                        Text(choice.name).tag(choice.name)
                    }
                }
                .pickerStyle(.menu)
                .frame(maxWidth: 200)
            }

            if selected == .listening {
                HStack {
                    Text("Simulated voice level")
                        .font(.callout)
                    Slider(value: $voiceLevel, in: 0...1)
                        .frame(maxWidth: 260)
                }
            }

            Text("Eye color here is for testing only and doesn't change your saved setting.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: DeskTheme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: DeskTheme.cardRadius, style: .continuous)
                .strokeBorder(DeskTheme.cardStroke)
        )
    }

    // MARK: Library tile

    private func tile(_ entry: Entry) -> some View {
        let isSelected = entry.state == selected
        return Button {
            selected = entry.state
            replayToken = UUID()
        } label: {
            VStack(spacing: 8) {
                // Smaller copy of the live face so the whole library fits.
                // The fringe holds still here so only the stage face animates
                // (13 animating faces at once used a lot of CPU).
                CharacterView(
                    state: entry.state,
                    tint: tint,
                    voiceLevel: entry.state == .listening ? 0.3 : 0,
                    livelyFringe: false
                ) {}
                    .scaleEffect(0.55)
                    .frame(width: 170, height: 95)
                    .allowsHitTesting(false)

                Text(entry.name)
                    .font(.headline)
                Text(entry.kaomoji)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(12)
            .background(
                isSelected ? DeskTheme.selectedFill : DeskTheme.cardFill,
                in: RoundedRectangle(cornerRadius: DeskTheme.cardRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DeskTheme.cardRadius, style: .continuous)
                    .strokeBorder(isSelected ? DeskTheme.accent.opacity(0.7) : DeskTheme.cardStroke)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(entry.name) expression")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    ExpressionLabView(savedEyeColorName: "Cyan")
        .deskScreen()
        .preferredColorScheme(.dark)
}
