import XCTest
@testable import FollowCam

final class StreamTargetTests: XCTestCase {
    func testParsesServerAndKey() throws {
        let target = try XCTUnwrap(StreamTarget(server: "  rtmp://a.rtmp.youtube.com/live2 ", key: " abcd-1234 \n"))
        XCTAssertEqual(target.server.absoluteString, "rtmp://a.rtmp.youtube.com/live2")
        XCTAssertEqual(target.server.host, "a.rtmp.youtube.com")
        XCTAssertEqual(target.key, "abcd-1234")
    }

    func testAcceptsRtmps() throws {
        let target = try XCTUnwrap(StreamTarget(server: "rtmps://live-api-s.facebook.com:443/rtmp", key: "k"))
        XCTAssertEqual(target.server.scheme, "rtmps")
        XCTAssertEqual(target.server.port, 443)
    }

    func testRejectsEmptyKey() {
        XCTAssertNil(StreamTarget(server: StreamTarget.youtube, key: ""))
        XCTAssertNil(StreamTarget(server: StreamTarget.youtube, key: "   \n"))
    }

    func testRejectsOtherSchemes() {
        XCTAssertNil(StreamTarget(server: "http://a.rtmp.youtube.com/live2", key: "k"))
        XCTAssertNil(StreamTarget(server: "srt://example.com:9000", key: "k"))
        XCTAssertNil(StreamTarget(server: "a.rtmp.youtube.com/live2", key: "k"))
    }

    func testRejectsMissingHost() {
        XCTAssertNil(StreamTarget(server: "rtmp://", key: "k"))
        XCTAssertNil(StreamTarget(server: "rtmp:///live2", key: "k"))
        XCTAssertNil(StreamTarget(server: "", key: "k"))
    }

    func testStripsTrailingSlash() throws {
        let target = try XCTUnwrap(StreamTarget(server: "rtmp://live.twitch.tv/app/", key: "k"))
        XCTAssertEqual(target.server.absoluteString, "rtmp://live.twitch.tv/app")
        XCTAssertEqual(target, StreamTarget(server: "rtmp://live.twitch.tv/app", key: "k"))
    }

    func testMaskHidesKey() throws {
        let target = try XCTUnwrap(StreamTarget(server: StreamTarget.youtube, key: "secret-key-123"))
        XCTAssertEqual(target.masked, "rtmp://a.rtmp.youtube.com/live2/***")
        XCTAssertFalse(target.masked.contains("secret"))
    }

    func testKeychainRoundTrip() throws {
        let target = try XCTUnwrap(StreamTarget(server: StreamTarget.twitch, key: "live_123_abc"))
        XCTAssertEqual(target.keychainValue, "rtmp://live.twitch.tv/app\nlive_123_abc")
        XCTAssertEqual(StreamTarget(keychainValue: target.keychainValue), target)
        XCTAssertNil(StreamTarget(keychainValue: "rtmp://live.twitch.tv/app"))
        XCTAssertNil(StreamTarget(keychainValue: "rtmp://live.twitch.tv/app\n"))
        XCTAssertEqual(StreamTarget.keychainKey, "bbb.rtmpURL")
    }

    func testPlatformConstants() throws {
        XCTAssertEqual(StreamTarget.youtube, "rtmp://a.rtmp.youtube.com/live2")
        XCTAssertEqual(StreamTarget.twitch, "rtmp://live.twitch.tv/app")
        XCTAssertNotNil(StreamTarget(server: StreamTarget.youtube, key: "k"))
        XCTAssertNotNil(StreamTarget(server: StreamTarget.twitch, key: "k"))
    }

    func testQualitySizes() {
        XCTAssertEqual(StreamQuality.p720.videoSize(landscape: true), CGSize(width: 1280, height: 720))
        XCTAssertEqual(StreamQuality.p720.videoSize(landscape: false), CGSize(width: 720, height: 1280))
        XCTAssertEqual(StreamQuality.p1080.videoSize(landscape: true), CGSize(width: 1920, height: 1080))
        XCTAssertEqual(StreamQuality.p1080.videoSize(landscape: false), CGSize(width: 1080, height: 1920))
        XCTAssertEqual(StreamQuality.p720.videoBitRate, 3_000_000)
        XCTAssertEqual(StreamQuality.p1080.videoBitRate, 5_000_000)
    }
}
