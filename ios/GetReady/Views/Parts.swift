import SwiftUI
import UniformTypeIdentifiers

// ---- top bar pieces ----

struct ClockText: View {
	let now: Date
	var size: CGFloat = 36
	var body: some View {
		Text(Morning.clock(now)).font(.rounded(size, .bold)).monospacedDigit().tracking(0.5)
	}
}

// "🏫 los um 07:30": tap to change today's leave time. Bold while changed.
struct LeaveChip: View {
	@Bindable var model: Morning
	var size: CGFloat = 17
	var showStart = false
	@State private var open = false

	var body: some View {
		Button { open = true } label: {
			HStack(spacing: 0) {
				Text("🏫 los um ")
				Text(model.leaveToday).underline(pattern: .dash)
				if showStart { Text(" · Start \(Morning.clock(model.startAt))") }
			}
			.font(.rounded(size, model.leaveChanged ? .bold : .medium))
			.monospacedDigit()
			.foregroundStyle(model.leaveChanged ? Theme.ink : Theme.soft(model.phase))
			.lineLimit(1)
		}
		.buttonStyle(.plain)
		.popover(isPresented: $open) {
			VStack(spacing: 4) {
				Text("Heute los um").font(.rounded(17, .semibold)).padding(.top, 14)
				DatePicker("Heute los um", selection: leaveDate, displayedComponents: .hourAndMinute)
					.datePickerStyle(.wheel)
					.labelsHidden()
					.environment(\.locale, Locale(identifier: "de_CH"))
				if model.leaveChanged {
					Button("Zurücksetzen") { model.setLeave(nil) }
						.font(.rounded(17, .semibold))
						.padding(.bottom, 14)
				}
			}
			.padding(.horizontal, 16)
			.presentationCompactAdaptation(.popover)
		}
	}

	private var leaveDate: Binding<Date> {
		Binding {
			let m = HM.minutes(model.leaveToday)
			return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
		} set: { d in
			let c = Calendar.current.dateComponents([.hour, .minute], from: d)
			model.setLeave(String(format: "%02d:%02d", c.hour ?? 0, c.minute ?? 0))
		}
	}
}

// "☀️ 9°", or "💧💧💧 9° · Regen ab 10:00" with the drops showing the strength.
struct WeatherChip: View {
	let report: Weather.Report?
	let now: Date
	var size: CGFloat = 17
	var color: Color

	var body: some View {
		if let w = report {
			if let r = w.rain {
				let c = Calendar.current.dateComponents([.hour, .minute], from: now)
				let soon = r.startMin <= (c.hour ?? 0) * 60 + (c.minute ?? 0)
				HStack(spacing: 4) {
					HStack(spacing: -size * 0.3) {
						ForEach(0..<5, id: \.self) { i in
							Text(r.snow ? "❄️" : "💧").font(.system(size: size * 0.8))
								.grayscale(i < r.drops ? 0 : 1).opacity(i < r.drops ? 1 : 0.3)
						}
					}
					Text("\(w.temp)° · \(r.snow ? "Schnee" : "Regen")\(soon ? "" : " ab \(HM.text(r.startMin))")")
				}
				.font(.rounded(size))
				.lineLimit(1)
				.minimumScaleFactor(0.7)
				.foregroundStyle(color)
			} else {
				Text("☀️ \(w.temp)°").font(.rounded(size)).lineLimit(1).foregroundStyle(color)
			}
		}
	}
}

// ⚙️ opens the settings only when held for 2 s, so a kid doesn't open them by
// accident: a ring around it fills up. A short tap wiggles it and shows a bubble.
struct GearButton: View {
	var size: CGFloat = 48
	let phase: Phase
	let action: () -> Void
	@State private var holding = false
	@State private var pressedAt = Date.distantPast
	@State private var tip = false
	@State private var nudge = 0.0
	@State private var opened = 0

	var body: some View {
		ZStack {
			Circle().stroke(Theme.track(phase), lineWidth: 3.5)
			Circle()
				.trim(from: 0, to: holding ? 1 : 0)
				.stroke(Theme.ring(phase), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
				.rotationEffect(.degrees(-90))
			Text("⚙️")
				.font(.system(size: size * 0.52))
				.rotationEffect(.degrees(holding ? 180 : nudge))
		}
		.padding(2)
		.frame(width: size, height: size)
		.contentShape(Circle())
		.onLongPressGesture(minimumDuration: 2, maximumDistance: 40) {
			holding = false
			tip = false
			opened += 1
			action()
		} onPressingChanged: { pressing in
			if pressing {
				pressedAt = Date()
				tip = false
				withAnimation(.linear(duration: 2)) { holding = true }
			} else {
				withAnimation(.easeOut(duration: 0.2)) { holding = false }
				if Date().timeIntervalSince(pressedAt) < 1.9 { wiggle() }
			}
		}
		.sensoryFeedback(.impact, trigger: opened)
		.overlay(alignment: .topTrailing) {
			if tip {
				Text("Gedrückt halten")
					.font(.rounded(15, .semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 12).padding(.vertical, 8)
					.background(Theme.ink, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
					.fixedSize()
					.offset(y: size + 6)
					.transition(.opacity)
					.allowsHitTesting(false)
			}
		}
		.accessibilityElement()
		.accessibilityLabel("Einstellungen")
		.accessibilityHint("Gedrückt halten")
		.accessibilityAddTraits(.isButton)
		.accessibilityAction { action() }
	}

	private func wiggle() {
		withAnimation(.easeInOut(duration: 0.12)) { nudge = -30 }
		withAnimation(.easeInOut(duration: 0.12).delay(0.12)) { nudge = 30 }
		withAnimation(.easeInOut(duration: 0.12).delay(0.24)) { nudge = 0 }
		withAnimation { tip = true }
		DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { withAnimation { tip = false } }
	}
}

// ---- the ring ----

struct RingView: View {
	let size: CGFloat
	let frac: Double
	let phase: Phase
	let emoji: String
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		ZStack {
			let line = size * 18 / 280
			Circle()
				.stroke(Theme.track(phase), lineWidth: line)
				.padding(size * 20 / 280)
			Circle()
				.trim(from: 0, to: min(1, max(0, frac)))
				.stroke(Theme.ring(phase), style: StrokeStyle(lineWidth: line, lineCap: .round))
				.rotationEffect(.degrees(-90))
				.padding(size * 20 / 280)
				.opacity(phase == .late ? 0 : 1)
				.animation(.linear(duration: 0.25), value: frac)
			Circle().fill(Theme.card).padding(size * 0.085)
			if phase == .late && !reduceMotion {
				TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
					let t = ctx.date.timeIntervalSinceReferenceDate
					emojiText.rotationEffect(.degrees(7 * sin(t / 0.8 * 2 * .pi)))
				}
			} else {
				emojiText
			}
		}
		.frame(width: size, height: size)
	}

	private var emojiText: some View {
		Text(emoji).font(.system(size: size * 0.48)).minimumScaleFactor(0.5).lineLimit(1)
	}
}

// ---- the routine on phones: a strip of big emoji tiles ----

struct Tile: View {
	let item: Item
	let done: Bool
	let current: Bool
	let size: CGFloat
	let phase: Phase

	var body: some View {
		let shape = RoundedRectangle(cornerRadius: size * 0.24, style: .continuous)
		ZStack(alignment: .bottomTrailing) {
			shape.fill(done ? Theme.card.opacity(0.5) : Theme.card)
			Text(item.emoji)
				.font(.system(size: size * 0.56))
				.opacity(done ? 0.35 : 1)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
			if done {
				CheckCircle(done: true, size: max(18, size * 0.26)).padding(5)
			}
		}
		.frame(width: size, height: size)
		.overlay(shape.strokeBorder(current ? Theme.ring(phase) : .clear, lineWidth: 3))
		.shadow(color: current ? Theme.ring(phase).opacity(0.3) : .clear, radius: 5, y: 3)
		.contentShape(.dragPreview, shape)
		.accessibilityElement()
		.accessibilityLabel(item.name)
		.accessibilityAddTraits(done ? [.isButton, .isSelected] : .isButton)
	}
}

// Hold a tile (or a row) to lift it, drag it over another one to swap places.
struct ReorderDrop: DropDelegate {
	let target: String
	@Binding var dragging: String?
	let model: Morning

	func dropEntered(info: DropInfo) {
		guard let d = dragging, d != target else { return }
		withAnimation(.snappy) { model.move(d, to: target) }
	}
	func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }
	func performDrop(info: DropInfo) -> Bool { dragging = nil; return true }
}

struct Strip: View {
	@Bindable var model: Morning
	let width: CGFloat
	let short: Bool
	@State private var dragging: String?

	var body: some View {
		let items = model.order
		let n = CGFloat(max(1, items.count)), gap: CGFloat = short ? 8 : 10
		let tile = min(short ? 66 : 84, max(short ? 56 : 64, (width - 32 - (n - 1) * gap) / n))
		let cur = model.currentIndex
		VStack(spacing: 4) {
			ScrollViewReader { proxy in
				ScrollView(.horizontal, showsIndicators: false) {
					HStack(spacing: gap) {
						ForEach(Array(items.enumerated()), id: \.element.id) { i, t in
							Tile(item: t, done: model.isDone(t), current: i == cur, size: tile, phase: model.phase)
								.id(t.id)
								.onTapGesture { model.toggle(t) }
								.onDrag {
									dragging = t.id
									return NSItemProvider(object: t.id as NSString)
								}
								.onDrop(of: [UTType.text], delegate: ReorderDrop(target: t.id, dragging: $dragging, model: model))
						}
					}
					.padding(.vertical, 6)
					.frame(minWidth: width - 32)
				}
				.safeAreaPadding(.horizontal, 16)
				.mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 16 / width),
				                             .init(color: .black, location: 1 - 16 / width), .init(color: .clear, location: 1)],
				                     startPoint: .leading, endPoint: .trailing))
				// keep the current tile in view, with the one before it showing; only
				// when the current one changes, so a kid can swipe ahead to look
				.onAppear { follow(proxy, cur, animated: false) }
				.onChange(of: cur) { follow(proxy, cur, animated: true) }
			}
			StepsLine(model: model)
				.padding(.horizontal, 16)
		}
	}

	private func follow(_ proxy: ScrollViewProxy, _ cur: Int?, animated: Bool) {
		let items = model.order
		guard !items.isEmpty else { return }
		let i = max(0, (cur ?? items.count - 1) - 1)
		if animated { withAnimation(.easeInOut) { proxy.scrollTo(items[i].id, anchor: .leading) } }
		else { proxy.scrollTo(items[i].id, anchor: .leading) }
	}
}

// The whole morning as one line, each item as long as its minutes.
struct StepsLine: View {
	@Bindable var model: Morning

	var body: some View {
		let items = model.order
		let cur = model.currentIndex
		var progress = 0.0
		if case .task(_, let p, let frac, _, _) = model.stage, p != .early { progress = 1 - frac }
		return GeometryReader { g in
			let total = CGFloat(max(1, items.reduce(0) { $0 + $1.minutes }))
			let room = g.size.width - CGFloat(max(0, items.count - 1)) * 3
			HStack(spacing: 3) {
				ForEach(Array(items.enumerated()), id: \.element.id) { i, t in
					let w = max(3, room * CGFloat(t.minutes) / total)
					ZStack(alignment: .leading) {
						Capsule().fill(model.isDone(t) ? Theme.go : Theme.track(model.phase))
						if i == cur {
							Capsule().fill(Theme.ring(model.phase)).frame(width: w * min(1, max(0, progress)))
						}
					}
					.frame(width: w)
				}
			}
		}
		.frame(height: 6)
		.opacity(items.count > 1 ? 1 : 0)
		.accessibilityHidden(true)
	}
}

// ---- lists: the side list (iPad, landscape) and the parents' sheet ----

struct ItemRow: View {
	let item: Item
	let done: Bool
	var current = false
	var phase: Phase = .early
	var big = true

	var body: some View {
		HStack(spacing: big ? 12 : 10) {
			CheckCircle(done: done, size: big ? 32 : 26, track: Theme.track(phase))
			Text(item.emoji).font(.system(size: big ? 28 : 22)).opacity(done ? 0.5 : 1)
			VStack(alignment: .leading, spacing: 1) {
				Text(item.name)
					.font(.rounded(big ? 19 : 16, .semibold))
					.lineLimit(2)
					.minimumScaleFactor(0.8)
					.strikethrough(done, color: Theme.ink)
					.opacity(done ? 0.55 : 1)
				if let m = item.min {
					Text("\(m) min").font(.rounded(13)).foregroundStyle(Theme.ink.opacity(0.62)).monospacedDigit()
				} else if let note = item.note {
					Text(note).font(.rounded(13)).foregroundStyle(Theme.ink.opacity(0.62)).lineLimit(1).minimumScaleFactor(0.7)
				}
			}
			Spacer(minLength: 0)
		}
		.foregroundStyle(Theme.ink)
		.padding(.horizontal, 12)
		.padding(.vertical, big ? 10 : 6)
		.background(done ? Theme.card.opacity(0.45) : Theme.card, in: RoundedRectangle(cornerRadius: big ? 18 : 14, style: .continuous))
		.overlay(RoundedRectangle(cornerRadius: big ? 18 : 14, style: .continuous)
			.strokeBorder(current ? Theme.ring(phase) : .clear, lineWidth: 3))
		.contentShape(.dragPreview, RoundedRectangle(cornerRadius: big ? 18 : 14, style: .continuous))
		.accessibilityElement(children: .combine)
		.accessibilityAddTraits(done ? [.isButton, .isSelected] : .isButton)
	}
}

struct ListTitle: View {
	let text: String
	var color = Theme.ink.opacity(0.62)
	var body: some View {
		Text(text.uppercased()).font(.rounded(14, .semibold)).tracking(1.1).foregroundStyle(color).padding(.leading, 4)
	}
}

// Wide screens: both lists on the side.
struct SideLists: View {
	@Bindable var model: Morning
	let compact: Bool
	@State private var dragging: String?

	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: compact ? 6 : 8) {
				ListTitle(text: "Meine Liste", color: Theme.soft(model.phase))
				let cur = model.currentIndex
				ForEach(Array(model.order.enumerated()), id: \.element.id) { i, t in
					ItemRow(item: t, done: model.isDone(t), current: i == cur, phase: model.phase, big: !compact)
						.onTapGesture { model.toggle(t) }
						.onDrag {
							dragging = t.id
							return NSItemProvider(object: t.id as NSString)
						}
						.onDrop(of: [UTType.text], delegate: ReorderDrop(target: t.id, dragging: $dragging, model: model))
				}
				if !model.parentsToday.isEmpty {
					ListTitle(text: "Eltern", color: Theme.soft(model.phase)).padding(.top, compact ? 8 : 14)
					ForEach(model.parentsToday) { p in
						ItemRow(item: p, done: model.isParentDone(p), phase: model.phase, big: false)
							.onTapGesture { model.toggleParent(p) }
					}
				}
			}
			.padding(4)
		}
		.scrollIndicators(.hidden)
	}
}

// Phones: the parents' list in a sheet, with "Neu starten".
struct ParentsSheet: View {
	@Bindable var model: Morning
	@State private var confirm = false

	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 8) {
				ListTitle(text: "Eltern").padding(.bottom, 2)
				ForEach(model.parentsToday) { p in
					ItemRow(item: p, done: model.isParentDone(p))
						.onTapGesture { model.toggleParent(p) }
				}
				ResetButton(model: model)
					.frame(maxWidth: .infinity)
					.padding(.top, 12)
			}
			.padding(.horizontal, 16)
			.padding(.top, 24)
		}
		.presentationDetents([.medium, .large])
		.presentationDragIndicator(.visible)
		.presentationBackground(Theme.sheet)
		.sensoryFeedback(.success, trigger: model.feedback)
	}
}

struct ResetButton: View {
	@Bindable var model: Morning
	var size: CGFloat = 17
	var color = Theme.ink.opacity(0.62)
	@State private var confirm = false

	var body: some View {
		Button("Neu starten") { confirm = true }
			.font(.rounded(size))
			.foregroundStyle(color)
			.confirmationDialog("Den Morgen neu starten?", isPresented: $confirm, titleVisibility: .visible) {
				Button("Neu starten", role: .destructive) { model.reset() }
				Button("Abbrechen", role: .cancel) {}
			}
	}
}
