//
//  TimersView.swift
//  MADeskAssistant
//
//  Several named countdowns. Each runs in its own round ring that empties
//  as time runs down and shifts from cyan to amber to red near the end;
//  the ":" pulses every second. Uses the same timers as Home
//  (AssistantViewModel), so the Home widget and voice commands
//  ("set a 45 second timer for room 2") always agree with this page.
//

import SwiftUI

struct TimersView: View {
    @Bindable var assistant: AssistantViewModel

    // New-timer setup
    @State private var label = ""
    @State private var minutes = 5
    @State private var seconds = 0

    // Renaming a timer in place
    @State private var editingID: DeskTimer.ID?
    @State private var editingText = ""
    @FocusState private var renameFocused: Bool

    /// One-tap lengths in seconds (30 sec up to 30 min).
    private let presets = [30, 60, 120, 300, 600, 900, 1_800]
    private let maxMinutes = 240

    private var totalSeconds: Int { minutes * 60 + seconds }
    private var atLimit: Bool { assistant.activeTimers.count >= AssistantViewModel.maxTimers }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                DeskScreenHeader(
                    title: "Timers",
                    subtitle: "Run up to \(AssistantViewModel.maxTimers) at once. The one ending soonest also shows on Home.",
                    systemImage: "timer"
                )

                setupCard

                if !assistant.timers.isEmpty {
                    HStack {
                        Text("Running")
                            .font(.headline)
                        Text("\(assistant.activeTimers.count)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(DeskTheme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(DeskTheme.selectedFill, in: Capsule())
                        Spacer()
                        if assistant.timers.contains(where: \.isFinished) {
                            Button("Clear Finished") {
                                assistant.clearFinishedTimers()
                            }
                            .buttonStyle(DeskCapsuleButtonStyle())
                        }
                    }

                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 260), spacing: 16)],
                        spacing: 16
                    ) {
                        ForEach(assistant.timers) { item in
                            timerCard(item)
                                .transition(.scale(scale: 0.9).combined(with: .opacity))
                        }
                    }
                }
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: assistant.timers.map(\.id))
            .deskColumn(maxWidth: 900)
        }
        .navigationTitle("Timers")
    }

    // MARK: New timer

    private var setupCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("New timer")
                .font(.headline)

            TextField("Label (optional), e.g. Nebulizer, room 2", text: $label)
                .textFieldStyle(DeskGlassTextFieldStyle())
                .onSubmit(startNewTimer)
            Text("Use non-identifying labels only, such as a room or task. No patient names.")
                .font(.caption)
                .foregroundStyle(.secondary)

            // Length: minutes and seconds, each with − / +.
            DeskWrapStack(spacing: 20, lineSpacing: 12) {
                stepper(
                    value: "\(minutes) min",
                    minusLabel: "One minute less",
                    plusLabel: "One minute more",
                    canMinus: minutes > 0,
                    canPlus: minutes < maxMinutes,
                    minus: { minutes -= 1 },
                    plus: { minutes += 1 }
                )
                stepper(
                    value: "\(seconds) sec",
                    minusLabel: "15 seconds less",
                    plusLabel: "15 seconds more",
                    canMinus: seconds > 0,
                    canPlus: seconds < 45,
                    minus: { seconds -= 15 },
                    plus: { seconds += 15 }
                )
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Quick picks")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.6))
                DeskWrapStack(spacing: 8) {
                    ForEach(presets, id: \.self) { length in
                        presetChip(length)
                    }
                }
            }

            HStack(spacing: 12) {
                Button {
                    startNewTimer()
                } label: {
                    Label("Start \(AssistantViewModel.clock(totalSeconds))", systemImage: "play.fill")
                }
                .buttonStyle(DeskCapsuleButtonStyle(prominent: true))
                .keyboardShortcut(.defaultAction)
                .disabled(totalSeconds == 0 || atLimit)

                if atLimit {
                    Text("Limit reached. Cancel a timer to start another.")
                        .font(.caption)
                        .foregroundStyle(DeskTheme.warning)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard(padding: 0)
    }

    private func startNewTimer() {
        guard totalSeconds > 0, !atLimit else { return }
        assistant.startTimer(seconds: totalSeconds, label: label)
        label = ""
    }

    // MARK: One timer

    private func timerCard(_ item: DeskTimer) -> some View {
        VStack(spacing: 14) {
            titleRow(item)

            DeskTimerRing(
                remaining: item.remaining,
                total: max(item.duration, 1),
                isPaused: item.isPaused,
                isFinished: item.isFinished,
                size: 170
            )

            // Change the time: −30s, +30s, +1 min.
            DeskWrapStack(spacing: 8) {
                Button("−30s") { assistant.adjustTimer(id: item.id, bySeconds: -30) }
                    .disabled(item.isFinished)
                    .accessibilityLabel("Remove 30 seconds")
                Button("+30s") { assistant.adjustTimer(id: item.id, bySeconds: 30) }
                    .accessibilityLabel("Add 30 seconds")
                Button("+1 min") { assistant.adjustTimer(id: item.id, bySeconds: 60) }
                    .accessibilityLabel("Add one minute")
            }
            .buttonStyle(DeskCapsuleButtonStyle())

            HStack(spacing: 28) {
                if item.isFinished {
                    Button("Dismiss") {
                        assistant.cancelTimer(id: item.id)
                    }
                    .buttonStyle(DeskCapsuleButtonStyle())
                } else {
                    circleButton(
                        systemImage: "xmark",
                        title: "Cancel \(item.label)",
                        tint: DeskTheme.warning
                    ) {
                        assistant.cancelTimer(id: item.id)
                    }

                    circleButton(
                        systemImage: item.isPaused ? "play.fill" : "pause.fill",
                        title: item.isPaused ? "Resume \(item.label)" : "Pause \(item.label)",
                        tint: DeskTheme.accent
                    ) {
                        if item.isPaused {
                            assistant.resumeTimer(id: item.id)
                        } else {
                            assistant.pauseTimer(id: item.id)
                        }
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .deskCard(padding: 0)
    }

    /// The timer's name. Tap it to rename; Return saves, Escape cancels.
    @ViewBuilder
    private func titleRow(_ item: DeskTimer) -> some View {
        if editingID == item.id {
            TextField("Timer label", text: $editingText)
                .textFieldStyle(DeskGlassTextFieldStyle())
                .focused($renameFocused)
                .onSubmit {
                    assistant.renameTimer(id: item.id, to: editingText)
                    editingID = nil
                }
                #if os(macOS)
                .onExitCommand { editingID = nil }
                #endif
                .onAppear { renameFocused = true }
        } else {
            Button {
                editingText = item.label
                editingID = item.id
            } label: {
                HStack(spacing: 6) {
                    Text(item.label)
                        .font(.headline)
                        .lineLimit(1)
                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(item.label). Rename")
        }
    }

    // MARK: Pieces

    private func presetChip(_ length: Int) -> some View {
        let isSelected = totalSeconds == length
        let title = length < 60 ? "\(length) sec" : "\(length / 60) min"
        return Button {
            minutes = length / 60
            seconds = length % 60
        } label: {
            Text(title)
                .font(.callout.weight(.medium))
                .foregroundStyle(.white.opacity(isSelected ? 1 : 0.85))
                .padding(.horizontal, 14)
                .frame(height: 34)
                .background(isSelected ? DeskTheme.selectedFill : DeskTheme.cardFill, in: Capsule())
                .overlay(Capsule().strokeBorder(isSelected ? DeskTheme.accent.opacity(0.7) : DeskTheme.cardStroke))
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(AssistantViewModel.spokenLength(length))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func stepper(
        value: String,
        minusLabel: String,
        plusLabel: String,
        canMinus: Bool,
        canPlus: Bool,
        minus: @escaping () -> Void,
        plus: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            roundIcon("minus", label: minusLabel, action: minus)
                .disabled(!canMinus)
            Text(value)
                .font(.title3.weight(.semibold))
                .monospacedDigit()
                .frame(minWidth: 72)
            roundIcon("plus", label: plusLabel, action: plus)
                .disabled(!canPlus)
        }
    }

    private func roundIcon(_ systemImage: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.headline)
                .frame(width: 38, height: 38)
                .background(DeskTheme.cardFill, in: Circle())
                .overlay(Circle().strokeBorder(DeskTheme.cardStroke))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func circleButton(
        systemImage: String,
        title: String,
        tint: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 54, height: 54)
                .background(tint.opacity(0.12), in: Circle())
                .overlay(Circle().strokeBorder(tint.opacity(0.45), lineWidth: 2))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
}

/// The round countdown: a track, a ring that empties as time runs down,
/// and the time in the middle with a pulsing colon.
struct DeskTimerRing: View {
    let remaining: Int
    let total: Int
    var isPaused: Bool = false
    var isFinished: Bool = false
    var size: CGFloat = 220
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fraction: Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, Double(remaining) / Double(total)))
    }

    private static let amber = Color(red: 0.96, green: 0.72, blue: 0.42)
    private static let red = Color(red: 0.94, green: 0.27, blue: 0.27)

    /// Cyan for most of the time, amber in the last third, red in the last
    /// tenth (or the last 30 seconds of anything longer than a minute).
    private var ringColor: Color {
        if isFinished || fraction <= 0.1 || (remaining <= 30 && total > 60) {
            return Self.red
        }
        if fraction <= 0.33 {
            return Self.amber
        }
        return DeskTheme.accent
    }

    /// The last colon dims on odd seconds while running, so it pulses once
    /// per second. Steady when paused, finished, or with Reduce Motion on.
    private var colonOpacity: Double {
        if isPaused || isFinished || reduceMotion { return 1 }
        return remaining % 2 == 0 ? 1 : 0.25
    }

    /// "1:05" + ":" + "00" for an hour or more, otherwise "4" + ":" + "30".
    private var leadingPart: String {
        let hours = remaining / 3600
        let minutes = (remaining % 3600) / 60
        return hours > 0 ? String(format: "%d:%02d", hours, minutes) : "\(minutes)"
    }

    private var lineWidth: CGFloat { max(8, size * 0.055) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: fraction)
                .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: ringColor.opacity(0.6), radius: size * 0.04)
                .animation(reduceMotion ? nil : .linear(duration: 1), value: fraction)
                .animation(.easeInOut(duration: 0.6), value: ringColor)

            VStack(spacing: 2) {
                HStack(spacing: 0) {
                    Text(leadingPart)
                    Text(":")
                        .opacity(colonOpacity)
                        .animation(.easeInOut(duration: 0.45), value: colonOpacity)
                    Text(String(format: "%02d", remaining % 60))
                }
                .font(.system(size: size * (remaining >= 3600 ? 0.18 : 0.24), weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(ringColor)
                .animation(.easeInOut(duration: 0.6), value: ringColor)

                if isFinished || isPaused {
                    Text(isFinished ? "Done" : "Paused")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
        }
        .frame(width: size, height: size)
        .padding(lineWidth / 2 + 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Timer")
        .accessibilityValue(
            isFinished
            ? "Done"
            : "\(AssistantViewModel.spokenLength(remaining)) remaining\(isPaused ? ", paused" : "")"
        )
    }
}

#Preview {
    TimersView(assistant: AssistantViewModel())
        .deskScreen()
        .preferredColorScheme(.dark)
}
