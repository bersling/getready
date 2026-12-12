import SwiftUI

// GetReady!: a morning routine timer for getting kids to school on time.
// The web app (index.html in the repo root) is the spec for behaviour, texts
// and the data model.
//
// Launch arguments (practice runs and screenshots):
//   -at 07:12          pretend it is 07:12 (progress kept apart from the real morning)
//   -speed 20          run the clock 20x faster
//   -demo YES          the default routine with Zürich's weather, not stored
//   -open settings     Debug builds: open settings | wizard | parents | finish
//   -reset YES         Debug builds: forget today's progress first (UI tests)
//   -rain 3            Debug builds: pretend 3 drops of rain from 10:00 (-rain 0: dry, 9°)
@main
struct GetReadyApp: App {
	@State private var model = Morning()
	@Environment(\.scenePhase) private var scenePhase

	var body: some Scene {
		WindowGroup {
			RootView(model: model)
				.onAppear { model.run() }
		}
		.onChange(of: scenePhase) { _, phase in
			// the screen stays on while the app is open
			UIApplication.shared.isIdleTimerDisabled = phase == .active
			if phase == .active { model.resume() }
		}
	}
}

struct WizardRequest: Identifiable {
	let id = UUID()
	let draft: Settings
	let canClose: Bool
}

struct RootView: View {
	@Bindable var model: Morning
	@State private var settingsOpen = false
	@State private var wizard: WizardRequest?
	@State private var pendingWizard: WizardRequest?
	@State private var launched = false

	var body: some View {
		MorningView(model: model) { settingsOpen = true }
			.statusBarHidden()
			.persistentSystemOverlays(.hidden)
			.preferredColorScheme(.light)
			.sheet(isPresented: $settingsOpen, onDismiss: {
				// "Assistent neu starten": the wizard follows once the sheet is gone
				if let w = pendingWizard { pendingWizard = nil; wizard = w }
			}) {
				SettingsView(draft: model.settings, weekday: model.weekday) { s in
					model.save(settings: s)
					settingsOpen = false
				} cancel: {
					settingsOpen = false
				} restartWizard: { draft in
					pendingWizard = WizardRequest(draft: draft, canClose: true)
					settingsOpen = false
				}
			}
			.fullScreenCover(item: $wizard) { w in
				WizardView(draft: w.draft, canClose: w.canClose, weekday: model.weekday) { s in
					model.save(settings: s)
					wizard = nil
				} cancel: {
					wizard = nil
				}
				// a cover doesn't inherit these; the whole app hides the status bar
				.statusBarHidden()
				.persistentSystemOverlays(.hidden)
			}
			.onChange(of: settingsOpen || wizard != nil) { _, open in model.quiet = open }
			.onAppear {
				guard !launched else { return }
				launched = true
				if model.firstRun { wizard = WizardRequest(draft: model.settings, canClose: false) }
				#if DEBUG
				switch UserDefaults.standard.string(forKey: "open") {
				case "settings": settingsOpen = true
				case "wizard": wizard = WizardRequest(draft: model.settings, canClose: true)
				case "parents": model.parentsOpen = true
				case "finish": model.debugFinish()
				default: break
				}
				#endif
			}
	}
}

#if DEBUG
extension Morning {
	// Screenshots of the finish screen: tick everything.
	func debugFinish() {
		for t in order { markDone(t) }
		for p in parentsToday { markParent(p) }
	}
}
#endif
