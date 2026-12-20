#if os(macOS)
import AppKit

@MainActor
enum DeskClipboard {
    // Explicit copies only. AppKit has no atomic "clear if still ours".
    // Never schedule a second write, even after checking the change count.
    @discardableResult
    static func copy(_ text: String, to board: NSPasteboard = .general) -> Bool {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
        let item = NSPasteboardItem()
        guard item.setString(text, forType: .string) else { return false }
        board.prepareForNewContents(with: .currentHostOnly)
        return board.writeObjects([item])
    }
}
#endif
