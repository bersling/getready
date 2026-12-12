import XCTest

// The App Store screenshots, in store order. Run on the iPhone 17 Pro Max and the
// iPad Pro 13-inch (M5) with TEST_RUNNER_SHOTS=<dir>; ios/scripts/asc-screenshots.mjs
// uploads them. See README, "App Store".
final class AppStoreShots: XCTestCase {
	private let app = XCUIApplication()

	override func setUp() { continueAfterFailure = false }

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

	// a tile on phones ("Frühstücken"), a row on the side on iPads ("🥣, Frühstücken, 15 min")
	private func tick(_ name: String) {
		app.buttons.matching(NSPredicate(format: "label == %@ OR label CONTAINS %@", name, ", \(name),")).firstMatch.tap()
	}

	func testStoreShots() {
		// 1: the morning under way, breakfast and dressing done
		launch(["-demo", "YES", "-at", "07:12:40", "-rain", "0"])
		tick("Frühstücken")
		tick("Anziehen")
		sleep(1)
		shot("1-timer")

		// 2: dawdling: red, and it beeps
		launch(["-demo", "YES", "-at", "07:14", "-rain", "0"])
		shot("2-late")

		// 3: rain: the drops, and Regensachen on the parents' list
		launch(["-demo", "YES", "-at", "07:05", "-rain", "3"])
		let parents = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Eltern'")).firstMatch
		if parents.exists && !app.staticTexts["Regensachen"].exists { parents.tap(); sleep(1) }
		shot("3-rain")

		// 4: done: the sticker
		launch(["-demo", "YES", "-at", "07:20", "-rain", "0", "-open", "finish"])
		sleep(1)
		shot("4-sticker")

		// 5: the setup: what the kid does in the morning
		launch(["-getready:settings", "", "-at", "06:30"])
		app.buttons["Los geht's"].tap()
		app.buttons["Überspringen"].tap()   // no postcode
		app.buttons["Weiter"].tap()   // leave time 07:30
		sleep(1)
		shot("5-list")
	}
}
