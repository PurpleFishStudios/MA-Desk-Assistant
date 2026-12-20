import SwiftUI
import Foundation
import Observation
import SwiftData

enum DeskSong: String {
    case daisy = "DaisyHum"
    case polkka = "PolkkaHum"
    case miku = "MikuHum"

    static func requested(in input: String) -> Self? {
        let phrase = input.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if phrase.range(of: #"^i(?:['’]?m| am)?\s+thinking[ ,]+miku$"#, options: .regularExpression) != nil { return .miku }
        if phrase.range(of: #"^((hum|sing|play) )?(ievan|levan|ivan|eva[n]?) polkk?a$"#, options: .regularExpression) != nil { return .polkka }
        return ["hum daisy bell", "hum daisy", "sing daisy bell", "daisy bell", "hum a tune"].contains(phrase) ? .daisy : nil
    }

    var duration: Double {
        switch self {
        case .daisy: 6.44
        case .polkka: 6.72
        case .miku: 4
        }
    }

    var caption: String {
        switch self {
        case .daisy: "♫ Daisy, Daisy… ♫"
        case .polkka: "♫ Ievan Polkka ♫"
        case .miku: DeskClip.miku.caption
        }
    }
}

enum CharacterState: String {
    case idle
    case listening
    case thinking
    case speaking
    case happy
    case curious, excited, embarrassed, concerned, hyperfocused
    case alert
    case quiet
    case sleeping
    case error
    case angry
    case confused
    case shocked
    case cute, hearts, refusal, humming

    var resetsForTyping: Bool {
        switch self {
        case .curious, .excited, .embarrassed, .concerned, .hyperfocused, .happy, .cute, .hearts, .confused, .angry, .shocked, .error, .alert:
            true
        case .idle, .thinking, .speaking, .sleeping, .quiet, .listening, .humming, .refusal:
            false
        }
    }

    /// Lets you ask for a face in chat, e.g. "show me your angry face",
    /// "make a confused face", or just "look shocked". Deliberately strict:
    /// short messages only, and the emotion word must sit right before
    /// "face"/"expression" or follow look/act/be. A visit description such as
    /// "angry rash on the face" does not match.
    static func requestedExpression(in input: String) -> CharacterState? {
        let raw = input.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        // Typing a kaomoji on its own gets the matching face back.
        let phrase = raw.trimmingCharacters(in: .punctuationCharacters)
        if ["heart eyes", "show me heart eyes", "show me your heart eyes", "love eyes", "😍", "<3"].contains(phrase) || raw == "<3" { return .hearts }
        if phrase.range(of: #"^(please )?open (the )?pod ?bay doors?(,? (please|hal))?$"#, options: .regularExpression) != nil { return .refusal }
        if DeskSong.requested(in: phrase) != nil { return .humming }
        let kaomoji: [String: CharacterState] = [
            "uwu": .cute, "owo": .cute, "^^": .happy, "^_^": .happy, "(^^)": .happy,
            "^o^": .happy, ">_<": .angry, "> <": .angry, "o_o": .shocked, "o_0": .confused, "-_-": .sleeping
        ]
        if let match = kaomoji[raw] { return match }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        guard text.split(separator: " ").count <= 7 else { return nil }
        // Require a standalone request so descriptions of a face stay in the visit.
        for state in [Self.curious, .excited, .embarrassed, .concerned, .hyperfocused, .idle] {
            let word = state == .idle ? "ready" : state.rawValue
            let pattern = "^(?:(?:look|act|be|get) (?:so |really |very )?\(word)|(?:(?:show me|make) (?:your |a |an )?)?\(word) (?:face|expression))$"
            if text.range(of: pattern, options: .regularExpression) != nil { return state }
        }
        let words: [(String, CharacterState)] = [
            ("angry", .angry), ("mad", .angry),
            ("confused", .confused), ("puzzled", .confused),
            ("shocked", .shocked), ("surprised", .shocked),
            ("thinking", .thinking),
            ("happy", .happy), ("joyful", .happy),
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

/// One countdown. In-memory only; use fictional labels (e.g. "Room 2").
struct DeskTimer: Identifiable, Equatable {
    let id = UUID()
    var label: String
    /// Full length in seconds (grows when time is added).
    var duration: Int
    var remaining: Int
    var isPaused = false
    var isFinished = false
    /// When a running timer reaches zero. The countdown is worked out from
    /// this, so it stays correct even if the app was in the background.
    /// nil while paused or finished.
    var endDate: Date? = nil
}

@Observable
final class AssistantViewModel {
    private let tasksStorageKeyPrefix = "maDeskAssistant.tasks."
    private let selectedUserStorageKey = "maDeskAssistant.selectedUser"
    private let quietModeStorageKey = "maDeskAssistant.quietMode"
    private let sleepingStorageKey = "maDeskAssistant.sleeping"

    // Nil until the first load. A rename or removal can invalidate the old display name.
    private var loadedTaskOwnerID: String?
    private var selectedName = ""
    var selectedUser: String {
        get { selectedName }
        set {
            guard newValue != selectedName else { return }
            guard !profileID(for: newValue).isEmpty else {
                responseText = "Select a profile with a unique name and ID."
                return
            }
            saveTasks()
            selectedName = newValue
            // Settings can switch profiles while the chat view is absent.
            commandText = ""
            responseText = Self.welcomeMessage
            saveSettings()
            loadTasksForSelectedProfile()
        }
    }

    var activeProfileID: String {
        profileID(for: selectedUser)
    }

    var characterState: CharacterState = .idle

    var readReplies: Bool {
        get { ProfileSpeech.shared[activeProfileID] }
        set { ProfileSpeech.shared[activeProfileID] = newValue }
    }
    var commandText = ""
    var responseText = AssistantViewModel.welcomeMessage
    static let welcomeMessage = "I'm here. The note stays as it is until you ask me to change it."
    /// Home conversation, one thread per profile. In memory only: not saved
    /// to UserDefaults or SwiftData, so it clears when the app quits.
    var chatThreads = HomeChatThreads()
    // One return trip from the note editor. Never select a substitute.
    var returnNoteID: PersistentIdentifier?
    var isQuietMode = false {
        // Quiet (and Sleep) mode silences timer alarms. Re-schedule running
        // timers so their pending notifications match the new setting.
        didSet {
            if oldValue != isQuietMode { refreshTimerAlerts() }
        }
    }
    var isSleeping = false
    var tasks: [DeskTask] = []
    /// Named countdowns (Timers page, Home widget, voice). Not saved between
    /// launches, the same as the single timer before.
    var timers: [DeskTimer] = []
    @ObservationIgnored private var lastOriginalCommand = ""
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

        // Original wording, so a timer name keeps its capital letters.
        lastOriginalCommand = commandText.trimmingCharacters(in: .whitespacesAndNewlines)
        commandText = ""
        handleCommand(command, cases: cases, onUnrecognized: onUnrecognized)
    }

    private func handleCommand(_ command: String, cases: [PracticeCase] = [], onUnrecognized: (() -> Void)? = nil) {
        if let reply = Pulse.casualReply(to: command) {
            responseText = reply
            if command.contains("joke") || command.contains("pun") {
                characterState = .embarrassed
            } else if command.hasPrefix("thank") {
                characterState = .excited
            } else {
                characterState = .curious
            }
            return
        }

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

        } else if command.contains("show tasks") || command.contains("my tasks") || command.contains("show task list") {
            showTasks()

        } else if isAddTaskCommand(command) {
            addTask(from: command)

        } else if command.contains("complete task") || command.contains("finish task") {
            completeTask(from: command)

        } else if command.contains("cancel timer") || command.contains("stop timer") {
            cancelTimer()

        } else if command.contains("timer") {
            // "set a 45 second timer", "2 minutes 30 seconds", and
            // "… for nebulizer room 2" (the part after "for" names it).
            let seconds = extractTimerSeconds(from: command) ?? 5 * 60
            let wording = lastOriginalCommand.lowercased() == command ? lastOriginalCommand : command
            startTimer(seconds: seconds, label: extractTimerLabel(from: wording))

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
        • “Set a 45 second timer for nebulizer room 2”
        • “Cancel timer” (cancels the one ending soonest)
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

    func acceptsReply(for profile: String, request: UUID, current: UUID?) -> Bool {
        !profile.isEmpty && request == current && activeProfileID == profile
    }

    private func profileID(for profileName: String) -> String {
        Self.uniqueOwner(named: profileName, in: profiles)
    }

    // Case ownership ignores whitespace and case. Retain the original ID for
    // existing task keys, but reject collisions under the case-store rules.
    private static func uniqueOwner(named name: String, in profiles: [DeskProfile]) -> String {
        let matches = profiles.filter { $0.displayName == name }
        guard matches.count == 1, let id = matches.first?.id else { return "" }
        let owner = id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !owner.isEmpty, profiles.filter({
            $0.id.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == owner
        }).count == 1 else { return "" }
        return id
    }

    func addProfile(named name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let id = UUID().uuidString.lowercased()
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
        guard profiles.count > 1, !profile.id.isEmpty,
              profileID(for: profile.displayName) == profile.id else { return }
        let remaining = profiles.filter { $0.id != profile.id }
        guard let next = remaining.first(where: { candidate in
            !Self.uniqueOwner(named: candidate.displayName, in: remaining).isEmpty
        }) else {
            responseText = "Add a profile with a unique name before removing this one."
            return
        }
        profiles = remaining
        DeskProfile.save(profiles)
        if selectedUser == profile.displayName {
            selectedUser = next.displayName
        }
        responseText = "Removed profile \(profile.displayName). Its saved notes stay in the data store and are not deleted."
        characterState = .idle
    }

    func renameActiveProfile(to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !activeProfileID.isEmpty, !trimmed.isEmpty, let index = profiles.firstIndex(where: { $0.displayName == selectedUser }) else { return }
        guard !profiles.indices.contains(where: {
            $0 != index && profiles[$0].displayName.caseInsensitiveCompare(trimmed) == .orderedSame
        }) else {
            responseText = "A profile named \(trimmed) already exists."
            return
        }
        profiles[index].displayName = trimmed
        DeskProfile.save(profiles)
        selectedUser = trimmed
        responseText = "Renamed the active profile to \(trimmed)."
        characterState = .happy
    }

    private func loadSavedData() {
        let defaults = UserDefaults.standard
        profiles = DeskProfile.load()
        let saved = defaults.string(forKey: selectedUserStorageKey) ?? ""
        selectedName = profileID(for: saved).isEmpty
            ? profiles.first(where: { !profileID(for: $0.displayName).isEmpty })?.displayName ?? ""
            : saved
        eyeColorName = defaults.string(forKey: "maDeskAssistant.eyeColor") ?? "Cyan"
        isQuietMode = defaults.bool(forKey: quietModeStorageKey)
        isSleeping = defaults.bool(forKey: sleepingStorageKey)
        loadTasksForSelectedProfile()
    }

    private func loadTasksForSelectedProfile() {
        let defaults = UserDefaults.standard
        let owner = activeProfileID
        loadedTaskOwnerID = owner.isEmpty ? nil : owner
        guard !owner.isEmpty,
              let savedTasksData = defaults.data(forKey: tasksStorageKeyPrefix + owner),
              let decodedTasks = try? JSONDecoder().decode([DeskTask].self, from: savedTasksData) else {
            tasks = []
            return
        }
        tasks = decodedTasks
    }

    func saveTasks() {
        guard let owner = loadedTaskOwnerID,
              let encodedTasks = try? JSONEncoder().encode(tasks) else { return }
        UserDefaults.standard.set(encodedTasks, forKey: tasksStorageKeyPrefix + owner)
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

    // MARK: Timers (several, named)

    static let maxTimers = 8
    /// Longest timer: 4 hours, the same limit the voice command used.
    static let maxTimerSeconds = 4 * 60 * 60

    /// Timers still counting (running or paused), not finished ones.
    var activeTimers: [DeskTimer] {
        timers.filter { !$0.isFinished }
    }

    /// True while any timer is counting. Drives the Home widget.
    var isTimerRunning: Bool {
        !activeTimers.isEmpty
    }

    /// The timer that will finish first (running ones before paused ones).
    var soonestTimer: DeskTimer? {
        activeTimers.min { lhs, rhs in
            if lhs.isPaused != rhs.isPaused { return !lhs.isPaused }
            return lhs.remaining < rhs.remaining
        }
    }

    var timerRemaining: Int { soonestTimer?.remaining ?? 0 }
    var isTimerPaused: Bool { soonestTimer?.isPaused ?? false }

    func startTimer(minutes: Int) {
        startTimer(seconds: minutes * 60, label: nil)
    }

    func startTimer(seconds: Int, label: String? = nil) {
        guard activeTimers.count < Self.maxTimers else {
            responseText = "You already have \(Self.maxTimers) timers running. Cancel one first."
            characterState = .alert
            return
        }
        let length = min(max(seconds, 1), Self.maxTimerSeconds)
        let trimmed = (label ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? "Timer \(timers.count + 1)" : String(trimmed.prefix(40))
        var newTimer = DeskTimer(label: name, duration: length, remaining: length)
        newTimer.endDate = Date().addingTimeInterval(TimeInterval(length))
        timers.append(newTimer)
        DeskTimerAlerts.requestPermissionIfNeeded()
        DeskTimerAlerts.scheduleFinish(id: newTimer.id, label: name, inSeconds: length, silent: isQuietMode)
        responseText = "\(name) set for \(Self.spokenLength(length)). I'll let you know."
        characterState = .happy
        startTickingIfNeeded()
    }

    /// One shared ticker counts every running timer down once per second.
    private func startTickingIfNeeded() {
        guard timer == nil, timers.contains(where: { !$0.isPaused && !$0.isFinished }) else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] activeTimer in
            guard let self else {
                activeTimer.invalidate()
                return
            }
            self.tickTimers()
        }
    }

    private func tickTimers() {
        var finished: [String] = []
        let now = Date()
        for index in timers.indices where !timers[index].isPaused && !timers[index].isFinished {
            guard let endDate = timers[index].endDate else { continue }
            let left = max(0, Int(endDate.timeIntervalSince(now).rounded(.up)))
            timers[index].remaining = left
            if left == 0 {
                timers[index].isFinished = true
                timers[index].endDate = nil
                finished.append(timers[index].label)
            }
        }
        if !finished.isEmpty {
            responseText = "\(finished.joined(separator: " and ")) \(finished.count == 1 ? "is" : "are") done."
            characterState = .alert
            if !isQuietMode {
                DeskTimerAlerts.playFinishSoundIfActive()
            }
        }
        stopTickingIfIdle()
    }

    private func stopTickingIfIdle() {
        if !timers.contains(where: { !$0.isPaused && !$0.isFinished }) {
            timer?.invalidate()
            timer = nil
        }
    }

    func pauseTimer(id: DeskTimer.ID) {
        guard let index = timers.firstIndex(where: { $0.id == id }), !timers[index].isFinished else { return }
        if let endDate = timers[index].endDate {
            timers[index].remaining = max(1, Int(endDate.timeIntervalSinceNow.rounded(.up)))
        }
        timers[index].endDate = nil
        timers[index].isPaused = true
        DeskTimerAlerts.cancelFinish(id: id)
        responseText = "\(timers[index].label) paused at \(Self.clock(timers[index].remaining))."
        characterState = .idle
        stopTickingIfIdle()
    }

    func resumeTimer(id: DeskTimer.ID) {
        guard let index = timers.firstIndex(where: { $0.id == id }), !timers[index].isFinished else { return }
        timers[index].isPaused = false
        timers[index].endDate = Date().addingTimeInterval(TimeInterval(timers[index].remaining))
        DeskTimerAlerts.scheduleFinish(id: id, label: timers[index].label, inSeconds: timers[index].remaining, silent: isQuietMode)
        responseText = "\(timers[index].label) resumed."
        startTickingIfNeeded()
    }

    /// Adds or removes time. Adding time to a finished timer starts it again.
    func adjustTimer(id: DeskTimer.ID, bySeconds delta: Int) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        // Bring the count up to date before changing it.
        if let endDate = timers[index].endDate {
            timers[index].remaining = max(0, Int(endDate.timeIntervalSinceNow.rounded(.up)))
        }
        let updated = min(max(timers[index].remaining + delta, 0), Self.maxTimerSeconds)
        timers[index].remaining = updated
        // Keep the ring sensible: the full length is never less than what is left.
        timers[index].duration = max(timers[index].duration, updated, 1)

        if updated > 0 && timers[index].isFinished {
            timers[index].isFinished = false
            timers[index].isPaused = false
            timers[index].duration = updated
        } else if updated == 0 && !timers[index].isFinished {
            timers[index].isFinished = true
            timers[index].isPaused = false
            timers[index].endDate = nil
            DeskTimerAlerts.cancelFinish(id: id)
            responseText = "\(timers[index].label) is done."
            characterState = .alert
        }

        if !timers[index].isFinished && !timers[index].isPaused {
            timers[index].endDate = Date().addingTimeInterval(TimeInterval(updated))
            DeskTimerAlerts.scheduleFinish(id: id, label: timers[index].label, inSeconds: updated, silent: isQuietMode)
        }
        startTickingIfNeeded()
        stopTickingIfIdle()
    }

    func renameTimer(id: DeskTimer.ID, to newLabel: String) {
        let trimmed = newLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = timers.firstIndex(where: { $0.id == id }) else { return }
        timers[index].label = String(trimmed.prefix(40))
        // Keep the pending notification's title in step with the new name.
        if let endDate = timers[index].endDate, !timers[index].isPaused, !timers[index].isFinished {
            DeskTimerAlerts.scheduleFinish(
                id: id,
                label: timers[index].label,
                inSeconds: max(1, Int(endDate.timeIntervalSinceNow.rounded(.up))),
                silent: isQuietMode
            )
        }
    }

    /// Re-schedules every running timer's notification (used when Quiet
    /// mode changes, so the sound setting applies to timers already running).
    private func refreshTimerAlerts() {
        for item in timers where !item.isPaused && !item.isFinished {
            guard let endDate = item.endDate else { continue }
            DeskTimerAlerts.scheduleFinish(
                id: item.id,
                label: item.label,
                inSeconds: max(1, Int(endDate.timeIntervalSinceNow.rounded(.up))),
                silent: isQuietMode
            )
        }
    }

    func cancelTimer(id: DeskTimer.ID) {
        guard let index = timers.firstIndex(where: { $0.id == id }) else { return }
        let label = timers[index].label
        let wasFinished = timers[index].isFinished
        timers.remove(at: index)
        DeskTimerAlerts.cancelFinish(id: id)
        stopTickingIfIdle()
        if !wasFinished {
            let left = activeTimers.count
            responseText = "Cancelled \(label). " + (left == 0 ? "I'm still here." : "\(left) still running.")
            characterState = .idle
        }
    }

    /// Voice "cancel timer": cancels the timer that would finish first.
    func cancelTimer() {
        guard let next = soonestTimer else {
            responseText = "There's no timer running."
            characterState = .idle
            return
        }
        cancelTimer(id: next.id)
    }

    func clearFinishedTimers() {
        timers.removeAll { $0.isFinished }
    }

    func formattedTimer() -> String {
        Self.clock(timerRemaining)
    }

    /// 1:05:00, 4:30, or 0:45.
    static func clock(_ seconds: Int) -> String {
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        let secs = seconds % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    /// "5 minutes", "45 seconds", "2 minutes 30 seconds".
    static func spokenLength(_ seconds: Int) -> String {
        let minutes = seconds / 60
        let secs = seconds % 60
        var parts: [String] = []
        if minutes > 0 { parts.append("\(minutes) minute\(minutes == 1 ? "" : "s")") }
        if secs > 0 { parts.append("\(secs) second\(secs == 1 ? "" : "s")") }
        return parts.isEmpty ? "0 seconds" : parts.joined(separator: " ")
    }

    /// Reads lengths like "45 seconds", "2 minutes 30 seconds", "1 hour",
    /// "10 min", or a bare number (minutes, as before). Lowercased input.
    func extractTimerSeconds(from command: String) -> Int? {
        let words = command
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .split(separator: " ")
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
        var total = 0
        var foundUnit = false
        for (index, word) in words.enumerated() {
            guard let value = Int(word), value > 0 else { continue }
            let unit = index + 1 < words.count ? words[index + 1] : ""
            if unit.hasPrefix("sec") {
                total += value
                foundUnit = true
            } else if unit.hasPrefix("min") {
                total += value * 60
                foundUnit = true
            } else if unit.hasPrefix("hour") || unit == "hr" || unit == "hrs" {
                total += value * 3600
                foundUnit = true
            }
        }
        if foundUnit, total > 0 {
            return min(total, Self.maxTimerSeconds)
        }
        return extractMinutes(from: command).map { $0 * 60 }
    }

    /// The timer's name: the words after "called", "named", "labeled", or
    /// the last "for" ("… timer for nebulizer room 2"). Ignored when that
    /// part is really a length ("timer for 5 minutes").
    func extractTimerLabel(from original: String) -> String? {
        let lower = original.lowercased()
        var start: String.Index?
        for marker in [" called ", " named ", " labeled ", " labelled "] {
            if let range = lower.range(of: marker) {
                start = range.upperBound
                break
            }
        }
        if start == nil, let range = lower.range(of: " for ", options: .backwards) {
            start = range.upperBound
        }
        guard let start else { return nil }
        let label = String(original[start...])
            .trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let check = label.lowercased()
        guard !label.isEmpty,
              !(label.first?.isNumber ?? false),
              !check.contains("minute"), !check.contains("second"),
              !check.contains("hour"), !check.hasPrefix("min"), !check.hasPrefix("sec")
        else { return nil }
        return String(label.prefix(40))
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

/// The 74-point resting gap closes before the first swing. At contact the
/// moving eye stops and the other takes over at the same speed.
struct EyeCradle {
    static let transition = 0.36
    static let halfPeriod = 0.58
    static let duration = 2 * transition + 8 * halfPeriod
    let left: CGSize
    let right: CGSize

    init(elapsed: Double) {
        let edge = min(elapsed, Self.duration - elapsed)
        let progress = max(0, min(1, edge / Self.transition))
        let inward = 37 * progress * progress * (3 - 2 * progress)
        let beat = max(0, min(8, (elapsed - Self.transition) / Self.halfPeriod))
        let angle = 0.72 * sin(.pi * beat) * exp(-0.035 * beat)
        let reach = 83 * sin(angle)
        let lift = 83 * (cos(angle) - 1)
        left = CGSize(width: inward + min(0, reach), height: reach < 0 ? lift : 0)
        right = CGSize(width: -inward + max(0, reach), height: reach > 0 ? lift : 0)
    }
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

// MARK: - White eyes with emotion-colored chromatic aberration
//
// The eye itself is always bright white. Emotion shows in the two colored
// "fringe" copies that sit slightly offset behind it (left / right), how far
// they split, and how they move. Values match the "Eye emotion chart" and
// "Eye motion spec" in the MA Desk Theme & Guides Figma file.

struct EyeFringe {
    enum Motion { case drift, orbit, jitter, glitch }

    var left: Color
    var right: Color
    /// Idle split in points (how far each fringe sits from the white core).
    var amplitude: CGFloat
    /// How fast the split drifts.
    var speed: Double
    var motion: Motion = .drift

    /// Extra split added on a reaction (state change or blink), then eased away.
    static let spikeAmplitude: CGFloat = 5
    /// Seconds for a reaction spike to mostly fade (about 450 ms to near zero).
    static let spikeDecay: Double = 0.15

    /// Glow looks softer on Mac LCD panels, so the split is reduced there.
    static var platformScale: CGFloat {
        #if os(macOS)
        return 0.8
        #else
        return 1
        #endif
    }

    /// - Parameter restingTint: the Eye color chosen in Settings. It colors the
    ///   resting fringe only; every other emotion has its own pair.
    static func forState(_ state: CharacterState, restingTint: Color) -> EyeFringe {
        switch state {
        case .hearts: return EyeFringe(left: .pink, right: .purple, amplitude: 3, speed: 2)
        case .refusal: return EyeFringe(left: .red, right: .red, amplitude: 2, speed: 1)
        case .idle, .humming: return EyeFringe(left: restingTint, right: rgb(0x3B6CFF), amplitude: 1.6, speed: 0.8)
        case .listening: return EyeFringe(left: rgb(0x2DD4BF), right: rgb(0x22D3EE), amplitude: 1.4, speed: 1.0)
        case .speaking:  return EyeFringe(left: rgb(0x38BDF8), right: rgb(0x5EEAD4), amplitude: 1.8, speed: 3.0)
        case .curious: return EyeFringe(left: .cyan, right: .purple, amplitude: 1.8, speed: 0.7)
        case .concerned: return EyeFringe(left: .mint, right: .blue, amplitude: 0.7, speed: 0.4)
        case .hyperfocused: return EyeFringe(left: restingTint, right: .cyan, amplitude: 1, speed: 0)
        case .excited, .happy: return EyeFringe(left: rgb(0xFFB020), right: rgb(0xFF4FA0), amplitude: 2.4, speed: 2.2)
        case .embarrassed, .cute: return EyeFringe(left: rgb(0xFF7AC8), right: rgb(0xB08CFF), amplitude: 2.0, speed: 1.4)
        case .thinking:  return EyeFringe(left: rgb(0xA78BFA), right: rgb(0x4F46E5), amplitude: 2.2, speed: 0.6, motion: .orbit)
        case .angry:     return EyeFringe(left: rgb(0xFF3B30), right: rgb(0xFF8A00), amplitude: 3.2, speed: 1.0, motion: .jitter)
        case .alert:     return EyeFringe(left: rgb(0xFBBF24), right: rgb(0xF97316), amplitude: 1.8, speed: 0.9)
        case .confused:  return EyeFringe(left: rgb(0x84CC16), right: rgb(0xC084FC), amplitude: 2.6, speed: 1.1)
        case .shocked:   return EyeFringe(left: rgb(0xFF2D75), right: rgb(0x2D5BFF), amplitude: 4.5, speed: 1.6, motion: .jitter)
        case .error:     return EyeFringe(left: rgb(0xFF1744), right: rgb(0xD500F9), amplitude: 3.5, speed: 1.0, motion: .glitch)
        case .sleeping:  return EyeFringe(left: rgb(0x3B5BDB), right: rgb(0x1E3A8A), amplitude: 0.9, speed: 0.35)
        case .quiet:     return EyeFringe(left: rgb(0x64748B), right: rgb(0x475569), amplitude: 0.5, speed: 0.3)
        }
    }

    /// Idle split at time `t` (seconds). Returns the offset for the right
    /// fringe; the left fringe uses the opposite offset.
    func split(at t: Double) -> CGSize {
        let a = Double(amplitude)
        switch motion {
        case .drift:
            // Two overlapping waves so the drift never visibly repeats.
            return CGSize(width: a * sin(t * speed * 1.7) + a * 0.4 * sin(t * speed * 3.1 + 1),
                          height: a * 0.5 * cos(t * speed * 1.3))
        case .orbit:
            return CGSize(width: a * cos(t * speed * 2), height: a * sin(t * speed * 2))
        case .jitter:
            // Deterministic shake (no random numbers per frame).
            let shake = sin(t * 37) * sin(t * 53)
            return CGSize(width: a * sin(t * speed * 1.7) + a * 0.5 * shake,
                          height: a * 0.5 * cos(t * speed * 1.3) + a * 0.25 * sin(t * 41))
        case .glitch:
            // Holds a position, then jumps: sharp steps instead of smooth drift.
            let steps: [(Double, Double)] = [(0, 0), (1.6, 0), (-1, 0.6), (2.2, 0), (0, -0.4)]
            let step = steps[Int(t * 6) % steps.count]
            return CGSize(width: a * step.0, height: a * step.1)
        }
    }

    private static func rgb(_ hex: UInt32) -> Color {
        Color(red: Double((hex >> 16) & 0xFF) / 255,
              green: Double((hex >> 8) & 0xFF) / 255,
              blue: Double(hex & 0xFF) / 255)
    }
}

struct CharacterView: View {
    let state: CharacterState
    var tint: Color
    var voiceLevel: Double
    /// When false, the fringe holds still (used for the small Face Lab tiles,
    /// so only the big face animates and CPU stays low).
    var livelyFringe: Bool = true
    var onTap: () -> Void

    @State private var face = FaceExpression()
    @State private var motion = FaceMotion()
    @State private var hovering = false
    @GestureState private var pull = CGSize.zero
    @State private var poke: UUID?
    @State private var rally: Date?
    @State private var cradleStart: Date?
    private var mood: CharacterState { poke == nil ? state : .angry }
    @State private var blinking = false
    /// When the last reaction spike started, and which way it pushes
    /// (0 = sideways for expression changes, .pi / 2 = up/down for blinks).
    @State private var spikeStart: Date = .distantPast
    @State private var spikeAngle: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Pauses the drift while the app is in the background or not frontmost.
    @Environment(\.scenePhase) private var scenePhase

    /// The fringe only needs per-frame updates when it is actually moving.
    private var fringeIsPaused: Bool {
        reduceMotion || !livelyFringe || scenePhase != .active
    }

    // Same size as the original round eyes: 82 × 84 points.
    private let eyeWidth: CGFloat = 82
    private let eyeHeight: CGFloat = 84

    private var fringe: EyeFringe {
        EyeFringe.forState(mood, restingTint: tint)
    }

    /// Total fringe offset at a moment: idle drift plus any fading reaction spike.
    private func aberration(at date: Date) -> CGSize {
        let scale = EyeFringe.platformScale
        if reduceMotion || !livelyFringe {
            // Static, gentle split; no drift or spikes.
            return CGSize(width: fringe.amplitude * 0.5 * scale, height: 0)
        }
        let t = date.timeIntervalSinceReferenceDate
        let drift = fringe.split(at: t)
        let elapsed = date.timeIntervalSince(spikeStart)
        let spike = elapsed >= 0 && elapsed < 1
            ? Double(EyeFringe.spikeAmplitude) * exp(-elapsed / EyeFringe.spikeDecay)
            : 0
        return CGSize(width: (drift.width + spike * cos(spikeAngle)) * scale,
                      height: (drift.height + spike * sin(spikeAngle) * 0.6) * scale)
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
        // Use a faster cadence for the brief pendulum collisions.
        TimelineView(.animation(minimumInterval: 1.0 / (cradleStart == nil ? 24.0 : 60.0), paused: fringeIsPaused)) { timeline in
            let split = aberration(at: timeline.date)
            let cradle = cradleStart.map { EyeCradle(elapsed: timeline.date.timeIntervalSince($0)) }
            let swing = fringeIsPaused || pull != .zero || mood != .idle ? nil : cradle
            ZStack {
                if let rally, !fringeIsPaused, pull == .zero {
                    EyeRally(elapsed: timeline.date.timeIntervalSince(rally), tint: tint)
                } else {
                    faceLayer(swing: swing, color: fringe.left, isCore: false)
                        .offset(x: -split.width, y: -split.height)
                        .blendMode(.screen)
                    faceLayer(swing: swing, color: fringe.right, isCore: false)
                        .offset(x: split.width, y: split.height)
                        .blendMode(.screen)
                    faceLayer(swing: swing, color: mood == .refusal ? .red : mood == .hearts ? .pink : .white, isCore: true)
                }
            }
        }
        .offset(pull)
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
        .simultaneousGesture(DragGesture(minimumDistance: 7)
            .updating($pull) { drag, offset, transaction in
                guard livelyFringe else { return }
                transaction.animation = nil
                offset = CGSize(width: max(-42, min(42, drag.translation.width)),
                                height: max(-32, min(32, drag.translation.height)))
            })
        .onTapGesture { point in
            let dx = abs(point.x - 140 - motion.x)
            if livelyFringe && abs(dx - 74) < 49 && abs(point.y - 75 - motion.y) < 54 {
                poke = UUID()
            } else { onTap() }
        }
        .accessibilityAction { onTap() }
        .task(id: poke) {
            guard poke != nil else { return }
            try? await Task.sleep(for: .milliseconds(1250))
            if !Task.isCancelled { poke = nil }
        }
        .task(id: poke?.uuidString ?? state.rawValue) { await run(mood) }
        .onChange(of: state) { _, _ in
            poke = nil
            spikeAngle = 0
            spikeStart = .now
        }
        .onChange(of: blinking) { _, isBlinking in
            guard isBlinking else { return }
            spikeAngle = .pi / 2
            spikeStart = .now
        }
        .accessibilityElement()
        .accessibilityLabel("Assistant face")
        .accessibilityValue(state.rawValue)
    }

    // MARK: Drawing

    /// One full copy of the face (eyes, mouth, arms) in a single color.
    /// The view stacks three copies: two offset colored fringes and the white core.
    private func faceLayer(swing: EyeCradle?, color: Color, isCore: Bool) -> some View {
        // Core gets a soft white bloom; fringes get a halo in their own color,
        // which is where most of the emotion color shows.
        let glowColor = isCore ? Color.white.opacity(0.55) : color.opacity(0.7)
        let glowRadius: CGFloat = isCore ? (hovering ? 22 : 10 + voiceLevel * 14) : (hovering ? 30 : 16 + voiceLevel * 20)
        return ZStack {
            HStack(spacing: face.spacing) {
                eye(face.left, mirrored: false, color: color)
                    .offset(swing?.left ?? .zero)
                eye(face.right, mirrored: true, color: color)
                    .offset(swing?.right ?? .zero)
            }
            // The mouth floats below the eyes so the eyes stay exactly where
            // they were in the original layout, with or without a mouth.
            mouth(color: color)
                .offset(y: eyeHeight / 2 + 20)
            if face.arms {
                ArmsShape()
                    .stroke(color, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .frame(width: eyeWidth * 2 + face.spacing + 110, height: 110)
                    .rotationEffect(.degrees(motion.armWave))
                    .transition(.scale.combined(with: .opacity))
            }
        }
        // Flatten the layer first, then blur it once: one glow per layer
        // (three per face) instead of one per eye, mouth, and arm.
        // (A GPU drawingGroup was tried here and raised memory and CPU in
        // Face Lab, so it was removed.)
        .compositingGroup()
        .shadow(color: glowColor, radius: glowRadius)
    }

    private func eye(_ glyph: EyeGlyph, mirrored: Bool, color: Color) -> some View {
        let shown: EyeGlyph = blinking && glyph.canBlink ? .line : glyph
        let scale = face.eyeScale * (1 + voiceBoost)
        return ZStack {
            if mood == .hearts {
                Image(systemName: "heart.fill").resizable().scaledToFit().foregroundStyle(color)
            } else if mood == .excited {
                Image(systemName: "sparkle").resizable().scaledToFit().foregroundStyle(color)
            } else if shown == .orb {
                // Original round eye shape, now a solid fill (white core or fringe color).
                Capsule()
                    .fill(color)
            } else {
                neon(EyeShape(glyph: shown, mirrored: mirrored), width: shown == .dot ? 20 : 14, color: color)
            }
        }
        .frame(width: eyeWidth * scale, height: eyeHeight * scale)
        .id(shown)
        .transition(.scale(scale: 0.6).combined(with: .opacity))
    }

    private func mouth(color: Color) -> some View {
        neon(MouthShape(glyph: face.mouth), width: 8, color: color)
            .frame(width: 58, height: 26)
            .opacity(face.mouth == .none ? 0 : 1)
            .scaleEffect(face.mouth == .none ? 0.5 : 1)
    }

    private func neon<S: Shape>(_ shape: S, width: CGFloat, color: Color) -> some View {
        shape.stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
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
        case .hearts: return FaceExpression(mouth: .smile)
        case .idle, .refusal, .humming:
            return FaceExpression()
        case .listening:
            return FaceExpression(eyeScale: 1.04, spacing: 64)
        case .speaking:
            return FaceExpression(mouth: .open, spacing: 66)
        case .curious:
            return FaceExpression(left: .orb, right: .ring, spacing: 66)
        case .excited:
            return FaceExpression(mouth: .grin, eyeScale: 1.08, spacing: 68)
        case .embarrassed:
            return FaceExpression(left: .chevron, right: .chevron, mouth: .smile, eyeScale: 0.8)
        case .concerned:
            return FaceExpression(left: .uArc, right: .uArc, eyeScale: 0.85, spacing: 64)
        case .hyperfocused:
            return FaceExpression(eyeScale: 0.72, spacing: 52)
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
        rally = nil
        cradleStart = nil
        motion = FaceMotion()
        blinking = false
        face = expression(for: state)

        switch state {
        case .refusal, .hyperfocused, .concerned: break
        case .curious, .embarrassed:
            if !reduceMotion && livelyFringe { motion.tilt = state == .curious ? 8 : -5 }
        case .excited:
            guard !reduceMotion, livelyFringe else { return }
            motion.y = -8
            try? await Task.sleep(for: .milliseconds(220))
            if !Task.isCancelled { motion.y = 0 }
        case .hearts, .humming:
            guard !reduceMotion, livelyFringe else { return }
            while !Task.isCancelled {
                face.eyeScale = face.eyeScale == 1 ? 1.13 : 1
                if state == .humming { motion.tilt = face.eyeScale == 1 ? -5 : 5 }
                try? await Task.sleep(for: .milliseconds(420))
            }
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
        var round = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 3.0...6.5)))
            guard !Task.isCancelled else { return }
            round += 1
            if glances && !fringeIsPaused && pull == .zero && round.isMultiple(of: 2) {
                // Alternate the three routines with ordinary blinks and glances.
                switch (round / 2) % 3 {
                case 1:
                    cradleStart = .now
                    try? await Task.sleep(for: .seconds(EyeCradle.duration))
                    guard !Task.isCancelled else { return }
                    cradleStart = nil
                case 2:
                    rally = .now
                    try? await Task.sleep(for: .seconds(5.44))
                    guard !Task.isCancelled else { return }
                    rally = nil
                default:
                    for left in [true, false, true, false] {
                        face = FaceExpression(left: left ? .line : .orb, right: left ? .orb : .line)
                        try? await Task.sleep(for: .milliseconds(250))
                        guard !Task.isCancelled else { return }
                        face = FaceExpression()
                        try? await Task.sleep(for: .milliseconds(180))
                        guard !Task.isCancelled else { return }
                    }
                }
            } else if !glances || Int.random(in: 0...3) > 0 {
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
    .background { DeskBackground() }
    .preferredColorScheme(.dark)
}

@MainActor
private struct ChatLoadingLine: View {
    private static let lines = [
        "Pretending to look busy…",
        "Paging my imaginary charge nurse…",
        "Saying “auscultation” to sound impressive…",
        "Looking for the pen I just had…",
        "Taking the pulse of the Wi-Fi…"
    ]
    @State private var index = Int.random(in: lines.indices)

    var body: some View {
        // Reserve the tallest line so wrapping never pushes the thread up.
        ZStack(alignment: .leading) {
            ForEach(Self.lines.indices, id: \.self) { i in
                Text(Self.lines[i]).opacity(i == index ? 1 : 0)
            }
        }
        .font(.subheadline.italic())
        .foregroundStyle(DeskTheme.mutedText)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityHidden(true)
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(4)) }
                catch { return }
                withAnimation(.easeInOut(duration: 0.4)) {
                    index = (index + 1) % Self.lines.count
                }
            }
        }
    }
}

@MainActor
struct ContentView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceChatMotion
    @Bindable var assistant: AssistantViewModel
    let ai: LocalAIService
    /// Opens another section (Home dock buttons). AppShellView supplies this;
    /// the default does nothing so previews still work.
    var onOpen: (AppSection) -> Void = { _ in }
    var onOpenNote: (PersistentIdentifier) -> Void = { _ in }
    var chatOnly = false
    var isPanel = false
    var resizeChat: () -> Void = {}
    @Environment(\.modelContext) private var modelContext
    @State private var homeICDLookup = HomeICDLookup()
    @State private var generationTask: Task<Void, Never>?
    @State private var requestID: UUID?
    @State private var isGenerating = false
    @State private var practiceNoteTask = false
    @State private var caseConversation = HomeCaseConversation()
    @State private var chatMemory = HomeConversationMemory()
    /// The message sent for the turn that is still running. Shown as a
    /// user message until `recordTurn` moves it into the thread.
    @State private var pendingUserText: String?
    private enum HomeSheet: String, Identifiable {
        case cases = "Browse cases"
        case voice = "Voice settings"
        var id: String { rawValue }
    }
    @State private var homeSheet: HomeSheet?
    @State private var showCaseBrowser = false
    @State private var showVoiceSettings = false
    @State private var performer = DeskPerformer()
    @AppStorage("deskVoice") private var replyVoice = DeskVoice.defaultVoice
    @State private var speech = HomeSpeech()
    @State private var homeVisible = false
    @State private var expressionResetTask: Task<Void, Never>?
    #if os(iOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif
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
            if chatOnly {
                chatWorkspace
            } else {
                homeWorkspace
            }
        }
        .sheet(item: $homeSheet) { sheet in
            NavigationStack {
                ScrollView {
                    Group {
                        switch sheet {
                        case .cases: caseControls
                        case .voice: voiceControls
                        }
                    }
                    .padding(20)
                }
                .background { DeskBackground() }
                .navigationTitle(sheet.rawValue)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { homeSheet = nil }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .onAppear {
            homeVisible = true
            if let id = assistant.returnNoteID {
                assistant.returnNoteID = nil
                if let note = profileCases.first(where: { $0.persistentModelID == id }) {
                    caseConversation.adopt(note, profileID: assistant.activeProfileID)
                }
            }
            // onDisappear clears the model's short memory. The thread itself
            // lives on AssistantViewModel, so pick up its latest turn again.
            restoreChatMemory()
        }
        .onChange(of: replyVoice) { _, _ in performer.stop() }
        .onChange(of: assistant.isSleeping) { _, asleep in
            if asleep { performer.stop() }
        }
        .onChange(of: assistant.readReplies) { _, enabled in
            if !enabled { performer.stop() }
        }
        .onChange(of: assistant.isQuietMode) { _, quiet in
            if quiet { performer.stop() }
        }
        .onChange(of: speech.isListening) { _, listening in
            if listening { performer.stop() }
            guard !isGenerating, listening || assistant.characterState == .listening else { return }
            assistant.characterState = listening ? .listening : (assistant.isSleeping ? .sleeping : .idle)
        }
        .onChange(of: isGenerating) { _, generating in
            speech.setControlsOnly(generating)
        }
        .onChange(of: sendVoiceAfterPause) { _, _ in
            // Changing submission policy must never submit an utterance captured under the old policy.
            speech.stop()
        }
        .onChange(of: chatOnly) { showingDashboard = true }
        .onChange(of: assistant.activeProfileID) { oldProfile, _ in
            showingDashboard = true
            performer.stop()
            speech.discardForProfileSwitch()
            // A turn still running belongs to the profile that sent it. File it
            // there as stopped before canceling, so it never shows up in the
            // new profile's thread.
            // Always as stopped: a reply that finished a moment before this
            // ran was already blocked by the profile guard, so responseText
            // may still be a placeholder like "One moment…".
            if let pending = pendingUserText {
                assistant.chatThreads.append(
                    user: pending,
                    reply: Self.profileSwitchStopMessage,
                    profileID: oldProfile,
                    stopped: true
                )
                pendingUserText = nil
            }
            cancelGeneration()
            caseConversation.reset()
            restoreChatMemory()
            homeSheet = nil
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
            performer.stop()
            homeVisible = false
            cancelGeneration()
            speech.stop()
            caseConversation.reset()
            chatMemory.reset()
        }
    }

    @State private var showingDashboard = true

    private var focusedHome: Bool {
        !chatOnly && !showingDashboard && (!chatTurns.isEmpty || pendingUserText != nil)
    }

    private var homeFace: some View {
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
    }

    @ViewBuilder private var caseStatus: some View {
        if chatMemory.awaitingNote {
            Text("Ready when you are. The next message starts a new note.")
                .font(.callout)
                .foregroundStyle(DeskTheme.accent.opacity(0.9))
                .frame(maxWidth: 790, alignment: .leading)
        } else if let item = currentChatCase {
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
                Button("Open note", systemImage: "doc.text") {
                    onOpenNote(item.persistentModelID)
                }
                .buttonStyle(.plain)
                .foregroundStyle(DeskTheme.accent)
                Text("ROS: \(PracticeTemplateStore.exportText(from: item.ros).isEmpty ? "nothing selected" : PracticeTemplateStore.exportText(from: item.ros))")
                Text("Exam: \(PracticeTemplateStore.exportText(from: item.pe).isEmpty ? "nothing selected" : PracticeTemplateStore.exportText(from: item.pe))")
                let cpt = PracticeCPTStore.load(item.cptDraftData).map(\.code).joined(separator: ", ")
                Text("CPT: \(cpt.isEmpty ? "none" : cpt)")
            }
            .font(.callout)
            .foregroundStyle(.white.opacity(0.86))
            .padding(14)
            .frame(maxWidth: 790, alignment: .leading)
            .background(DeskTheme.selectedFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .transition(.scale(scale: 0.9).combined(with: .opacity))
        } else if !compactHome && !focusedHome {
            Text("Nothing is open. Say “start a note”, then tell me the visit.")
                .font(.callout)
                .foregroundStyle(.white.opacity(0.55))
                .frame(maxWidth: 790, alignment: .center)
        }
    }

    private var caseShortcuts: some View {
        HStack(spacing: 16) {
            if !chatMemory.awaitingNote, let item = currentChatCase {
                Button("Open note", systemImage: "doc.text") {
                    onOpenNote(item.persistentModelID)
                }
                .help("Open \(item.title) in Practice Cases")
            }
            Button("Practice Cases", systemImage: "folder") {
                if !chatMemory.awaitingNote { assistant.returnNoteID = currentChatCase?.persistentModelID }
                onOpen(.practiceCases)
            }
        }
        .font(.callout.weight(.semibold))
        .buttonStyle(.plain)
        .foregroundStyle(DeskTheme.accent)
    }

    private var focusedConversation: some View {
        VStack(spacing: 10) {
            homeFace
                .scaleEffect(0.44)
                .frame(height: 74)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .leading) {
                    Button("Home", systemImage: "chevron.left") { showingDashboard = true }
                        .buttonStyle(.plain)
                        .foregroundStyle(DeskTheme.accent)
                        .frame(minHeight: 44)
                }
                .overlay(alignment: .trailing) {
                    if !compactHome { caseShortcuts }
                }
            if compactHome { caseShortcuts }
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 16) {
                        if assistant.isTimerRunning { timerPanel }
                        threadContent
                        caseStatus
                        Color.clear.frame(height: 1).id("focused-bottom")
                    }
                    .padding(.vertical, 14)
                }
                // Keep the viewport independent of the transcript's ideal size.
                .frame(minHeight: 0, maxHeight: .infinity)
                .defaultScrollAnchor(.top, for: .alignment)
                .mask(LinearGradient(stops: [
                    .init(color: .clear, location: 0),
                    .init(color: .black, location: 0.012),
                    .init(color: .black, location: 0.98),
                    .init(color: .clear, location: 1)
                ], startPoint: .top, endPoint: .bottom))
                .onChange(of: threadScrollKey, initial: true) { previous, next in
                    withAnimation(reduceChatMotion || previous == next ? nil : .easeOut(duration: 0.25)) {
                        reader.scrollTo("focused-bottom", anchor: .bottom)
                    }
                }
            }
            Text(LocalAIService.safetyNote)
                .font(.caption)
                .foregroundStyle(DeskTheme.mutedText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: min(860, homeControlsWidth))
        .padding(.horizontal, compactHome ? 20 : 28)
    }

    private var dashboard: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 28)
                .padding(.top, 12)
                .frame(maxWidth: 1_100)
                .frame(maxWidth: .infinity)

            // Figma guide: the face and greeting sit centered in the open
            // space. Bubbles (reply, open note) appear below the greeting
            // only when they have something to show. Task and timer
            // widgets pop in beside the eyes on wide screens (Mac, iPad)
            // and stack under the greeting on iPhone.
            GeometryReader { proxy in
                let sideWidgets = proxy.size.width >= Self.sideWidgetMinWidth
                ScrollView(.vertical) {
                    VStack(spacing: compactHome ? 30 : 22) {
                        // 220 + 12 + 280 (face) + 12 + 220 = 744 pt, plus 56 pt of
                        // padding, fits the 820 pt minimum width below.
                        HStack(alignment: .center, spacing: 12) {
                            if sideWidgets {
                                ZStack {
                                    if hasOpenTasks {
                                        taskPanel
                                            .transition(.scale(scale: 0.8, anchor: .trailing).combined(with: .opacity))
                                    }
                                }
                                .frame(width: Self.sideWidgetWidth)
                            }

                            homeFace
                                // Figma: about 64-point eyes on Home (the face is drawn
                                // at 82 points, so scale it to roughly 80%).
                                .scaleEffect(compactHome ? 0.96 : 0.8)
                                .frame(height: compactHome ? 96 : 120)

                            if sideWidgets {
                                ZStack {
                                    if assistant.isTimerRunning {
                                        timerPanel
                                            .transition(.scale(scale: 0.8, anchor: .leading).combined(with: .opacity))
                                    }
                                }
                                .frame(width: Self.sideWidgetWidth)
                            }
                        }
                        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: assistant.isTimerRunning)
                        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: hasOpenTasks)

                        VStack(spacing: 6) {
                            Text(compactHome ? "Hello, \(assistant.selectedUser)" : assistant.greeting)
                                .minimumScaleFactor(0.8)
                                .font(.system(size: compactHome ? 30 : 28, weight: .semibold, design: .rounded))
                                .foregroundStyle(DeskTheme.accent)
                                // Faint red/blue split, matching the eyes' aberration.
                                .shadow(color: Color(red: 1, green: 0.18, blue: 0.46).opacity(0.45), radius: 0, x: -0.7, y: 0)
                                .shadow(color: Color(red: 0.18, green: 0.36, blue: 1).opacity(0.45), radius: 0, x: 0.7, y: 0)
                                .multilineTextAlignment(.center)
                            Text("What are we charting today?")
                                .font(compactHome ? .subheadline : .callout)
                                .foregroundStyle(DeskTheme.mutedText)
                        }

                        // Long replies scroll inside their bubble (up to ~40% of the
                        // open space) so the face and greeting stay in view.
                        homeBubbles(
                            maxReplyHeight: max(160, proxy.size.height * 0.4),
                            stackWidgets: !sideWidgets
                        )
                            .padding(.top, compactHome ? -6 : 8)
                    }
                    .padding(.horizontal, compactHome ? 20 : 28)
                    // Figma: the eyes sit about a quarter of the way down.
                    .padding(.top, compactHome ? min(64, proxy.size.height * 0.12) : max(24, proxy.size.height * 0.14))
                    .padding(.bottom, 24)
                    .frame(maxWidth: 1_100)
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height, alignment: .top)
                }
                .scrollBounceBehavior(.basedOnSize)
                // The eyes' glow is drawn outside their frame. Let it show
                // past the scroll edge, then fade the top 28 points so the
                // face dissolves when scrolled instead of being cut flat.
                .scrollClipDisabled()
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0),
                            .init(color: .black, location: min(1, 28 / max(proxy.size.height, 1))),
                            // Soft fade at the bottom too, so content never looks
                            // sliced flat above the input bar.
                            .init(color: .black, location: max(0, 1 - 24 / max(proxy.size.height, 1))),
                            .init(color: .clear, location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .padding(.top, -20)
                )
            }

        }
    }

    private var homeWorkspace: some View {
        // A command changes the Home contents, never the window's proposed size.
        GeometryReader { viewport in
            homeLayout
                .frame(width: viewport.size.width, height: viewport.size.height, alignment: .top)
        }
    }

    private var homeLayout: some View {
        VStack(spacing: 0) {
            ZStack {
                if focusedHome {
                    focusedConversation
                } else {
                    dashboard
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
            .clipped()

            // Pinned bottom area: dock, input bar, then folded voice settings.
            // iPhone and iPad use the floating tab bar (DeskTabBar) for
            // these sections, so the dock buttons are Mac-only.
            VStack(spacing: 12) {
                #if os(macOS)
                if !focusedHome { homeDock }
                #endif
                commandPanel
                    .frame(maxWidth: focusedHome ? 860 : homeControlsWidth)
            }
            .padding(.horizontal, compactHome ? 20 : 28)
            .padding(.top, 10)
            .padding(.bottom, compactHome ? 10 : 14)
            .frame(maxWidth: .infinity)
            .layoutPriority(1)
            .background(
                // Soft fade into the bottom of the background instead of a dark band.
                LinearGradient(
                    colors: [.clear, DeskTheme.backgroundColors[2].opacity(0.85)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            )
        }
    }

    private var chatWorkspace: some View {
        VStack(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Label("AI Chat", systemImage: "bubble.left.and.bubble.right")
                        .font(.title2.bold())
                    Text(assistant.selectedUser + " · On this device")
                        .font(.caption)
                        .foregroundStyle(DeskTheme.mutedText)
                }
                Spacer()
                Button(action: resizeChat) {
                    Label(isPanel ? "Expand chat" : "Return to workspace",
                          systemImage: isPanel ? "arrow.up.left.and.arrow.down.right" : "sidebar.right")
                        .labelStyle(.iconOnly)
                }
                .help(isPanel ? "Expand chat" : "Return to workspace")
            }
            caseShortcuts
            Divider()
            ScrollViewReader { reader in
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !ai.isAvailable {
                            Text(ai.statusMessage).font(.callout)
                        }
                        if chatMemory.awaitingNote {
                            Text("The next message starts a new note.").font(.callout)
                        } else if let title = caseConversation.currentTitle {
                            Label(title, systemImage: "doc.text").font(.callout)
                        }
                        if chatTurns.isEmpty && pendingUserText == nil {
                            Text("Try a question").font(.headline)
                            ForEach(["Quiz me on medical terminology", "Explain the parts of a SOAP note"], id: \.self) { prompt in
                                Button(prompt) { assistant.commandText = prompt }
                                    .disabled(!assistant.commandText.isEmpty || speech.isListening)
                            }
                        }
                        threadContent
                    }
                    .padding(.vertical, 8)
                }
                .onChange(of: threadScrollKey, initial: true) { _, _ in
                    if !chatTurns.isEmpty || pendingUserText != nil {
                        reader.scrollTo(Self.threadBottomID, anchor: .bottom)
                    }
                }
            }
            Text(LocalAIService.safetyNote)
                .font(.caption)
                .foregroundStyle(DeskTheme.mutedText)
            commandPanel
        }
        .padding(16)
        .frame(maxWidth: 780)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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

    /// Same Abyss navy background as every other screen (DeskTheme).
    private var background: some View {
        DeskBackground()
    }

    /// Figma guide: no title block on Home; the eyes are the hero.
    /// The profile and status now live in the round profile button at the
    /// top right of the toolbar (ProfileMenuButton), so Home keeps only a
    /// small date line, and only where there is room for it (Mac, iPad).
    @ViewBuilder
    private var header: some View {
        if showsDateLine {
            HStack {
                Text(
                    Date.now,
                    format: .dateTime.weekday(.wide).month().day().hour().minute()
                )
                .font(.caption)
                .foregroundStyle(DeskTheme.mutedText)
                .lineLimit(1)

                Spacer()
            }
        }
    }

    private var compactHome: Bool { chatOnly || !showsDateLine }

    private var showsDateLine: Bool {
        #if os(iOS)
        return horizontalSizeClass != .compact
        #else
        return true
        #endif
    }

    // MARK: Home dock (Figma guide)

    #if os(macOS)
    private let homeControlsWidth: CGFloat = 1_060

    private var homeDock: some View {
        let sections: [AppSection] = [.practiceCases, .tasks, .timers, .icd10, .cpt]
        return GlassEffectContainer(spacing: 6) {
            HStack(spacing: 10) {
                ForEach(sections) { section in
                    Button {
                        onOpen(section)
                    } label: {
                        let icon = Image("Dock-\(section.rawValue)")
                            .renderingMode(.template)
                            .foregroundStyle(DeskTheme.accent)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 8) {
                                icon
                                Text(section == .practiceCases ? "Practice cases" : DeskTabBar.shortTitle(for: section))
                                    .font(.system(size: 14, weight: .medium))
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            icon
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 14))
                        .contentShape(.rect(cornerRadius: 14))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(section.title)
                    .help("Open \(section.title)")
                }
            }
        }
        .frame(maxWidth: homeControlsWidth)
    }
    #else
    private var homeControlsWidth: CGFloat { 680 }
    #endif

    /// Timer widget: pops in only while a timer runs. Shows the one ending
    /// soonest; the Timers page lists them all.
    private var timerPanel: some View {
        let next = assistant.soonestTimer
        let others = max(assistant.activeTimers.count - 1, 0)
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(next?.label ?? "Timer", systemImage: "timer")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.65))
                    .labelStyle(DeskWidgetLabelStyle())
                    .lineLimit(1)
                Spacer(minLength: 6)
                if others > 0 {
                    Text("+\(others) more")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }

            Text(assistant.isTimerPaused ? "\(assistant.formattedTimer()) · paused" : assistant.formattedTimer())
                .font(.system(size: assistant.isTimerPaused ? 24 : 32, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(DeskTheme.accent)
                .accessibilityLabel("\(next?.label ?? "Timer"), \(assistant.formattedTimer()) remaining")

            if let next {
                Button("Cancel") {
                    assistant.cancelTimer(id: next.id)
                }
                .buttonStyle(DeskCapsuleButtonStyle(tint: DeskTheme.warning))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard(padding: 0)
    }

    private var caseControls: some View {
        HomeCaseRecallView(activeProfileID: assistant.activeProfileID) { answer in
            homeSheet = nil
            cancelGeneration()
            assistant.responseText = answer
            assistant.characterState = .idle
        } onOpen: { item in
            caseConversation.adopt(item, profileID: assistant.activeProfileID)
        }
        .padding(.top, 8)
        .disabled(isGenerating)
    }

    private var voiceControls: some View {
        VStack(alignment: .leading, spacing: 8) {
            // Full status here, since the label above is cut to one line.
            Text("Status: \(speech.status)")
                .font(.caption)
                .foregroundStyle(DeskTheme.accent.opacity(0.9))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            Toggle("Read replies aloud when the mic is off", isOn: $assistant.readReplies)
                .toggleStyle(.switch)
                .font(.caption)
            DeskVoiceSettings()
            Button("Preview reply voice") {
                performer.speak("Hi! Your desk is ready. Would you like to start a practice case?")
            }
            .disabled(assistant.isQuietMode || assistant.isSleeping || speech.isListening)
            .font(.caption)
            Toggle("Send Home voice messages after a pause", isOn: $sendVoiceAfterPause)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.85))
            Text(sendVoiceAfterPause
                 ? "Auto-send is on: finalized speech runs through Ask, including commands that can save or edit fictional cases/tasks. Say ‘stop listening’ or ‘you can stop now’ to turn capture off. Fictional data only."
                 : "Review mode: speech stays in the input for Ask. Enable auto-send above for hands-free replies. Say ‘stop listening’ to turn capture off.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)
            Text("Pause: \(speech.pauseSeconds, specifier: "%.1f") seconds")
                .font(.caption)
            Slider(value: Binding(get: { speech.pauseSeconds }, set: { speech.pauseSeconds = $0 }), in: 1...5, step: 0.5)
            Text("Sound threshold: \(speech.soundThresholdDB, specifier: "%.0f") dBFS")
                .font(.caption)
            Slider(value: Binding(get: { speech.soundThresholdDB }, set: { speech.soundThresholdDB = $0 }), in: -60 ... -25, step: 1)
                .disabled(speech.isListening)
            Text("Move toward −25 dBFS to ignore quieter voices before you speak. Nearby voices can still trigger commands or mix with your speech. The mic cannot identify you.")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white.opacity(0.8))
        .padding(.top, 6)
    }

    // MARK: Home bubbles (Figma: shown only when in use)

    /// Reply, open note, and the optional case browser, stacked under the
    /// greeting. Each one only appears when it has content. On narrow screens
    /// (`stackWidgets`) the timer and task widgets stack here too, first.
    private func homeBubbles(maxReplyHeight: CGFloat, stackWidgets: Bool) -> some View {
        VStack(spacing: 14) {
            if stackWidgets && assistant.isTimerRunning {
                timerPanel
                    .frame(maxWidth: 620)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }

            if stackWidgets && hasOpenTasks {
                taskPanel
                    .frame(maxWidth: 620)
                    .transition(.scale(scale: 0.9).combined(with: .opacity))
            }

            if compactHome && chatTurns.isEmpty && pendingUserText == nil &&
                assistant.responseText == AssistantViewModel.welcomeMessage {
                Text(assistant.responseText)
                    .font(.body)
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                    .deskCard(padding: 16)
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("Conversation", systemImage: "bubble.left.and.bubble.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.65))
                        Spacer()
                        if !chatTurns.isEmpty {
                            Button("Resume chat") { showingDashboard = false }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(DeskTheme.accent)
                            Button("Clear chat") { clearHomeScreen() }
                                .buttonStyle(.plain)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(DeskTheme.accent)
                                .accessibilityHint("Empties this profile's conversation. Practice cases are not changed.")
                        }
                    }
                    // A short thread shows in full. A longer one switches to a
                    // scrolling view that follows the newest message, with a soft
                    // fade at the edges to hint there is more.
                    ScrollViewReader { reader in
                        ViewThatFits(in: .vertical) {
                            threadContent
                            ScrollView(.vertical) {
                                threadContent
                                    .padding(.top, 6)
                                    .padding(.bottom, 18)
                            }
                            .defaultScrollAnchor(.bottom)
                            .scrollIndicators(.visible)
                            .mask(
                                LinearGradient(
                                    // Soft fade at both edges so scrolled text never
                                    // looks sliced off under the label or at the bottom.
                                    stops: [
                                        .init(color: .clear, location: 0),
                                        .init(color: .black, location: 0.06),
                                        .init(color: .black, location: 0.85),
                                        .init(color: .clear, location: 1)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        }
                        .frame(maxHeight: maxReplyHeight)
                        // Keep the newest message in view whenever a turn is added,
                        // a turn starts, or the live reply changes.
                        .onChange(of: threadScrollKey) { _, _ in
                            withAnimation(reduceChatMotion ? nil : .easeOut(duration: 0.25)) {
                                reader.scrollTo(Self.threadBottomID, anchor: .bottom)
                            }
                        }
                    }
                    if chatMemory.style == .brief {
                        Text("Keeping it short for you. Not saved on a case.")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.55))
                    } else if chatMemory.style == .detailed {
                        Text("Staying with the details for this chat. Not saved on a case.")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    // Shown once here instead of at the end of every AI reply.
                    Label(LocalAIService.safetyNote, systemImage: "info.circle")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(16)
                .frame(maxWidth: 620, alignment: .leading)

            }

            caseStatus

            if !compactHome {
                DisclosureGroup("Browse cases — optional exact-text controls", isExpanded: $showCaseBrowser) {
                    caseControls
                }
                .foregroundStyle(.white.opacity(0.6))
                .font(.callout)
                // Mac: no blue keyboard-focus box around the disclosure arrow.
                .focusEffectDisabled()
                .frame(maxWidth: 790)
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: assistant.isTimerRunning)
        .animation(.spring(response: 0.45, dampingFraction: 0.75), value: assistant.tasks.filter { !$0.isComplete }.count)
    }

    // MARK: Home widgets (Figma: "Bubble / Side widget")

    /// Window width at which the task and timer widgets sit beside the eyes
    /// instead of stacking under the greeting.
    private static let sideWidgetMinWidth: CGFloat = 820
    private static let sideWidgetWidth: CGFloat = 220

    private var hasOpenTasks: Bool {
        assistant.tasks.contains { !$0.isComplete }
    }

    // MARK: Conversation thread

    private static let threadBottomID = "home-thread-bottom"

    /// Finished turns for the profile at the desk.
    private var chatTurns: [HomeChatTurn] {
        assistant.chatThreads.turns(for: assistant.activeProfileID)
    }

    /// The reply area under the thread shows `responseText` live while a turn
    /// runs, and for status messages that are not part of a turn (switched
    /// profiles, microphone off, an eye tap). Once a turn is recorded its
    /// reply is already the last message, so it isn't shown twice.
    private var showsLiveReply: Bool {
        if pendingUserText != nil { return true }
        let live = assistant.responseText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !live.isEmpty else { return false }
        // Stored replies are trimmed (and very long ones shortened), so
        // compare the same way or a long reply would show twice.
        return HomeChatThreads.cleaned(live) != chatTurns.last?.reply
    }

    private static let profileSwitchStopMessage = "Stopped when you switched profiles. Nothing new was saved. If this was a note, check Practice Cases: a note is saved only if it is listed there."


    /// Changes whenever the bottom of the thread changes.
    private var threadScrollKey: String {
        "\(chatTurns.last?.id.uuidString ?? "")|\(pendingUserText ?? "")|\(assistant.responseText.hashValue)"
    }

    private var messageEntrance: AnyTransition {
        .asymmetric(
            insertion: reduceChatMotion ? .opacity : .opacity.combined(with: .offset(y: 12)),
            removal: .identity
        )
    }

    private var threadContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            ForEach(chatTurns) { turn in
                userMessage(turn.user)
                replyMessage(turn.reply)
                    .transition(messageEntrance)
            }
            if let pending = pendingUserText {
                userMessage(pending)
                    .transition(messageEntrance)
            }
            if showsLiveReply {
                VStack(alignment: .leading, spacing: 6) {
                    replyMessage(assistant.responseText)
                    if isGenerating, pendingUserText != nil {
                        ChatLoadingLine()
                            .id(requestID)
                            .transition(.opacity.animation(.easeIn(duration: 0.35).delay(0.25)))
                    }
                }
                .id(assistant.responseText)
                .transition(messageEntrance)
            }
            Color.clear
                .frame(height: 1)
                .id(Self.threadBottomID)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .animation(.easeOut(duration: 0.32), value: threadScrollKey)
    }

    private func userMessage(_ text: String) -> some View {
        Text(text)
            .font(.body.weight(.medium))
            .foregroundStyle(DeskTheme.accent)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, 32)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("You: \(text)")
    }

    private func replyMessage(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 16, weight: .regular, design: .rounded))
            .foregroundStyle(.white.opacity(0.9))
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("MA Desk: \(text)")
    }

    /// Moves a finished turn into this profile's thread and into the model's
    /// short memory. Callers have already checked that the reply belongs to
    /// the profile that is active now.
    private func recordTurn(user: String, reply: String, clip: DeskClip? = nil) {
        if assistant.readReplies && !assistant.isQuietMode && !assistant.isSleeping && !speech.isListening
            && ![CharacterState.refusal, .humming].contains(assistant.characterState) {
            performer.speak(reply, clip: clip)
        }
        chatMemory.remember(user: user, assistant: reply)
        assistant.chatThreads.append(user: user, reply: reply, profileID: assistant.activeProfileID)
        pendingUserText = nil
    }

    /// Clears the model's short memory, then reloads the latest turn from the
    /// active profile's thread so "make that shorter" still has something
    /// to refer to after a profile switch or a trip to another page.
    private func restoreChatMemory() {
        chatMemory.reset()
        if let last = HomeChatThreads.lastCompleted(chatTurns) {
            chatMemory.remember(user: last.user, assistant: last.reply)
        }
    }

    // MARK: Bottom input area

    private var compactSpeechText: String {
        if speech.isFinalizing || speech.isStarting { return speech.status }
        return speech.liveText.isEmpty ? "Say “stop listening” to turn off the mic." : speech.liveText
    }

    private var commandPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            if focusedHome || chatOnly {
                if !speech.isListening && !speech.isStarting &&
                    speech.status != "Voice is off." &&
                    speech.status != "Microphone off. Unsent text remains for review." {
                    Text(speech.status)
                        .font(.callout)
                        .foregroundStyle(DeskTheme.mutedText)
                } else if speech.isListening || speech.isStarting || !speech.liveText.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "waveform")
                            .foregroundStyle(DeskTheme.accent)
                        Text(speech.isStarting ? "Starting…" : speech.isListening
                             ? (isGenerating ? "Listening for stop" : "Listening") : "Last heard")
                            .fontWeight(.semibold)
                        Text(compactSpeechText)
                            .foregroundStyle(DeskTheme.mutedText)
                            .lineLimit(2)
                            .truncationMode(.head)
                            .textSelection(.enabled)
                    }
                    .font(.callout)
                }
            } else if speech.isListening || !speech.liveText.isEmpty {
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
                        .lineLimit(2)
                        .truncationMode(.head)
                        .font(.system(size: 22, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                    Capsule()
                        .fill(Color.cyan.opacity(0.85))
                        .frame(width: max(12, 280 * speech.inputLevel), height: 6)
                }
                .padding(12)
                .frame(maxWidth: homeControlsWidth, alignment: .leading)
                .background(DeskTheme.selectedFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            commandButtons
            if !compactHome && !focusedHome && !chatOnly {
                voiceSettings
                    .frame(maxWidth: homeControlsWidth)
            }
        }
        .frame(maxWidth: homeControlsWidth)
    }

    /// Voice options folded away by default. The current voice status stays
    /// visible in the row so you can still see what the mic is doing.
    private var voiceSettings: some View {
        DisclosureGroup(isExpanded: $showVoiceSettings) {
            voiceControls
        } label: {
            HStack(spacing: 8) {
                Label("Voice settings", systemImage: "waveform")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
                Spacer(minLength: 8)
                Text(speech.status)
                    .font(.caption)
                    .foregroundStyle(DeskTheme.accent.opacity(0.85))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .frame(maxWidth: homeControlsWidth, alignment: .leading)
    }

    /// Figma guide: one glass input bar with the send button inside it, the
    /// round mic beside it, and the less-used actions folded into a menu.
    private var commandButtons: some View {
        GlassEffectContainer(spacing: 6) {
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    TextField(
                        chatMemory.awaitingNote ? "Ready when you are. Type the visit." : (compactHome ? "Ask or start a note" : "Ask, follow up, or start a note"),
                        text: Binding(
                            get: { assistant.commandText },
                            set: { draft in
                                guard draft != assistant.commandText else { return }
                                assistant.commandText = draft
                                // Programmatically restored drafts must keep their review alert.
                                guard assistant.characterState.resetsForTyping, !assistant.isSleeping,
                                      !isGenerating, !speech.isListening, !speech.isStarting else { return }
                                expressionResetTask?.cancel()
                                assistant.characterState = .idle
                            }
                        )
                    )
                    .accessibilityIdentifier("home.command")
                    .textFieldStyle(.plain)
                    .font(.system(size: 16))
                    .disabled(speech.isListening || speech.isStarting)
                    // A successful reply can arrive after typing has already begun.
                    .onChange(of: isGenerating) { _, generating in
                        if !generating, assistant.characterState == .happy, !assistant.commandText.isEmpty,
                           !assistant.isSleeping, !speech.isListening, !speech.isStarting {
                            assistant.characterState = .idle
                        }
                    }
                    .onSubmit {
                        submitHomeInput()
                    }

                    if isGenerating {
                        ProgressView().controlSize(.small)
                        Button("Stop") { cancelGeneration() }
                            .buttonStyle(.plain)
                            .foregroundStyle(DeskTheme.warning)
                            .help("Stop the current reply")
                    } else {
                        Button {
                            submitHomeInput()
                        } label: {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(Color.black.opacity(0.8))
                                .frame(width: 32, height: 32)
                                .background(DeskTheme.accent, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(.return, modifiers: .command)
                        .help("Ask")
                        .accessibilityLabel("Ask")
                    }
                }
                .padding(.leading, 18)
                .padding(.trailing, 7)
                .frame(height: 46)
                .glassEffect(.regular, in: Capsule())

                Button {
                    assistant.readReplies.toggle()
                } label: {
                    Image(systemName: assistant.readReplies ? "speaker.wave.2.fill" : "speaker.slash")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(assistant.readReplies ? DeskTheme.accent : Color.primary)
                        .frame(width: 46, height: 46)
                        .glassEffect(.regular.tint(assistant.readReplies ? DeskTheme.accent.opacity(0.18) : nil).interactive(), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Spoken replies")
                .accessibilityValue(assistant.readReplies ? "On" : "Off")
                .help(assistant.readReplies ? "Turn off spoken replies" : "Read replies aloud when the mic is off")

                Button {
                    toggleHomeVoice()
                } label: {
                    Image(systemName: (speech.isListening || speech.isStarting) ? "mic.fill" : "mic")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle((speech.isListening || speech.isStarting) ? Color.red : DeskTheme.accent)
                        .frame(width: 46, height: 46)
                        .glassEffect(.regular.tint((speech.isListening || speech.isStarting) ? Color.red.opacity(0.2) : nil).interactive(), in: Circle())
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .help(speech.status)
                .accessibilityLabel((speech.isListening || speech.isStarting) ? "Stop listening" : "Start listening")

                Menu {
                    if focusedHome {
                        #if os(macOS)
                        ForEach([AppSection.practiceCases, .tasks, .timers, .icd10, .cpt]) { section in
                            Button(section.title) { onOpen(section) }
                        }
                        Divider()
                        #endif
                    } else if !chatOnly && !chatTurns.isEmpty {
                        Button("Focus conversation", systemImage: "bubble.left") { showingDashboard = false }
                    }
                    if compactHome || focusedHome || chatOnly {
                        Button("Browse cases", systemImage: "folder") { homeSheet = .cases }
                        Button("Voice settings", systemImage: "waveform") { homeSheet = .voice }
                        Divider()
                    }
                    Button("Clear", systemImage: "eraser") { clearHomeScreen() }
                    Divider()
                    Button(
                        assistant.isQuietMode ? "Turn off quiet mode" : "Quiet mode",
                        systemImage: assistant.isQuietMode ? "speaker.wave.2.fill" : "speaker.slash.fill"
                    ) {
                        if assistant.isQuietMode {
                            assistant.disableQuietMode()
                        } else {
                            assistant.enableQuietMode()
                        }
                    }
                    Button(
                        assistant.isSleeping ? "Wake up" : "Sleep mode",
                        systemImage: assistant.isSleeping ? "sun.max.fill" : "moon.fill"
                    ) {
                        if assistant.isSleeping {
                            assistant.wakeUp()
                        } else {
                            assistant.enableSleepMode()
                        }
                    }
                } label: {
                    Image(systemName: assistant.isSleeping ? "moon.fill" : (assistant.isQuietMode ? "speaker.slash.fill" : "ellipsis"))
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 46, height: 46)
                        .glassEffect(.regular.interactive(), in: Circle())
                        .contentShape(Circle())
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("More Home actions")
                .help("Clear, quiet mode, sleep mode")
            }
        }
        .frame(maxWidth: homeControlsWidth)
    }

    /// Task widget: pops in only while there are unfinished tasks. Shows the
    /// first three; the Tasks page has the full list.
    private var taskPanel: some View {
        let open = assistant.tasks.filter { !$0.isComplete }
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("Tasks", systemImage: "checklist")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.65))
                    .labelStyle(DeskWidgetLabelStyle())

                Spacer(minLength: 8)

                Text("\(open.count) left")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.55))
            }

            ForEach(open.prefix(3)) { task in
                Button {
                    assistant.toggleTask(task)
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Image(systemName: "circle")
                            .foregroundStyle(.white.opacity(0.65))
                        Text(task.title)
                            .font(.callout.weight(.medium))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Mark \(task.title) done")
            }

            if open.count > 3 {
                Text("+\(open.count - 3) more on the Tasks page")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .deskCard(padding: 0)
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
        performer.stop()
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

        // Safety net: if the last turn ended on a path that didn't record
        // it, keep it in the thread with the reply that was showing.
        if let unfinished = pendingUserText {
            recordTurn(user: unfinished, reply: assistant.responseText)
        }
        showingDashboard = false
        pendingUserText = input

        if assistant.isSleeping {
            assistant.submitCommand(cases: profileCases)
            recordTurn(user: input, reply: assistant.responseText)
            return
        }

        if HomeTurnRouter.isFreshPrompt(input) {
            assistant.commandText = ""
            clearHomeScreen()
            return
        }

        let voiceCommand = input.lowercased().trimmingCharacters(in: .punctuationCharacters)
        let voiceCommands = ["turn on voice": true, "turn voice on": true, "voice on": true,
                             "turn off voice": false, "turn voice off": false, "voice off": false]
        if !chatMemory.awaitingNote, let enabled = voiceCommands[voiceCommand] {
            assistant.commandText = ""
            assistant.readReplies = enabled
            if enabled { speech.stop() }
            finishTurn(input, enabled ? "Spoken replies are on." : "Spoken replies are off.", state: .idle)
            return
        }

        if !chatMemory.awaitingNote, let fact = CareTopic.reply(input) {
            assistant.commandText = ""
            finishTurn(input, fact, state: .idle)
            return
        }

        if !chatMemory.awaitingNote, let clip = DeskClip.spokenRequest(input) {
            assistant.commandText = ""
            if fromVoice && assistant.readReplies && !assistant.isQuietMode { speech.stop() }
            finishTurn(input, clip.caption, state: .idle, clip: clip)
            return
        }

        // "Show me your angry face": show the expression, then relax back to idle.
        if !chatMemory.awaitingNote, let expression = CharacterState.requestedExpression(in: input) {
            assistant.commandText = ""
            let song = DeskSong.requested(in: input)
            let reply = song?.caption ?? expressionReply(for: expression)
            finishTurn(input, reply, state: expression)
            var duration = song?.duration ?? 5
            if !assistant.isQuietMode && (expression == .refusal || expression == .humming) {
                speech.stop()
                if let song { duration = performer.hum(song) } else { performer.speak(reply) }
            }
            expressionResetTask?.cancel()
            expressionResetTask = Task { @MainActor in
                try? await Task.sleep(for: .seconds(duration))
                guard !Task.isCancelled, assistant.characterState == expression else { return }
                assistant.characterState = assistant.isSleeping ? .sleeping : .idle
            }
            return
        }

        // "Start a note" waits. The next sentence is the visit, and only then is a case saved.
        if chatMemory.awaitingNote {
            assistant.commandText = ""
            let visit = PracticeNoteChatRouter.narrative(from: input)
            if visit.holdForReview {
                holdCodingRequest(input)
                return
            }
            let repeatedStart = PracticeNoteChatRouter.isWaitingStart(input)
            if repeatedStart || input.count < 12 {
                if !repeatedStart {
                    assistant.commandText = input
                }
                finishTurn(input, "Ready when you are. Tell me the visit in the next message, or say “clear” to stop.", state: .idle)
                return
            }
            chatMemory.finishNoteIntake()
            beginPracticeNote(.start(visit), user: input)
            return
        }

        if PracticeNoteChatRouter.isWaitingStart(input) {
            assistant.commandText = ""
            chatMemory.expectNote()
            finishTurn(input, "Okay. Ready when you are.", state: .happy)
            return
        }

        // "Check my note": the student-template checks run in app code, not in the model.
        if PracticeNoteRubric.isCheckCommand(input) {
            assistant.commandText = ""
            let reply = currentChatCase.map { PracticeNoteRubric.report(for: $0) }
                ?? "No practice case is open, so there is nothing to check. Open a saved case or start a note first. Nothing was changed."
            finishTurn(input, reply, state: currentChatCase == nil ? .concerned : .idle)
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
            recordTurn(user: input, reply: assistant.responseText)
        }
    }

    private func clearHomeScreen() {
        showingDashboard = false
        // Drop the running turn first so cancelGeneration doesn't file it.
        pendingUserText = nil
        cancelGeneration()
        assistant.chatThreads.clear(profileID: assistant.activeProfileID)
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
        case .hearts: return "♡ Right back at you!"
        case .refusal: return "I’m sorry, \(assistant.selectedUser). I’m afraid I can’t do that."
        case .thinking: return "(• •) Hmm, let me think…"
        case .idle: return "Ready when you are."
        case .curious: return "Okay, now I need to know how that works."
        case .excited: return "Oh, this is my favorite part!"
        case .embarrassed: return "Yep. I heard that pun too."
        case .concerned: return "I’m listening. Let’s take it one step at a time."
        case .hyperfocused: return "One thing at a time. I’m all in."
        case .happy: return "ヽ(^▽^)/ Yay!"
        case .cute: return "(UωU) Hehe."
        case .sleeping: return "(- -) So sleepy… say “wake up” if you need me."
        default: return "Like this?"
        }
    }

    private func finishTurn(_ user: String, _ reply: String, state: CharacterState, clip: DeskClip? = nil) {
        assistant.responseText = reply
        assistant.characterState = state
        recordTurn(user: user, reply: reply, clip: clip)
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
        let visit = PracticeVisitType(stored: item.visitType)
        let vitals = PracticeVitalsStore.load(item.vitalsData).summary
        // New template fields are capped so long notes still fit the on-device model.
        func capped(_ text: String) -> String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return "not entered" }
            return trimmed.count > 400 ? String(trimmed.prefix(400)) + "…" : trimmed
        }
        return """
        Title: \(item.title)
        Identifier: \(item.identifier)
        Visit type: \(visit == .notSet ? "not chosen" : visit.title)
        Reason: \(item.reasonForVisit)
        History: \(item.hpi)
        Past medical history: \(capped(item.pastHistory))
        Family history: \(capped(item.familyHistory))
        Social history: \(capped(item.socialHistory))
        ROS: \(ros.isEmpty ? "nothing selected" : ros)
        Vital signs: \(vitals.isEmpty ? "not entered" : vitals)
        Exam: \(exam.isEmpty ? "nothing selected" : exam)
        Diagnostic results: \(capped(item.diagnosticResults))
        Assessment: \(item.assessment)
        Plan: \(item.plan)
        ICD-10-CM references: \(icd.isEmpty ? "none" : icd)
        CPT practice codes: \(cpt.isEmpty ? "none" : cpt)
        Template check, computed by the app from the student SOAP template:
        \(PracticeNoteRubric.aiSummary(for: item))
        """
    }

    private func generateReply(_ input: String, revising: Bool = false) {
        guard !input.isEmpty else { return }
        let id = UUID()
        let profile = assistant.activeProfileID
        let earlierUser = chatMemory.lastUser
        let earlierReply = chatMemory.lastAssistant
        // A few shortened turns before the previous one, from this profile only.
        let earlierTurns = HomeChatThreads.earlierTurns(
            assistant.chatThreads.turns(for: profile),
            limit: 3
        )
        let style = chatMemory.style
        let tasks = input.lowercased().contains("task") ? deskTaskContext() : "Not requested."
        let caseContext = revising
            ? "Not requested. Rewrite the previous reply only."
            : openCaseContext()
        let name = assistant.selectedUser
        requestID = id
        isGenerating = true
        assistant.characterState = .thinking
        assistant.responseText = "Drafting a reply on this device…"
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
                    earlierTurns: earlierTurns,
                    style: style,
                    taskContext: tasks,
                    revising: revising,
                    personName: name
                )
                try Task.checkCancellation()
                guard assistant.acceptsReply(for: profile, request: id, current: requestID) else { return }
                assistant.responseText = answer
                assistant.characterState = .happy
                recordTurn(user: input, reply: answer)
            } catch is CancellationError {
                guard assistant.acceptsReply(for: profile, request: id, current: requestID) else { return }
                let stopped = "On-device reply stopped. Nothing was saved to a practice case."
                assistant.responseText = stopped
                assistant.characterState = .idle
                recordTurn(user: input, reply: stopped)
            } catch {
                guard assistant.acceptsReply(for: profile, request: id, current: requestID) else { return }
                let failed = """
                The on-device model could not answer: \(error.localizedDescription)

                Note, ICD-10, and CPT commands still work. Nothing was saved to a practice case.
                """
                assistant.responseText = failed
                assistant.characterState = .error
                recordTurn(user: input, reply: failed)
            }
        }
    }

    private func searchHomeICD(_ term: String, user: String) {
        let id = UUID()
        let profile = assistant.activeProfileID

        requestID = id
        isGenerating = true
        assistant.characterState = .hyperfocused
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

                guard assistant.acceptsReply(for: profile, request: id, current: requestID) else {
                    return
                }

                let caseNote = caseConversation.currentTitle.map {
                    "\n\nThis search did not change the open case: \($0)."
                } ?? "\n\nNo practice case was changed."
                let reply = answer + caseNote
                assistant.responseText = reply
                assistant.characterState = .idle
                recordTurn(user: user, reply: reply)
            } catch is CancellationError {
                if assistant.acceptsReply(for: profile, request: id, current: requestID) {
                    let stopped = "ICD-10-CM search canceled."
                    assistant.responseText = stopped
                    assistant.characterState = .idle
                    recordTurn(user: user, reply: stopped)
                }
            } catch {
                guard assistant.acceptsReply(for: profile, request: id, current: requestID) else {
                    return
                }

                let failed = """
                Local ICD-10-CM lookup failed:
                \(error)

                No AI-generated code was substituted.
                """
                assistant.responseText = failed
                assistant.characterState = .error
                recordTurn(user: user, reply: failed)
            }
        }
    }

    private func holdCodingRequest(_ input: String) {
        speech.stop()
        assistant.commandText = input
        finishTurn(input, "Check the coding request. Nothing was saved. Review the editable message. Include the visit and label each code, for example “Patient has cough. Add CPT 99214.”", state: .alert)
    }

    private func beginPracticeNote(_ action: PracticeNoteChatAction, user: String) {
        switch action {
        case .start(let visit) where visit.holdForReview:
            holdCodingRequest(user)
            return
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
                guard assistant.acceptsReply(for: profile, request: id, current: requestID) else { return }
                assistant.responseText = message
                assistant.characterState = .happy
                recordTurn(user: user, reply: message)
            } catch is CancellationError {
                guard assistant.acceptsReply(for: profile, request: id, current: requestID) else { return }
                let stopped = "Stopped. Check Practice Cases before starting another draft. A note is saved only if it is listed there."
                assistant.responseText = stopped
                assistant.characterState = .idle
                recordTurn(user: user, reply: stopped)
            } catch {
                guard assistant.acceptsReply(for: profile, request: id, current: requestID) else { return }
                let failed = """
                The practice note could not be finished:
                \(error)

                No AI-generated code was substituted.
                """
                assistant.responseText = failed
                assistant.characterState = .error
                recordTurn(user: user, reply: failed)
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
            let stopped = stoppedMessage(noteTask: noteTask)
            assistant.responseText = stopped
            assistant.characterState = .idle
            // Keep the stopped turn in the thread so the message isn't lost.
            // Thread only: the model's short memory keeps the last real reply,
            // the same as before this change.
            if let pending = pendingUserText {
                assistant.chatThreads.append(user: pending, reply: stopped, profileID: assistant.activeProfileID, stopped: true)
                pendingUserText = nil
            }
        }
    }

    private func stoppedMessage(noteTask: Bool) -> String {
        noteTask
            ? "Stopped. Check Practice Cases before starting another draft. A note is saved only if it is listed there."
            : "Generation stopped. Partial draft discarded."
    }
}

/// Small widget label: cyan icon, muted text (Figma: side widget header).
struct DeskWidgetLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon
                .foregroundStyle(DeskTheme.accent)
            configuration.title
        }
    }
}

#Preview {
    ContentView(assistant: AssistantViewModel(), ai: LocalAIService())
}
