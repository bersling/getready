import XCTest

// Smoke test of the main flows, in practice mode with the default routine
// (Frühstücken 15, Anziehen 9, Zähne putzen 5, Jacke anziehen 2, Schuhe anziehen 3;
// los um 07:30, so the morning starts at 06:56). Screenshots go to $SHOTS
// (xcodebuild: TEST_RUNNER_SHOTS=/some/dir).
final class FlowTests: XCTestCase {
	private let app = XCUIApplication()

	override func setUp() {
		continueAfterFailure = false
	}

	private func launch(_ args: [String]) {
		app.launchArguments = args + ["-reset", "YES"]
		app.launch()
	}

	private func shot(_ name: String) {
		guard let dir = ProcessInfo.processInfo.environment["SHOTS"] else { return }
		let data = XCUIScreen.main.screenshot().pngRepresentation
		try? data.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
	}

	private func text(_ s: String) -> XCUIElement {
		app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
	}

	private func button(_ s: String) -> XCUIElement {
		app.buttons.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
	}

	// A row of the list on screen (not a tile behind the sheet).
	private func row(_ s: String) -> XCUIElement {
		app.collectionViews.buttons.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
	}

	// Lists are lazy: swipe up until the element is there.
	private func scrollTo(_ e: XCUIElement) -> XCUIElement {
		for _ in 0..<6 where !(e.exists && e.isHittable) { app.swipeUp() }
		return e
	}

	// App Review tests in the afternoon: a later leave time for today starts the timer.
	func testAfternoonLeaveTime() {
		launch(["-demo", "YES", "-at", "15:00"])
		XCTAssert(app.staticTexts["Bis morgen!"].waitForExistence(timeout: 5))
		button("los um").tap()
		let wheels = app.pickerWheels
		XCTAssert(wheels.firstMatch.waitForExistence(timeout: 3))
		wheels.element(boundBy: 0).adjust(toPickerWheelValue: "15")
		wheels.element(boundBy: 1).adjust(toPickerWheelValue: "30")
		shot("afternoon-picker")
		app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.97)).tap()
		XCTAssert(text("bis 15:11").waitForExistence(timeout: 3))
		XCTAssert(app.buttons["Fertig ✓"].isHittable)
		shot("afternoon-running")
	}

	func testMorning() {
		launch(["-demo", "YES", "-at", "07:00"])
		XCTAssert(app.staticTexts["Frühstücken"].waitForExistence(timeout: 5))
		XCTAssert(text("bis 07:11").exists)
		shot("phone-active")

		// Fertig ticks the current task; the saved time goes to the next one
		app.buttons["Fertig ✓"].tap()
		XCTAssert(text("gespart").waitForExistence(timeout: 2))
		XCTAssert(app.staticTexts["Anziehen"].exists)
		shot("phone-saved")

		// Hoppla unticks it again
		app.buttons["Hoppla, rückgängig"].tap()
		XCTAssert(text("bis 07:11").waitForExistence(timeout: 2))

		// a tile ticks (and unticks) any item
		let teeth = app.buttons["Zähne putzen"]
		teeth.tap()
		XCTAssert(teeth.isSelected)
		teeth.tap()
		XCTAssertFalse(teeth.isSelected)

		// hold a tile and drag it onto another: they swap places
		let shoes = app.buttons["Schuhe anziehen"], dress = app.buttons["Anziehen"]
		XCTAssertLessThan(dress.frame.minX, shoes.frame.minX)
		shoes.press(forDuration: 1.2, thenDragTo: dress)
		sleep(1)
		XCTAssertLessThan(shoes.frame.minX, dress.frame.minX, "drag to reorder")
		shot("phone-reordered")

		// today's leave time
		button("los um").tap()
		let wheel = app.pickerWheels.element(boundBy: 0)
		XCTAssert(wheel.waitForExistence(timeout: 2))
		wheel.adjust(toPickerWheelValue: "08")
		XCTAssert(text("geht los um 07:56").waitForExistence(timeout: 2), "leave 08:30 moves the start")
		shot("phone-leave")
		app.buttons["Zurücksetzen"].tap()
		app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()   // close the popover

		// parents' sheet
		button("Eltern").tap()
		let znueni = button("Znüni vorbereiten")
		XCTAssert(znueni.waitForExistence(timeout: 2))
		znueni.tap()
		XCTAssert(znueni.isSelected)
		shot("phone-parents")
		app.swipeDown(velocity: .fast)
	}

	func testGearAndSettings() {
		launch(["-demo", "YES", "-at", "07:00"])
		let gear = app.buttons["Einstellungen"]
		XCTAssert(gear.waitForExistence(timeout: 5))

		// a short tap only shows the bubble
		gear.tap()
		XCTAssert(app.staticTexts["Gedrückt halten"].waitForExistence(timeout: 2))
		XCTAssertFalse(app.navigationBars["Einstellungen"].exists)

		// held for 2 s it opens the settings
		gear.press(forDuration: 2.6)
		XCTAssert(app.navigationBars["Einstellungen"].waitForExistence(timeout: 3))
		shot("phone-settings")

		// the kid's list: edit an item
		button("Liste Kind").tap()
		XCTAssert(app.staticTexts["Vorschläge"].waitForExistence(timeout: 2) || text("Start um").exists)
		shot("phone-list")
		row("Anziehen").tap()
		XCTAssert(app.steppers.firstMatch.waitForExistence(timeout: 2))
		app.steppers.firstMatch.buttons.element(boundBy: 1).tap()   // + one minute
		XCTAssert(app.steppers.firstMatch.label.contains("10 min") || text("10 min").exists)
		app.buttons["Sa"].tap()
		app.buttons["So"].tap()
		shot("phone-item")
		app.navigationBars.buttons.element(boundBy: 0).tap()
		XCTAssert(row("10 min · Mo–Fr").waitForExistence(timeout: 2))

		// add a suggestion, then reorder in edit mode
		scrollTo(row("Milch trinken")).tap()
		for _ in 0..<6 where !app.buttons["Bearbeiten"].isHittable { app.swipeDown() }
		XCTAssert(text("Heute:").exists || text("Start um").exists)
		app.buttons["Bearbeiten"].tap()
		shot("phone-list-edit")
		app.buttons["Fertig"].firstMatch.tap()
		app.navigationBars.buttons.element(boundBy: 0).tap()

		// save
		app.navigationBars["Einstellungen"].buttons["Fertig"].tap()
		XCTAssertFalse(app.navigationBars["Einstellungen"].waitForExistence(timeout: 1))
		XCTAssert(app.buttons["Milch trinken"].exists)
	}

	func testWizard() {
		// an empty settings value: a fresh device, so the wizard runs
		launch(["-getready:settings", "", "-at", "06:30"])
		XCTAssert(app.buttons["Los geht's"].waitForExistence(timeout: 5))
		shot("wizard-0")
		app.buttons["Los geht's"].tap()

		let plz = app.textFields.firstMatch
		XCTAssert(plz.waitForExistence(timeout: 2))
		XCTAssert(app.buttons["Überspringen"].exists)
		plz.tap()
		plz.typeText("8134")
		XCTAssert(text("8134 Adliswil ✓").waitForExistence(timeout: 2))
		shot("wizard-1")
		app.buttons["Weiter"].tap()

		XCTAssert(app.datePickers.firstMatch.waitForExistence(timeout: 2))
		shot("wizard-2")
		app.buttons["Weiter"].tap()

		XCTAssert(text("Start um").waitForExistence(timeout: 2))
		scrollTo(button("Milch trinken")).tap()
		let own = scrollTo(app.textFields["Eigene Sache"])
		own.tap()
		own.typeText("Velo holen")
		app.buttons["Hinzufügen"].tap()
		for _ in 0..<6 where !text("Start um").isHittable { app.swipeDown() }
		shot("wizard-3")
		XCTAssert(scrollTo(button("Velo holen")).exists)
		app.buttons["Weiter"].tap()

		XCTAssert(app.staticTexts["Und die Eltern?"].waitForExistence(timeout: 2))
		shot("wizard-4")
		app.buttons["Fertig"].tap()

		XCTAssert(app.buttons["Fertig ✓"].waitForExistence(timeout: 3))
		XCTAssert(app.buttons["Velo holen"].exists)
		shot("phone-after-wizard")
	}

	// Wide layouts: iPad, and phones on their side.
	func testWideShots() {
		launch(["-demo", "YES", "-at", "07:04"])
		XCTAssert(app.buttons["Fertig ✓"].waitForExistence(timeout: 5))
		app.buttons["Fertig ✓"].tap()
		XCUIDevice.shared.orientation = .landscapeLeft
		sleep(2)
		shot("landscape")
		XCUIDevice.shared.orientation = .portrait
		sleep(1)
		shot("portrait")
	}
}
