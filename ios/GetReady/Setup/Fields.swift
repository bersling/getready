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
				HStack(spacing: 12) {
					EmojiField(emoji: $own) { pick(own) }
						.frame(width: 64, height: 56)
						.background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
						.accessibilityLabel("Eigenes Emoji")
					Button("Übernehmen") { pick(own) }
						.buttonStyle(PillStyle(small: true))
						.disabled(own.isEmpty)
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

	private func pick(_ e: String) {
		guard !e.isEmpty else { return }
		choose(e)
		dismiss()
	}
}

extension Character {
	// Emoji only: not digits, # or * (which are emoji too, as keycap bases).
	var isEmoji: Bool {
		guard let first = unicodeScalars.first else { return false }
		return first.properties.isEmojiPresentation || (first.properties.isEmoji && (unicodeScalars.count > 1 || first.value > 0x238C))
	}
}

// One emoji, typed on the keyboard. Opens straight on the emoji keyboard; a new
// emoji replaces the one there, anything else is ignored.
struct EmojiField: UIViewRepresentable {
	@Binding var emoji: String
	let submit: () -> Void

	final class Field: UITextField {
		override var textInputMode: UITextInputMode? {
			UITextInputMode.activeInputModes.first { $0.primaryLanguage == "emoji" } ?? super.textInputMode
		}
	}

	final class Coordinator: NSObject, UITextFieldDelegate {
		var parent: EmojiField
		init(_ parent: EmojiField) { self.parent = parent }

		func textField(_ f: UITextField, shouldChangeCharactersIn range: NSRange, replacementString s: String) -> Bool {
			if s.isEmpty {   // backspace
				f.text = ""
				parent.emoji = ""
			} else if let e = s.last(where: \.isEmoji) {
				f.text = String(e)
				parent.emoji = String(e)
			}
			return false
		}

		func textFieldShouldReturn(_ f: UITextField) -> Bool {
			parent.submit()
			return false
		}
	}

	func makeCoordinator() -> Coordinator { Coordinator(self) }

	func makeUIView(context: Context) -> Field {
		let f = Field()
		f.font = .systemFont(ofSize: 34)
		f.textAlignment = .center
		f.placeholder = "🙂"
		f.tintColor = .clear   // no caret: it's one emoji, not text
		f.returnKeyType = .done
		f.delegate = context.coordinator
		f.setContentHuggingPriority(.defaultLow, for: .horizontal)
		f.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
		return f
	}

	func updateUIView(_ f: Field, context: Context) {
		context.coordinator.parent = self
		if f.text != emoji { f.text = emoji }
	}
}
