import Foundation

/// An RTMP(S) destination: the server URL (scheme, host, app path) and the stream key.
///
/// The key is a secret. It lives only in the Keychain (`StreamTarget.keychainKey`) and in memory.
/// Never print or log `key`, `keychainValue`, or a URL built from them; use `masked` for display.
struct StreamTarget: Equatable {
    /// Keychain account under which `keychainValue` is stored (docs/BROADCAST.md section 4).
    static let keychainKey = "bbb.rtmpURL"
    static let youtube = "rtmp://a.rtmp.youtube.com/live2"
    static let twitch = "rtmp://live.twitch.tv/app"

    /// rtmp:// or rtmps:// with host and app path, e.g. rtmp://a.rtmp.youtube.com/live2
    let server: URL
    let key: String

    /// Trims both fields; rejects an empty key, a scheme other than rtmp/rtmps and a missing host.
    /// A trailing slash on the server is dropped.
    init?(server: String, key: String) {
        var serverText = server.trimmingCharacters(in: .whitespacesAndNewlines)
        let keyText = key.trimmingCharacters(in: .whitespacesAndNewlines)
        while serverText.hasSuffix("/") {
            serverText.removeLast()
        }
        guard !keyText.isEmpty,
              !keyText.contains(where: { $0.isNewline }),
              let url = URL(string: serverText),
              let scheme = url.scheme?.lowercased(), scheme == "rtmp" || scheme == "rtmps",
              let host = url.host, !host.isEmpty else { return nil }
        self.server = url
        self.key = keyText
    }

    /// Restores a target from the string stored in the Keychain ("<server>\n<key>").
    init?(keychainValue: String) {
        let parts = keychainValue.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2 else { return nil }
        self.init(server: String(parts[0]), key: String(parts[1]))
    }

    /// Display form with the key hidden, e.g. "rtmp://a.rtmp.youtube.com/live2/***".
    var masked: String { server.absoluteString + "/***" }

    /// What goes in the Keychain under `StreamTarget.keychainKey`.
    var keychainValue: String { server.absoluteString + "\n" + key }
}

/// Output quality. Both are 30 fps, keyframe every 2 s, H.264 High (auto level), AAC 128 kbps.
enum StreamQuality: String, CaseIterable, Codable {
    case p720
    case p1080

    static let frameRate: Double = 30
    static let keyFrameIntervalSeconds: Int32 = 2
    static let audioBitRate = 128_000

    var videoBitRate: Int {
        switch self {
        case .p720: return 3_000_000
        case .p1080: return 5_000_000
        }
    }

    /// Landscape 1280x720 / 1920x1080, portrait 720x1280 / 1080x1920.
    func videoSize(landscape: Bool) -> CGSize {
        let (long, short): (CGFloat, CGFloat) = self == .p720 ? (1280, 720) : (1920, 1080)
        return landscape ? CGSize(width: long, height: short) : CGSize(width: short, height: long)
    }
}
