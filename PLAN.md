# Plan: Get Ready for every family (App Store)

Goal: turn the family-specific morning timer into a generic app that other
families can set up themselves, and publish it to the App Store as
**GetReady!**, German only for now. Two separate apps: the **web app** (this
repo's `index.html`, GitHub Pages) and a **native iOS app** in SwiftUI. App
Store metadata and submission get scripted over the App Store Connect API, as
in Toddler Games (`~/IT-Projects/toddler-games`).

Written 2026-12-11. Status (2026-12-12): **Phase 1 done**, **Phase 2 done**
(the iOS app is built and installed on our iPhone), **Phase 3 done**:
version 1.0 (build 3) submitted on 2026-12-14; App Review asked for more
information (2.1) on 2026-12-15, answered and resubmitted the same day:
Waiting for Review. Work through the phases in order; each one ships on its own. The README documents
both apps as they are; this file holds the decisions and what's left to do.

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
layout was redone: the strip of tiles, the ring, Fertig at the thumb, the
parents' list in a drawer (README, "What it does").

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
   - add suggestions with +, delete with the bin (and undo), drag to reorder,
     tap to rename, change the minutes, set weekdays,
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

## Phase 2: native iOS app (SwiftUI) — done

Built 2026-12-12 in `ios/`; the README ("iOS app") documents it: features,
build and install, launch arguments, UI tests, file layout. It has the same
features, texts and data model as the web app, which stays the spec.

How it turned out, beyond the original plan:

- SwiftUI, iOS 17+, iPhone and iPad, all orientations, no packages. xcodegen
  (`ios/project.yml`) generates the Xcode project and `Info.plist`; neither is
  committed.
- Phone: top bar, strip of tiles with the line for the whole morning, ring,
  **Fertig** at the thumb, the parents' list in a sheet. From 600 pt wide
  (iPad, phones in landscape): both lists on the side, as on the web.
- No "Guten Morgen" tap screen (sound needs no unlock natively). The screen
  stays on; sounds play with the silent switch on.
- Lists in the wizard and settings: tap a row to edit it on its own page,
  swipe to remove, **Bearbeiten** to reorder. Own emoji: one emoji from the
  emoji keyboard.
- Icon and launch screen: a drawn smiling sun (`ios/make-icon.swift`), not the
  Apple 🌞 emoji, whose artwork belongs to Apple.
- UI tests: `FlowTests` (the main flows) and `ScreenTour` (every screen as a
  screenshot). Look at all screenshots before shipping a UI change, on the
  newest iOS simulator and an iPhone SE.
- On the iPad simulator (iPadOS 26) apps run in windows, so the system status
  bar shows above the app; in full screen it's hidden like on the iPhone.

A whole real morning with the app hasn't happened yet; the user decided to
submit anyway (2026-12-12).

## Phase 3: App Store — submitted

Built 2026-12-12; the README ("App Store") documents the scripts and how to
release a new version. App record: **GetReady!**, app id `6846095511`, bundle
ID `com.bersling.getready`, SKU `getready`, German, team `MTV8K47N4D`,
https://appstoreconnect.apple.com/apps/6846095511.

**This repo is public: never commit keys, `.env` or `.p8` files.**

Decided with the user (2026-12-12):

- **Switzerland only.** Liechtenstein was wanted too, but it has no App Store
  territory of its own (not in Apple's list of 175).
- **Released right after approval** (`AFTER_APPROVAL`).
- Submit without waiting for a real morning with the app.
- The texts and the 10 screenshots were shown and approved. Changed after
  that: "⚙️" in the description became "das Zahnrad" (Apple refuses emoji
  there). No promotional text.

Done:

1. Privacy manifest: no tracking, no data; required-reason APIs
   `UserDefaults` (CA92.1) and the active keyboards (54BD.1, the emoji field).
2. Open-Meteo's terms: the free API is for non-commercial use, which they
   define as "private or non-profit websites or apps that do not have
   subscriptions or advertising". So the app stays free of ads and
   subscriptions, or it needs a paid plan / another weather source.
3. `privacy.html` on GitHub Pages: privacy policy and support page.
4. `ios/release.sh`: archive and upload with the next free build number (also
   for Toddler Games, see README). Build **3** is uploaded and processed
   (build 2 never got uploaded: `Info.plist` had the build number baked in).
5. `ios/scripts/`: `asc-metadata.mjs` (texts, URLs, category Lifestyle, age
   4+, free, Switzerland, review contact and notes), `asc-screenshots.mjs`,
   `asc-submit.mjs`; all applied.
6. Screenshots: `AppStoreShots` UI test via `ios/shots.sh`, iPhone 17 Pro Max
   and iPad Pro 13" (M5), 5 each: timer, late, rain + parents, sticker, the
   kid's list in the wizard. The wizard now hides the status bar like the
   rest of the app (it showed it, and the iPad window grip).
7. The review notes tell App Review to tap "los um 07:30" and set today's
   leave time to ~30 min from now; `FlowTests.testAfternoonLeaveTime` checks
   that this starts the timer in the afternoon.

Left:

- App Privacy ("Data Not Collected") was published by hand on 2026-12-14
  (not in the API); then 1.0 / build 3 was submitted.
- 2026-12-15: rejected with "2.1 Information Needed": Apple wants a screen
  recording from a physical device (starting at app launch) and answers on
  purpose, setup, external services, regions, third-party material and
  in-app purchases. The answers are the review notes in
  `ios/scripts/asc-metadata.mjs` (already written to App Store Connect).
  Done the same day: replied with the text and a 1-minute iPhone recording
  (re-encoded to 720 px, under the 10 MB browser upload limit), answered
  the new age-rating questions (dating, location sharing; now in the
  script), then "Update Review" on the version page, which enables
  "Resubmit to App Review" on the submission page. Waiting for Review again,
  same build 3.
- If Apple rejects it: read the reason in App Store Connect, fix, upload a
  new build with `ios/release.sh`, submit that build number.
- After approval: install from the App Store over the dev build and check
  the settings survive (same bundle ID; if not, run the wizard again).

Android: later, as its own native app (Kotlin, Jetpack Compose). Not in scope now.
