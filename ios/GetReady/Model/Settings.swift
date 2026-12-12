import Foundation

// Everything a family sets up, kept on the device as JSON in UserDefaults under
// "getready:settings", the same shape as the web app's localStorage value:
//   { v: 1, plz?, place?, lat?, lon?, leave: "07:30",
//     kids: [{ id, emoji, name, min, days? }], parents: [{ id, emoji, name, days? }] }
// `days` limits an item to some weekdays (1 = Monday ... 7 = Sunday); missing
// means every day. The morning starts at `leave` minus today's kid minutes.

struct Item: Codable, Identifiable, Hashable {
	var id: String
	var emoji: String
	var name: String
	var min: Int?        // kids' items only
	var days: [Int]?     // nil = every day
	var note: String?    // shown under the name (rain gear only, never stored)

	init(id: String, emoji: String, name: String, min: Int? = nil, days: [Int]? = nil, note: String? = nil) {
		self.id = id; self.emoji = emoji; self.name = name; self.min = min; self.days = days; self.note = note
	}

	private enum CodingKeys: String, CodingKey { case id, emoji, name, min, days }

	// Lenient: a broken field doesn't lose the whole list; normalized() cleans up.
	init(from decoder: Decoder) throws {
		let c = try decoder.container(keyedBy: CodingKeys.self)
		id = (try? c.decode(String.self, forKey: .id)) ?? ""
		emoji = (try? c.decode(String.self, forKey: .emoji)) ?? "⭐"
		name = (try? c.decode(String.self, forKey: .name)) ?? ""
		min = (try? c.decode(Int.self, forKey: .min)) ?? (try? c.decode(Double.self, forKey: .min)).map { Int($0.rounded()) }
		days = try? c.decode([Int].self, forKey: .days)
		note = nil
	}

	func encode(to encoder: Encoder) throws {
		var c = encoder.container(keyedBy: CodingKeys.self)
		try c.encode(id, forKey: .id)
		try c.encode(emoji, forKey: .emoji)
		try c.encode(name, forKey: .name)
		try c.encodeIfPresent(min, forKey: .min)
		try c.encodeIfPresent(days, forKey: .days)
	}

	func on(_ weekday: Int) -> Bool { days?.contains(weekday) ?? true }
	var minutes: Int { min ?? 0 }
}

struct Settings: Codable, Equatable {
	var v = 1
	var plz: String?
	var place: String?
	var lat: Double?
	var lon: Double?
	var leave = "07:30"
	var kids: [Item] = []
	var parents: [Item] = []

	var hasPlace: Bool { lat != nil && lon != nil }

	// Cleans up whatever was stored, so the rest can trust it.
	func normalized() -> Settings {
		func days(_ v: [Int]?) -> [Int]? {
			let d = Array(Set((v ?? []).filter { (1...7).contains($0) })).sorted()
			return d.isEmpty || d.count == 7 ? nil : d
		}
		func list(_ items: [Item], timed: Bool) -> [Item] {
			var seen = Set<String>()
			return items.compactMap { t in
				let name = t.name.trimmingCharacters(in: .whitespacesAndNewlines)
				guard !t.id.isEmpty, !name.isEmpty, seen.insert(t.id).inserted else { return nil }
				var item = Item(id: t.id, emoji: t.emoji.isEmpty ? "⭐" : t.emoji, name: name)
				if timed { item.min = Swift.min(90, Swift.max(1, t.min ?? 5)) }
				item.days = days(t.days)
				return item
			}
		}
		var out = Settings()
		out.leave = leave.range(of: #"^\d\d:\d\d$"#, options: .regularExpression) != nil ? leave : "07:30"
		out.kids = list(kids, timed: true)
		out.parents = list(parents, timed: false)
		if let lat, let lon, lat.isFinite, lon.isFinite {
			out.lat = lat; out.lon = lon
			if let plz, plz.range(of: #"^\d{4}$"#, options: .regularExpression) != nil {
				out.plz = plz; out.place = place ?? ""
			}
		}
		return out
	}

	static let key = "getready:settings"

	static func load() -> Settings? {
		guard let data = UserDefaults.standard.data(forKey: key) ?? UserDefaults.standard.string(forKey: key)?.data(using: .utf8),
		      let s = try? JSONDecoder().decode(Settings.self, from: data) else { return nil }
		let n = s.normalized()
		return n.kids.isEmpty ? nil : n
	}

	func store() {
		if let data = try? JSONEncoder().encode(self) {
			UserDefaults.standard.set(String(decoding: data, as: UTF8.self), forKey: Settings.key)
		}
	}

	static func defaults() -> Settings {
		Settings(leave: "07:30",
		         kids: Catalog.pick(Catalog.kids, ["breakfast", "dress", "teeth", "jacket", "shoes"]),
		         parents: Catalog.pick(Catalog.parents, ["znueni", "water"]))
	}
}

enum Catalog {
	// Suggestions for the two lists. Progress is keyed by `id`: keep them stable
	// (the same ids as the web app).
	static let kids: [Item] = [
		Item(id: "breakfast", emoji: "🥣", name: "Frühstücken", min: 15),
		Item(id: "milk", emoji: "🥛", name: "Milch trinken", min: 10),
		Item(id: "teeth", emoji: "🪥", name: "Zähne putzen", min: 5),
		Item(id: "hair", emoji: "🪮", name: "Haare kämmen", min: 4),
		Item(id: "dress", emoji: "👕", name: "Anziehen", min: 9),
		Item(id: "toilet", emoji: "🚽", name: "Aufs WC gehen", min: 3),
		Item(id: "hands", emoji: "🧼", name: "Hände waschen", min: 2),
		Item(id: "face", emoji: "💦", name: "Gesicht waschen", min: 2),
		Item(id: "bed", emoji: "🛏️", name: "Bett machen", min: 3),
		Item(id: "bag", emoji: "🎒", name: "Schulthek packen", min: 3),
		Item(id: "jacket", emoji: "🧥", name: "Jacke anziehen", min: 2),
		Item(id: "shoes", emoji: "👟", name: "Schuhe anziehen", min: 3),
		Item(id: "hat", emoji: "🧢", name: "Mütze und Handschuhe", min: 2),
		Item(id: "sunscreen", emoji: "🧴", name: "Sonnencreme", min: 2),
		Item(id: "medicine", emoji: "💊", name: "Medizin nehmen", min: 1),
		Item(id: "pet", emoji: "🐱", name: "Haustier füttern", min: 3),
		Item(id: "goodbye", emoji: "👋", name: "Tschüss sagen", min: 2),
	]
	static let parents: [Item] = [
		Item(id: "znueni", emoji: "🍎", name: "Znüni vorbereiten"),
		Item(id: "water", emoji: "💧", name: "Wasserflasche füllen"),
		Item(id: "library", emoji: "📚", name: "Bibliothek"),
		Item(id: "swim", emoji: "🩱", name: "Badesachen einpacken"),
		Item(id: "gym", emoji: "👟", name: "Turnsachen einpacken"),
		Item(id: "lunch", emoji: "🥪", name: "Zmittag einpacken"),
		Item(id: "homework", emoji: "✍️", name: "Hausaufgaben unterschreiben"),
	]
	// Added to the parents' list on days with rain (or snow) in the morning.
	static let rainGear = Item(id: "rain", emoji: "🌧️", name: "Regensachen", note: "Schirm · Stiefel · Regenhose · Regenjacke")

	// For own items: a few to pick from (any emoji from the keyboard works too).
	static let emojis = [
		"🥣", "🥛", "🍞", "🍎", "🍌", "🥪", "🧃", "💧", "🪥", "🪮", "🧼", "🛁",
		"🚽", "👕", "👖", "🧦", "👗", "🧥", "👟", "🧢", "🧤", "🧣", "☂️", "🕶️",
		"🎒", "📚", "✏️", "🎵", "🎹", "⚽️", "🚲", "🛴", "🚌", "🧴", "💊", "🐱",
		"🐶", "🐠", "🪴", "🧸", "📖", "🛏️", "⏰", "👋", "🤗", "⭐", "❤️", "🌈",
	]

	// Stickers for the finish screen, handed out in this order (one per morning),
	// so the same one doesn't come back for months.
	static let stickers = [
		"🦄", "🚀", "🦖", "🌈", "🐙", "🏆", "🦊", "🍕", "🐳", "⚡️", "🦁", "🎸",
		"🐼", "🌋", "🦋", "🏰", "🐸", "🛸", "🍩", "🐯", "🎈", "🦜", "🌟", "🐢",
		"🦒", "🎨", "🐬", "🍉", "🦕", "🧸", "🐨", "🚂", "🦩", "🍦", "🐝", "🎪",
		"🦔", "🌻", "🐧", "🏎️", "🦓", "🎃", "🐞", "🪐", "🦘", "🍓", "🐲", "⛵️",
		"🦦", "🌵", "🐿️", "🎡", "🦭", "🍭", "🐊", "🚁", "🦚", "🥨", "🐘", "🎠",
		"🦥", "🌺", "🐌", "🛹", "🦈", "🧁", "🐒", "🏔️", "🦉", "🍪", "🐠", "🪁",
		"🐻", "🌊", "🦀", "🚒", "🐱", "🍒", "🐶", "🎢", "🦅", "🥥", "🐰", "🧩",
		"🦝", "🌙", "🐡", "🚜", "🐮", "🍍", "🐷", "🎯", "🦫", "🍌", "🐹", "🪀",
		"🦬", "☃️", "🐥", "🚲", "🐴", "🥕", "🐭", "🎺", "🐇", "🍄", "🦙", "💎",
	]

	static func pick(_ catalog: [Item], _ ids: [String]) -> [Item] {
		ids.compactMap { id in catalog.first { $0.id == id } }
	}

	static func newId() -> String {
		"x" + String(Int(Date().timeIntervalSince1970 * 1000), radix: 36) + String(Int.random(in: 0..<1_679_616), radix: 36)
	}
}

// Times of day as "HH:MM" and minutes since midnight.
enum HM {
	static let weekdays = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

	static func minutes(_ hhmm: String) -> Int {
		let p = hhmm.split(separator: ":").compactMap { Int($0) }
		return p.count == 2 ? p[0] * 60 + p[1] : 0
	}

	static func text(_ minutes: Int) -> String {
		let m = ((minutes % 1440) + 1440) % 1440
		return String(format: "%02d:%02d", m / 60, m % 60)
	}

	// "jeden Tag", "Mo–Fr", "Mo, Mi, Fr"
	static func daysLabel(_ days: [Int]?) -> String {
		guard let days, !days.isEmpty else { return "jeden Tag" }
		var parts: [String] = []
		var i = 0
		while i < days.count {
			var j = i
			while j + 1 < days.count && days[j + 1] == days[j] + 1 { j += 1 }
			if j - i >= 2 { parts.append("\(weekdays[days[i] - 1])–\(weekdays[days[j] - 1])") }
			else { for k in i...j { parts.append(weekdays[days[k] - 1]) } }
			i = j + 1
		}
		return parts.joined(separator: ", ")
	}

	// For a kids' list being edited: "Start um 06:56 · los um 07:30" and "34 min";
	// `today` when some items only count on some weekdays.
	struct Summary { let today: Bool; let start: String; let leave: String; let minutes: Int }

	static func summary(_ s: Settings, weekday: Int) -> Summary? {
		guard !s.kids.isEmpty else { return nil }
		let mins = s.kids.filter { $0.on(weekday) }.reduce(0) { $0 + $1.minutes }
		return Summary(today: s.kids.contains { $0.days != nil }, start: text(minutes(s.leave) - mins), leave: s.leave, minutes: mins)
	}
}
