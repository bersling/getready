# Plan: Get Ready for every family (App Store)

Goal: turn the family-specific morning timer into a generic app that other
families can set up themselves, and publish it to the App Store as
**GetReady!**, German only for now. Two separate apps: the **web app** (this
repo's `index.html`, GitHub Pages) and a **native iOS app** in SwiftUI. App
Store metadata and submission get scripted over the App Store Connect API, as
in Toddler Games (`~/IT-Projects/toddler-games`).

Written 2026-12-11. Status: **Phase 1 done** (2026-12-11; phone layout
redone 2026-12-12), **Phase 2 built** (2026-12-12, installed on our iPhone; a
real morning with it still to run), **Phase 3 next**. Work through the phases
in order; each one ships on its own.

## Decisions already made

| Topic | Decision |
| ----- | -------- |
| Name | **GetReady!** in the App Store (German UI, no localisation yet) |
| Apps | A web app and a **separate native iOS app (SwiftUI)**. No Capacitor, Flutter or other cross-platform layer: the best UX wins (decided 2026-12-11, confirmed 2026-12-12). Android later, as its own native app. |
| UI texts | Only titles, labels and buttons. **No explanatory or marketing sentences** anywhere in the app (no intro lines, no hints, no empty-state texts). |
| Time model | The family sets **when they have to leave**. Every task keeps its own length; the start is `leave time − sum of today's task minutes`. Never squeeze tasks to fit. |
| Weekday items | Items (kid and parents) can be limited to certain weekdays. Nothing smarter: no "every second Friday", no dates. |
| Parents' list | Gets its own wizard step, with the same editor as the kid's list. |
| Web version (GitHub Pages) | Same content as the app: generic and customisable, wizard on first visit. |
| Our own family | We use the **local** `index.html`. The buddy chip and swim dates stay private to it, through the git-ignored `personal.js`. Neither the web version nor the App Store app has them. The private-link hash (`#buddy=...`) isn't needed any more and can go. |

## Phase 1: generic web app (this repo, GitHub Pages) — done

Built 2026-12-11 as planned; the README documents the result. Differences
from the plan below: swisstopo publishes the PLZ table in WGS84 too, so
`tools/build-plz.mjs` needs no LV95 conversion. Also added: devices that used
the first version keep their routine instead of getting the wizard; an hour
after the leave time the screen shows "Bis morgen!" instead of beeping; a new
day resets the progress even if the app stays open overnight. The wizard
and settings have no explanatory texts (see "UI texts" above), so the
sentences planned below for the wizard were left out. On 2026-12-12 the phone
layout was redone (see Phase 2, "Phone screen").

### Settings, stored on the device

One `localStorage` key, `getready:settings`, versioned:

```js
{
  v: 1,
  plz: "8001", place: "Zürich", lat: 47.37, lon: 8.54,   // all optional
  leave: "07:30",                                       // "HH:MM"
  kids:    [{ id, emoji, name, min, days? }],           // in routine order
  parents: [{ id, emoji, name, days? }],
}
```

- `days` is a list of weekdays (1 = Monday ... 7 = Sunday). Missing = every day.
- The start time is derived, never stored: today's kid items (after the
  weekday filter) summed up, counted back from the leave time.
- The per-day "los um" chip in the header stays: it overrides `leave` for
  today only (already built).
- Dragging items in the main screen writes the new order back into `kids`.
- `Regensachen` stays automatic on rainy days (not in the settings).
- Stickers, sounds, the per-day progress and practice mode (`?at=`, `?speed=`)
  stay as they are.

### Wizard (first start, or "Assistent neu starten" in the settings)

0. **Willkommen**: the sun and the name, nothing else.
1. **Postleitzahl**, Swiss only, can be skipped ("Überspringen"). Used for
   the weather: rain in the morning → Regensachen on the parents' list. Show
   the town name once a valid PLZ is entered ("8134 Adliswil ✓").
2. **Wann müsst ihr los?** A time field (default 07:30).
3. **Was macht dein Kind am Morgen?** A list editor:
   - a catalog of common items, **5 preselected** (suggestion: Frühstücken,
     Anziehen, Zähne putzen, Jacke anziehen, Schuhe anziehen),
   - tick items on or off, drag to reorder, tap to rename, change the minutes,
     set weekdays,
   - add your own item with a name and an emoji (curated emoji grid plus a
     text field for any emoji from the keyboard),
   - shows live: "Start um 06:55 · los um 07:30".
4. **Und die Eltern?** Same editor; Znüni vorbereiten and Wasserflasche füllen
   preselected. Can be skipped.

Catalog ideas (German, Swiss wording), minutes in brackets:

- Kid: 🥣 Frühstücken (15), 🥛 Milch trinken (10), 🪥 Zähne putzen (5),
  🪮 Haare kämmen (4), 👕 Anziehen (9), 🚽 Aufs WC gehen (3),
  🧼 Hände waschen (2), 💦 Gesicht waschen (2), 🛏️ Bett machen (3),
  🎒 Schulthek packen (3), 🧥 Jacke anziehen (2), 👟 Schuhe anziehen (3),
  🧢 Mütze und Handschuhe (2), 🧴 Sonnencreme (2), 💊 Medizin nehmen (1),
  🐱 Haustier füttern (3), 👋 Tschüss sagen (2).
- Parents: 🍎 Znüni vorbereiten, 💧 Wasserflasche füllen, 📚 Bibliothek,
  🩱 Badesachen einpacken, 👟 Turnsachen einpacken, 🥪 Zmittag einpacken,
  ✍️ Hausaufgaben unterschreiben.

### Settings screen

A ⚙️ button in the header. Hold it for about 2 seconds to open the settings,
so the kid doesn't open them by accident. Same sections as the wizard (Ort,
Losgehzeit, Liste Kind, Liste Eltern), plus "Assistent neu starten" and an
"Über" line with the weather credit (Open-Meteo data is CC BY 4.0 and needs
attribution).

### PLZ → coordinates

Bundle a Swiss PLZ table with coordinates in the app (swisstopo's open
"Amtliches Ortschaftenverzeichnis", about 4000 rows, converted LV95 → WGS84
once by a script in this repo). It works offline, checks the PLZ at once, and
the PLZ never leaves the device. Only the weather request sends coordinates,
as today. (Fallback if the table turns out to be awkward: the Open-Meteo
geocoding API, which also searches by postal code.)

### Our own (local) version

We open the local `index.html`, which loads the git-ignored `personal.js`.
Give `personal.js` an optional `settings` object with our routine (today's
`TASKS` and `PARENTS`, leave 07:55, our lat/lon). When there are no saved
settings yet, it seeds them, so the local version opens with our routine and
no wizard. The private extras keep working on top, from `personal.js` only:
the buddy chip, and swim dates turning Badesachen on only on those Fridays.
The web version and the app never load `personal.js`, so they stay generic.

### Phase 1 is done when

- A fresh browser gets the wizard, finishes it in under a minute, and the
  morning runs with the chosen items, times and weather.
- The local version (with `personal.js`) opens with our routine, buddy chip
  and swim dates, and no wizard.
- Everything in the wizard can be changed later in the settings.
- README documents the wizard, settings and data model.

## Phase 2: native iOS app (SwiftUI) — built

Built 2026-12-12 as planned; the README ("iOS app") documents the result.
Differences from the plan below: no "Guten Morgen" tap screen (sound needs no
unlock natively); list items are edited on their own page (tap a row), with
swipe to remove and **Bearbeiten** to reorder; a `-demo` launch argument shows
the default routine for screenshots; UI tests in `ios/GetReadyUITests` save
screenshots, ready for Phase 3. On iPadOS 26 the simulator runs apps in
windows, where the system status bar stays above the app; full screen hides it.
Still open: run a real morning with it on our phone.

Goal: the best possible UX on the phone, so full native Swift/SwiftUI
(confirmed 2026-12-12). Same stack and setup as `~/IT-Projects/babymonitor`:
look there first for the Xcode project layout, signing and shipping.

### Phone screen

The web app's phone screen (since 2026-12-12) is the layout to start from;
make it feel native rather than copying it pixel by pixel:

- top bar: clock, "los um 07:30" (tap to change today's leave time), weather, ⚙️;
- the routine as a strip of big emoji tiles (never smaller than ~64 pt):
  swipe it when there are many, it follows the current one; tap ticks, hold
  lifts a tile to reorder; a line under it shows the whole morning, each item
  as long as its minutes;
- the big ring with emoji, task name and time left; hours before the start
  ("1:39:58");
- a big **Fertig** button at the thumb, "Hoppla" to undo;
- the parents' list in a sheet (native: `.sheet` with detents) behind
  **👪 Eltern** with the number of open to-dos; "Neu starten" in that sheet;
- ⚙️ needs a 2 s hold: a ring around it fills up, a short tap wiggles it and
  shows "Gedrückt halten";
- no explanatory text anywhere, only titles, labels and buttons.

iPad and phones in landscape: the kid's list on the side, the ring next to it
(like the web app from 600 px wide).

### Build

- New folder `ios/` with an Xcode project (SwiftUI, iOS 17+, iPhone and iPad).
  A separate implementation, not a wrapper: the web app (Phase 1) is the
  working spec for behaviour, texts and the data model (see README).
- Same features as the web app: wizard, settings (hold ⚙️), the timer screen
  with both lists, weekdays, the per-day leave time, weather and rain gear,
  stickers, sounds, practice mode for screenshots (a launch argument instead
  of `?at=`).
- Settings as `Codable` in `UserDefaults` (or a JSON file), same shape as
  `getready:settings`. The PLZ table ships as a bundled resource generated
  from the same swisstopo data (extend `tools/build-plz.mjs` to also write
  JSON).
- Native touches, worth having anyway and they help with review
  (guideline 4.2, minimum functionality):
  - keep the screen awake while the app is open (`isIdleTimerDisabled`),
  - audio session `playback`, so the beeps sound even with the silent switch on,
  - iPhone and iPad, portrait and landscape, no status bar.
- No packages needed if possible (URLSession for Open-Meteo, AVFoundation for
  the tones). If one turns out to be needed, ask first.
- Icon and splash: the sunrise 🌞 look of the start screen.
- Put it on our own phone with the `ios-ship` skill and run a real morning
  with it.

## Phase 3: App Store

App record, created 2026-12-11:

| Field | Value |
| ----- | ----- |
| Name | GetReady! |
| Apple ID (app id for the API) | `6846095511` |
| Bundle ID | `com.bersling.getready` (explicit, no capabilities) |
| SKU | `getready` |
| Primary language | German |
| Team | `MTV8K47N4D`, same account as Toddler Games |
| App Store Connect | https://appstoreconnect.apple.com/apps/6846095511 |

Then scripted, as far as possible:

- Copy `asc-metadata.mjs` / `asc-submit.mjs` from Toddler Games, adapt them to
  the new app id and one locale (`de-DE`). Reuse the same App Store Connect API
  key, read from outside this repo. **This repo is public: never commit
  keys, `.env` or `.p8` files.**
- Script archive and upload (`xcodebuild archive` + `-exportArchive` with the
  API key). That's the step Toddler Games still does by hand, so do it so
  both can use it.
- Privacy policy and support page on GitHub Pages (`privacy.html`). App Privacy:
  "Data Not Collected". Settings stay on the device; the weather request sends
  coordinates to Open-Meteo, which answers in real time.
- **Check Open-Meteo's terms before submitting.** The free API is for
  non-commercial use. A free app without ads should be fine, but confirm it.
  Alternatives: MeteoSwiss open data, or Apple WeatherKit.
- Category Lifestyle (or Education), **not** the Kids category (extra rules
  on links and data). Age rating 4+.
- Screenshots for iPhone 6.9" and iPad 13" from the simulator, using practice
  mode (the launch argument; `?at=07:12` on the web) and the default routine.
- German description, subtitle and keywords.

Android: later, as its own native app (Kotlin, Jetpack Compose). Not in scope now.
