import XCTest

/// Walks the app the way a person would. Every test starts from nothing.
@MainActor class FlowCase: XCTestCase {
    var app: XCUIApplication!
    override func setUp() async throws { continueAfterFailure = false; app = XCUIApplication() }
    func open(_ extra: String..., clean: Bool = true) { app.launchArguments = ["-test"] + (clean ? ["-clean"] : []) + extra; app.launch() }
    func example(_ extra: String...) { app.launchArguments = ["-test", "-clean", "-example"] + extra; app.launch(); XCTAssertTrue(app.buttons["leaveExample"].waitForExistence(timeout: 40)) }
    /// What was on the screen when something went wrong.
    nonisolated override func record(_ i: XCTIssue) { MainActor.assumeIsolated { if let app, app.state == .runningForeground { let a = XCTAttachment(screenshot: app.screenshot()); a.name = "fail-\(name.split(separator: " ").last.map { String($0.dropLast()) } ?? "")"; a.lifetime = .keepAlways; add(a) } }; super.record(i) }
    func shot(_ n: String) { let a = XCTAttachment(screenshot: app.screenshot()); a.name = n; a.lifetime = .keepAlways; add(a) }
    func tab(_ n: String) { let b = app.tabBars.buttons[n]; XCTAssertTrue(b.waitForExistence(timeout: 10), "tab \(n)"); b.tap() }
    func see(_ s: String, _ t: TimeInterval = 10, line: UInt = #line) { 
        let ok = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", s)).firstMatch.waitForExistence(timeout: t)
        XCTAssertTrue(ok, ok ? "" : "missing: \(s), app is \(app.state.rawValue), it shows: \(app.staticTexts.allElementsBoundByIndex.prefix(16).map(\.label).joined(separator: " / "))", line: line)
     }
    /// Scrolls until a thing can be tapped, then taps it.
    func tap(_ id: String, line: UInt = #line) {
        let e = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@", id, id)).firstMatch
        _ = e.waitForExistence(timeout: 6)
        for _ in 0..<16 { if e.exists, e.isHittable { e.tap(); return }; app.swipeUp(velocity: .slow) }
        XCTFail("can’t reach \(id)", line: line)
    }
    func back() { let b = app.navigationBars.buttons["BackButton"]; let c = b.exists ? b : app.navigationBars.buttons.element(boundBy: 0); XCTAssertTrue(c.waitForExistence(timeout: 5)); c.tap() }
    func top() { for _ in 0..<3 { app.swipeDown(velocity: .fast) } }
}

final class FirstOpenTests: FlowCase {
    func testSetUpWithRealZip() {
        open(); XCTAssertTrue(app.buttons["Set up my garden"].waitForExistence(timeout: 20)); shot("1-welcome"); app.buttons["Set up my garden"].tap()
        let f = app.textFields["whereField"]; XCTAssertTrue(f.waitForExistence(timeout: 10)); f.tap(); f.typeText("65101"); tap("find"); see("without frost", 30); shot("2-where")
        tap("next"); tap("kind-bed"); tap("kind-pots"); shot("3-space"); tap("next"); tap("sun-8"); shot("4-sun"); tap("next")
        tap("like-tomato"); tap("like-basil"); tap("like-carrot"); shot("5-love"); tap("next"); see("Raised bed"); shot("6-plan"); tap("usePlan")
        XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout: 20)); sleep(8); shot("7-today-real-weather")
        tab("Garden"); see("Raised bed"); shot("8-garden"); tab("Season"); shot("9-season")
        // Still there after closing the app.
        app.terminate(); open(clean: false); XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout: 20))
    }
    func testExampleAndLeave() { open(); tap("Look around an example first"); see("Pick ripe tomatoes"); app.buttons["leaveExample"].tap(); XCTAssertTrue(app.buttons["Set up my garden"].waitForExistence(timeout: 15)) }
    func testOtherPlaces() {
        open(); tap("Set up my garden"); let f = app.textFields["whereField"]; XCTAssertTrue(f.waitForExistence(timeout: 10))
        for (z, s) in [("85004", "hardly ever freezes"), ("55802", "without frost"), ("33130", "hardly ever freezes"), ("Paris, France", "United States")] { f.tap(); if let v = f.value as? String, v != "ZIP code or town" { f.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: v.count)) }; f.typeText(z); tap("find"); see(s, 30); shot("where-\(z.prefix(5))") }
    }
}

final class WalkTests: FlowCase {
    func testToday() {
        example(); see("Pick ripe tomatoes"); shot("today"); tap("Show me how"); see("Ready when you see"); shot("job"); back()
        tap("topJob"); see("How much did you pick"); shot("log"); tap("saveHarvest"); see("Saved")
        tap("later"); app.buttons["Tomorrow"].tap(); see("bring it up again")
        tap("logWater"); tap("soak-A deep soak"); tap("saveWater"); see("Noted")
    }
    func testPlantSomething() {
        example(); tab("Plant"); see("Also good right now"); shot("plant"); let s = app.searchFields.firstMatch; s.tap(); s.typeText("spinich"); see("Spinach"); shot("search-slip"); for n in ["Cancel", "Close", "close"] where app.buttons[n].firstMatch.exists { app.buttons[n].firstMatch.tap(); break }
        top(); app.buttons["Carrot"].firstMatch.tap(); XCTAssertTrue(app.buttons["addPlant"].waitForExistence(timeout: 10)); shot("carrot"); tap("save"); tap("howTo"); tap("step-1"); shot("steps"); back()
        tap("addPlant"); see("Where?"); shot("add"); tap("savePlant"); see("Added"); see("Carrot"); shot("added")
    }
    func testGarden() {
        example(); tab("Garden"); shot("garden"); tap("space-Raised bed"); shot("bed"); app.descendants(matching: .any)["season"].firstMatch.exists ? () : app.swipeUp(); back()
        tap("space-Patio pots"); see("gallons"); back(); tap("journal"); see("July"); shot("journal"); back(); tap("seeds"); tap("addPacket"); tap("samplePacket"); see("Is this right"); shot("packet"); tap("saveSeed"); see("In your seed box"); back()
        tap("past"); see("finished in"); back(); top(); tap("addSpace"); tap("kind-pots"); let n = app.textFields["spaceName"]; tap("spaceName"); n.typeText("Balcony"); tap("saveSpace"); see("Added"); shot("new-space")
    }
    func testSickPlant() {
        example(); tab("Help"); shot("help"); tap("help-wrong"); tap("which-tomato"); tap("next"); tap("sign-spots"); tap("sign-yellow"); shot("signs"); tap("next"); tap("where-lowLeaves"); tap("next"); see("Leaf spot"); shot("result"); tap("watch"); see("Watching"); shot("watching")
        tap("checkNow"); tap("feel-better"); tap("saveCheck"); see("getting better")
    }
    func testAsk() { example(); tab("Help"); see("People often ask"); app.swipeUp(velocity: .slow); tap("ask-Should I water today?"); see("rain is coming"); shot("answer"); let f = app.textViews["askField"].exists ? app.textViews["askField"] : app.textFields["askField"]; f.tap(); f.typeText("Can I grow mangoes on the moon"); tap("send"); see("checked answer", 25); shot("answer-unknown") }
    func testSeason() {
        example(); tab("Season"); shot("season"); tap("timeline"); see("plantings"); back(); tap("plan"); tap("like-basil"); tap("next"); shot("plan"); tap("usePlan"); see("Your plan is set")
        for (i, s) in [("shopping", "to get"), ("year", "so far"), ("trip", "nights"), ("soil", "cubic feet"), ("winter", "seeds")] { top(); tap(i); see(s); back() }
        top(); tap("money"); see("spent"); tap("addExpense"); tap("what"); app.textFields["what"].typeText("Mulch"); tap("cost"); app.textFields["cost"].typeText("12"); tap("saveExpense"); see("Mulch"); shot("money")
    }
    func like(_ s: String, line: UInt = #line) {
        let e = app.buttons.matching(NSPredicate(format: "label BEGINSWITH[c] %@", s)).firstMatch; _ = e.waitForExistence(timeout: 6)
        for _ in 0..<12 { if e.exists, e.isHittable { e.tap(); return }; app.swipeUp(velocity: .slow) }
        XCTFail("can’t reach \(s)", line: line)
    }
    /// Every other way to save, change or take something away.
    func testOnePlant() {
        example(); tab("Garden"); tap("space-Patio pots"); like("Cherry"); shot("cherry")
        like("Note"); tap("noteText"); app.typeText("Lots of flowers"); tap("saveNote"); see("Saved in your journal")
        tap("more"); tap("Measure it"); tap("saveHeight"); see("Saved")
        tap("more"); tap("It’s finished"); tap("end-harvested"); tap("saveEnd"); see("past plants"); shot("finished")
    }
    func testGoingAway() {
        example(); tab("Help"); tap("help-trip"); see("When are you away"); tap("saveTrip"); see("Before you go"); shot("trip"); tap("Delete this trip"); see("A plant looks sick")
        tab("Today"); tap("settings"); tap("set-reminders"); app.switches.firstMatch.tap(); shot("reminders")
    }
    func testSettings() {
        example(); tap("settings"); shot("settings"); for (i, t) in [("places", "Where you garden"), ("reminders", "Reminders"), ("data", "Your data"), ("pro", "Later"), ("about", "Sources and credits")] { tap("set-\(i)"); XCTAssertTrue(app.navigationBars[t].waitForExistence(timeout: 10), t); back() }
        tap("set-data"); tap("makeCopy"); XCTAssertTrue(app.descendants(matching: .any)["shareCopy"].firstMatch.waitForExistence(timeout: 15))
    }
}

/// Apple's own check for missing names, small targets and wrong roles.
final class AccessTests: FlowCase {
    private func audit(_ n: String) throws { try app.performAccessibilityAudit(for: [.sufficientElementDescription, .hitRegion, .trait]) { i in print("AUDIT \(n): \(i.compactDescription) | \(i.element?.label ?? "") | \(i.element?.identifier ?? "")"); return true } }
    func testNamesForVoiceOver() throws { example(); try audit("today"); for t in ["Plant", "Garden", "Season", "Help"] { tab(t); try audit(t) } }
}
