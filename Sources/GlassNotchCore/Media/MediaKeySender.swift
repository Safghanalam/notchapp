import AppKit
import Foundation

public enum MediaKey: Int32, Sendable {
    case playPause = 16 // NX_KEYTYPE_PLAY
    case next = 17      // NX_KEYTYPE_NEXT
    case previous = 18  // NX_KEYTYPE_PREVIOUS
}

/// Sends standard macOS NX media key events as a universal transport fallback.
public enum MediaKeySender {
    public static func send(_ key: MediaKey) {
        post(key: key, down: true)
        post(key: key, down: false)
    }

    private static func post(key: MediaKey, down: Bool) {
        let flags = NSEvent.ModifierFlags(rawValue: down ? 0xA00 : 0xB00)
        let data1 = Int((key.rawValue << 16) | (down ? 0xA00 : 0xB00))

        guard let event = NSEvent.otherEvent(
            with: .systemDefined,
            location: .zero,
            modifierFlags: flags,
            timestamp: 0,
            windowNumber: 0,
            context: nil,
            subtype: 8,
            data1: data1,
            data2: -1
        ), let cgEvent = event.cgEvent else {
            return
        }

        cgEvent.post(tap: .cghidEventTap)
    }
}
