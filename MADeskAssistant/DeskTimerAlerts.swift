//
//  DeskTimerAlerts.swift
//  MADeskAssistant
//
//  What happens when a timer finishes:
//  • App in front: plays a short sound right away.
//  • App in the background or closed window: a system notification
//    ("Room 2 is done") with the same sound.
//
//  Uses Apple's built-in sounds for now. To use your own sound later:
//  1. Add the file to the app target in Xcode (for example
//     "desk-chime.caf"; .caf, .aiff, or .wav, under 30 seconds).
//  2. Set `customSoundFile` below to its exact file name.
//  Nothing else needs to change.
//

import Foundation
import UserNotifications
import AudioToolbox
#if os(macOS)
import AppKit
#else
import UIKit
#endif

enum DeskTimerAlerts {
    /// Your own finish sound, once you make one, e.g. "desk-chime.caf".
    /// nil = Apple's default ("Glass" on Mac, the standard alert tone on
    /// iPhone and iPad).
    static let customSoundFile: String? = nil

    private static var didAskPermission = false

    /// Asks once, the first time you start a timer, whether the app may show
    /// notifications. Saying no only turns off background alerts; the
    /// in-app sound still plays while the app is open.
    static func requestPermissionIfNeeded() {
        guard !didAskPermission else { return }
        didAskPermission = true
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    /// Schedules the "done" notification. Shows the timer's label, so labels
    /// should never contain patient names. `silent` (Quiet or Sleep mode)
    /// keeps the banner but drops the sound.
    static func scheduleFinish(id: UUID, label: String, inSeconds seconds: Int, silent: Bool = false) {
        cancelFinish(id: id)
        guard seconds > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = "\(label) is done"
        content.body = "Timer finished."
        if silent {
            content.sound = nil
        } else if let customSoundFile {
            content.sound = UNNotificationSound(named: UNNotificationSoundName(customSoundFile))
        } else {
            content.sound = .default
        }

        let trigger = UNTimeIntervalNotificationTrigger(
            timeInterval: TimeInterval(seconds),
            repeats: false
        )
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: id.uuidString, content: content, trigger: trigger)
        )
    }

    /// Removes a pending notification (timer paused, changed, or cancelled).
    static func cancelFinish(id: UUID) {
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [id.uuidString])
    }

    /// Plays the finish sound in the app. Only while the app is in front;
    /// otherwise the notification plays it, so you never hear it twice.
    static func playFinishSoundIfActive() {
        #if os(macOS)
        guard NSApplication.shared.isActive else { return }
        if let customSoundFile,
           let url = Bundle.main.url(forResource: customSoundFile, withExtension: nil),
           let sound = NSSound(contentsOf: url, byReference: true) {
            sound.play()
            return
        }
        NSSound(named: NSSound.Name("Glass"))?.play()
        #else
        guard UIApplication.shared.applicationState == .active else { return }
        if let customSoundFile,
           let url = Bundle.main.url(forResource: customSoundFile, withExtension: nil) {
            var soundID: SystemSoundID = 0
            AudioServicesCreateSystemSoundID(url as CFURL, &soundID)
            AudioServicesPlayAlertSound(soundID)
            return
        }
        // 1005 is one of Apple's built-in system alert sounds.
        AudioServicesPlayAlertSound(SystemSoundID(1005))
        #endif
    }
}
