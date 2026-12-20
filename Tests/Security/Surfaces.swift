import AppKit

// No sheet presentation or on-screen window is needed to exercise the chain.
private final class FixtureWindow: NSWindow {
    var fixtureSheet: NSWindow?
    override var attachedSheet: NSWindow? { fixtureSheet }
}

@main struct Surfaces {
    @MainActor static func main() {
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        precondition(DeskClipboard.copy("Fictional A", to: board))
        precondition(board.string(forType: .string) == "Fictional A")
        precondition(!DeskClipboard.copy(" ", to: board))
        precondition(board.string(forType: .string) == "Fictional A")
        board.clearContents()
        precondition(board.setString("Later copy", forType: .string))
        let generation = board.changeCount
        _ = NSApplication.shared
        func makeWindow() -> FixtureWindow {
            FixtureWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 300),
                          styleMask: [.titled], backing: .buffered, defer: false)
        }
        let window = makeWindow()
        let sheet = makeWindow()
        window.fixtureSheet = sheet
        let surfaces = [window.contentView!, sheet.contentView!]
        for surface in surfaces {
            surface.addSubview(NSTextField(labelWithString: "Fictional private note"))
        }
        let observer = PrivacyCover.Observer()
        surfaces[0].addSubview(observer)
        func emit(_ name: Notification.Name) {
            NotificationCenter.default.post(name: name, object: NSApp)
        }
        emit(NSApplication.didBecomeActiveNotification)
        let originals = surfaces.map { $0.subviews }
        emit(NSApplication.willResignActiveNotification)
        emit(NSApplication.willResignActiveNotification)
        for (index, surface) in surfaces.enumerated() {
            surface.setFrameSize(NSSize(width: 610, height: 420))
            precondition(surface.subviews.count == originals[index].count + 1)
            let top = surface.subviews.last!
            precondition(top.frame == surface.bounds && !top.isHidden && top.alphaValue == 1)
            precondition(top.layer?.backgroundColor?.alpha == 1)
        }
        emit(NSApplication.didBecomeActiveNotification)
        precondition(surfaces.map { $0.subviews } == originals)
        print("PASS opaque Mac window and simulated sheet covers, resize, restore")
        precondition(board.changeCount == generation && board.string(forType: .string) == "Later copy")
        print("PASS explicit private-board copy, rejected blank, later content retained")
    }
}
