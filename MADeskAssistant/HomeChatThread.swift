//
//  HomeChatThread.swift
//  MADeskAssistant
//
//  The Home conversation, one thread per profile. Held in memory only:
//  nothing here is written to SwiftData or UserDefaults, so every thread
//  is gone when the app quits.
//
//  Plain value types with pure functions, so they can be unit tested
//  without a model container or the on-device model.
//

import Foundation

/// One finished exchange: what was typed or said, and the reply shown.
struct HomeChatTurn: Identifiable, Equatable {
    let id: UUID
    let user: String
    let reply: String
    /// True when the turn was cut short (stop, clear, profile switch). Shown
    /// in the thread, but never treated as the reply to revise or remember.
    let isStopped: Bool

    init(id: UUID = UUID(), user: String, reply: String, isStopped: Bool = false) {
        self.id = id
        self.user = user
        self.reply = reply
        self.isStopped = isStopped
    }
}

/// Every profile's Home thread, keyed by profile ID.
struct HomeChatThreads: Equatable {
    /// Turns kept per profile. Older turns drop off the top.
    static let maxTurns = 40
    /// Longest stored message or reply, in characters.
    static let maxStoredCharacters = 4_000

    private var threads: [String: [HomeChatTurn]] = [:]

    func turns(for profileID: String) -> [HomeChatTurn] {
        threads[Self.key(profileID)] ?? []
    }

    /// Adds a finished turn to one profile's thread. Empty text is ignored.
    mutating func append(user: String, reply: String, profileID: String, stopped: Bool = false) {
        let key = Self.key(profileID)
        let userText = Self.cleaned(user)
        let replyText = Self.cleaned(reply)
        guard !key.isEmpty, !userText.isEmpty, !replyText.isEmpty else { return }
        var list = threads[key] ?? []
        list.append(HomeChatTurn(user: userText, reply: replyText, isStopped: stopped))
        threads[key] = Self.trimmed(list, maxTurns: Self.maxTurns)
    }

    /// Empties one profile's thread. Other profiles are untouched.
    mutating func clear(profileID: String) {
        threads[Self.key(profileID)] = nil
    }

    // MARK: Pure helpers

    static func key(_ profileID: String) -> String {
        profileID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func cleaned(_ text: String) -> String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.count > maxStoredCharacters ? String(value.prefix(maxStoredCharacters)) + "…" : value
    }

    /// Keeps the newest `maxTurns` turns, in order.
    static func trimmed(_ turns: [HomeChatTurn], maxTurns: Int) -> [HomeChatTurn] {
        guard maxTurns > 0 else { return [] }
        return turns.count > maxTurns ? Array(turns.suffix(maxTurns)) : turns
    }

    /// The latest turn that finished normally, or nil. This is the one the
    /// model's short memory holds, and the one "make that shorter" revises.
    static func lastCompleted(_ turns: [HomeChatTurn]) -> HomeChatTurn? {
        turns.last { !$0.isStopped }
    }

    /// Completed turns before the latest completed one, newest last, at most
    /// `limit`. The latest completed turn is already sent to the model on its
    /// own ("Previous message" / "Your previous reply"), so it is left out
    /// here. Stopped turns are skipped.
    static func earlierTurns(_ turns: [HomeChatTurn], limit: Int) -> [HomeChatTurn] {
        let completed = turns.filter { !$0.isStopped }
        guard limit > 0, completed.count > 1 else { return [] }
        return Array(completed.dropLast().suffix(limit))
    }

    /// Formats earlier turns for the model prompt, oldest first.
    /// Each side is shortened, and `removing` (the app's safety footer) is
    /// taken out of replies so it isn't repeated back to the model.
    static func promptHistory(
        _ turns: [HomeChatTurn],
        userLimit: Int = 240,
        replyLimit: Int = 360,
        removing footer: String = ""
    ) -> String {
        guard !turns.isEmpty else { return "None." }
        return turns.map { turn in
            "Them: \(shortened(turn.user, limit: userLimit))\nYou: \(shortened(stripping(footer, from: turn.reply), limit: replyLimit))"
        }
        .joined(separator: "\n\n")
    }

    static func stripping(_ footer: String, from text: String) -> String {
        guard !footer.isEmpty else { return text }
        return text.replacingOccurrences(of: footer, with: "")
    }

    static func shortened(_ text: String, limit: Int) -> String {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return "(nothing)" }
        return value.count > limit ? String(value.prefix(limit)) + "…" : value
    }
}
