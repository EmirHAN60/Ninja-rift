import XCTest

/// A real reminder in the simulator: the switch, the question of iOS, and the message on the home screen.
@MainActor
final class ReminderUITests: XCTestCase {
    func testASwitchedOnReminderArrives() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication(), home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        app.launchArguments = ["-AppleLanguages", "(en)", "-remindAfter", "15"]
        app.launch()
        let off = app.buttons["Reminders: off"]
        XCTAssertTrue(off.waitForExistence(timeout: 40))
        XCTAssertTrue(app.frame.contains(off.frame), "The switch fits on the screen")
        off.tap()
        let allow = home.buttons["Allow"]
        XCTAssertTrue(allow.waitForExistence(timeout: 20), "iOS asks")
        allow.tap()
        XCTAssertTrue(app.buttons["Reminders: on"].waitForExistence(timeout: 20))
        XCUIDevice.shared.press(.home)
        let message = home.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Clear a stage and earn gems'")).firstMatch
        XCTAssertTrue(message.waitForExistence(timeout: 60), "The reminder arrives")
        app.activate()
        let on = app.buttons["Reminders: on"]
        XCTAssertTrue(on.waitForExistence(timeout: 20))
        on.tap()
        XCTAssertTrue(off.waitForExistence(timeout: 10))
    }
}
