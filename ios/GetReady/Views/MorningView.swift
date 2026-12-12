import SwiftUI

// The timer screen. Phones (narrower than 600 pt) give the screen to the kid: a
// top bar, the routine as a strip of big tiles, the ring, a big Fertig at the
// thumb; the parents' list sits in a sheet. iPads and phones in landscape show
// both lists on the side and the ring next to them.
struct MorningView: View {
	@Bindable var model: Morning
	let openSettings: () -> Void

	var body: some View {
		GeometryReader { g in
			let wide = g.size.width >= 600
			ZStack {
				PhaseBackground(phase: model.phase)
				if wide { wideLayout(g.size) } else { phoneLayout(g.size) }
				if model.stage == .finished && !model.finishDismissed {
					FinishOverlay(model: model, size: g.size)
						.transition(.opacity)
						.zIndex(2)
				}
			}
			.animation(.easeInOut(duration: 0.3), value: model.stage == .finished && !model.finishDismissed)
		}
		.sensoryFeedback(.success, trigger: model.feedback)
	}

	// ---- phones ----
	private func phoneLayout(_ size: CGSize) -> some View {
		let short = size.height < 640
		return VStack(spacing: short ? 8 : 12) {
			VStack(spacing: 2) {
				HStack {
					ClockText(now: model.now, size: short ? 30 : 36)
					Spacer()
					GearButton(size: 48, phase: model.phase, action: openSettings)
				}
				.zIndex(1)   // the gear's "Gedrückt halten" bubble hangs over the row below
				HStack(alignment: .firstTextBaseline) {
					LeaveChip(model: model, size: short ? 15 : 17)
						.fixedSize()
						.layoutPriority(1)
					Spacer(minLength: 8)
					WeatherChip(report: model.weather, now: model.now, size: short ? 15 : 17, color: Theme.soft(model.phase))
						.multilineTextAlignment(.trailing)
				}
			}
			.padding(.horizontal, 16)
			.zIndex(1)
			if !model.order.isEmpty {
				Strip(model: model, width: size.width, short: short)
			}
			StageView(model: model, phone: true)
			VStack(spacing: 8) {
				DoneButton(model: model, size: short ? 28 : 32)
				HStack {
					UndoButton(model: model, size: short ? 15 : 16)
					Spacer()
					ParentsButton(model: model, size: short ? 15 : 17)
				}
			}
			.padding(.horizontal, 16)
		}
		.padding(.top, short ? 6 : 10)
		.padding(.bottom, 8)
		.sheet(isPresented: $model.parentsOpen) { ParentsSheet(model: model) }
	}

	// ---- iPads and landscape ----
	private func wideLayout(_ size: CGSize) -> some View {
		let compact = size.height < 520
		return VStack(spacing: compact ? 6 : 16) {
			HStack(alignment: .center, spacing: 18) {
				ClockText(now: model.now, size: compact ? 26 : 40)
				LeaveChip(model: model, size: compact ? 14 : 18, showStart: true)
				WeatherChip(report: model.weather, now: model.now, size: compact ? 14 : 18, color: Theme.soft(model.phase))
				Spacer()
				ResetButton(model: model, size: compact ? 14 : 18, color: Theme.soft(model.phase))
				GearButton(size: compact ? 38 : 48, phase: model.phase, action: openSettings)
			}
			.zIndex(1)
			HStack(alignment: .top, spacing: compact ? 16 : 36) {
				SideLists(model: model, compact: compact)
					.frame(width: max(220, size.width * (compact ? 0.34 : 0.36)))
				VStack(spacing: compact ? 4 : 12) {
					StageView(model: model, phone: false)
					DoneButton(model: model, size: compact ? 22 : 34)
						.frame(maxWidth: compact ? 360 : 480)
					UndoButton(model: model, size: compact ? 14 : 18)
				}
			}
		}
		.padding(.horizontal, compact ? 12 : 32)
		.padding(.top, compact ? 6 : 16)
		.padding(.bottom, compact ? 4 : 16)
		.frame(maxWidth: 1100)
	}
}

// The ring with the current task, its time left and a hint.
struct StageView: View {
	@Bindable var model: Morning
	let phone: Bool

	var body: some View {
		GeometryReader { g in
			let w = g.size.width, h = g.size.height
			let ring = min(w * (phone ? 0.86 : 0.80), h * (phone ? 0.58 : 0.56), phone ? 380 : 440)
			let title = min(phone ? 42 : 52, max(phone ? 24 : 20, min(w * 0.10, h * 0.075)))
			let big = min(phone ? 80 : 76, max(34, min(w * 0.19, h * 0.13)))
			let hint = min(22, max(15, min(w * 0.046, h * 0.042)))
			let s = content
			VStack(spacing: 2) {
				RingView(size: ring, frac: s.frac, phase: model.phase, emoji: s.emoji)
				Text(s.title)
					.font(.rounded(title, .bold))
					.multilineTextAlignment(.center)
					.lineLimit(2)
					.minimumScaleFactor(0.6)
					.padding(.top, 4)
				if !s.timer.isEmpty {
					Text(s.timer)
						.font(.rounded(s.words ? title * 0.8 : s.long ? big * 0.7 : big, s.words ? .semibold : .bold))
						.foregroundStyle(s.words ? Theme.soft(model.phase) : Theme.ink)
						.monospacedDigit()
						.lineLimit(1)
						.minimumScaleFactor(0.5)
				}
				Text(s.hint)
					.font(.rounded(hint))
					.foregroundStyle(Theme.soft(model.phase))
					.multilineTextAlignment(.center)
					.lineLimit(2)
					.minimumScaleFactor(0.7)
			}
			.foregroundStyle(Theme.ink)
			.padding(.horizontal, 12)
			.frame(width: w, height: h)
		}
	}

	private var content: (emoji: String, title: String, timer: String, hint: String, frac: Double, words: Bool, long: Bool) {
		switch model.stage {
		case .calm(let e, let t, let h): return (e, t, "", h, 1, false, false)
		case .parents(let p, let open):
			return (p.emoji, p.name, open == 1 ? "noch 1 Sache" : "noch \(open) Sachen", "für die Eltern", 1, true, false)
		case .task(let t, let phase, let frac, let timer, let hint):
			return (t.emoji, t.name, timer, hint, frac, false, phase == .late)
		case .finished:
			return (model.sticker, "", "", "Viel Spass in der Schule!", 1, false, false)
		}
	}
}

struct DoneButton: View {
	@Bindable var model: Morning
	let size: CGFloat

	var body: some View {
		let active = { if case .task = model.stage { return true }; if case .parents = model.stage { return true }; return false }()
		Button { model.pressDone() } label: {
			Text("Fertig ✓")
				.font(.rounded(size, .bold))
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, size * 0.5)
				.background(Theme.go, in: Capsule())
		}
		.buttonStyle(PressStyle())
		.opacity(active ? 1 : 0)
		.disabled(!active)
	}
}

struct UndoButton: View {
	@Bindable var model: Morning
	let size: CGFloat

	var body: some View {
		let show: Bool = {
			switch model.stage {
			case .task, .finished: return model.anythingTicked
			case .parents: return true
			case .calm: return false
			}
		}()
		Button("Hoppla, rückgängig") { model.undo() }
			.font(.rounded(size))
			.foregroundStyle(Theme.soft(model.phase))
			.padding(.vertical, 8)
			.opacity(show ? 1 : 0)
			.disabled(!show)
	}
}

// Phones: "👪 Eltern" with the number of open to-dos; opens the parents' sheet.
struct ParentsButton: View {
	@Bindable var model: Morning
	let size: CGFloat

	var body: some View {
		let open = model.openParents.count
		Button { model.parentsOpen = true } label: {
			HStack(spacing: 8) {
				Text("👪 Eltern").font(.rounded(size, .semibold)).foregroundStyle(Theme.ink)
				Text(open > 0 ? "\(open)" : "✓")
					.font(.rounded(size - 2, .semibold))
					.foregroundStyle(.white)
					.frame(minWidth: 28, minHeight: 28)
					.padding(.horizontal, open > 9 ? 6 : 0)
					.background(open > 0 ? Theme.ring(model.phase == .late ? .active : model.phase) : Theme.go, in: Capsule())
			}
			.padding(.leading, 16).padding(.trailing, 8).padding(.vertical, 8)
			.background(Theme.card, in: Capsule())
		}
		.buttonStyle(PressStyle())
	}
}

// "Hier ist dein Sticker!": one sticker per morning. A tap closes it.
struct FinishOverlay: View {
	@Bindable var model: Morning
	let size: CGSize
	@State private var pop = false

	var body: some View {
		ZStack {
			Theme.paper(.finished).ignoresSafeArea()
			VStack(spacing: 8) {
				Text("Hier ist dein Sticker!")
					.font(.rounded(min(64, max(32, size.width * 0.085)), .bold))
					.multilineTextAlignment(.center)
				Text(model.sticker)
					.font(.system(size: min(240, size.width * 0.42, size.height * 0.36)))
					.scaleEffect(pop ? 1 : 0.01)
					.rotationEffect(.degrees(pop ? 0 : -30))
				Text("Viel Spass in der Schule!")
					.font(.rounded(min(26, max(18, size.width * 0.05))))
					.foregroundStyle(Theme.ink.opacity(0.62))
			}
			.foregroundStyle(Theme.ink)
			.padding(24)
		}
		.contentShape(Rectangle())
		.onTapGesture { model.finishDismissed = true }
		.onAppear { withAnimation(.spring(response: 0.6, dampingFraction: 0.55).delay(0.1)) { pop = true } }
	}
}
