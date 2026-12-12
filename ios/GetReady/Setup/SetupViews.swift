import SwiftUI

// First start (or "Assistent neu starten"): five short steps.
struct WizardView: View {
	@State var draft: Settings
	let canClose: Bool
	let weekday: Int
	let save: (Settings) -> Void
	let cancel: () -> Void
	@State private var step = 0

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
					if canClose { Button("Abbrechen", action: cancel).font(.rounded(17)).foregroundStyle(Theme.ink.opacity(0.62)) }
				}
				.frame(minHeight: 44)
				.padding(.horizontal, 20)

				page
					.frame(maxWidth: .infinity, maxHeight: .infinity)
					.id(step)
					.transition(.opacity)

				HStack(spacing: 10) {
					if step > 0 {
						Button("Zurück") { withAnimation { step -= 1 } }
							.buttonStyle(PillStyle(soft: true))
					}
					Spacer()
					if step == Self.titles.count - 1 {
						Button("Überspringen") { draft.parents = []; save(draft) }
							.font(.rounded(17))
							.foregroundStyle(Theme.ink.opacity(0.62))
					}
					Button(nextLabel, action: next)
						.buttonStyle(PillStyle())
						.disabled(step == 3 && draft.kids.isEmpty)
				}
				.padding(.horizontal, 20)
				.padding(.top, 12)
				.padding(.bottom, 16)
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
		if step == Self.titles.count - 1 { save(draft) } else { withAnimation { step += 1 } }
	}
}

struct PillStyle: ButtonStyle {
	var soft = false
	@Environment(\.isEnabled) private var enabled

	func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.font(.rounded(20, soft ? .semibold : .bold))
			.foregroundStyle(soft ? Theme.ink : .white)
			.padding(.horizontal, 28)
			.padding(.vertical, 14)
			.background(soft ? Theme.card : Theme.go, in: Capsule())
			.opacity(enabled ? 1 : 0.35)
			.scaleEffect(configuration.isPressed ? 0.97 : 1)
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
