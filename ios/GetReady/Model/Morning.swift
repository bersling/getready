import Foundation
import Observation

// One morning: today's items, what's ticked, the timing, and the sounds.
// The same rules as the web app (index.html), which is the spec.
//
// Timing: every item keeps its own length. The morning starts at the leave time
// minus today's kid minutes. The current task starts when the previous one was
// ticked (at the earliest at the start) and ends late enough for every open task
// after it to get its full minutes before the leave time. So time saved earlier
// flows into it, and time lost earlier comes out of it.

enum Phase: String { case early, active, low, late, finished }

enum Stage: Equatable {
	case calm(emoji: String, title: String, hint: String)              // nothing today, or the morning is over
	case parents(item: Item, open: Int)                                // kid done, parents' to-dos left
	case task(item: Item, phase: Phase, frac: Double, timer: String, hint: String)
	case finished
}

@Observable
final class Morning {
	static let lowSeconds: TimeInterval = 60          // last minute turns yellow
	static let beepEvery: TimeInterval = 5            // how often to beep while overdue
	static let morningOver: TimeInterval = 60 * 60    // an hour after the leave time, the morning is over

	// ---- clock (practice runs: launch arguments `-at 07:12` and `-speed 20`) ----
	let practice: Bool
	private let speed: Double
	private let realStart = Date()
	private let simStart: Date
	private(set) var now = Date()

	private func clock() -> Date {
		simStart.addingTimeInterval(Date().timeIntervalSince(realStart) * speed)
	}

	// ---- settings ----
	private(set) var settings: Settings
	let firstRun: Bool
	private let demo: Bool   // `-demo YES`: the default routine, not stored (screenshots)

	// ---- today ----
	private(set) var doneAt: [String: Double] = [:]       // kids: id -> ms it was ticked
	private(set) var parentsDone: [String: Double] = [:]  // parents: id -> ms it was ticked
	private(set) var leaveOverride: String?               // today's leave time, if changed
	private var loadedDay = ""
	var finishDismissed = false   // tapped away; stays closed until something is unticked
	var parentsOpen = false       // phones: the parents' sheet
	var quiet = false             // wizard or settings open: no sounds

	// ---- weather ----
	private(set) var weather: Weather.Report?
	private var weatherAt = Date.distantPast
	private var weatherTask: Task<Void, Never>?

	private let sound = Sound()
	private var prevKey = ""
	private var lastBeep = Date.distantPast
	private var timer: Timer?
	private(set) var feedback = 0   // bumps on every tick of an item (haptics)

	init() {
		let args = UserDefaults.standard
		let at = args.string(forKey: "at")
		let sp = args.double(forKey: "speed")
		practice = at != nil || sp > 0
		speed = max(0.1, sp > 0 ? sp : 1)
		var start = realStart
		if let at {
			let p = at.split(separator: ":").compactMap { Int($0) }
			if p.count >= 2 {
				start = Calendar.current.date(bySettingHour: p[0], minute: p[1], second: p.count > 2 ? p[2] : 0, of: realStart) ?? realStart
			}
		}
		simStart = start
		now = start
		demo = args.bool(forKey: "demo")
		if demo {
			var s = Settings.defaults()
			s.plz = "8001"; s.place = "Zürich"; s.lat = 47.37; s.lon = 8.54
			settings = s
			firstRun = false
		} else if let s = Settings.load() {
			settings = s
			firstRun = false
		} else {
			settings = Settings.defaults().normalized()
			firstRun = true
		}
		#if DEBUG
		if args.bool(forKey: "reset") {   // UI tests: start the day from scratch
			for key in args.dictionaryRepresentation().keys where key.hasPrefix("getready:") && key != Settings.key {
				args.removeObject(forKey: key)
			}
		}
		#endif
		loadDay()
	}

	func run() {
		guard timer == nil else { return }
		let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in self?.tick() }
		RunLoop.main.add(t, forMode: .common)
		timer = t
		tick()
	}

	// ---- dates ----
	private var cal: Calendar { Calendar.current }
	var weekday: Int { weekday(of: now) }
	private func weekday(of d: Date) -> Int { (cal.component(.weekday, from: d) + 5) % 7 + 1 }   // 1 = Monday
	private func todayAt(_ hhmm: String) -> Date {
		let m = HM.minutes(hhmm)
		return cal.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: now) ?? now
	}
	private var today: String {
		let c = cal.dateComponents([.year, .month, .day], from: now)
		return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
	}
	private var dayKey: String { "getready:\(today)\(practice ? ":practice" : "")" }
	static func clock(_ d: Date) -> String {
		let c = Calendar.current.dateComponents([.hour, .minute], from: d)
		return String(format: "%02d:%02d", c.hour!, c.minute!)
	}
	static func duration(_ seconds: TimeInterval) -> String {
		let s = max(0, Int(seconds.rounded()))
		if s >= 3600 { return String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) }
		return String(format: "%d:%02d", s / 60, s % 60)
	}
	private static func minutesText(_ seconds: TimeInterval) -> String { "\(Int((seconds / 60).rounded())) min" }

	// ---- persistence (per day, reset automatically tomorrow) ----
	private struct DayState: Codable {
		var kids: [String: Double]?
		var parents: [String: Double]?
		var end: String?
	}

	private func loadDay() {
		loadedDay = today
		doneAt = [:]; parentsDone = [:]; leaveOverride = nil
		let d = UserDefaults.standard
		if let s = d.string(forKey: dayKey), let state = try? JSONDecoder().decode(DayState.self, from: Data(s.utf8)) {
			doneAt = state.kids ?? [:]
			parentsDone = state.parents ?? [:]
			if let e = state.end, e.range(of: #"^\d\d:\d\d$"#, options: .regularExpression) != nil { leaveOverride = e }
		}
		// earlier days' progress and stickers aren't needed any more
		for key in d.dictionaryRepresentation().keys
		where key.range(of: #"^getready:\d{4}-\d\d-\d\d"#, options: .regularExpression) != nil && !key.hasPrefix("getready:\(today)") {
			d.removeObject(forKey: key)
		}
	}

	private func save() {
		let state = DayState(kids: doneAt, parents: parentsDone, end: leaveOverride)
		if let data = try? JSONEncoder().encode(state) {
			UserDefaults.standard.set(String(decoding: data, as: UTF8.self), forKey: dayKey)
		}
	}

	// ---- today's morning ----
	var order: [Item] { settings.kids.filter { $0.on(weekday) } }
	var parentsToday: [Item] {
		settings.parents.filter { $0.on(weekday) } + (weather?.rain != nil ? [Catalog.rainGear] : [])
	}
	func isDone(_ t: Item) -> Bool { doneAt[t.id] != nil }
	func isParentDone(_ p: Item) -> Bool { parentsDone[p.id] != nil }
	var currentIndex: Int? { order.firstIndex { !isDone($0) } }
	var openParents: [Item] { parentsToday.filter { !isParentDone($0) } }
	var nothingToday: Bool { order.isEmpty && parentsToday.isEmpty }
	var allDone: Bool { !nothingToday && currentIndex == nil && openParents.isEmpty }
	var anythingTicked: Bool { !doneAt.isEmpty || !parentsDone.isEmpty }

	var leaveToday: String { leaveOverride.flatMap { $0 != settings.leave ? $0 : nil } ?? settings.leave }
	var leaveChanged: Bool { leaveToday != settings.leave }
	var endAt: Date { todayAt(leaveToday) }
	var startAt: Date { endAt.addingTimeInterval(-Double(order.reduce(0) { $0 + $1.minutes }) * 60) }

	private func taskWindow(_ i: Int) -> (start: Date, end: Date, bonus: TimeInterval) {
		let items = order
		let ticks = items.filter(isDone).compactMap { doneAt[$0.id] }.map { Date(timeIntervalSince1970: $0 / 1000) }
		let start = ([startAt] + ticks).max()!
		let after = items[(i + 1)...].filter { !isDone($0) }.reduce(0) { $0 + $1.minutes }
		let end = endAt.addingTimeInterval(-Double(after) * 60)
		return (start, end, end.timeIntervalSince(start) - Double(items[i].minutes) * 60)
	}

	// What the middle of the screen shows right now.
	var stage: Stage {
		let t = now
		if nothingToday { return .calm(emoji: "🌴", title: "Heute ist nichts auf der Liste", hint: "Schönen Tag!") }
		if allDone { return .finished }
		if t >= endAt.addingTimeInterval(Self.morningOver) { return .calm(emoji: "🌙", title: "Bis morgen!", hint: tomorrowText) }
		guard let i = currentIndex else {
			let open = openParents
			return .parents(item: open[0], open: open.count)
		}
		let cur = order[i]
		let w = taskWindow(i)
		if t < startAt {
			return .task(item: cur, phase: .early, frac: 1, timer: Self.duration(startAt.timeIntervalSince(t)),
			             hint: "geht los um \(Self.clock(startAt))")
		}
		if t < w.end {
			let left = w.end.timeIntervalSince(t)
			let low = left <= Self.lowSeconds
			let hint = low ? "Schnell, gleich ist die Zeit um!"
				: w.bonus >= 60 ? "bis \(Self.clock(w.end)) · \(Self.minutesText(w.bonus)) gespart 🎉"
				: "bis \(Self.clock(w.end))"
			return .task(item: cur, phase: low ? .low : .active, frac: left / max(1, w.end.timeIntervalSince(w.start)),
			             timer: Self.duration(left), hint: hint)
		}
		return .task(item: cur, phase: .late, frac: 0, timer: "\(Self.duration(t.timeIntervalSince(w.end))) zu spät",
		             hint: "hätte um \(Self.clock(w.end)) fertig sein sollen")
	}

	var phase: Phase {
		switch stage {
		case .calm: return .early
		case .parents, .finished: return .finished
		case .task(_, let p, _, _, _): return p
		}
	}

	private var tomorrowText: String {
		let wd = weekday % 7 + 1
		let items = settings.kids.filter { $0.on(wd) }
		if items.isEmpty { return "Morgen ist nichts auf der Liste." }
		return "Morgen geht's um \(HM.text(HM.minutes(settings.leave) - items.reduce(0) { $0 + $1.minutes })) los"
	}

	// Today's sticker: picked once per day from a running counter, then kept.
	var sticker: String {
		let d = UserDefaults.standard, key = "\(dayKey):sticker"
		if let s = d.string(forKey: key) { return s }
		let n = d.integer(forKey: "getready:stickerCount")
		let s = Catalog.stickers[n % Catalog.stickers.count]
		d.set(n + 1, forKey: "getready:stickerCount")
		d.set(s, forKey: key)
		return s
	}

	// ---- the loop: clock, new day, sounds ----
	func tick() {
		now = clock()
		if today != loadedDay {   // a new day while the app stayed open
			loadDay()
			finishDismissed = false
			prevKey = ""
		}
		let audible = !quiet
		switch stage {
		case .task(let cur, let phase, _, _, _):
			let key = "\(cur.id):\(phase == .low ? Phase.active.rawValue : phase.rawValue)"
			if audible && key != prevKey {
				if prevKey.hasPrefix("\(cur.id):early") && (phase == .active || phase == .low) { sound.play(.start) }
				if phase == .late { sound.play(.late); lastBeep = Date() }
			}
			prevKey = key
			if audible && phase == .late && Date().timeIntervalSince(lastBeep) >= Self.beepEvery {
				sound.play(.late); lastBeep = Date()
			}
		case .calm: prevKey = "calm"
		case .parents: prevKey = "parents"
		case .finished: break
		}
		if Date().timeIntervalSince(weatherAt) > 30 * 60 { loadWeather() }
	}

	// ---- actions ----
	private var nowMs: Double { now.timeIntervalSince1970 * 1000 }

	func toggle(_ t: Item) { isDone(t) ? unmark(t) : markDone(t) }
	func toggleParent(_ p: Item) { isParentDone(p) ? unmarkParent(p) : markParent(p) }

	func markDone(_ t: Item? = nil) {
		guard let t = t ?? currentIndex.map({ order[$0] }), !isDone(t) else { return }
		doneAt[t.id] = nowMs
		save()
		sound.play(allDone ? .finish : .done)
		feedback += 1
		prevKey = ""
		tick()
	}

	func unmark(_ t: Item) {
		doneAt[t.id] = nil
		save()
		prevKey = ""
		finishDismissed = false
		tick()
	}

	func markParent(_ p: Item) {
		guard !isParentDone(p) else { return }
		parentsDone[p.id] = nowMs
		save()
		if allDone { sound.play(.finish); parentsOpen = false } else { sound.play(.done) }
		feedback += 1
		tick()
	}

	func unmarkParent(_ p: Item) {
		parentsDone[p.id] = nil
		save()
		finishDismissed = false
		tick()
	}

	// The big button: the kid's current task, or once that list is done, the
	// parents' next open to-do.
	func pressDone() {
		switch stage {
		case .task: markDone()
		case .parents(let p, _): markParent(p)
		default: break
		}
	}

	// Un-tick whatever was ticked most recently, on either list.
	func undo() {
		let kids = order.compactMap { t in doneAt[t.id].map { ($0, { self.unmark(t) }) } }
		let parents = parentsToday.compactMap { p in parentsDone[p.id].map { ($0, { self.unmarkParent(p) }) } }
		(kids + parents).max { $0.0 < $1.0 }?.1()
	}

	func reset() {
		doneAt = [:]; parentsDone = [:]
		save()
		prevKey = ""
		finishDismissed = false
		tick()
	}

	// Today's leave time (top bar). Only for today: tomorrow is back to the settings.
	func setLeave(_ hhmm: String?) {
		leaveOverride = hhmm.flatMap { $0 != settings.leave ? $0 : nil }
		save()
		prevKey = ""
		tick()
	}

	// Dragging a tile: today's items take the slots today's items had in the full
	// list (items for other weekdays stay where they are).
	func move(_ id: String, to target: String) {
		var ids = order.map(\.id)
		guard id != target, let from = ids.firstIndex(of: id), let to = ids.firstIndex(of: target) else { return }
		ids.remove(at: from)
		ids.insert(id, at: to)
		let byId = Dictionary(uniqueKeysWithValues: order.map { ($0.id, $0) })
		var k = 0
		let shown = Set(ids)
		settings.kids = settings.kids.map { t in
			guard shown.contains(t.id) else { return t }
			defer { k += 1 }
			return byId[ids[k]]!
		}
		if !demo { settings.store() }
		prevKey = ""
	}

	func save(settings s: Settings) {
		let moved = s.lat != settings.lat || s.lon != settings.lon
		settings = s.normalized()
		if !demo { settings.store() }
		prevKey = ""
		if moved { weather = nil; loadWeather() }
		tick()
	}

	// ---- weather ----
	func loadWeather() {
		weatherAt = Date()
		weatherTask?.cancel()
		guard let lat = settings.lat, let lon = settings.lon else { weather = nil; return }
		#if DEBUG
		if UserDefaults.standard.object(forKey: "rain") != nil {   // -rain 0: a dry morning
			let fake = UserDefaults.standard.integer(forKey: "rain")
			weather = Weather.Report(temp: 9, rain: fake > 0 ? Weather.Rain(snow: false, drops: min(5, fake), startMin: 600) : nil)
			return
		}
		#endif
		weatherTask = Task { @MainActor in
			let report = try? await Weather.fetch(lat: lat, lon: lon)
			guard !Task.isCancelled else { return }
			weather = report   // offline: no chip and no rain gear
		}
	}

	// back in front: catch up on the clock, the day and the weather
	func resume() {
		if Date().timeIntervalSince(weatherAt) > 10 * 60 { loadWeather() }
		tick()
	}
}
