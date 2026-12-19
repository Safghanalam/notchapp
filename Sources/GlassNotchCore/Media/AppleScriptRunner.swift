import Foundation

public struct AppleScriptResult: Sendable {
    public let stringValue: String?
    public let errorCode: Int?
    public let errorMessage: String?

    public var isPermissionDenied: Bool {
        errorCode == -1743
    }
}

/// Runs NSAppleScript safely on a dedicated serial background queue so it never blocks the UI thread.
public final class AppleScriptRunner: Sendable {
    private static let queue = DispatchQueue(label: "com.glassnotch.applescript", qos: .utility)

    public init() {}

    public func run(_ source: String) async -> AppleScriptResult {
        await withCheckedContinuation { continuation in
            Self.queue.async {
                var errorDict: NSDictionary?
                let script = NSAppleScript(source: source)
                let output = script?.executeAndReturnError(&errorDict)

                if let errorDict {
                    let code = errorDict[NSAppleScript.errorNumber] as? Int
                    let message = errorDict[NSAppleScript.errorMessage] as? String
                    continuation.resume(returning: AppleScriptResult(
                        stringValue: nil,
                        errorCode: code,
                        errorMessage: message
                    ))
                } else {
                    continuation.resume(returning: AppleScriptResult(
                        stringValue: output?.stringValue,
                        errorCode: nil,
                        errorMessage: nil
                    ))
                }
            }
        }
    }
}
