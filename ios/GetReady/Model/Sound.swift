import AVFoundation

// The four sounds, synthesised like the web app's oscillators: a chime when a
// task begins, beeps while overdue, a jingle on done, a fanfare at the end.
// The audio session is `playback`, so they sound even with the silent switch on,
// and mixes with other apps' audio.
final class Sound {
	enum Kind: CaseIterable { case start, late, done, finish }

	private let engine = AVAudioEngine()
	private let player = AVAudioPlayerNode()
	private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
	private var buffers: [Kind: AVAudioPCMBuffer] = [:]
	private var ready = false

	private struct Tone { let freq: Double; let at: Double; let dur: Double; var square = false; var gain = 0.18 }

	private static let tones: [Kind: [Tone]] = [
		.start: [Tone(freq: 523, at: 0, dur: 0.25), Tone(freq: 659, at: 0.18, dur: 0.35)],
		.late: [0, 0.2, 0.4].map { Tone(freq: 880, at: $0, dur: 0.13, square: true, gain: 0.10) },
		.done: [523, 659, 784, 1047].enumerated().map { Tone(freq: $1, at: Double($0) * 0.09, dur: 0.3) },
		.finish: [523, 659, 784, 1047, 1319].enumerated().map { Tone(freq: $1, at: Double($0) * 0.12, dur: 0.5) },
	]

	init() {
		for k in Kind.allCases { buffers[k] = render(Self.tones[k]!) }
	}

	private func setUp() {
		guard !ready else { return }
		let s = AVAudioSession.sharedInstance()
		try? s.setCategory(.playback, mode: .default, options: [.mixWithOthers])
		try? s.setActive(true)
		engine.attach(player)
		engine.connect(player, to: engine.mainMixerNode, format: format)
		ready = true
	}

	func play(_ kind: Kind) {
		setUp()
		// an interruption or route change stops the engine: start it again
		if !engine.isRunning {
			do { try engine.start() } catch { return }
		}
		guard let b = buffers[kind] else { return }
		player.scheduleBuffer(b, at: nil, options: [.interrupts])
		if !player.isPlaying { player.play() }
	}

	// Each tone: a 15 ms exponential attack to `gain`, then an exponential decay
	// over `dur`, like the web app's gain ramps.
	private func render(_ tones: [Tone]) -> AVAudioPCMBuffer {
		let rate = format.sampleRate
		let length = (tones.map { $0.at + $0.dur }.max() ?? 0) + 0.05
		let frames = AVAudioFrameCount(length * rate)
		let buf = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames)!
		buf.frameLength = frames
		let out = buf.floatChannelData![0]
		for i in 0..<Int(frames) { out[i] = 0 }
		let floor = 0.0001, attack = 0.015
		for t in tones {
			let first = Int(t.at * rate), count = Int(t.dur * rate)
			for n in 0..<count where first + n < Int(frames) {
				let x = Double(n) / rate
				let env = x < attack
					? floor * pow(t.gain / floor, x / attack)
					: t.gain * pow(floor / t.gain, (x - attack) / (t.dur - attack))
				let phase = 2 * Double.pi * t.freq * x
				let wave = t.square ? (sin(phase) >= 0 ? 1.0 : -1.0) : sin(phase)
				out[first + n] += Float(wave * env)
			}
		}
		return buf
	}
}
