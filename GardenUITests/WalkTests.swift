import XCTest
@MainActor final class WalkTests: XCTestCase { func testOpens() { let a = XCUIApplication(); a.launchArguments = ["-test", "-clean", "-example"]; a.launch(); XCTAssertTrue(a.buttons["leaveExample"].waitForExistence(timeout: 30)) } }
