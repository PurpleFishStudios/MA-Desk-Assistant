//
//  LocalAIService.swift
//  MADeskAssistant
//
//  Uses the on-device Apple language model. Questions stay on this Mac.
//
//  Each reply uses a fresh LanguageModelSession. A session keeps every
//  earlier prompt in its transcript, so reusing one would carry the open
//  case from one profile into another and would eventually overflow the
//  model's context window. Home already passes the previous message and
//  reply, plus a few shortened earlier turns from the same profile's
//  thread, in each prompt, so no session memory is needed.
//

import Foundation
import FoundationModels
import Observation

@MainActor
@Observable
final class LocalAIService {
    var isLoading = false
    private(set) var statusMessage = "Checking the on-device model."
    private let model = SystemLanguageModel.default

    /// True once the model was found available. Stays false while it is
    /// unavailable, so the next call checks again.
    private var isPrepared = false

    /// An empty, prewarmed session waiting for the next reply. It holds no
    /// transcript, so it is safe to hand to any profile. Used once, then
    /// cleared.
    private var warmSession: LanguageModelSession?

    var isAvailable: Bool {
        if case .available = model.availability { return true }
        return false
    }

    func prepareIfNeeded() async {
        guard !isPrepared else { return }
        isLoading = true
        defer { isLoading = false }
        switch model.availability {
        case .available:
            isPrepared = true
            let session = makeSession()
            session.prewarm()
            warmSession = session
            statusMessage = "On-device Apple model is ready. It answers questions that are not desk commands. Text stays on this Mac."
        case .unavailable(let reason):
            isPrepared = false
            warmSession = nil
            statusMessage = Self.message(for: reason)
        }
    }

    /// Returns a session with an empty transcript for exactly one reply.
    private func freshSession() -> LanguageModelSession {
        if let session = warmSession {
            warmSession = nil
            return session
        }
        return makeSession()
    }

    private func makeSession() -> LanguageModelSession {
        LanguageModelSession(model: model, instructions: Self.instructions)
    }

    func reply(
        to input: String,
        caseContext: String,
        earlierUser: String = "",
        earlierReply: String = "",
        earlierTurns: [HomeChatTurn] = [],
        style: HomeReplyStyle = .usual,
        taskContext: String = "Not requested.",
        revising: Bool = false,
        personName: String = ""
    ) async throws -> String {
        await prepareIfNeeded()
        guard isPrepared else {
            return """
            \(statusMessage)

            Note, ICD-10, and CPT commands still work. Nothing was saved to a practice case.
            """
        }
        let session = freshSession()
        let length: String
        switch style {
        case .brief:
            length = "Use one or two short sentences."
        case .detailed:
            length = "You may use a short paragraph. Stay on the question."
        case .usual:
            length = "Use a few short sentences."
        }
        let focus = revising
            ? "They want the previous reply said again, more simply or more briefly. Do that. Do not switch to the practice case."
            : "Use the previous reply only when their new message refers to it, such as “that”, “the second one”, or “shorter”."
        let who = personName.trimmingCharacters(in: .whitespacesAndNewlines)
        let nameLine = who.isEmpty
            ? "Someone is at the desk."
            : "You are with \(who). Use the name once in a while, not in every sentence."
        let prompt = """
        \(length)
        \(focus)
        \(nameLine)
        Be calm, warm, and precise. Answer the new message first. Bring up the open case only when the new message is about the note or the case. Offer one next step when they seem stuck.
        Do not list commands unless they asked what you can do. Do not imitate a film character.

        Earlier in this chat, oldest first, shortened. Use it only when the new message refers back to it:
        \(HomeChatThreads.promptHistory(earlierTurns, removing: Self.safetyLine))

        Previous message:
        \(Self.promptText(earlierUser, limit: 500))

        Your previous reply:
        \(Self.promptText(earlierReply, limit: 1_200))

        Open fictional practice case, retrieved by the app:
        \(caseContext)

        Desk tasks, retrieved by the app. Suggest an order only if they asked about tasks. Do not say a task was completed.
        \(taskContext)

        New message:
        \(input)
        """
        let response = try await session.respond(to: prompt)
        let text = response.content.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty {
            return "I didn't get a reply back. Nothing was saved."
        }
        // The safety reminder is shown once under the Home conversation
        // (`LocalAIService.safetyNote`), not repeated on every reply.
        return text
    }

    /// Shown once under the Home conversation card.
    static let safetyNote = "Replies are practice material, not a diagnosis or a billing decision. A note changes only when you ask."

    /// The footer older replies in this session may still end with. Still
    /// stripped from prompt text so it is never fed back to the model.
    private static let safetyLine = "I have not changed the note. This is practice material, not a diagnosis or a billing decision."

    private static func promptText(_ text: String, limit: Int) -> String {
        var value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let footer = safetyLine
        if let range = value.range(of: footer) {
            value.removeSubrange(range)
        }
        value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return "None." }
        if value.count > limit {
            return String(value.prefix(limit)) + "…"
        }
        return value
    }

    private static let instructions = """
    You are MA Desk, a calm presence at the desk. You are warm and precise, like a trusted colleague who stays nearby.
    Speak in plain sentences. No slang, no catchphrases, and no film characters.
    The app already chose which case and which tasks you can see. For the case and the tasks, use only that text.
    General questions come first. If they ask what a term or abbreviation means, or how part of a SOAP note or a desk routine works, answer it directly in plain words, for example “HPI stands for History of Present Illness.” Do not mention the open case or a blank note in that answer. If you are not sure of a meaning, say so instead of guessing.
    If they ask about the note or the case and no case is open, say so gently and do not invent a note.
    You cannot change a note, choose a diagnosis, choose a billing code, or mark a task complete.
    If they ask you to save or add something, tell them the sentence that does it, such as “Start a note” or “Add CPT 99213”, and do not claim it was saved.
    When they ask about the note and something is missing from it, name it kindly and offer to stay on that part.
    The open case may include a template check that the app computed from the student SOAP template. Treat its lines as correct and do not count or grade the note yourself.
    When they ask how to improve the note, start with the MISSING lines, then the REVIEW lines, most important first. Name the section, then suggest the question they could ask the fictional patient to fill the gap.
    For an episodic visit, suggest questions that help rule the listed differential diagnoses in or out.
    Never invent citations, references, ICD-10 codes, medication doses, exam findings, or patient answers. If a citation is needed, say the note needs one from their own sources.
    For the full checklist, tell them to say “check my note”.
    If there is no previous reply and they refer to one, say you do not have one yet.
    Every clinical detail is fictional practice material, not medical advice.
    """

    private static func message(for reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .appleIntelligenceNotEnabled:
            return "Apple Intelligence is turned off, so the on-device model cannot answer yet. Turn it on in System Settings, then reopen Local AI."
        case .deviceNotEligible:
            return "This Mac cannot run the on-device Apple model. Note, ICD-10, and CPT commands still work."
        case .modelNotReady:
            return "The on-device model is not ready yet. Wait for Apple Intelligence to finish downloading, then reopen Local AI."
        @unknown default:
            return "The on-device model is unavailable. Note, ICD-10, and CPT commands still work."
        }
    }
}
