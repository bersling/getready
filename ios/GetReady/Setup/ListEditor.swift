import SwiftUI

enum ListKind { case kids, parents }

// The list editor, for the kid's list (with minutes) and the parents' list:
// the items in order (drag to reorder, swipe to remove, tap to edit), the
// suggestions not on the list yet, and an own item.
struct ListEditor<Header: View>: View {
	@Binding var draft: Settings
	let kind: ListKind
	let weekday: Int
	@ViewBuilder var header: Header
	@State private var spare: [Item] = []   // own items taken off the list: offered again
	@State private var ownEmoji = "⭐"
	@State private var ownName = ""
	@State private var pickingEmoji = false
	@FocusState private var ownFocused: Bool

	private var timed: Bool { kind == .kids }
	private var catalog: [Item] { timed ? Catalog.kids : Catalog.parents }
	private var items: [Item] {
		get { timed ? draft.kids : draft.parents }
		nonmutating set { if timed { draft.kids = newValue } else { draft.parents = newValue } }
	}
	private var offer: [Item] {
		let has = Set(items.map(\.id))
		return catalog.filter { !has.contains($0.id) } + spare
	}

	var body: some View {
		List {
			Section { header }
				.listRowBackground(Color.clear)
				.listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4))
			if timed, let sum = HM.summary(draft, weekday: weekday) {
				Section {
					VStack(alignment: .leading, spacing: 2) {
						if sum.today { Text("Heute").font(.rounded(14, .semibold)).foregroundStyle(Theme.ink.opacity(0.62)) }
						HStack(alignment: .firstTextBaseline) {
							Text("Start um \(sum.start) · los um \(sum.leave)")
								.font(.rounded(18, .semibold))
								.lineLimit(1)
								.minimumScaleFactor(0.75)
							Spacer(minLength: 8)
							Text("\(sum.minutes) min").font(.rounded(16)).foregroundStyle(Theme.ink.opacity(0.62)).fixedSize()
						}
					}
					.monospacedDigit()
					.foregroundStyle(Theme.ink)
				}
			}
			if !items.isEmpty {
				Section {
					ForEach(items) { t in
						NavigationLink {
							ItemEditor(item: binding(t.id), timed: timed)
						} label: {
							EditorRow(item: t, timed: timed)
						}
					}
					.onMove { from, to in items.move(fromOffsets: from, toOffset: to) }
					.onDelete { at in
						for t in at.map({ items[$0] }) where !catalog.contains(where: { $0.id == t.id }) { spare.append(t) }
						items.remove(atOffsets: at)
					}
				} header: {
					HStack {
						Spacer()
						if items.count > 1 { EditButton().textCase(nil).font(.rounded(16, .semibold)) }
					}
				}
			}
			if !offer.isEmpty {
				Section("Vorschläge") {
					ForEach(offer) { t in
						Button { add(t) } label: {
							HStack(spacing: 12) {
								Image(systemName: "plus.circle.fill").font(.system(size: 22)).foregroundStyle(Theme.go)
								Text(t.emoji).font(.system(size: 24))
								Text(t.name).font(.rounded(17)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.75)
								Spacer()
								if let m = t.min { Text("\(m) min").font(.rounded(15)).foregroundStyle(Theme.ink.opacity(0.62)) }
							}
						}
					}
				}
			}
			Section("Eigene Sache") {
				HStack(spacing: 10) {
					Button { pickingEmoji = true } label: {
						Text(ownEmoji).font(.system(size: 26))
							.frame(width: 44, height: 44)
							.background(Theme.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
					}
					.buttonStyle(.plain)
					.accessibilityLabel("Emoji wählen")
					TextField("Eigene Sache", text: $ownName)
						.font(.rounded(17))
						.focused($ownFocused)
						.submitLabel(.done)
						.onSubmit(addOwn)
					Button("Hinzufügen", action: addOwn)
						.buttonStyle(PillStyle(small: true))
						.disabled(ownName.trimmingCharacters(in: .whitespaces).isEmpty)
				}
			}
		}
		.scrollContentBackground(.hidden)
		.background(Theme.calm)
		.sheet(isPresented: $pickingEmoji) { EmojiPicker(current: ownEmoji) { ownEmoji = $0 } }
	}

	private func binding(_ id: String) -> Binding<Item> {
		Binding {
			items.first { $0.id == id } ?? Item(id: id, emoji: "⭐", name: "")
		} set: { v in
			if let i = items.firstIndex(where: { $0.id == id }) { items[i] = v }
		}
	}

	private func add(_ t: Item) {
		withAnimation {
			spare.removeAll { $0.id == t.id }
			items.append(t)
		}
	}

	private func addOwn() {
		let name = ownName.trimmingCharacters(in: .whitespaces)
		guard !name.isEmpty else { ownFocused = true; return }
		withAnimation { items.append(Item(id: Catalog.newId(), emoji: ownEmoji, name: String(name.prefix(40)), min: timed ? 5 : nil)) }
		ownEmoji = "⭐"
		ownName = ""
		ownFocused = false
	}
}

struct EditorRow: View {
	let item: Item
	let timed: Bool

	var body: some View {
		HStack(spacing: 12) {
			Text(item.emoji).font(.system(size: 28))
			VStack(alignment: .leading, spacing: 2) {
				Text(item.name).font(.rounded(18, .semibold)).foregroundStyle(Theme.ink).lineLimit(1).minimumScaleFactor(0.75)
				Text(timed ? "\(item.minutes) min · \(HM.daysLabel(item.days))" : HM.daysLabel(item.days))
					.font(.rounded(14))
					.monospacedDigit()
					.foregroundStyle(Theme.ink.opacity(0.62))
			}
		}
		.padding(.vertical, 2)
	}
}

// One item: emoji, name, minutes, weekdays.
struct ItemEditor: View {
	@Binding var item: Item
	let timed: Bool
	@State private var name = ""
	@State private var pickingEmoji = false

	var body: some View {
		Form {
			Section {
				HStack(spacing: 14) {
					Button { pickingEmoji = true } label: {
						Text(item.emoji).font(.system(size: 40))
							.frame(width: 64, height: 64)
							.background(Theme.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
					}
					.buttonStyle(.plain)
					.accessibilityLabel("Emoji ändern")
					TextField("Name", text: $name)
						.font(.rounded(22, .semibold))
						.submitLabel(.done)
						.onChange(of: name) { _, v in
							let n = v.trimmingCharacters(in: .whitespaces)
							if !n.isEmpty { item.name = String(n.prefix(40)) }
						}
				}
			}
			if timed {
				Section {
					Stepper(value: Binding { item.minutes } set: { item.min = min(90, max(1, $0)) }, in: 1...90) {
						Text("\(item.minutes) min").font(.rounded(22, .semibold)).monospacedDigit()
					}
				}
			}
			Section("Tage") {
				HStack(spacing: 6) {
					ForEach(1...7, id: \.self) { d in
						let on = item.on(d)
						Button { toggle(d) } label: {
							Text(HM.weekdays[d - 1])
								.font(.rounded(16, .semibold))
								.foregroundStyle(on ? .white : Theme.ink.opacity(0.62))
								.frame(maxWidth: .infinity, minHeight: 40)
								.background(on ? Theme.blue : Theme.ink.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
						}
						.buttonStyle(.plain)
						.accessibilityAddTraits(on ? .isSelected : [])
					}
				}
			}
		}
		.scrollContentBackground(.hidden)
		.background(Theme.calm)
		.navigationTitle(item.name)
		.navigationBarTitleDisplayMode(.inline)
		.onAppear { name = item.name }
		.sheet(isPresented: $pickingEmoji) { EmojiPicker(current: item.emoji) { item.emoji = $0 } }
	}

	// At least one day stays on; all seven means every day.
	private func toggle(_ d: Int) {
		let days = (1...7).filter { $0 == d ? !item.on($0) : item.on($0) }
		guard !days.isEmpty else { return }
		item.days = days.count == 7 ? nil : days
	}
}
