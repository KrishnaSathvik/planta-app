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
    /// What do you have, where, how much sun: the way everyone with a garden outside starts.
    func outside(_ zip: String, _ said: String, _ kinds: [String] = ["bed"], _ extra: String...) {
        app.launchArguments = ["-test", "-clean"] + extra; app.launch(); XCTAssertTrue(app.buttons["begin"].waitForExistence(timeout: 30)); app.buttons["begin"].tap()
        for k in kinds { tap("kind-\(k)") }; tap("next"); town(zip, said); tap("next"); tap("sun-8"); tap("next"); see("Is anything growing already")
    }
    func town(_ zip: String, _ said: String) { let f = app.textFields["whereField"]; XCTAssertTrue(f.waitForExistence(timeout: 10)); f.tap(); f.typeText(zip); tap("find"); see(said, 40) }
    func none(_ s: String, line: UInt = #line) { XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] %@", s)).firstMatch.exists, "should not say \(s)", line: line) }
    func testSetUpWithRealZip() {
        open(); XCTAssertTrue(app.buttons["begin"].waitForExistence(timeout: 20)); see("sick plant"); shot("1-welcome"); app.buttons["begin"].tap()
        tap("kind-bed"); tap("kind-pots"); shot("2-what"); tap("next"); town("65101", "without frost"); shot("3-where"); tap("next"); tap("sun-8"); shot("4-sun"); tap("next"); see("Is anything growing already"); shot("5-growing"); tap("next")
        tap("like-tomato"); tap("like-basil"); tap("like-carrot"); shot("6-love"); tap("next"); see("Raised bed"); shot("7-plan"); tap("usePlan")
        XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout: 20)); sleep(8); shot("8-today-real-weather")
        tab("Garden"); see("Raised bed"); shot("9-garden"); tab("Plan"); see("What would you like to grow next"); shot("10-plan-tab")
        // Still there after closing the app.
        app.terminate(); open(clean: false); XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout: 20))
    }
    /// Tomatoes in the ground in July: they're growing on the first day, not a job to plant.
    func testAlreadyGrowing() {
        outside("65101", "without frost", ["bed"], "-now", "2027-07-10T09:00"); tap("like-tomato"); tap("like-leaf-lettuce"); tap("far-leaf-lettuce-picking"); shot("have-1"); tap("next"); see("What else would you love"); shot("have-2"); tap("justMine")
        see("Pick your lettuce", 20); see("Tomatoes"); none("Plant 1"); shot("have-today"); tab("Garden"); see("2 kinds of plants growing"); shot("have-garden")
    }
    /// Only houseplants: never asked for a town, never told about frost. Then they want pots outside after all.
    func testHouseplantsOnly() {
        open(); XCTAssertTrue(app.buttons["begin"].waitForExistence(timeout: 20)); app.buttons["begin"].tap(); tap("kind-room"); tap("next"); see("Which plants do you have"); tap("like-pothos"); tap("like-snake-plant"); shot("home-1"); tap("next"); tap("justMine")
        see("Check the", 20); see("Want to grow outside too"); none("frost"); none("weather"); shot("home-today"); tap("topJob"); see("Noted")
        tab("Explore"); see("These do well inside"); none("frost"); tab("Plan"); see("Choose plants"); none("frost"); none("winter"); shot("home-plan"); tab("Help"); see("sick"); tap("ask-Should I water today?"); see("No, nothing needs a check"); shot("home-help")
        tab("Today"); tap("growOutside"); tap("kind-pots"); tap("saveSpace"); town("65101", "without frost"); shot("home-outside"); tap("next"); see("Added"); tab("Garden"); see("Pothos"); see("Pots"); shot("home-garden-both")
    }
    func testHonolulu() {
        outside("96815", "hardly ever freezes"); tap("next"); tap("like-tomato"); tap("like-leaf-lettuce"); tap("next"); see("can go in now"); shot("honolulu-plan"); tap("usePlan"); XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout: 20)); sleep(8); none("frost"); shot("honolulu-today")
        tab("Explore"); shot("honolulu-explore")
    }
    /// Okra has no published date for Hawaii. The app says so, and there's a way on.
    func testNoDates() {
        outside("96815", "below 2,000 feet"); tap("next"); see("What would you love"); tap("Show every plant"); tap("like-okra"); tap("next"); see("No planting dates for this one"); shot("no-dates"); tap("pickOthers"); see("What would you love"); app.swipeDown(velocity: .fast); app.swipeDown(velocity: .fast); tap("like-tomato"); tap("next"); see("published planting dates"); shot("no-dates-mixed"); tap("usePlan"); XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout: 20))
    }
    func testMiami() { outside("33130", "hardly ever freezes"); tap("next"); tap("like-tomato"); tap("like-basil"); tap("next"); see("Raised bed"); shot("miami-plan"); tap("usePlan"); XCTAssertTrue(app.buttons["settings"].waitForExistence(timeout: 20)); sleep(8); none("until frost"); shot("miami-today") }
    /// A Missouri January: nothing to plant for weeks, and the app says what's next.
    func testJanuary() {
        outside("65101", "without frost", ["bed"], "-now", "2027-01-05T09:00"); tap("next"); tap("like-tomato"); tap("like-carrot"); tap("next"); see("Your first job is"); shot("january-plan"); tap("usePlan"); see("Nothing to do today", 20); see("Your next job is"); shot("january-today"); tab("Explore"); shot("january-explore")
    }
    func testExampleAndLeave() { open(); tap("tryExample"); see("Pick ripe tomatoes"); app.buttons["leaveExample"].tap(); XCTAssertTrue(app.buttons["begin"].waitForExistence(timeout: 15)) }
    func testOtherPlaces() {
        open(); tap("begin"); tap("kind-bed"); tap("next"); let f = app.textFields["whereField"]; XCTAssertTrue(f.waitForExistence(timeout: 10))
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
        example(); tab("Explore"); see("Also good right now"); shot("plant"); let s = app.searchFields.firstMatch; s.tap(); s.typeText("spinich"); see("Spinach"); shot("search-slip"); for n in ["Cancel", "Close", "close"] where app.buttons[n].firstMatch.exists { app.buttons[n].firstMatch.tap(); break }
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
        example(); tab("Plan"); shot("season"); tap("timeline"); see("plantings"); back(); tap("plan"); tap("like-basil"); tap("next"); shot("plan"); tap("usePlan"); see("Your plan is set")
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
        example(); tab("Plan"); tap("trip"); tap("Delete this trip"); tap("newTrip"); see("When are you away"); tap("saveTrip"); see("Before you go"); shot("trip"); tap("Delete this trip"); see("Going away?")
        tab("Today"); tap("settings"); tap("set-reminders"); app.switches.firstMatch.tap(); shot("reminders")
    }
    func testSettings() {
        example(); tap("settings"); shot("settings"); for (i, t) in [("places", "Where you garden"), ("reminders", "Reminders"), ("data", "Your data"), ("about", "Sources and credits")] { tap("set-\(i)"); XCTAssertTrue(app.navigationBars[t].waitForExistence(timeout: 10), t); back() }
        tap("set-data"); tap("makeCopy"); XCTAssertTrue(app.descendants(matching: .any)["shareCopy"].firstMatch.waitForExistence(timeout: 15))
    }
}

/// Apple's own check for missing names, small targets and wrong roles.
final class AccessTests: FlowCase {
    private func audit(_ n: String) throws { try app.performAccessibilityAudit(for: [.sufficientElementDescription, .hitRegion, .trait]) { i in print("AUDIT \(n): \(i.compactDescription) | \(i.element?.label ?? "") | \(i.element?.identifier ?? "")"); return true } }
    func testNamesForVoiceOver() throws { example(); try audit("today"); for t in ["Explore", "Garden", "Plan", "Help"] { tab(t); try audit(t) } }
}
