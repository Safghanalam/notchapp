import Foundation

public struct MeetingLink: Equatable, Sendable {
    public let url: URL
    public let provider: MeetingProvider
}

public enum MeetingLinkParser {
    private static let patterns: [(MeetingProvider, String)] = [
        (.zoom, #"https?://(?:[a-z0-9-]+\.)?zoom\.us/(?:j|my|w)/[^\s<>"')\]}]+"#),
        (.googleMeet, #"https?://meet\.google\.com/[a-z]{3}-[a-z]{4}-[a-z]{3}(?:\?[^\s<>"')\]}]*)?"#),
        (.teams, #"https?://teams\.microsoft\.com/l/meetup-join/[^\s<>"')\]}]+"#),
        (.teams, #"https?://teams\.live\.com/meet/[^\s<>"')\]}]+"#),
        (.webex, #"https?://(?:[a-z0-9-]+\.)?webex\.com/(?:meet|join)/[^\s<>"')\]}]+"#)
    ]

    public static func extract(url: URL?, location: String?, notes: String?) -> MeetingLink? {
        let candidates = [url?.absoluteString, location, notes].compactMap { $0 }
        for text in candidates where !text.isEmpty {
            if let found = extract(from: text) {
                return found
            }
        }
        return nil
    }

    public static func extract(from text: String) -> MeetingLink? {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        for (provider, pattern) in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
                  let match = regex.firstMatch(in: text, options: [], range: range),
                  let swiftRange = Range(match.range, in: text) else {
                continue
            }
            var raw = String(text[swiftRange])
            while let last = raw.last, ".,;:!?".contains(last) {
                raw.removeLast()
            }
            if let url = URL(string: raw) {
                return MeetingLink(url: url, provider: provider)
            }
        }
        return nil
    }
}
