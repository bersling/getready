import SwiftUI

// First start (or "Assistent neu starten"): five short steps.
struct WizardView: View {
	@State var draft: Settings
	let canClose: Bool
	let weekday: Int
	let save: (Settings) -> Void
	let cancel: () -> Void
	@State private var step = 0
	@State private var forward = true

	private static let titles = [
		"Willkommen bei GetReady!", "Postleitzahl", "Wann müsst ihr los?",
		"Was macht dein Kind am Morgen?", "Und die Eltern?",
	]

	var body: some View {
		NavigationStack {
			VStack(spacing: 0) {
				HStack {
					HStack(spacing: 8) {
						ForEach(0..<Self.titles.count, id: \.self) { i in
							Circle().fill(i <= step ? Theme.blue : Theme.ink.opacity(0.1)).frame(width: 10, height: 10)
						}
					}
					.accessibilityElement()
					.accessibilityLabel("Schritt \(step + 1) von \(Self.titles.count)")
					Spacer()
					if step == Self.titles.count - 1 {
						Button("Überspringen") { draft.parents = []; save(draft) }
							.font(.rounded(17)).foregroundStyle(Theme.ink.opacity(0.62)).lineLimit(1)
					}
					if canClose {
						Button("Abbrechen", action: cancel).font(.rounded(17)).foregroundStyle(Theme.ink.opacity(0.62)).lineLimit(1)
							.padding(.leading, 12)
					}
				}
				.frame(minHeight: 44)
				.padding(.horizontal, 20)

				page
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.clipped()
					.id(step)
					.transition(.push(from: forward ? .trailing : .leading))

				HStack(spacing: 10) {
					if step > 0 {
						Button("Zurück") { forward = false; withAnimation(.snappy) { step -= 1 } }
							.buttonStyle(PillStyle(soft: true))
					}
					Spacer(minLength: 12)
					Button(nextLabel, action: next)
						.buttonStyle(PillStyle())
						.disabled(step == 3 && draft.kids.isEmpty)
				}
				.padding(.horizontal, 20)
				.padding(.top, 12)
				.padding(.bottom, 16)
				.animation(nil, value: step)   // the page slides, the buttons just switch
			}
			.frame(maxWidth: 640)
			.frame(maxWidth: .infinity)
			.background(Theme.calm)
			.foregroundStyle(Theme.ink)
			.toolbar(.hidden, for: .navigationBar)
		}
		.tint(Theme.blue)
	}

	private var title: some View {
		Text(Self.titles[step])
			.font(.rounded(34, .bold))
			.fixedSize(horizontal: false, vertical: true)
			.frame(maxWidth: .infinity, alignment: .leading)
	}

	@ViewBuilder private var page: some View {
		switch step {
		case 0:
			VStack {
				title.padding(.horizontal, 20).padding(.top, 8)
				Spacer()
				Image("LaunchSun").resizable().scaledToFit().frame(width: 220).accessibilityHidden(true)
				Spacer()
			}
		case 1:
			VStack(alignment: .leading, spacing: 24) {
				title
				PlaceField(draft: $draft)
				Spacer()
			}
			.padding(.horizontal, 20).padding(.top, 8)
		case 2:
			VStack(alignment: .leading, spacing: 24) {
				title
				DatePicker("Losgehzeit", selection: leaveBinding($draft), displayedComponents: .hourAndMinute)
					.datePickerStyle(.wheel)
					.labelsHidden()
					.environment(\.locale, Locale(identifier: "de_CH"))
					.frame(maxWidth: .infinity)
				Spacer()
			}
			.padding(.horizontal, 20).padding(.top, 8)
		case 3:
			ListEditor(draft: $draft, kind: .kids, weekday: weekday) { title }
		default:
			ListEditor(draft: $draft, kind: .parents, weekday: weekday) { title }
		}
	}

	private var nextLabel: String {
		switch step {
		case 0: return "Los geht's"
		case 1: return draft.hasPlace ? "Weiter" : "Überspringen"
		case Self.titles.count - 1: return "Fertig"
		default: return "Weiter"
		}
	}

	private func next() {
		if step == Self.titles.count - 1 { save(draft) } else { forward = true; withAnimation(.snappy) { step += 1 } }
	}
}

// Our buttons: green with white text (soft: white with ink), never wrapping.
struct PillStyle: ButtonStyle {
	var soft = false
	var small = false
	@Environment(\.isEnabled) private var enabled

	func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.font(.rounded(small ? 17 : 20, soft ? .semibold : .bold))
			.lineLimit(1)
			.fixedSize()
			.contentTransition(.identity)   // a new label replaces the old one, no cross-fade
			.foregroundStyle(!enabled ? Theme.ink.opacity(0.35) : soft ? Theme.ink : .white)
			.padding(.horizontal, small ? 16 : 26)
			.padding(.vertical, small ? 9 : 14)
			.background(!enabled ? Theme.ink.opacity(0.08) : soft ? Theme.card : Theme.go, in: Capsule())
			.contentShape(Capsule())
			.scaleEffect(configuration.isPressed ? 0.96 : 1)
			.animation(.easeOut(duration: 0.12), value: configuration.isPressed)
	}
}

// Hold ⚙️: the same parts as the wizard. Changes count once you tap Fertig.
struct SettingsView: View {
	@State var draft: Settings
	let weekday: Int
	let save: (Settings) -> Void
	let cancel: () -> Void
	let restartWizard: (Settings) -> Void

	var body: some View {
		NavigationStack {
			Form {
				Section("Ort") { PlaceField(draft: $draft, big: false) }
				Section("Losgehzeit") {
					DatePicker("Los um", selection: leaveBinding($draft), displayedComponents: .hourAndMinute)
						.environment(\.locale, Locale(identifier: "de_CH"))
				}
				Section {
					listLink("Liste Kind", .kids, draft.kids)
					listLink("Liste Eltern", .parents, draft.parents)
				}
				Section {
					Button("Assistent neu starten") { restartWizard(draft) }
				} footer: {
					Text("GetReady! · Wetterdaten: [Open-Meteo.com](https://open-meteo.com/) (CC BY 4.0) · PLZ: © swisstopo")
						.padding(.top, 12)
				}
			}
			.font(.rounded(17))
			.scrollContentBackground(.hidden)
			.background(Theme.calm)
			.navigationTitle("Einstellungen")
			.toolbar {
				ToolbarItem(placement: .cancellationAction) { Button("Abbrechen", action: cancel) }
				ToolbarItem(placement: .confirmationAction) {
					Button("Fertig") { save(draft) }.fontWeight(.bold).disabled(draft.kids.isEmpty)
				}
			}
		}
		.tint(Theme.blue)
		.interactiveDismissDisabled()
	}

	private func listLink(_ title: String, _ kind: ListKind, _ items: [Item]) -> some View {
		NavigationLink {
			ListEditor(draft: $draft, kind: kind, weekday: weekday) { EmptyView() }
				.navigationTitle(title)
		} label: {
			LabeledContent(title) {
				Text(items.prefix(6).map(\.emoji).joined() + (items.count > 6 ? "…" : "")).lineLimit(1)
			}
		}
	}
}
