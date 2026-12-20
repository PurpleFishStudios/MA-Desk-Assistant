import SwiftUI

/// Cover the presentation surface, including presented sheets, before snapshots.
#if os(iOS)
import UIKit

struct PrivacyCover: UIViewRepresentable {
    func makeUIView(context: Context) -> Observer { Observer() }
    func updateUIView(_ view: Observer, context: Context) {}

    final class Observer: UIView {
        private let shield = UIView()
        override func didMoveToWindow() {
            super.didMoveToWindow()
            let center = NotificationCenter.default
            center.removeObserver(self)
            shield.removeFromSuperview()
            guard let scene = window?.windowScene else { return }
            for event in [UIScene.willDeactivateNotification, UIScene.didEnterBackgroundNotification] {
                center.addObserver(self, selector: #selector(cover), name: event, object: scene)
            }
            center.addObserver(self, selector: #selector(reveal), name: UIScene.didActivateNotification, object: scene)
            if scene.activationState != .foregroundActive { cover() }
        }

        @objc private func cover() {
            guard let window else { return }
            shield.backgroundColor = UIColor.systemBackground.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
            shield.frame = window.bounds
            shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            shield.isAccessibilityElement = true
            shield.accessibilityLabel = "MA Desk hidden"
            shield.accessibilityViewIsModal = true
            window.addSubview(shield)
        }

        @objc private func reveal() { shield.removeFromSuperview() }
    }
}
#elseif os(macOS)
import AppKit

struct PrivacyCover: NSViewRepresentable {
    func makeNSView(context: Context) -> Observer { Observer() }
    func updateNSView(_ view: Observer, context: Context) {}

    final class Observer: NSView {
        private var shields: [NSView] = []
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            let center = NotificationCenter.default
            center.removeObserver(self)
            reveal()
            guard window != nil else { return }
            center.addObserver(self, selector: #selector(cover), name: NSApplication.willResignActiveNotification, object: nil)
            center.addObserver(self, selector: #selector(reveal), name: NSApplication.didBecomeActiveNotification, object: nil)
            if !NSApp.isActive { cover() }
        }

        @objc private func cover() {
            reveal()
            var target = window
            while let current = target {
                target = current.attachedSheet
                guard let content = current.contentView else { continue }
                let shield = NSView(frame: content.bounds)
                shield.autoresizingMask = [.width, .height]
                shield.wantsLayer = true
                shield.layer?.backgroundColor = NSColor(white: 0.08, alpha: 1).cgColor
                content.addSubview(shield)
                shields.append(shield)
            }
        }

        @objc private func reveal() {
            shields.forEach { $0.removeFromSuperview() }
            shields.removeAll()
        }
    }
}
#endif
