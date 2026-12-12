import XCTest

// Every screen once, for looking at them (and for the App Store screenshots).
// Run with TEST_RUNNER_SHOTS=<dir>; each test saves PNGs there.
final class ScreenTour: XCTestCase {
	private let app = XCUIApplication()

	override func setUp() { continueAfterFailure = true }

	private func launch(_ args: [String]) {
		app.terminate()
		app.launchArguments = args + ["-reset", "YES"]
		app.launch()
		_ = app.buttons["Einstellungen"].waitForExistence(timeout: 5)
		sleep(1)
	}

	private func shot(_ name: String) {
		guard let dir = ProcessInfo.processInfo.environment["SHOTS"] else { return }
		try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir).appendingPathComponent("\(name).png"))
	}

	private func button(_ s: String) -> XCUIElement {
		app.buttons.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
	}

	private func row(_ s: String) -> XCUIElement {
		app.collectionViews.buttons.matching(NSPredicate(format: "label CONTAINS %@", s)).firstMatch
	}

	func testTimerStates() {
		let states: [(String, [String])] = [
			("early", ["-at", "06:30"]),
			("active-rain", ["-at", "07:00", "-rain", "5"]),
			("low", ["-at", "07:10:20"]),
			("late", ["-at", "07:14"]),
			("over", ["-at", "09:00"]),
		]
		for (name, args) in states {
			launch(["-demo", "YES"] + args)
			shot("timer-\(name)")
		}
		launch(["-demo", "YES", "-at", "07:00"])
		for t in ["Frühstücken", "Anziehen", "Zähne putzen", "Jacke anziehen", "Schuhe anziehen"] { app.buttons[t].tap() }
		sleep(1)
		shot("timer-parents")
		app.buttons["Fertig ✓"].tap()
		app.buttons["Fertig ✓"].tap()
		sleep(2)
		shot("timer-finish")
		app.tap()
		sleep(1)
		shot("timer-finished")
	}

	func testSheetsAndSettings() {
		launch(["-demo", "YES", "-at", "07:00", "-rain", "2"])
		app.buttons["Einstellungen"].tap()
		sleep(1)
		shot("gear-tip")
		sleep(3)

		button("los um").tap()
		sleep(1)
		shot("leave")
		app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.97)).tap()

		button("Eltern").tap()
		sleep(1)
		shot("parents-sheet")
		app.swipeDown(velocity: .fast)
		sleep(1)

		app.buttons["Einstellungen"].press(forDuration: 2.6)
		sleep(1)
		shot("settings")
		button("Liste Kind").tap()
		sleep(1)
		shot("list-top")
		for _ in 0..<4 { app.swipeUp() }
		shot("list-bottom")

		// own item: emoji from the keyboard, then the name
		app.buttons["Emoji wählen"].tap()
		sleep(1)
		shot("emoji-grid")
		let field = app.textFields["Eigenes Emoji"]
		field.tap()
		field.typeText("a😆")
		field.typeText("🈺")
		sleep(1)
		shot("emoji-typed")
		app.buttons["Übernehmen"].tap()
		let own = app.textFields["Eigene Sache"]
		own.tap()
		own.typeText("Velo holen")
		shot("own-ready")
		app.buttons["Hinzufügen"].tap()
		sleep(1)
		shot("own-added")

		for _ in 0..<4 { app.swipeDown() }
		row("Anziehen").tap()
		sleep(1)
		shot("item")
	}

	func testWizard() {
		launch(["-getready:settings", "", "-at", "06:30"])
		shot("wizard-0")
		app.buttons["Los geht's"].tap()
		shot("wizard-1")
		app.textFields.firstMatch.tap()
		app.textFields.firstMatch.typeText("8134")
		sleep(1)
		shot("wizard-1-plz")
		app.buttons["Weiter"].tap()
		shot("wizard-2")
		app.buttons["Weiter"].tap()
		sleep(1)
		shot("wizard-3")
		for _ in 0..<5 { app.swipeUp() }
		shot("wizard-3-bottom")
		app.buttons["Weiter"].tap()
		sleep(1)
		shot("wizard-4")
		for _ in 0..<4 { app.swipeUp() }
		shot("wizard-4-bottom")
	}
}
