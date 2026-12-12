# Plan: Get Ready for every family (App Store)

Goal: turn the family-specific morning timer into a generic app that other
families can set up themselves, and publish it to the App Store as
**GetReady!**, German only for now. Two separate apps: the **web app** (this
repo's `index.html`, GitHub Pages) and a **native iOS app** in SwiftUI. App
Store metadata and submission get scripted over the App Store Connect API, as
in Toddler Games (`~/IT-Projects/toddler-games`).

Written 2026-12-11. Status (2026-12-12): **Phase 1 done**, **Phase 2 done**
(the iOS app is built and installed on our iPhone), **Phase 3 next**. Work
through the phases in order; each one ships on its own. The README documents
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

Not confirmed yet: a whole real morning with the app on our phone (planned
before submitting; ask whether it happened).

## Phase 3: App Store — next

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

**This repo is public: never commit keys, `.env` or `.p8` files.**

### Already in place

- Version `1.0`, build `1` (`MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` in
  `ios/project.yml`). Every upload needs a higher build number.
- `ITSAppUsesNonExemptEncryption: false` (no export compliance questions),
  display name **GetReady!**, the 1024 px icon without transparency.
- Signing and API access: one App Store Connect API key, the same one Toddler
  Games, babymonitor and switchbot use. Its IDs are in `ios/.env` (git-ignored:
  `APPSTORECONNECT_KEY_ID`, `APPSTORECONNECT_ISSUER_ID`, plus `IPHONE_UDID`);
  the key file is `~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8`.
  `ios/ship.sh` shows the `xcodebuild` flags that sign with it.
- The Open-Meteo credit ("Wetterdaten: Open-Meteo.com (CC BY 4.0)") and
  "PLZ: © swisstopo" are in the app's settings.

### Ask the user first (plain words)

- **Which countries?** The postcode lookup and the weather only know Swiss and
  Liechtenstein postcodes, and the wording is Swiss (Znüni, Schulthek,
  Zmittag). Elsewhere the app works, just without weather. Switzerland (and
  Liechtenstein) only, or also Germany and Austria?
- After approval: release at once, or by hand?
- Did a real morning with the app happen (see Phase 2)?

### To do, in this order

1. **Privacy manifest** `ios/GetReady/PrivacyInfo.xcprivacy`: no tracking, no
   collected data, and the required-reason API `UserDefaults`
   (`NSPrivacyAccessedAPICategoryUserDefaults`, reason `CA92.1`: the app's own
   data). Apple flags uploads that use `UserDefaults` without it.
2. **Check Open-Meteo's terms.** The free API is for non-commercial use. A
   free app without ads should be fine, but confirm it before submitting.
   Alternatives: MeteoSwiss open data, or Apple WeatherKit.
3. **`privacy.html` on GitHub Pages** (German, also the support page): no
   account, no tracking, no data collected; settings and progress stay on the
   device; with a postcode set, the weather request sends rounded coordinates
   to Open-Meteo, which answers in real time. A contact for support.
4. **Archive and upload script** (`ios/release.sh`): `xcodegen generate`,
   `xcodebuild archive` (Release, `generic/platform=iOS`,
   `-allowProvisioningUpdates` and the API key flags as in `ship.sh`) with a new
   build number each time, then `-exportArchive` with an `ExportOptions.plist`
   (`method` `app-store-connect`, `destination` `upload`). Toddler Games still
   uploads by hand, so write it to work for both.
5. **Metadata and submit scripts**: copy
   `~/IT-Projects/toddler-games/scripts/asc-metadata.mjs` and
   `asc-submit.mjs` (no dependencies; JWT + App Store Connect API) into
   `ios/scripts/` and adapt them:
   - `APP_ID` `6846095511`, one locale `de-DE`;
   - read the key from `~/.appstoreconnect/private_keys/` with the IDs from
     `ios/.env`. Toddler Games looks for `AuthKey_*.p8` in the working
     folder, which must never happen in this repo;
   - Toddler Games' metadata script copies the description from the previous
     version. Version 1.0 has none, so this one writes the texts itself:
     name, subtitle, description, keywords, promotional text, support URL and
     privacy URL.
   Write the German texts plainly, with no AI-sounding copy, and show them to
   the user before uploading.
6. **Screenshots** from the iOS 26.5 simulators: iPhone 6.9" = **iPhone 17 Pro
   Max**, iPad 13" = **iPad Pro 13-inch (M5)**. Add a UI test like
   `ScreenTour` that sets up the chosen screens with `-demo YES -at …` (UI
   tests run Debug builds, so `-open` and `-rain` work too). The iPad
   simulator runs apps in windows with the system status bar above them: set
   it to full-screen apps, or at least clean the bar up with `xcrun simctl
   status_bar <id> override --time 09:41 --batteryLevel 100`. Look at every
   screenshot before uploading.
7. **App Store Connect settings**: category Lifestyle (or Education; **not** the Kids
   category: extra rules on links and data), age rating 4+, App Privacy "Data
   Not Collected", price free, availability per the countries answer,
   copyright. Review notes, in English: no login; the settings open by
   **holding the ⚙️ button for 2 seconds** (on purpose, so kids don't open
   them); the timer counts back from the leave time.
8. **Submit** with the submit script, once the build has been processed.

Our phone has the dev build (same bundle ID). Installing the App Store or
TestFlight build over it may reset the settings: then run the wizard again.

Android: later, as its own native app (Kotlin, Jetpack Compose). Not in scope now.
