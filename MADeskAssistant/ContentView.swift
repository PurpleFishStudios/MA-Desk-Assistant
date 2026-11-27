import SwiftUI
import Foundation
import Observation
import SwiftData

enum CharacterState: String {
    case idle
    case listening
    case thinking
    case speaking
    case happy
    case alert
    case quiet
    case sleeping
    case error
    case angry
    case confused
    case shocked
    case cute

    /// Lets you ask for a face in chat, e.g. "show me your angry face",
    /// "make a confused face", or just "look shocked". Deliberately strict:
    /// short messages only, and the emotion word must sit right before
    /// "face"/"expression" or follow look/act/be. A visit description such as
    /// "angry rash on the face" does not match.
    static func requestedExpression(in input: String) -> CharacterState? {
        let raw = input.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        // Typing a kaomoji on its own gets the matching face back.
        let kaomoji: [String: CharacterState] = [
            "uwu": .cute, "owo": .cute, "^^": .happy, "^_^": .happy, "(^^)": .happy,
            "^o^": .happy, ">_<": .angry, "> <": .angry, "o_o": .shocked, "o_0": .confused, "-_-": .sleeping
        ]
        if let match = kaomoji[raw] { return match }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard text.split(separator: " ").count <= 7 else { return nil }
        let words: [(String, CharacterState)] = [
            ("angry", .angry), ("mad", .angry),
            ("confused", .confused), ("puzzled", .confused),
            ("shocked", .shocked), ("surprised", .shocked),
            ("thinking", .thinking),
            ("happy", .happy), ("joyful", .happy), ("excited", .happy),
            ("sleepy", .sleeping),
            ("cute", .cute), ("uwu", .cute)
        ]
        for (word, state) in words {
            let facePattern = "\\b\(word) (face|expression)\\b"
            let commandPattern = "^(look|act|be|get) (so |really |very )?\(word)$"
            if text.range(of: facePattern, options: .regularExpression) != nil
                || text.range(of: commandPattern, options: .regularExpression) != nil {
                return state
            }
        }
        return nil
    }
}

struct DeskTask: Identifiable, Equatable, Codable {
    let id: UUID
    var title: String
    var isComplete: Bool

    init(id: UUID = UUID(), title: String, isComplete: Bool = false) {
        self.id = id
        self.title = title
        self.isComplete = isComplete
    }
}

struct DeskProfile: Identifiable, Hashable, Codable {
    var id: String
    var displayName: String

    static let storageKey = "maDeskAssistant.profiles"
    static let builtIn: [DeskProfile] = [
        DeskProfile(id: "sebastian", displayName: "Sebastian"),
        DeskProfile(id: "medical-assistant", displayName: "Medical Assistant"),
        DeskProfile(id: "front-desk", displayName: "Front Desk"),
        DeskProfile(id: "clinician", displayName: "Clinician"),
        DeskProfile(id: "guest", displayName: "Guest")
    ]

    static func load() -> [DeskProfile] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([DeskProfile].self, from: data),
              !saved.isEmpty else { return builtIn }
        return saved
    }

    static func save(_ profiles: [DeskProfile]) {
        guard let data = try? JSONEncoder().encode(profiles) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}

@Observable
final class AssistantViewModel {
    private let tasksStorageKeyPrefix = "maDeskAssistant.tasks."
    private let selectedUserStorageKey = "maDeskAssistant.selectedUser"
    private let quietModeStorageKey = "maDeskAssistant.quietMode"
    private let sleepingStorageKey = "maDeskAssistant.sleeping"

    var selectedUser = "Sebastian" {
        willSet {
            guard newValue != selectedUser else { return }
            saveTasks(forProfileName: selectedUser)
        }

        didSet {
            guard oldValue != selectedUser else { return }
            saveSettings()
            loadTasksForSelectedProfile()
        }
    }

    var activeProfileID: String {
        profileID(for: selectedUser)
    }

    var characterState: CharacterState = .idle
    var commandText = ""
    var responseText = "I'm here. The note stays as it is until you ask me to change it."
    var isQuietMode = false
    var isSleeping = false
    var tasks: [DeskTask] = []
    var timerRemaining = 0
    var isTimerRunning = false
    var eyeColorName = "Cyan"
    var profiles: [DeskProfile] = DeskProfile.load()

    private var timer: Timer?

    init() {
        loadSavedData()
    }

    deinit {
        timer?.invalidate()
    }

    var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 {
            return "Good morning, \(selectedUser)."
        } else if hour < 17 {
            return "Good afternoon, \(selectedUser)."
        } else {
            return "Good evening, \(selectedUser)."
        }
    }

    var statusTitle: String {
        if isSleeping { return "Sleeping" }
        if isQuietMode { return "Quiet" }
        return "Active"
    }

    var statusColor: Color {
        if isSleeping { return .indigo }
        if isQuietMode { return .purple }
        return .green
    }

    func submitCommand(cases: [PracticeCase] = [], onUnrecognized: (() -> Void)? = nil) {
        let command = commandText
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()

        guard !command.isEmpty else {
            responseText = "Tell me what you need, or say “help”."
            characterState = .alert
            return
        }

        if isSleeping &&
            !command.contains("wake up") &&
            !command.contains("wake") {
            responseText = "I'm resting. Say “wake up” when you want me."
            characterState = .sleeping
            return
        }

        characterState = .thinking
        responseText = "Thinking..."

        commandText = ""
        handleCommand(command, cases: cases, onUnrecognized: onUnrecognized)
    }

    private func handleCommand(_ command: String, cases: [PracticeCase] = [], onUnrecognized: (() -> Void)? = nil) {
        if HomeTurnRouter.talksRatherThanCommands(command) {
            onUnrecognized?()
            return
        }

        if command == "help" || command == "commands" || command == "what can you do" || command.contains("help") {
            showHelp()

        } else if command.contains("what time") || command == "time" || command.contains("tell time") {
            tellTime()

        } else if command.contains("diagnosis") || command.contains("assessment") {
            recallAssessment(from: cases)

        } else if command.contains("plan") || command.contains("treatment") {
            recallPlan(from: cases)

        } else if command.contains("summarize") || command.contains("summary") {
            summarizeLatestCase(from: cases)

        } else if command.contains("my cases") || command.contains("list cases") {
            listCases(from: cases)

        } else if command.contains("quiet mode") || command.contains("be quiet") || command.contains("mute") {
            enableQuietMode()

        } else if command.contains("wake up") || command.contains("wake") || command.contains("turn on sound") || command.contains("unmute") {
            wakeUp()

        } else if command.contains("sleep mode") || command.contains("go to sleep") || command.contains("go sleep") {
            enableSleepMode()

        } else if command.contains("tell me a joke") || command.contains("joke") {
            tellJoke()

        } else if command.contains("show tasks") || command.contains("my tasks") || command.contains("show task list") {
            showTasks()

        } else if isAddTaskCommand(command) {
            addTask(from: command)

        } else if command.contains("complete task") || command.contains("finish task") {
            completeTask(from: command)

        } else if command.contains("cancel timer") || command.contains("stop timer") {
            cancelTimer()

        } else if command.contains("timer") {
            let minutes = extractMinutes(from: command) ?? 5
            startTimer(minutes: minutes)

        } else if command.contains("water") && (command.contains("plant") || command.contains("pothos") || command.contains("snake plant")) {
            plantResponse()

        } else if command.contains("medicine") || command.contains("medication") || command.contains("dosage") || command.contains("dose") || command.contains("prescription") {
            medicalSafetyResponse()

        } else if command.contains("calendar") {
            responseText = "Calendar integration is planned for the next version. This prototype currently runs local features only."
            characterState = .idle

        } else if command.contains("news") {
            responseText = "News lookup will be added when we connect the app to a web-search service."
            characterState = .idle

        } else if let onUnrecognized {
            onUnrecognized()
        } else {
            responseText = """
            I'm not sure what you'd like me to do.
            Say “help” and I'll show you the way.
            """
            characterState = .confused
        }
    }

    private func showHelp() {
        responseText = """
        Available Commands:

        💬 Conversation, nothing is saved:
        • “Explain that more simply” uses the last reply
        • “Go back to the rash case” opens that saved case
        • “Keep your answers short” lasts for this chat only

        📝 Practice Notes:
        • “Start a note. Patient is a 60 year old with h/o hypertension and c/o cough, and wants a work note.”
        • “Remove night sweats from ROS”
        • “Add sore throat to ROS”
        • “Remove wheeze from PE”
        • “What diagnosis did I document?”
        • “What is the plan?”
        • “Summarize my last case”
        • “List my cases”

        🔎 Codes for review, not a final assignment:
        • “What is the code for diabetes?”
        • “Find codes for hypertension”
        • “ICD-10 asthma”
        • “Add ICD cough” / “Remove ICD R05.9”
        • “Add CPT 99213 established office visit” / “Remove CPT 99213”
        • “What is a CPT code?”

        📋 Tasks:
        • “Add task [title]” (e.g. “Add task call pharmacy”)
        • “Show tasks”
        • “Complete task”

        ⏱️ Timers & Utilities:
        • “Set a [X] minute timer” (e.g. “Set a 15 minute timer”)
        • “Cancel timer”
        • “What time is it?”

        🤖 Assistant Controls:
        • “Quiet mode” / “Wake up”
        • “Sleep mode”
        • “Tell me a joke”
        • “Water plant”
        """
        characterState = .happy
    }

    private func recallAssessment(from cases: [PracticeCase]) {
        guard let latest = cases.first else {
            responseText = "No saved fictional cases found for \(selectedUser)."
            characterState = .idle
            return
        }

        let assessmentText = latest.assessment.trimmingCharacters(in: .whitespacesAndNewlines)
        if assessmentText.isEmpty {
            responseText = "Case “\(latest.title)” has no assessment entered yet."
        } else {
            responseText = "Documented assessment for “\(latest.title)”:\n\(assessmentText)\n\n(Source: Saved fictional note. Not a live clinical diagnosis.)"
        }
        characterState = .happy
    }

    private func recallPlan(from cases: [PracticeCase]) {
        guard let latest = cases.first else {
            responseText = "No saved fictional cases found for \(selectedUser)."
            characterState = .idle
            return
        }

        let planText = latest.plan.trimmingCharacters(in: .whitespacesAndNewlines)
        if planText.isEmpty {
            responseText = "Case “\(latest.title)” has no plan entered yet."
        } else {
            responseText = "Documented plan for “\(latest.title)”:\n\(planText)\n\n(Source: Saved fictional note.)"
        }
        characterState = .happy
    }

    private func summarizeLatestCase(from cases: [PracticeCase]) {
        guard let latest = cases.first else {
            responseText = "No saved fictional cases found for \(selectedUser)."
            characterState = .idle
            return
        }

        let r = latest.reasonForVisit.isEmpty ? "Not entered" : latest.reasonForVisit
        let h = latest.hpi.isEmpty ? "Not entered" : latest.hpi
        let a = latest.assessment.isEmpty ? "Not entered" : latest.assessment
        let p = latest.plan.isEmpty ? "Not entered" : latest.plan

        responseText = "Summary of “\(latest.title)”:\n• Reason: \(r)\n• HPI: \(h)\n• Assessment: \(a)\n• Plan: \(p)"
        characterState = .happy
    }

    private func listCases(from cases: [PracticeCase]) {
        if cases.isEmpty {
            responseText = "\(selectedUser) has no saved fictional cases."
        } else {
            let titles = cases.prefix(3).map(\.title).joined(separator: ", ")
            responseText = "\(selectedUser) has \(cases.count) saved case\(cases.count == 1 ? "" : "s"): \(titles)."
        }
        characterState = .happy
    }

    private func isAddTaskCommand(_ command: String) -> Bool {
        let normalized = command
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        let taskPrefixes = [
            "add task", "add a task", "new task", "create task",
            "create a task", "make task", "make a task", "remember to",
            "remind me to", "please add task", "please add a task"
        ]

        return taskPrefixes.contains { normalized.hasPrefix($0) }
    }

    private func profileID(for profileName: String) -> String {
        profiles.first(where: {
            $0.displayName == profileName
        })?.id ?? profiles.first?.id ?? "guest"
    }

    func addProfile(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let id = trimmed.lowercased().replacingOccurrences(of: " ", with: "-")
        guard !profiles.contains(where: { $0.id == id || $0.displayName.compare(trimmed, options: .caseInsensitive) == .orderedSame }) else {
            responseText = "A profile named \(trimmed) already exists."
            return
        }
        profiles.append(DeskProfile(id: id, displayName: trimmed))
        DeskProfile.save(profiles)
        selectedUser = trimmed
        responseText = "Added clinic profile \(trimmed). New fictional notes stay on this profile."
        characterState = .happy
    }

    func removeProfile(_ profile: DeskProfile) {
        guard profiles.count > 1 else { return }
        profiles.removeAll { $0.id == profile.id }
        DeskProfile.save(profiles)
        if selectedUser == profile.displayName {
            selectedUser = profiles[0].displayName
        }
        responseText = "Removed profile \(profile.displayName). Its saved notes stay in the data store and are not deleted."
        characterState = .idle
    }

    func renameActiveProfile(to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = profiles.firstIndex(where: { $0.displayName == selectedUser }) else { return }
        profiles[index].displayName = trimmed
        DeskProfile.save(profiles)
        selectedUser = trimmed
        responseText = "Renamed the active profile to \(trimmed)."
        characterState = .happy
    }

    private func tasksStorageKey(for profileName: String) -> String {
        "\(tasksStorageKeyPrefix)\(profileID(for: profileName))"
    }

    private var tasksStorageKey: String {
        tasksStorageKey(for: selectedUser)
    }

    private func loadSavedData() {
        let defaults = UserDefaults.standard
        profiles = DeskProfile.load()
        selectedUser = defaults.string(forKey: selectedUserStorageKey) ?? profiles.first?.displayName ?? "Sebastian"
        eyeColorName = defaults.string(forKey: "maDeskAssistant.eyeColor") ?? "Cyan"
        isQuietMode = defaults.bool(forKey: quietModeStorageKey)
        isSleeping = defaults.bool(forKey: sleepingStorageKey)
        loadTasksForSelectedProfile()
    }

    private func loadTasksForSelectedProfile() {
        let defaults = UserDefaults.standard
        guard let savedTasksData = defaults.data(forKey: tasksStorageKey),
              let decodedTasks = try? JSONDecoder().decode([DeskTask].self, from: savedTasksData) else {
            tasks = []
            return
        }
        tasks = decodedTasks
    }

    func saveTasks() {
        saveTasks(forProfileName: selectedUser)
    }

    private func saveTasks(forProfileName profileName: String) {
        guard let encodedTasks = try? JSONEncoder().encode(tasks) else { return }
        UserDefaults.standard.set(encodedTasks, forKey: tasksStorageKey(for: profileName))
    }

    func saveSettings() {
        let defaults = UserDefaults.standard
        defaults.set(selectedUser, forKey: selectedUserStorageKey)
        defaults.set(eyeColorName, forKey: "maDeskAssistant.eyeColor")
        defaults.set(isQuietMode, forKey: quietModeStorageKey)
        defaults.set(isSleeping, forKey: sleepingStorageKey)
    }

    func tellTime() {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        responseText = "It's \(formatter.string(from: Date()))."
        characterState = .happy
    }

    func enableQuietMode() {
        isQuietMode = true
        isSleeping = false
        saveSettings()
        responseText = "Quiet mode is on. I will keep notifications silent."
        characterState = .quiet
    }

    func disableQuietMode() {
        isQuietMode = false
        isSleeping = false
        saveSettings()
        responseText = "Quiet mode is off. Sound is enabled."
        characterState = .happy
    }

    func enableSleepMode() {
        isSleeping = true
        isQuietMode = true
        saveSettings()
        responseText = "I'll rest. Say “wake up” when you want me."
        characterState = .sleeping
    }

    func wakeUp() {
        isSleeping = false
        isQuietMode = false
        saveSettings()
        responseText = "I'm here."
        characterState = .happy
    }

    func tellJoke() {
        let jokes = [
            "Why did the cell go to therapy? It had too many issues with its membrane.",
            "Why do biologists look forward to casual Fridays? They are allowed to wear genes.",
            "What did one neuron say to another neuron? I think I am losing my mind.",
            "Why did the medical student bring a ladder? To reach the next level of training."
        ]
        responseText = jokes.randomElement() ?? "I had a joke, but it divided by zero."
        characterState = .happy
    }

    func showTasks() {
        let incompleteTasks = tasks.filter { !$0.isComplete }
        if incompleteTasks.isEmpty {
            responseText = "You have no unfinished tasks."
        } else {
            let taskNames = incompleteTasks.prefix(3).map(\.title).joined(separator: ", ")
            responseText = "You have \(incompleteTasks.count) unfinished task\(incompleteTasks.count == 1 ? "" : "s"): \(taskNames)."
        }
        characterState = .happy
    }

    func addTask(from command: String) {
        let prefixes = [
            "add task", "add a task", "new task", "create task",
            "create a task", "make task", "make a task", "remember to",
            "remind me to", "please add task", "please add a task"
        ]

        var taskTitle = command
        for prefix in prefixes {
            if command.hasPrefix(prefix) {
                taskTitle = command
                    .replacingOccurrences(of: prefix, with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                break
            }
        }

        guard !taskTitle.isEmpty else {
            responseText = "Tell me what task you want to add. Example: “Add task call pharmacy.”"
            characterState = .alert
            return
        }

        let formattedTitle = taskTitle.capitalized
        tasks.append(DeskTask(title: formattedTitle))
        saveTasks()
        responseText = "Added task: \(formattedTitle)."
        characterState = .happy
    }

    func completeTask(from command: String) {
        let incompleteTasks = tasks.filter { !$0.isComplete }
        guard let firstTask = incompleteTasks.first else {
            responseText = "You do not have any unfinished tasks to complete."
            characterState = .idle
            return
        }

        toggleTask(firstTask)
        responseText = "Marked “\(firstTask.title)” as complete."
        characterState = .happy
    }

    func plantResponse() {
        responseText = "Plant reminder noted. Check the soil first: water when the top 1–2 inches are dry for most houseplants."
        characterState = .happy
    }

    func medicalSafetyResponse() {
        responseText = "Medical-reference mode is not active yet. This assistant may later provide general educational information and transparent calculators, but it must not diagnose, prescribe, or give patient-specific dosing advice."
        characterState = .alert
    }

    func extractMinutes(from command: String) -> Int? {
        let words = command.split(separator: " ")
        for word in words {
            let cleanedWord = word
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: ".", with: "")
            if let value = Int(cleanedWord), value > 0, value <= 240 {
                return value
            }
        }
        return nil
    }

    func startTimer(minutes: Int) {
        timer?.invalidate()
        timerRemaining = minutes * 60
        isTimerRunning = true
        responseText = "Timer set for \(minutes) minute\(minutes == 1 ? "" : "s"). I'll let you know."
        characterState = .happy

        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] activeTimer in
            guard let self else {
                activeTimer.invalidate()
                return
            }
            if self.timerRemaining > 0 {
                self.timerRemaining -= 1
            } else {
                activeTimer.invalidate()
                self.isTimerRunning = false
                self.responseText = "The timer is finished."
                self.characterState = .alert
            }
        }
    }

    func cancelTimer() {
        timer?.invalidate()
        timer = nil
        timerRemaining = 0
        isTimerRunning = false
        responseText = "Timer cancelled. I'm still here."
        characterState = .idle
    }

    func formattedTimer() -> String {
        let minutes = timerRemaining / 60
        let seconds = timerRemaining % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    func toggleTask(_ task: DeskTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].isComplete.toggle()
        if tasks[index].isComplete {
            responseText = "Completed task: \(tasks[index].title)."
            characterState = .happy
        } else {
            responseText = "Reopened task: \(tasks[index].title)."
            characterState = .idle
        }
        saveTasks()
    }
}

// MARK: - Kaomoji-style face
//
// The resting face keeps the original round glowing eyes. Expressions swap
// each eye for a simple glowing glyph, like a kaomoji:
//   joy (^‿^) (◕‿◕) (^o^)/ ヽ(^▽^)/   cute (UωU)   angry (> <)
//   shocked (°□°)   confused (o O)   thinking (・ ・)   sleepy (- -)

enum EyeGlyph: Equatable {
    case orb        // ◕ original round glowing eye
    case ring       // o
    case bigRing    // O
    case dot        // ・
    case happyArc   // ^
    case uArc       // U  (UwU)
    case line       // -
    case chevron    // > on the left eye, < on the right

    var canBlink: Bool {
        switch self {
        case .orb, .ring, .bigRing, .dot: return true
        default: return false
        }
    }
}

enum MouthGlyph: Equatable {
    case none
    case smile   // ‿
    case cat     // ω
    case open    // o
    case square  // □
    case grin    // ▽
}

struct FaceExpression: Equatable {
    var left: EyeGlyph = .orb
    var right: EyeGlyph = .orb
    var mouth: MouthGlyph = .none
    var arms = false          // ヽ( )/
    var eyeScale: CGFloat = 1
    var spacing: CGFloat = 74
}

struct FaceMotion: Equatable {
    var x: CGFloat = 0
    var y: CGFloat = 0
    var tilt: Double = 0
    var armWave: Double = 0
}

struct EyeShape: Shape {
    var glyph: EyeGlyph
    var mirrored: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        func point(_ px: CGFloat, _ py: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + (mirrored ? 1 - px : px) * w, y: rect.minY + py * h)
        }
        switch glyph {
        case .orb, .bigRing:
            path.addEllipse(in: rect.insetBy(dx: w * 0.1, dy: h * 0.1))
        case .ring:
            path.addEllipse(in: rect.insetBy(dx: w * 0.27, dy: h * 0.27))
        case .dot:
            path.addEllipse(in: rect.insetBy(dx: w * 0.4, dy: h * 0.4))
        case .happyArc:
            path.move(to: point(0.12, 0.7))
            path.addQuadCurve(to: point(0.88, 0.7), control: point(0.5, 0.0))
        case .uArc:
            path.move(to: point(0.15, 0.25))
            path.addQuadCurve(to: point(0.85, 0.25), control: point(0.5, 1.15))
        case .line:
            path.move(to: point(0.1, 0.52))
            path.addLine(to: point(0.9, 0.52))
        case .chevron:
            path.move(to: point(0.22, 0.2))
            path.addLine(to: point(0.8, 0.5))
            path.addLine(to: point(0.22, 0.8))
        }
        return path
    }
}

struct MouthShape: Shape {
    var glyph: MouthGlyph

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        func point(_ px: CGFloat, _ py: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + px * w, y: rect.minY + py * h)
        }
        switch glyph {
        case .none:
            break
        case .smile:
            path.move(to: point(0.12, 0.2))
            path.addQuadCurve(to: point(0.88, 0.2), control: point(0.5, 1.1))
        case .cat:
            path.move(to: point(0.06, 0.25))
            path.addQuadCurve(to: point(0.5, 0.3), control: point(0.28, 1.1))
            path.addQuadCurve(to: point(0.94, 0.25), control: point(0.72, 1.1))
        case .open:
            path.addEllipse(in: rect.insetBy(dx: w * 0.34, dy: h * 0.08))
        case .square:
            path.addRoundedRect(in: rect.insetBy(dx: w * 0.3, dy: h * 0.05), cornerSize: CGSize(width: 3, height: 3))
        case .grin:
            path.move(to: point(0.2, 0.12))
            path.addLine(to: point(0.8, 0.12))
            path.addLine(to: point(0.5, 0.92))
            path.closeSubpath()
        }
        return path
    }
}

/// ヽ  / celebration arms beside the eyes.
struct ArmsShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let w = rect.width
        let h = rect.height
        path.move(to: CGPoint(x: rect.minX + w * 0.1, y: rect.minY + h * 0.72))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.02, y: rect.minY + h * 0.18))
        path.move(to: CGPoint(x: rect.minX + w * 0.9, y: rect.minY + h * 0.72))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.98, y: rect.minY + h * 0.18))
        return path
    }
}

struct CharacterView: View {
    let state: CharacterState
    var tint: Color
    var voiceLevel: Double
    var onTap: () -> Void

    @State private var face = FaceExpression()
    @State private var motion = FaceMotion()
    @State private var hovering = false
    @State private var blinking = false

    // Same size as the original round eyes: 82 × 84 points, glow radius 70.
    private let eyeWidth: CGFloat = 82
    private let eyeHeight: CGFloat = 84

    private var glow: Color {
        switch state {
        case .error: return .red
        case .alert: return .yellow
        case .angry: return Color(red: 1.0, green: 0.36, blue: 0.24)
        case .cute: return Color(red: 1.0, green: 0.55, blue: 0.82)
        case .thinking: return .orange
        case .sleeping, .quiet: return tint.opacity(0.55)
        default: return tint
        }
    }

    /// Eyes grow with your voice while listening.
    private var voiceBoost: CGFloat {
        state == .listening ? CGFloat(min(max(voiceLevel, 0), 1)) * 0.35 : 0
    }

    private var followsPointer: Bool {
        switch state {
        case .idle, .happy, .listening, .cute: return true
        default: return false
        }
    }

    var body: some View {
        ZStack {
            HStack(spacing: face.spacing) {
                eye(face.left, mirrored: false)
                eye(face.right, mirrored: true)
            }
            // The mouth floats below the eyes so the eyes stay exactly where
            // they were in the original layout, with or without a mouth.
            mouth
                .offset(y: eyeHeight / 2 + 20)
            if face.arms {
                    ArmsShape()
                        .stroke(glow, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .overlay(
                            ArmsShape()
                                .stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        )
                        .frame(width: eyeWidth * 2 + face.spacing + 110, height: 110)
                        .rotationEffect(.degrees(motion.armWave))
                        .shadow(color: glow.opacity(0.8), radius: 12)
                        .transition(.scale.combined(with: .opacity))
            }
        }
        .rotationEffect(.degrees(motion.tilt))
        .offset(x: motion.x, y: motion.y)
        .frame(width: 280, height: 150)
        .contentShape(Rectangle())
        .animation(.spring(response: 0.32, dampingFraction: 0.7), value: face)
        .animation(.spring(response: 0.3, dampingFraction: 0.66), value: motion)
        .animation(.easeInOut(duration: 0.07), value: blinking)
        .animation(.easeOut(duration: 0.12), value: voiceLevel)
        .onContinuousHover { phase in
            switch phase {
            case .active(let point):
                hovering = true
                guard followsPointer else { return }
                motion.x = max(-1, min(1, (point.x - 140) / 140)) * 18
                motion.y = max(-1, min(1, (point.y - 75) / 75)) * 10
            case .ended:
                hovering = false
                if followsPointer {
                    motion.x = 0
                    motion.y = 0
                }
            }
        }
        .onTapGesture { onTap() }
        .task(id: state) {
            await run(state)
        }
        .accessibilityElement()
        .accessibilityLabel("Assistant face")
        .accessibilityValue(state.rawValue)
    }

    // MARK: Drawing

    private func eye(_ glyph: EyeGlyph, mirrored: Bool) -> some View {
        let shown: EyeGlyph = blinking && glyph.canBlink ? .line : glyph
        let scale = face.eyeScale * (1 + voiceBoost)
        return ZStack {
            if shown == .orb {
                // Original round glowing eye, same gradient as before.
                Capsule()
                    .fill(
                        RadialGradient(
                            colors: [.white.opacity(0.98), glow, glow.opacity(0.25)],
                            center: .center,
                            startRadius: 2,
                            endRadius: 70 * scale
                        )
                    )
            } else {
                neon(EyeShape(glyph: shown, mirrored: mirrored), width: shown == .dot ? 20 : 14)
            }
        }
        .frame(width: eyeWidth * scale, height: eyeHeight * scale)
        .shadow(color: glow.opacity(0.85), radius: hovering ? 32 : 18 + voiceLevel * 20)
        .id(shown)
        .transition(.scale(scale: 0.6).combined(with: .opacity))
    }

    private var mouth: some View {
        neon(MouthShape(glyph: face.mouth), width: 8)
            .frame(width: 58, height: 26)
            .shadow(color: glow.opacity(0.8), radius: 10)
            .opacity(face.mouth == .none ? 0 : 1)
            .scaleEffect(face.mouth == .none ? 0.5 : 1)
    }

    private func neon<S: Shape>(_ shape: S, width: CGFloat) -> some View {
        ZStack {
            shape.stroke(glow, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            shape.stroke(Color.white.opacity(0.92), style: StrokeStyle(lineWidth: width * 0.42, lineCap: .round, lineJoin: .round))
        }
    }

    // MARK: Expressions

    private static let joyFaces: [FaceExpression] = [
        FaceExpression(left: .happyArc, right: .happyArc, mouth: .smile, spacing: 62),            // (^‿^)
        FaceExpression(left: .orb, right: .orb, mouth: .smile, eyeScale: 0.95, spacing: 66),      // (◕‿◕)
        FaceExpression(left: .happyArc, right: .happyArc, mouth: .open, arms: true, spacing: 62), // ヽ(^o^)/
        FaceExpression(left: .happyArc, right: .happyArc, mouth: .grin, arms: true, spacing: 62)  // ヽ(^▽^)/
    ]

    private func expression(for state: CharacterState) -> FaceExpression {
        switch state {
        case .idle:
            return FaceExpression()
        case .listening:
            return FaceExpression(eyeScale: 1.04, spacing: 64)
        case .speaking:
            return FaceExpression(mouth: .open, spacing: 66)
        case .happy:
            return Self.joyFaces.randomElement() ?? FaceExpression()
        case .cute:
            return FaceExpression(left: .uArc, right: .uArc, mouth: .cat, spacing: 60)            // (UωU)
        case .thinking:
            return FaceExpression(eyeScale: 0.82, spacing: 72)                                    // (• •) small round eyes
        case .angry:
            return FaceExpression(left: .chevron, right: .chevron, spacing: 58)                   // (> <)
        case .alert:
            return FaceExpression(left: .dot, right: .dot, spacing: 64)                           // (・ ・) wary
        case .confused:
            return FaceExpression(left: .ring, right: .bigRing, spacing: 70)                      // (o O)
        case .shocked, .error:
            return FaceExpression(left: .ring, right: .ring, mouth: .square, eyeScale: 1.1, spacing: 76) // (°□°)
        case .sleeping, .quiet:
            return FaceExpression(left: .line, right: .line, spacing: 72)                         // (- -)
        }
    }

    private func run(_ state: CharacterState) async {
        motion = FaceMotion()
        blinking = false
        face = expression(for: state)

        switch state {
        case .idle, .listening, .alert:
            await blinkLoop(glances: state == .idle)

        case .speaking:
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(180))
                face.mouth = face.mouth == .open ? .smile : .open
            }

        case .happy:
            for _ in 0..<2 where !Task.isCancelled {
                motion.y = -12
                motion.armWave = face.arms ? 6 : 0
                try? await Task.sleep(for: .milliseconds(170))
                motion.y = 0
                motion.armWave = face.arms ? -6 : 0
                try? await Task.sleep(for: .milliseconds(190))
            }
            motion.armWave = 0
            await blinkLoop(glances: false)

        case .cute:
            var right = true
            while !Task.isCancelled {
                motion.tilt = right ? 6 : -6
                right.toggle()
                try? await Task.sleep(for: .milliseconds(900))
            }

        case .thinking:
            var right = true
            while !Task.isCancelled {
                motion.y = -10
                motion.x = right ? 16 : -16
                right.toggle()
                try? await Task.sleep(for: .milliseconds(900))
            }

        case .angry:
            for offset: CGFloat in [-8, 8, -6, 6, -3, 0] where !Task.isCancelled {
                motion.x = offset
                try? await Task.sleep(for: .milliseconds(55))
            }

        case .shocked:
            face.eyeScale = 0.7
            try? await Task.sleep(for: .milliseconds(90))
            face = expression(for: .shocked)
            motion.y = -6

        case .error:
            motion.y = -6
            try? await Task.sleep(for: .milliseconds(650))
            face = expression(for: .confused)
            await confusedLoop()

        case .confused:
            await confusedLoop()

        case .sleeping, .quiet:
            // Slow breathing.
            while !Task.isCancelled {
                motion.y = 3
                try? await Task.sleep(for: .seconds(1.8))
                motion.y = -1
                try? await Task.sleep(for: .seconds(1.8))
            }
        }
    }

    private func confusedLoop() async {
        var flip = false
        while !Task.isCancelled {
            motion.tilt = flip ? -6 : 9
            try? await Task.sleep(for: .seconds(Double.random(in: 1.2...2.0)))
            guard !Task.isCancelled else { return }
            flip.toggle()
            // Swap which eye is the big "O".
            let left = face.left
            face.left = face.right
            face.right = left
        }
    }

    private func blinkLoop(glances: Bool) async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 3.0...6.5)))
            guard !Task.isCancelled else { return }
            if !glances || Int.random(in: 0...3) > 0 {
                await blink()
            } else if !hovering {
                motion.x = [-16, 16, 0].randomElement() ?? 0
                motion.y = [0, -8].randomElement() ?? 0
                try? await Task.sleep(for: .milliseconds(800))
                if !hovering {
                    motion.x = 0
                    motion.y = 0
                }
            }
        }
    }

    private func blink() async {
        blinking = true
        try? await Task.sleep(for: .milliseconds(110))
        blinking = false
        if Int.random(in: 0...9) == 0 {
            try? await Task.sleep(for: .milliseconds(170))
            blinking = true
            try? await Task.sleep(for: .milliseconds(100))
            blinking = false
        }
    }
}

#Preview("Expressions") {
    let states: [CharacterState] = [
        .idle, .happy, .cute, .thinking, .listening, .speaking,
        .angry, .alert, .confused, .shocked, .error, .sleeping
    ]
    ScrollView {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 340))], spacing: 28) {
            ForEach(states, id: \.self) { state in
                VStack(spacing: 8) {
                    CharacterView(state: state, tint: .cyan, voiceLevel: 0.3) {}
                    Text(state.rawValue)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
        }
        .padding(24)
    }
    .background(DeskBackground())
    .preferredColorScheme(.dark)
}

@MainActor
struct ContentView: View {
    @Bindable var assistant: AssistantViewModel
    let ai: LocalAIService
    @Environment(\.modelContext) private var modelContext
    @State private var homeICDLookup = HomeICDLookup()
    @State private var generationTask: Task<Void, Never>?
    @State private var requestID: UUID?
    @State private var isGenerating = false
    @State private var practiceNoteTask = false
    @State private var caseConversation = HomeCaseConversation()
    @State private var chatMemory = HomeConversationMemory()
    @State private var showCaseBrowser = false
    @State private var speech = HomeSpeech()
    @State private var homeVisible = false
    @State private var expressionResetTask: Task<Void, Never>?
    @AppStorage("maDeskAssistant.home.sendVoiceAfterPause.v1") private var sendVoiceAfterPause = false
    @Query(sort: \PracticeCase.updatedAt, order: .reverse) private var allCases: [PracticeCase]
    

    private var profileCases: [PracticeCase] {
        let owner = assistant.activeProfileID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !owner.isEmpty else { return [] }
        return allCases.filter {
            guard let id = $0.ownerProfileID else { return false }
            return id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == owner
        }
    }

    var body: some View {
        ZStack {
            background
            VStack(spacing: 0) {
            ScrollView(.vertical) {
                VStack(spacing: 22) {
                    header
                    CharacterView(
                        state: assistant.characterState,
                        tint: DeskEyeColor.color(named: assistant.eyeColorName),
                        voiceLevel: speech.isListening ? speech.inputLevel : 0
                    ) {
                        assistant.characterState = .listening
                        if let title = caseConversation.currentTitle {
                            assistant.responseText = "I'm with you. The open note is \(title). Ask what's missing, or tell me what to add. I won't change it unless you ask."
                        } else {
                            assistant.responseText = "I'm with you. Nothing is open yet, so I won't save a sentence until you start a note or choose a case."
                        }
                    }
                        .frame(height: 150)
                        .padding(.top, 16)
                    Text(assistant.greeting)
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Assistant response", systemImage: "text.bubble")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.65))
                        Text(assistant.responseText)
                            .font(.system(size: 16, weight: .regular, design: .rounded))
                            .foregroundStyle(.white.opacity(0.9))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                        if chatMemory.style == .brief {
                            Text("Keeping it short for you. Not saved on a case.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.55))
                        } else if chatMemory.style == .detailed {
                            Text("Staying with the details for this chat. Not saved on a case.")
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    .padding(18)
                    .frame(maxWidth: 790, alignment: .leading)
                    .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16))

                    if let item = currentChatCase {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label("Saving into \(item.title) · \(item.identifier)", systemImage: "doc.text.fill")
                                    .font(.headline)
                                Spacer()
                                Button("Undo") { undoCaseEdit() }
                                Button("Redo") { redoCaseEdit() }
                                Button("Clear") {
                                    caseConversation.reset()
                                    assistant.responseText = "All right. Nothing is open now, so the next sentence stays in the chat."
                                }
                            }
                            Text("ROS: \(PracticeTemplateStore.exportText(from: item.ros).isEmpty ? "nothing selected" : PracticeTemplateStore.exportText(from: item.ros))")
                            Text("Exam: \(PracticeTemplateStore.exportText(from: item.pe).isEmpty ? "nothing selected" : PracticeTemplateStore.exportText(from: item.pe))")
                            let cpt = PracticeCPTStore.load(item.cptDraftData).map(\.code).joined(separator: ", ")
                            Text("CPT: \(cpt.isEmpty ? "none" : cpt)")
                        }
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.86))
                        .padding(14)
                        .frame(maxWidth: 790, alignment: .leading)
                        .background(Color.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
                    } else if chatMemory.awaitingNote {
                        Text("Ready when you are. The next message starts the note.")
                            .font(.callout)
                            .foregroundStyle(.cyan.opacity(0.9))
                            .frame(maxWidth: 790, alignment: .leading)
                    } else {
                        Text("Nothing is open. Say “start a note”, then tell me the visit.")
                            .font(.callout)
                            .foregroundStyle(.white.opacity(0.7))
                            .frame(maxWidth: 790, alignment: .leading)
                    }

                    if assistant.isTimerRunning { timerPanel }

                    DisclosureGroup("Browse cases — optional exact-text controls", isExpanded: $showCaseBrowser) {
                        HomeCaseRecallView(activeProfileID: assistant.activeProfileID) { answer in
                            cancelGeneration()
                            assistant.responseText = answer
                            assistant.characterState = .idle
                        } onOpen: { item in
                            caseConversation.adopt(item, profileID: assistant.activeProfileID)
                        }
                        .padding(.top, 8)
                        .disabled(isGenerating)
                    }
                    .foregroundStyle(.white.opacity(0.75))
                    .frame(maxWidth: 790)

                    taskPanel
                }
                .padding(28)
                .frame(maxWidth: 1_100)
                .frame(maxWidth: .infinity)
            }
            commandPanel
                .padding(.horizontal, 28)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(.black.opacity(0.28))
            }
        }
        .desktopMinSize(width: 900, height: 740)
        .onAppear { homeVisible = true }
        .onChange(of: speech.isListening) { _, listening in
            guard !isGenerating else { return }
            assistant.characterState = listening ? .listening : (assistant.isSleeping ? .sleeping : .idle)
        }
        .onChange(of: isGenerating) { _, generating in
            speech.setControlsOnly(generating)
        }
        .onChange(of: sendVoiceAfterPause) { _, _ in
            // Changing submission policy must never submit an utterance captured under the old policy.
            speech.stop()
        }
        .onChange(of: assistant.activeProfileID) { _, _ in
            speech.stop()
            cancelGeneration()
            caseConversation.reset()
            chatMemory.reset()
            showCaseBrowser = false
            assistant.commandText = ""
            assistant.responseText = "Switched profiles. I'm here when you are."
            assistant.characterState = assistant.isSleeping ? .sleeping : .idle
        }
        .onChange(of: profileCases.map(\.persistentModelID)) { _, _ in
            guard caseConversation.currentCaseWasRemoved(from: profileCases) else { return }
            caseConversation.reset()
            assistant.responseText = "The selected chat case is no longer in this profile. Select it again by title or identifier."
            assistant.characterState = .alert
        }
        .onDisappear {
            homeVisible = false
            cancelGeneration()
            speech.stop()
            caseConversation.reset()
            chatMemory.reset()
        }
    }

    private var currentChatCase: PracticeCase? {
        guard let id = caseConversation.currentCaseID else { return nil }
        return profileCases.first { $0.persistentModelID == id }
    }

    private func undoCaseEdit() {
        assistant.responseText = HomePracticeNoteController.CaseEditHistory.undo(in: profileCases, modelContext: modelContext)
        assistant.characterState = .idle
    }

    private func redoCaseEdit() {
        assistant.responseText = HomePracticeNoteController.CaseEditHistory.redo(in: profileCases, modelContext: modelContext)
        assistant.characterState = .idle
    }

    private var background: some View {
        LinearGradient(
            colors: [.black, Color(red: 0.015, green: 0.035, blue: 0.09), .black],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text("MA Desk Assistant")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)

                Text(
                    Date.now,
                    format: .dateTime.weekday(.wide).month().day().year().hour().minute()
                )
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.62))
            }

            Spacer()

            Picker("Profile", selection: $assistant.selectedUser) {
                ForEach(assistant.profiles) { profile in
                    Text(profile.displayName)
                        .tag(profile.displayName)
                }
            }
            .pickerStyle(.menu)
            .frame(width: 175)

            statusPill(
                title: assistant.statusTitle,
                color: assistant.statusColor
            )
        }
    }

    private var timerPanel: some View {
        HStack(spacing: 16) {
            Image(systemName: "timer")
                .font(.title2)
                .foregroundStyle(.yellow)

            Text(assistant.formattedTimer())
                .font(.system(size: 34, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)

            Button("Cancel Timer") {
                assistant.cancelTimer()
            }
            .buttonStyle(.bordered)
            .tint(.red)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 18))
    }

    private var commandPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Send Home voice messages after a pause", isOn: $sendVoiceAfterPause)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
                .frame(maxWidth: 790, alignment: .leading)
            Text(sendVoiceAfterPause
                 ? "Auto-send is on: finalized speech runs through Ask, including commands that can save or edit fictional cases/tasks. Say ‘stop listening’ or ‘you can stop now’ to turn capture off. Fictional data only."
                 : "Review mode: speech stays in the input for Ask. Enable auto-send above for hands-free replies. Say ‘stop listening’ to turn capture off.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
                .frame(maxWidth: 790, alignment: .leading)
            Text(speech.status)
                .font(.caption)
                .foregroundStyle(.cyan.opacity(0.85))
                .textSelection(.enabled)
                .frame(maxWidth: 790, alignment: .leading)
            DisclosureGroup("Home voice pause settings") {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Pause: \(speech.pauseSeconds, specifier: "%.1f") seconds")
                    Slider(value: Binding(get: { speech.pauseSeconds }, set: { speech.pauseSeconds = $0 }), in: 1...5, step: 0.5)
                    Text("Sound threshold: \(speech.soundThresholdDB, specifier: "%.0f") dBFS")
                    Slider(value: Binding(get: { speech.soundThresholdDB }, set: { speech.soundThresholdDB = $0 }), in: -60 ... -25, step: 1)
                    Text("Less-negative thresholds ignore more quiet sound but can miss quiet speech. Background noise can delay completion. Wait for finalization before speaking again.")
                        .font(.caption)
                }.foregroundStyle(.white.opacity(0.8))
            }
            .foregroundStyle(.white.opacity(0.75))
            .frame(maxWidth: 790, alignment: .leading)
            if speech.isListening || !speech.liveText.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(speech.inputLevel > 0.08 ? Color.cyan : Color.white.opacity(0.35))
                            .frame(width: 10, height: 10)
                        Text(speech.isListening ? "Listening" : "Last thing heard")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.cyan)
                        Spacer()
                        Text(speech.inputLevel > 0.08 ? "Hearing sound" : "Quiet")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    Text(speech.liveText.isEmpty ? speech.status : speech.liveText)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                    Capsule()
                        .fill(Color.cyan.opacity(0.85))
                        .frame(width: max(12, 280 * speech.inputLevel), height: 6)
                }
                .padding(12)
                .frame(maxWidth: 790, alignment: .leading)
                .background(Color.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            }
            commandButtons
        }
    }

    private var commandButtons: some View {
        HStack(spacing: 12) {
            TextField(
                chatMemory.awaitingNote ? "Ready when you are. Type the visit." : "Ask, follow up, or start a note",
                text: $assistant.commandText
            )
            .textFieldStyle(.roundedBorder)
            .font(.system(size: 16))
            .disabled(speech.isListening || speech.isStarting)
            .onSubmit {
                submitHomeInput()
            }

            Button {
                toggleHomeVoice()
            } label: {
                Image(systemName: (speech.isListening || speech.isStarting) ? "mic.fill" : "mic")
            }
            .buttonStyle(.bordered)
            .tint((speech.isListening || speech.isStarting) ? .red : .cyan)
            .help(speech.status)

            Button {
                submitHomeInput()
            } label: {
                Label("Ask", systemImage: "paperplane.fill")
            }
            .buttonStyle(.borderedProminent)
            .tint(.cyan)
            .disabled(isGenerating)

            Button("Clear") { clearHomeScreen() }
                .buttonStyle(.bordered)
                .help("Clear the reply and start a new prompt")

            if isGenerating {
                ProgressView().controlSize(.small)
                Button("Stop") { cancelGeneration() }
            }

            Button {
                if assistant.isQuietMode {
                    assistant.disableQuietMode()
                } else {
                    assistant.enableQuietMode()
                }
            } label: {
                Image(systemName: assistant.isQuietMode ? "speaker.slash.fill" : "speaker.wave.2.fill")
            }
            .buttonStyle(.bordered)
            .help("Toggle quiet mode")

            Button {
                if assistant.isSleeping {
                    assistant.wakeUp()
                } else {
                    assistant.enableSleepMode()
                }
            } label: {
                Image(systemName: assistant.isSleeping ? "sun.max.fill" : "moon.fill")
            }
            .buttonStyle(.bordered)
            .help("Toggle sleep mode")
        }
        .frame(maxWidth: 790)
    }

    private var taskPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("Tasks", systemImage: "checklist")
                    .font(.headline)
                    .foregroundStyle(.white)

                Spacer()

                Text("\(assistant.tasks.filter { !$0.isComplete }.count) remaining")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.62))
            }

            Divider()
                .overlay(.white.opacity(0.15))

            if assistant.tasks.allSatisfy({ $0.isComplete }) {
                Text("No tasks yet.")
                    .foregroundStyle(.white.opacity(0.6))
            } else {
                ForEach(assistant.tasks.filter { !$0.isComplete }) { task in
                    Button {
                        assistant.toggleTask(task)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: task.isComplete ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(task.isComplete ? .green : .white.opacity(0.65))

                            Text(task.title)
                                .strikethrough(task.isComplete)
                                .foregroundStyle(task.isComplete ? .white.opacity(0.40) : .white)

                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: 790, alignment: .leading)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
    }

    private func toggleHomeVoice() {
        speech.toggle(onText: { spoken in
            guard homeVisible, !isGenerating else { return }
            assistant.commandText = spoken
        }, onUtterance: { spoken in
            guard homeVisible else { return false }
            guard sendVoiceAfterPause else { return false }
            guard !isGenerating else { return true }
            let input = HomeSpeech.removingWakePrefix(spoken)
            guard !input.isEmpty else { return true }
            assistant.commandText = input
            submitHomeInput(fromVoice: true)
            speech.setControlsOnly(isGenerating)
            return homeVisible && sendVoiceAfterPause
        }, onStoppedByVoice: {
            // Do not send a stop utterance to AI or to saved-note/task routes.
            assistant.commandText = ""
            if !isGenerating {
                assistant.responseText = "Microphone off. Click the microphone when you want me to listen again."
                assistant.characterState = assistant.isSleeping ? .sleeping : .idle
            }
        })
        speech.setControlsOnly(isGenerating)
    }

    private func submitHomeInput(fromVoice: Bool = false) {
        if HomeSpeech.isStopCommand(assistant.commandText) {
            speech.stop(reason: "Microphone off by command.")
            assistant.commandText = ""
            if !isGenerating {
                assistant.responseText = "Microphone off. Click the microphone to listen again."
                assistant.characterState = assistant.isSleeping ? .sleeping : .idle
            }
            return
        }
        guard !isGenerating else { return }
        // Manual Ask ends capture to prevent the same partial utterance being submitted again.
        if !fromVoice { speech.stop() }

        let input = assistant.commandText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !input.isEmpty else {
            assistant.responseText = "Enter a question or command first."
            assistant.characterState = .alert
            return
        }

        if assistant.isSleeping {
            assistant.submitCommand(cases: profileCases)
            chatMemory.remember(user: input, assistant: assistant.responseText)
            return
        }

        if HomeTurnRouter.isFreshPrompt(input) {
            assistant.commandText = ""
            clearHomeScreen()
            return
        }

        // "Show me your angry face": show the expression, then relax back to idle.
        if !chatMemory.awaitingNote, let expression = CharacterState.requestedExpression(in: input) {
            assistant.commandText = ""
            finishTurn(input, expressionReply(for: expression), state: expression)
            expressionResetTask?.cancel()
            expressionResetTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled, assistant.characterState == expression else { return }
                assistant.characterState = assistant.isSleeping ? .sleeping : .idle
            }
            return
        }

        // "Start a note" waits. The next sentence is the visit, and only then is a case saved.
        if chatMemory.awaitingNote {
            assistant.commandText = ""
            if PracticeNoteChatRouter.isWaitingStart(input) || input.count < 12 {
                finishTurn(input, "Ready when you are. Tell me the visit in the next message, or say “clear” to stop.", state: .idle)
                return
            }
            chatMemory.finishNoteIntake()
            beginPracticeNote(.start(PracticeNoteChatRouter.narrative(from: input)), user: input)
            return
        }

        if PracticeNoteChatRouter.isWaitingStart(input) {
            assistant.commandText = ""
            chatMemory.expectNote()
            finishTurn(input, "Okay. Ready when you are.", state: .happy)
            return
        }

        // Saves and code lookup stay in application code. The model does not run these.
        if let action = PracticeNoteChatRouter.action(for: input) {
            assistant.commandText = ""
            if PracticeNoteChatRouter.looksLikeVisit(input), PracticeNoteChatRouter.needsOpenNote(action) {
                beginPracticeNote(.start(PracticeNoteChatRouter.narrative(from: input)), user: input)
            } else {
                beginPracticeNote(action, user: input)
            }
            return
        }

        if PracticeNoteChatRouter.looksLikeVisit(input) {
            assistant.commandText = ""
            beginPracticeNote(.start(PracticeNoteChatRouter.narrative(from: input)), user: input)
            return
        }

        if let term = HomeICDLookup.searchTerm(from: input) {
            assistant.commandText = ""
            searchHomeICD(term, user: input)
            return
        }

        if input.lowercased().hasPrefix("ai ") {
            assistant.commandText = ""
            generateReply(String(input.dropFirst(3)))
            return
        }

        if let answer = caseConversation.handle(
            input,
            cases: profileCases,
            profileID: assistant.activeProfileID
        ) {
            assistant.commandText = ""
            finishTurn(input, answer, state: .idle)
            return
        }

        if let intent = chatMemory.interpret(input) {
            assistant.commandText = ""
            applyConversation(intent, user: input)
            return
        }

        assistant.submitCommand(cases: profileCases) {
            generateReply(input)
        }
        if !isGenerating {
            chatMemory.remember(user: input, assistant: assistant.responseText)
        }
    }

    private func clearHomeScreen() {
        cancelGeneration()
        chatMemory.finishNoteIntake()
        assistant.commandText = ""
        speech.stop()
        let reply = "Cleared. Say “start a note” when you want a new one."
        assistant.responseText = reply
        assistant.characterState = .idle
        chatMemory.remember(user: "clear", assistant: reply)
    }

    private func expressionReply(for state: CharacterState) -> String {
        switch state {
        case .angry: return "(> <) Grr! Don't worry, I'm not actually mad."
        case .confused: return "(o O)? This is my confused face."
        case .shocked: return "(°□°) Whoa!"
        case .thinking: return "(• •) Hmm, let me think…"
        case .happy: return "ヽ(^▽^)/ Yay!"
        case .cute: return "(UωU) Hehe."
        case .sleeping: return "(- -) So sleepy… say “wake up” if you need me."
        default: return "Like this?"
        }
    }

    private func finishTurn(_ user: String, _ reply: String, state: CharacterState) {
        assistant.responseText = reply
        assistant.characterState = state
        chatMemory.remember(user: user, assistant: reply)
    }

    private func applyConversation(_ intent: HomeTurnIntent, user: String) {
        switch intent {
        case .setStyle(let style):
            chatMemory.use(style)
            let reply: String
            switch style {
            case .brief:
                reply = "Of course. I'll keep it short for this chat. Say “normal answers” if you want my usual pace. I haven't saved that anywhere."
            case .detailed:
                reply = "I can stay with you a little longer on each answer. I still won't save a note, a code, or a task unless you ask."
            case .usual:
                reply = "Back to my usual pace. I still won't save anything unless you ask."
            }
            finishTurn(user, reply, state: .happy)
        case .needsEarlierReply:
            finishTurn(user, "I don't have an earlier reply to soften yet. Tell me what you'd like explained. Nothing was saved.", state: .idle)
        case .reviseLastReply:
            generateReply(user, revising: true)
        case .reopenCase(let hint):
            let reply = caseConversation.resumeDescribed(
                hint,
                cases: profileCases,
                profileID: assistant.activeProfileID
            )
            finishTurn(user, reply, state: .happy)
        }
    }

    private func deskTaskContext() -> String {
        let open = assistant.tasks.filter { !$0.isComplete }
        guard !open.isEmpty else { return "No unfinished desk tasks." }
        let lines = open.prefix(8).enumerated().map { "\($0.offset + 1). \($0.element.title)" }
        let extra = open.count > 8 ? "\nAnd \(open.count - 8) more." : ""
        return lines.joined(separator: "\n") + extra
    }


    private func openCaseContext() -> String {
        guard let item = currentChatCase else {
            return "No practice case is open."
        }
        let ros = PracticeTemplateStore.exportText(from: item.ros)
        let exam = PracticeTemplateStore.exportText(from: item.pe)
        let icd = item.codeReferences
            .map { "\($0.code) \($0.descriptionText)" }
            .joined(separator: "; ")
        let cpt = PracticeCPTStore.load(item.cptDraftData)
            .map(PracticeCPTStore.displayLine)
            .joined(separator: "; ")
        return """
        Title: \(item.title)
        Identifier: \(item.identifier)
        Reason: \(item.reasonForVisit)
        History: \(item.hpi)
        ROS: \(ros.isEmpty ? "nothing selected" : ros)
        Exam: \(exam.isEmpty ? "nothing selected" : exam)
        Assessment: \(item.assessment)
        Plan: \(item.plan)
        ICD-10-CM references: \(icd.isEmpty ? "none" : icd)
        CPT practice codes: \(cpt.isEmpty ? "none" : cpt)
        """
    }

    private func generateReply(_ input: String, revising: Bool = false) {
        guard !input.isEmpty else { return }
        let id = UUID()
        let profile = assistant.activeProfileID
        let earlierUser = chatMemory.lastUser
        let earlierReply = chatMemory.lastAssistant
        let style = chatMemory.style
        let tasks = input.lowercased().contains("task") ? deskTaskContext() : "Not requested."
        let caseContext = revising
            ? "Not requested. Rewrite the previous reply only."
            : openCaseContext()
        let name = assistant.selectedUser
        requestID = id
        isGenerating = true
        assistant.characterState = .thinking
        assistant.responseText = "One moment. I'm only reading, not changing the note."
        generationTask = Task { @MainActor in
            defer {
                if requestID == id {
                    requestID = nil
                    isGenerating = false
                    generationTask = nil
                }
            }
            do {
                let answer = try await ai.reply(
                    to: input,
                    caseContext: caseContext,
                    earlierUser: earlierUser,
                    earlierReply: earlierReply,
                    style: style,
                    taskContext: tasks,
                    revising: revising,
                    personName: name
                )
                try Task.checkCancellation()
                guard requestID == id, assistant.activeProfileID == profile else { return }
                assistant.responseText = answer
                assistant.characterState = .happy
                chatMemory.remember(user: input, assistant: answer)
            } catch is CancellationError {
                guard requestID == id, assistant.activeProfileID == profile else { return }
                let stopped = "On-device reply stopped. Nothing was saved to a practice case."
                assistant.responseText = stopped
                assistant.characterState = .idle
                chatMemory.remember(user: input, assistant: stopped)
            } catch {
                guard requestID == id, assistant.activeProfileID == profile else { return }
                let failed = """
                The on-device model could not answer: \(error.localizedDescription)

                Note, ICD-10, and CPT commands still work. Nothing was saved to a practice case.
                """
                assistant.responseText = failed
                assistant.characterState = .error
                chatMemory.remember(user: input, assistant: failed)
            }
        }
    }

    private func searchHomeICD(_ term: String, user: String) {
        let id = UUID()
        let profile = assistant.activeProfileID

        requestID = id
        isGenerating = true
        assistant.characterState = .thinking
        assistant.responseText = "Searching the local ICD-10-CM database…"

        generationTask = Task { @MainActor in
            defer {
                if requestID == id {
                    requestID = nil
                    isGenerating = false
                    generationTask = nil
                }
            }

            do {
                let answer = try await homeICDLookup.search(term)

                try Task.checkCancellation()

                guard requestID == id,
                      assistant.activeProfileID == profile else {
                    return
                }

                let caseNote = caseConversation.currentTitle.map {
                    "\n\nThis search did not change the open case: \($0)."
                } ?? "\n\nNo practice case was changed."
                let reply = answer + caseNote
                assistant.responseText = reply
                assistant.characterState = .idle
                chatMemory.remember(user: user, assistant: reply)
            } catch is CancellationError {
                if requestID == id, assistant.activeProfileID == profile {
                    let stopped = "ICD-10-CM search canceled."
                    assistant.responseText = stopped
                    assistant.characterState = .idle
                    chatMemory.remember(user: user, assistant: stopped)
                }
            } catch {
                guard requestID == id,
                      assistant.activeProfileID == profile else {
                    return
                }

                let failed = """
                Local ICD-10-CM lookup failed:
                \(error)

                No AI-generated code was substituted.
                """
                assistant.responseText = failed
                assistant.characterState = .error
                chatMemory.remember(user: user, assistant: failed)
            }
        }
    }

    private func beginPracticeNote(_ action: PracticeNoteChatAction, user: String) {
        switch action {
        case .explainCPT:
            finishTurn(user, PracticeNoteChatRouter.cptHelp, state: .idle)
            return
        case .lookupCPT(let term):
            finishTurn(user, PracticeCPTLibrary.lookupReply(for: term), state: .idle)
            return
        case .explainICD:
            finishTurn(user, PracticeNoteChatRouter.icdHelp, state: .idle)
            return
        default:
            break
        }

        let id = UUID()
        let profile = assistant.activeProfileID
        let profileName = assistant.selectedUser
        requestID = id
        isGenerating = true
        practiceNoteTask = true
        assistant.characterState = .thinking
        assistant.responseText = "Preparing the fictional practice note…"
        generationTask = Task { @MainActor in
            defer {
                if requestID == id {
                    requestID = nil
                    isGenerating = false
                    practiceNoteTask = false
                    generationTask = nil
                }
            }
            do {
                let message = try await HomePracticeNoteController.perform(
                    action,
                    profileID: profile,
                    profileName: profileName,
                    cases: profileCases,
                    conversation: caseConversation,
                    modelContext: modelContext,
                    lookup: homeICDLookup
                )
                try Task.checkCancellation()
                guard requestID == id, assistant.activeProfileID == profile else { return }
                assistant.responseText = message
                assistant.characterState = .happy
                chatMemory.remember(user: user, assistant: message)
            } catch is CancellationError {
                guard requestID == id, assistant.activeProfileID == profile else { return }
                let stopped = "Stopped. Check Practice Cases before starting another draft. A note is saved only if it is listed there."
                assistant.responseText = stopped
                assistant.characterState = .idle
                chatMemory.remember(user: user, assistant: stopped)
            } catch {
                guard requestID == id, assistant.activeProfileID == profile else { return }
                let failed = """
                The practice note could not be finished:
                \(error)

                No AI-generated code was substituted.
                """
                assistant.responseText = failed
                assistant.characterState = .error
                chatMemory.remember(user: user, assistant: failed)
            }
        }
    }

    private func cancelGeneration() {
        let active = isGenerating
        let noteTask = practiceNoteTask
        requestID = nil
        practiceNoteTask = false
        homeICDLookup.cancel()
        generationTask?.cancel()
        generationTask = nil
        isGenerating = false
        if active {
            assistant.responseText = noteTask
                ? "Stopped. Check Practice Cases before starting another draft. A note is saved only if it is listed there."
                : "Generation stopped. Partial draft discarded."
            assistant.characterState = .idle
        }
    }

    private func statusPill(title: String, color: Color) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(color)
                .frame(width: 9, height: 9)

            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.white.opacity(0.10), in: Capsule())
    }
}

#Preview {
    ContentView(assistant: AssistantViewModel(), ai: LocalAIService())
}
