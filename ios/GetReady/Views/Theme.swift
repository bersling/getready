import SwiftUI

extension Color {
	init(hex: UInt32, opacity: Double = 1) {
		self.init(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255,
		          blue: Double(hex & 255) / 255, opacity: opacity)
	}
}

extension Font {
	static func rounded(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font {
		.system(size: size, weight: weight, design: .rounded)
	}
}

// The colours of the web app: the background tells the state at a glance.
enum Theme {
	static let ink = Color(hex: 0x1E2340)
	static let go = Color(hex: 0x1FB964)
	static let card = Color.white
	static let calm = Color(hex: 0xE6F4FF)
	static let sheet = Color(hex: 0xF3F8FF)
	static let blue = Color(hex: 0x2B5BD7)

	static func paper(_ p: Phase) -> Color {
		switch p {
		case .early, .active: return calm
		case .low: return Color(hex: 0xFFF0B3)
		case .late: return Color(hex: 0xFF6F61)
		case .finished: return Color(hex: 0xCFF3DB)
		}
	}

	static func ring(_ p: Phase) -> Color {
		switch p {
		case .early, .active: return blue
		case .low: return Color(hex: 0xE8930C)
		case .late: return ink
		case .finished: return go
		}
	}

	static func track(_ p: Phase) -> Color { ink.opacity(p == .late ? 0.22 : 0.10) }
	static func soft(_ p: Phase) -> Color { ink.opacity(p == .late ? 0.75 : 0.62) }
}

// The background, pulsing red while overdue.
struct PhaseBackground: View {
	let phase: Phase
	@Environment(\.accessibilityReduceMotion) private var reduceMotion

	var body: some View {
		if phase == .late && !reduceMotion {
			TimelineView(.animation(minimumInterval: 1 / 30)) { ctx in
				let t = ctx.date.timeIntervalSinceReferenceDate
				let k = (1 - cos(t / 1.6 * 2 * .pi)) / 2   // 0 → 1 → 0 every 1.6 s
				Color(.sRGB, red: 1, green: (0x6F + (0xB3 - 0x6F) * k) / 255, blue: (0x61 + (0xA9 - 0x61) * k) / 255)
			}
			.ignoresSafeArea()
		} else {
			Theme.paper(phase)
				.animation(.easeInOut(duration: 0.6), value: phase)
				.ignoresSafeArea()
		}
	}
}

// Big buttons shrink a little while pressed.
struct PressStyle: ButtonStyle {
	func makeBody(configuration: Configuration) -> some View {
		configuration.label
			.scaleEffect(configuration.isPressed ? 0.97 : 1)
			.animation(.easeOut(duration: 0.12), value: configuration.isPressed)
	}
}

struct CheckCircle: View {
	let done: Bool
	var size: CGFloat = 32
	var track = Theme.track(.early)

	var body: some View {
		ZStack {
			Circle().strokeBorder(done ? Theme.go : track, lineWidth: 3)
			if done {
				Circle().fill(Theme.go)
				Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .heavy)).foregroundStyle(.white)
			}
		}
		.frame(width: size, height: size)
	}
}
