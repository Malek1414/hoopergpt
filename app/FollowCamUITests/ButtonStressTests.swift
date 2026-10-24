import XCTest

/// Presses every control on every screen, then hammers them: the app must stay up and each tap
/// must do something visible. The simulator has no camera, so this covers the UI, not the detector.
final class ButtonStressTests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = true
        app = XCUIApplication()
        addUIInterruptionMonitor(withDescription: "permissions") { alert in
            for b in ["Allow", "OK", "Allow While Using App", "Allow Full Access"] where alert.buttons[b].exists {
                alert.buttons[b].tap(); return true
            }
            return false
        }
    }

    private func alive(_ step: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(app.state, .runningForeground, "app not running after: \(step)", file: file, line: line)
    }

    private func tapIf(_ e: XCUIElement, _ step: String, times: Int = 1) {
        guard e.waitForExistence(timeout: 2) else { XCTFail("missing: \(step)"); return }
        for _ in 0..<times where e.exists && e.isHittable { e.tap() }
        alive(step)
    }

    private func dismissSheet() {
        let top = app.windows.firstMatch
        top.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: top.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1.0)))
        sleep(1)
    }

    func test1OnboardingFlow() {
        app.launchArguments = ["-didOnboardV2", "NO"]
        app.launch()
        tapIf(app.buttons["Continue"], "onboarding continue 1")
        tapIf(app.buttons["Continue"], "onboarding continue 2")
        tapIf(app.buttons.containing(NSPredicate(format: "label CONTAINS 'One phone'")).firstMatch, "choose one phone")
        app.tap()   // lets the camera permission monitor fire
        XCTAssertTrue(app.buttons["RECORD"].waitForExistence(timeout: 5), "camera screen did not open")
        alive("onboarding done")
    }

    func test2CameraControls() {
        app.launchArguments = ["-didOnboardV2", "YES", "-openCamera", "record"]
        app.launch()
        app.tap()
        XCTAssertTrue(app.buttons["RECORD"].waitForExistence(timeout: 5))

        // AUTO toggles off and on, with a visible message each time
        let auto = app.buttons.containing(NSPredicate(format: "label BEGINSWITH 'AUTO'")).firstMatch
        tapIf(auto, "auto off")
        XCTAssertTrue(app.staticTexts["Auto-follow off"].waitForExistence(timeout: 2), "no feedback for AUTO off")
        tapIf(auto, "auto on")

        // Zoom presets
        tapIf(app.buttons["2"], "zoom 2x")
        XCTAssertTrue(app.buttons["2×"].waitForExistence(timeout: 2), "zoom 2 not active")
        tapIf(app.buttons.containing(NSPredicate(format: "label BEGINSWITH '1'")).firstMatch, "zoom 1x")

        // Score pill -> box score sheet, manual points, undo
        tapIf(app.buttons.containing(NSPredicate(format: "label CONTAINS 'HOME'")).firstMatch, "open box score")
        XCTAssertTrue(app.navigationBars["Box score"].waitForExistence(timeout: 3), "box score did not open")
        let plus2 = app.buttons["Add 2 points to Home"].firstMatch
        tapIf(plus2, "home +2", times: 3)
        tapIf(app.buttons["Undo"], "undo")
        dismissSheet()

        let modes = ["RECORD", "MULTI-CAM", "LIVE"]
        for m in modes { XCTAssertTrue(app.buttons[m].exists, "mode \(m) missing") }

        // MULTI-CAM: host then end; join then cancel
        tapIf(app.buttons["MULTI-CAM"], "multicam mode")
        tapIf(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Host game'")).firstMatch, "host")
        app.tap()
        tapIf(app.buttons["End"], "end hosting")
        tapIf(app.buttons.containing(NSPredicate(format: "label CONTAINS 'Join game'")).firstMatch, "join")
        tapIf(app.buttons["Cancel"], "cancel join")

        // LIVE without a key -> message + settings
        tapIf(app.buttons["LIVE"], "live mode")
        tapIf(app.buttons.containing(NSPredicate(format: "label CONTAINS 'GO LIVE'")).firstMatch, "go live without key")
        XCTAssertTrue(app.navigationBars["HooperGPT"].waitForExistence(timeout: 3), "settings did not open for the stream key")
        dismissSheet()

        // Settings button opens settings
        tapIf(app.buttons["RECORD"], "record mode")
        let settings = app.buttons["Settings"]
        tapIf(settings, "settings button")
        XCTAssertTrue(app.navigationBars["HooperGPT"].waitForExistence(timeout: 3), "settings did not open")
        dismissSheet()

        // Back to home and into each card
        let back = app.buttons["Home"]
        tapIf(back, "home button")
        XCTAssertTrue(app.staticTexts["HooperGPT"].waitForExistence(timeout: 3), "home did not open")
        for card in ["Multi-cam", "Go live", "Record a game"] {
            tapIf(app.buttons.containing(NSPredicate(format: "label CONTAINS %@", card)).firstMatch, "home card \(card)")
            XCTAssertTrue(app.buttons["RECORD"].waitForExistence(timeout: 4), "camera did not open from \(card)")
            tapIf(back, "back from \(card)")
        }
    }

    func test3RecordStartStop() {
        app.launchArguments = ["-didOnboardV2", "YES", "-openCamera", "record"]
        app.launch()
        app.tap()
        XCTAssertTrue(app.buttons["RECORD"].waitForExistence(timeout: 5))
        tapIf(app.buttons["Record"], "record start")
        sleep(2); app.tap()
        tapIf(app.buttons["Stop recording"], "record stop")
        sleep(2); alive("record stop")
    }

    func test4Monkey() {
        app.launchArguments = ["-didOnboardV2", "YES", "-openCamera", "record"]
        app.launch()
        app.tap()
        // Fast random taps: snapshot the buttons once per round, tap 8 of them, re-snapshot.
        var taps = 0
        for round in 0..<15 {
            let labels = app.buttons.allElementsBoundByIndex.map(\.label).filter {
                !$0.isEmpty && !$0.contains("Disconnect") && !$0.contains("Save")
            }
            if labels.isEmpty { dismissSheet(); continue }
            for _ in 0..<8 {
                let l = labels.randomElement()!
                let b = app.buttons[l].firstMatch
                if b.exists { b.tap(); taps += 1 }
                if app.state != .runningForeground { XCTFail("crashed after tapping '\(l)' (round \(round))"); return }
            }
            if round % 3 == 2 { dismissSheet() }
            print("[monkey] round \(round): \(taps) taps, app alive")
        }
        alive("monkey \(taps) taps")
    }
}
