import SwiftUI

// Swiss postcode → place and coordinates (for the weather only).
struct PlaceField: View {
	@Binding var draft: Settings
	var big = true
	@State private var text = ""
	@FocusState private var focused: Bool

	var body: some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 12) {
				if big { Text("📍").font(.system(size: 44)) }
				TextField("PLZ", text: $text)
					.keyboardType(.numberPad)
					.textContentType(.postalCode)
					.font(.rounded(big ? 30 : 20, .semibold))
					.monospacedDigit()
					.focused($focused)
					.padding(.horizontal, big ? 16 : 0)
					.padding(.vertical, big ? 10 : 0)
					.frame(width: big ? 150 : nil)
					.background {
						if big {
							RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.card)
							RoundedRectangle(cornerRadius: 16, style: .continuous)
								.strokeBorder(focused ? Theme.blue : Theme.ink.opacity(0.1), lineWidth: 3)
						}
					}
					.accessibilityLabel("Postleitzahl")
			}
			if let status {
				Text(status.text)
					.font(.rounded(big ? 18 : 16, status.ok ? .semibold : .regular))
					.foregroundStyle(status.ok ? Color(hex: 0x12884A) : Color(hex: 0xC0392B))
			}
		}
		.onAppear { text = draft.plz ?? "" }
		.onChange(of: text) { _, v in
			let digits = String(v.filter(\.isNumber).prefix(4))
			if digits != v { text = digits; return }
			if digits == draft.plz { return }
			draft.plz = nil; draft.place = nil; draft.lat = nil; draft.lon = nil
			if digits.count == 4, let hit = Postcodes.all[digits] {
				draft.plz = digits; draft.place = hit.name; draft.lat = hit.lat; draft.lon = hit.lon
				focused = false
			}
		}
	}

	private var status: (text: String, ok: Bool)? {
		if let plz = draft.plz, draft.hasPlace { return ("\(plz) \(draft.place ?? "") ✓", true) }
		if text.count == 4 { return ("Unbekannte PLZ", false) }
		return nil
	}
}

// "HH:MM" as a Date for the time pickers.
func leaveBinding(_ draft: Binding<Settings>) -> Binding<Date> {
	Binding {
		let m = HM.minutes(draft.wrappedValue.leave)
		return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
	} set: { d in
		let c = Calendar.current.dateComponents([.hour, .minute], from: d)
		draft.wrappedValue.leave = String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0)
	}
}

// Emoji picker: a grid of suggestions, or any emoji from the keyboard.
struct EmojiPicker: View {
	let current: String
	let choose: (String) -> Void
	@Environment(\.dismiss) private var dismiss
	@State private var own = ""

	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVGrid(columns: [GridItem(.adaptive(minimum: 50), spacing: 6)], spacing: 6) {
					ForEach(Catalog.emojis, id: \.self) { e in
						Button { pick(e) } label: {
							Text(e).font(.system(size: 30))
								.frame(maxWidth: .infinity, minHeight: 50)
								.background(Theme.card, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
								.overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
									.strokeBorder(e == current ? Theme.blue : .clear, lineWidth: 3))
						}
						.buttonStyle(.plain)
					}
				}
				HStack(spacing: 10) {
					TextField("🙂", text: $own)
						.font(.system(size: 30))
						.multilineTextAlignment(.center)
						.frame(width: 80)
						.padding(.vertical, 6)
						.background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
						.onSubmit { pick(firstEmoji) }
						.accessibilityLabel("Eigenes Emoji")
					Button("Übernehmen") { pick(firstEmoji) }
						.buttonStyle(.borderedProminent)
						.tint(Theme.go)
						.disabled(firstEmoji.isEmpty)
					Spacer()
				}
				.padding(.top, 16)
			}
			.padding(16)
			.background(Theme.calm)
			.navigationTitle("Emoji wählen")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } }
		}
		.presentationDetents([.medium, .large])
	}

	private var firstEmoji: String {
		own.trimmingCharacters(in: .whitespaces).first.map(String.init) ?? ""
	}

	private func pick(_ e: String) {
		guard !e.isEmpty else { return }
		choose(e)
		dismiss()
	}
}
