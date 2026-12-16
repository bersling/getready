# GetReady!

A morning routine timer for getting kids to school on time. One task at a
time, a ring that drains as the minutes run out, a beep when you're overdue,
and a big green **Fertig** button. All on-screen text is German.

Each family sets up its own routine on the device: where they live (for the
weather), when they have to leave, and what the kid and the parents do in the
morning. Web: <https://bersling.github.io/getready/>. iPhone and iPad (Swiss
App Store): <https://apps.apple.com/ch/app/getready/id6846095511>.

There are two apps: the **web app** (`index.html`, GitHub Pages) and a
separate **native iOS app** in SwiftUI (`ios/`, see [iOS app](#ios-app)). The
web app is the spec for both: behaviour, texts and data model.

## Run it

Open `index.html` in a browser. No build, no server needed. On a tablet or
phone, add it to the home screen so it opens full-screen.

Tap the sunrise screen once to start. That tap is what allows sound to play,
so don't skip it.

## First start: the wizard

A device without settings opens a short wizard (under a minute):

1. **Willkommen**.
2. **Postleitzahl** (Swiss, can be skipped): only for the weather. Rain in
   the morning puts **Regensachen** on the parents' list. A valid PLZ shows
   its place (`8134 Adliswil ✓`). Without one there's no weather.
3. **Wann müsst ihr los?** The leave time (default 07:30).
4. **Was macht dein Kind am Morgen?** The kid's list, with 5 items preselected
   (Frühstücken, Anziehen, Zähne putzen, Jacke anziehen, Schuhe anziehen) and
   more suggestions below. Add one with **+**, delete one with the bin on the
   right (**Rückgängig** shows for 7 seconds; a deleted suggestion is offered
   again below, an own item is gone), drag them by the grip ⠿, tap a name to
   rename it, change the minutes, set the weekdays (📅), tap the emoji to
   change it, or add your own item. The top line shows the
   result live: `Start um 06:56 · los um 07:30 · 34 min`.
5. **Und die Eltern?** The same editor without minutes; Znüni vorbereiten and
   Wasserflasche füllen preselected. **Überspringen** means no parents' list.

## Settings

The ⚙️ button in the header: **hold it for 2 seconds** (a ring around it
fills up; a short tap wiggles it and shows a "Gedrückt halten" bubble), so a
kid doesn't open it by accident. It has the same parts as the
wizard (Ort, Losgehzeit, Liste Kind, Liste Eltern), plus **Assistent neu
starten** (the wizard, prefilled with the current settings) and the credits.
Changes count once you tap **Fertig**; **Abbrechen** (or Escape) drops them.

## How the timing works

Every item has its own length in minutes. The family sets **when they have to
leave**; the morning **starts** at the leave time minus the minutes of today's
items. Nothing gets squeezed to fit.

- A task starts the moment the previous one is ticked (at the earliest at the
  start).
- Its deadline is "late enough that every task still open after it gets its
  full minutes before the leave time". So:
  - **Done early?** The saved time is added to the next task
    (the hint shows e.g. `bis 07:28 · 8 min gespart 🎉`).
  - **Late?** The lost time comes out of the next task, so the morning still
    ends at the leave time.
  - Ticking a later task ahead of time frees its minutes for the current one.
- **Leaving earlier (or later) today?** Tap the leave time in the header
  (`🏫 los um 07:30 · Start 06:56`) and change it. The start moves with it.
  It's bold while changed, counts for today only, and clearing the field goes
  back to the settings' time.
- An hour after the leave time the morning is over: the screen says
  "Bis morgen!" and when tomorrow starts, instead of beeping all day.
- A day with nothing on either list (all items limited to other weekdays)
  shows "Heute ist nichts auf der Liste".

## What it does

- A checklist on the side shows today's items with their minutes. Tap any
  item to tick it off (or untick it), in any order. The big timer always shows
  the first item that isn't ticked yet.
- **On phones** the screen is for the kid: the routine as a strip of big
  emoji tiles (many items: swipe it; it follows the current one), a line
  under it for the whole morning (each item as long as its minutes), a big
  ring and **Fertig**. Tap a tile to tick it; hold it to drag it. The parents' list and
  **Neu starten** are in a drawer behind the **👪 Eltern** button, which shows
  how many to-dos are still open.
- **Drag and drop** an item to reorder the routine (mouse or finger). A plain
  tap still ticks. The new order is saved into the settings.
- A second, smaller **Eltern** checklist holds untimed to-dos. They count:
  the morning is only finished when both lists are ticked. Once the kid's list
  is done, the middle shows the parents' next open to-do
  ("noch 2 Sachen · für die Eltern") and **Fertig** ticks that.
- **Weekdays**: any item (kid or parents) can be limited to some weekdays,
  e.g. Bibliothek only on Mondays. Nothing smarter (no dates, no "every
  second Friday").
- **Weather**: with a PLZ set, the header shows the current temperature from
  [Open-Meteo](https://open-meteo.com) (free, no key), with a sun if it stays
  dry between 07:30 and 12:30 (`☀️ 9°`). If real rain or snow is forecast in
  that window (at least 0.5 mm/h AND 60% probability in a 15-minute slot), the
  sun becomes five drops (❄️ for snow), filled by the heaviest slot's
  strength: 1 drop from 0.5 mm/h, 2 from 1, 3 from 2.5, 4 from 5, 5 from
  10 mm/h. It also says when it starts (`💧💧💧 9° · Regen ab 10:00`), and a
  **Regensachen** item (Schirm, Stiefel, Regenhose, Regenjacke) is added to
  the parents' list. Thresholds live in the `WEATHER` constant. Without
  internet the chip stays hidden and no rain item is shown.
- Background colour tells the state at a glance: blue while on track, yellow
  in the last minute, pulsing red when overdue.
- Beeps every 5 seconds while overdue, plays a chime when the morning starts,
  and a happy jingle when a task is marked done.
- Progress is saved in the browser for the day, so a reload or an accidental
  close doesn't lose it. It resets the next day (also if the app stays open
  overnight).
- **Fertig** ticks the task shown in the middle. **Hoppla, rückgängig**
  unticks the one ticked most recently, on either list. **Neu starten** clears
  the day.
- The finish screen says "Hier ist dein Sticker!" and hands out a sticker
  emoji. There are 108 of them, given out in a fixed order, one new one per
  morning, so none repeats for over three months.

## Data model

Everything stays on the device, in `localStorage`:

| Key | What |
| --- | ---- |
| `getready:settings` | the family's setup, see below |
| `getready:YYYY-MM-DD` | the day's progress: `{ kids: {id: tickedAt}, parents: {id: tickedAt}, end? }` (`end` = today's changed leave time) |
| `getready:YYYY-MM-DD:practice` | the same for practice runs |
| `getready:YYYY-MM-DD:sticker`, `getready:stickerCount` | today's sticker, and how many were handed out |

```js
// getready:settings
{
  v: 1,
  plz: "8001", place: "Zürich", lat: 47.37, lon: 8.54,  // optional, only for the weather
  leave: "07:30",                                      // "HH:MM"
  kids:    [{ id, emoji, name, min, days? }],          // in routine order
  parents: [{ id, emoji, name, days? }],
}
```

- `days`: weekdays the item shows on, 1 = Monday ... 7 = Sunday. Missing =
  every day.
- `id`: suggestions have fixed ids (`breakfast`, `milk`, `teeth`, ...; see
  `KID_CATALOG` and `PARENT_CATALOG` in the script); own items get a random
  one. Progress is keyed by it.
- The start time is never stored: it's `leave` minus today's `min`s.
- Whatever is stored is cleaned up on load (`normalize()`), so a broken value
  can't break the morning.

Devices that used the first version (one family's routine built in, a
drag order in `getready:order`, a private link in `getready:personal`) keep
that routine, order and weather spot instead of getting the wizard. The old
keys are removed after that.

## Postcodes

`plz.js` (and `ios/GetReady/Resources/plz.json` for the iOS app) maps every Swiss (and Liechtenstein) postcode to its place and
coordinates (2 decimals, about 1 km: plenty for a forecast). It's loaded only
when the place is edited, works offline, and the PLZ never leaves the device;
only the weather request sends the coordinates. It's generated from
swisstopo's open "Amtliches Ortschaftenverzeichnis" (© swisstopo), which they
also publish in WGS84, so no coordinate conversion is needed:

```
node tools/build-plz.mjs    # needs curl and unzip; rewrites plz.js and plz.json
```

## Our own version (`personal.js`)

The web version is generic. Our family opens the **local** `index.html`, which
also loads the git-ignored `personal.js` (only when opened as a file or from
`localhost`, never on GitHub Pages). It sets `window.GETREADY_PERSONAL`:

```js
window.GETREADY_PERSONAL = {
  settings: { v: 1, leave: "07:55", lat: 47.31, lon: 8.53, kids: [...], parents: [...] },
  buddy: "Name",              // header chip "👭 heute mit Name" and the finish screen
  buddyDays: [1, 4, 5],       // on these weekdays (1 = Monday)
  swim: ["2026-08-28", ...],  // Badesachen (id "swim") shows only on these dates
};
```

`settings` seeds the settings on a device that has none yet, so the local
version opens with our routine and no wizard. After that the app's own
settings win: change them in the app. The buddy and swim dates always come
from `personal.js`. Keep real personal data out of this repo.

## Practice run

To try it outside the real morning, set the clock via the URL:

```
index.html?at=07:04            # pretend it is 07:04, real speed
index.html?at=07:04&speed=20   # same, but 20x faster
index.html?at=07:26:30         # seconds work too
```

Practice runs keep their progress separately from the real morning (the
settings and sticker counter are shared).

## iOS app

`ios/` holds a native SwiftUI app (iOS 17+, iPhone and iPad, no packages):
the same wizard, settings, timer, lists, weekdays, leave time per day,
weather and rain gear, stickers and sounds as the web app. Bundle ID
`com.bersling.getready`, display name **GetReady!**. It's generic: no
`personal.js`, no buddy chip, no swim dates.

What's different from the web app, because it's native:

- No "Guten Morgen" tap screen: sound needs no unlock, so it opens straight
  on the timer (the launch screen shows the sun).
- The screen stays on while the app is open, and the sounds play even with
  the silent switch on (audio session `playback`, mixed with other apps).
- Phones: the parents' list is a sheet (`.sheet` with detents) behind
  **👪 Eltern**, with **Neu starten** in it. iPads and phones in landscape show
  both lists on the side (from 600 pt wide), like the web app.
- Hold a tile (or a row on the side) to lift it and drag it onto another one to
  reorder. Taps tick, with a haptic.
- Lists in the wizard and settings: tap a row to edit it (emoji, name,
  minutes, weekdays), swipe to remove (an own item is still offered below
  until the list closes), **Bearbeiten** to reorder. Suggestions
  and "Eigene Sache" below. An own emoji: the field opens on the emoji
  keyboard and holds one emoji (a new one replaces it, letters are ignored).
- Data: the same keys and JSON as the web app, in `UserDefaults`
  (`getready:settings`, `getready:YYYY-MM-DD`, ...). Earlier days' progress
  and stickers are deleted.

Build and install on our iPhone (signing with the App Store Connect API key).
`ios/.env` (git-ignored) holds `APPSTORECONNECT_KEY_ID`,
`APPSTORECONNECT_ISSUER_ID` and `IPHONE_UDID`; the `.p8` stays in
`~/.appstoreconnect/private_keys/`:

```
ios/ship.sh            # build (Release) and install on the iPhone 15 Pro
ios/ship.sh --build    # only build and sign
ios/ship.sh <udid>     # another paired device
```

`ship.sh` runs `xcodegen`: the `.xcodeproj` and `Info.plist` are generated from
`ios/project.yml` and not committed. Install goes through `pymobiledevice3`
(see `~/IT-Projects/babymonitor/README.md` for pairing a new device). The icon
and launch sun are drawn by `ios/make-icon.swift` (`cd ios && swift make-icon.swift`).
The web app draws the same sun as an inline SVG (`#sun` in `index.html`).

Practice runs and screenshots use launch arguments instead of `?at=`:

```
-at 07:12        pretend it is 07:12 (progress kept apart from the real morning)
-speed 20        20x faster
-demo YES        the default routine with Zürich's weather, not stored
-open settings   Debug builds: open settings | wizard | parents | finish
-reset YES       Debug builds: forget today's progress first
-rain 3          Debug builds: pretend 3 drops of rain from 10:00 (-rain 0: dry, 9°)
```

UI tests (`ios/GetReadyUITests`): `FlowTests` walk through the morning, the
⚙️ hold, the settings, the wizard, the wide layouts and App Review's afternoon
(a later leave time for today starts the timer); `ScreenTour` visits
every screen (all timer states, rain, sheets, settings, list and emoji
editors, every wizard step); `AppStoreShots` makes the App Store screenshots. With `TEST_RUNNER_SHOTS=<dir>` both save
screenshots there. Look at all of them before shipping a UI change, on the
newest iOS simulator (the look changes between iOS versions) and on a small
phone (iPhone SE):

```
cd ios && xcodegen generate && xcodebuild test -project GetReady.xcodeproj \
  -scheme GetReady -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5'
```

```
ios/
  project.yml                  xcodegen spec (target, Info.plist keys, UI tests)
  ship.sh                      build and install on our iPhone
  release.sh, ExportOptions.plist   archive and upload to App Store Connect
  shots.sh                     the App Store screenshots
  scripts/                     App Store Connect API: metadata, screenshots, submit
  GetReady/PrivacyInfo.xcprivacy  privacy manifest
  GetReady/App/                entry, root view (wizard, settings, launch arguments)
  GetReady/Model/Settings.swift   settings, catalogs, normalize, "HH:MM" helpers
  GetReady/Model/Morning.swift    the day: clock, progress, timing, actions
  GetReady/Model/Weather.swift    Open-Meteo, rain rules, postcodes
  GetReady/Model/Sound.swift      the four sounds, synthesised
  GetReady/Views/              timer screen: top bar, strip, ring, lists, sheets
  GetReady/Setup/              wizard, settings, list and item editor
  GetReady/Resources/plz.json  postcodes (tools/build-plz.mjs)
  GetReadyUITests/             UI tests and screenshots
```

## App Store

**GetReady!** in the App Store: app id `6846095511`, bundle ID
`com.bersling.getready`, team `MTV8K47N4D`, primary language German, sold in
Switzerland only (the postcodes and the wording are Swiss; Liechtenstein has
no App Store territory of its own), free, category Lifestyle, age 4+,
released right after approval.
[App Store Connect](https://appstoreconnect.apple.com/apps/6846095511).

Everything goes through the App Store Connect API with the same key as
`ship.sh` (`ios/.env`, the `.p8` in `~/.appstoreconnect/private_keys/`; never
in this public repo). `ios/.env` also holds the review contact
(`REVIEW_FIRST_NAME`, `REVIEW_LAST_NAME`, `REVIEW_PHONE`, `REVIEW_EMAIL`).
The node scripts have no dependencies; without `--apply` they only show what
they would do.

```
ios/release.sh                                   # archive, upload; next build number from App Store Connect
ios/shots.sh                                     # screenshots into ios/build/shots/{iphone,ipad}
node ios/scripts/asc-metadata.mjs --version 1.0  # texts, URLs, category, age, price, countries, review notes
node ios/scripts/asc-screenshots.mjs --version 1.0
node ios/scripts/asc-submit.mjs --version 1.0 --build 3
node ios/scripts/asc.mjs get "/apps/6846095511/appStoreVersions"   # any GET
```

- A new version: raise `MARKETING_VERSION` in `ios/project.yml`, create the
  version in App Store Connect, then the steps above (`whatsNew` is needed
  from the second version on; add it to `asc-metadata.mjs`).
- `release.sh` also works for our other apps on the same team, e.g. Toddler
  Games: `ios/release.sh --app 6447790341 --scheme App --workspace
  ~/IT-Projects/toddler-games/client/ios/App/App.xcworkspace`.
- Screenshots: iPhone 6.9" (iPhone 17 Pro Max) and iPad 13" (iPad Pro M5),
  iOS 26.5 simulators, no captions. Look at every one before uploading.
- `privacy.html` (GitHub Pages) is the privacy policy and the support page.
- Not in the API, set by hand in App Store Connect: App Privacy, "Data Not
  Collected".
- The weather: Open-Meteo's free API is for non-commercial use; it counts
  "private or non-profit websites or apps that do not have subscriptions or
  advertising" as that, so the app must stay free of ads and subscriptions to
  keep using it (else: a paid Open-Meteo plan, MeteoSwiss open data or
  WeatherKit).
