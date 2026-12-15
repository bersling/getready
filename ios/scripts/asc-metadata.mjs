#!/usr/bin/env node
// Everything about the App Store page except screenshots and the build: texts, URLs,
// category, age rating, price, countries, review notes, release type.
//
//   node ios/scripts/asc-metadata.mjs --version 1.0            # show what would change
//   node ios/scripts/asc-metadata.mjs --version 1.0 --apply    # write it
//
// Idempotent: run it again after changing a text here. One locale, de-DE.
// Not in the API, so done by hand in App Store Connect: App Privacy ("Data Not Collected").

import { APP_ID, LOCALE, api, findVersion, run } from './asc.mjs';

const URL_PAGE = 'https://bersling.github.io/getready/privacy.html'; // privacy and support

const INFO = {
	name: 'GetReady!',
	subtitle: 'Morgenroutine für Kinder',
	privacyPolicyUrl: URL_PAGE,
};

const DESCRIPTION = `Ein Timer für den Morgen mit Kindern. Das Kind sieht immer nur die nächste Sache: ein grosses Bild, eine Uhr, die abläuft, und den grünen Knopf «Fertig». Am Schluss gibt es einen Sticker.

• Ihr stellt ein, wann ihr los müsst. Jede Sache hat ihre eigenen Minuten, daraus ergibt sich, wann der Morgen beginnt.
• Früher fertig: Die gesparte Zeit kommt zur nächsten Sache dazu. Zu spät: Die nächste Sache wird kürzer, damit ihr trotzdem pünktlich loskommt.
• Ist die Zeit um, wird der Bildschirm rot und es piept.
• Eine eigene Liste für die Eltern, zum Beispiel Znüni vorbereiten oder Wasserflasche füllen.
• Sachen nur an bestimmten Wochentagen, zum Beispiel Turnsachen am Dienstag.
• Mit Postleitzahl: Regnet es am Morgen, kommen die Regensachen auf die Liste der Eltern.
• Heute früher oder später los? Die Zeit lässt sich für einen Tag ändern.
• Die Einstellungen öffnen sich nur, wenn man das Zahnrad zwei Sekunden lang gedrückt hält.

Kein Konto, keine Werbung, kein Tracking. Alles bleibt auf dem Gerät.

Wetterdaten: Open-Meteo.com (CC BY 4.0). Postleitzahlen: © swisstopo.`;

const VERSION_TEXT = {
	description: DESCRIPTION,
	keywords: 'timer,schule,kindergarten,uhr,pünktlich,checkliste,routine,morgen,familie,anziehen,zähneputzen',
	supportUrl: URL_PAGE,
};

const VERSION = { copyright: '2026 Daniel Niederberger', releaseType: 'AFTER_APPROVAL' };
const CATEGORY = 'LIFESTYLE';
// The postcode lookup and the wording are Swiss. Liechtenstein has no App Store territory of
// its own (not in GET /territories).
const TERRITORIES = ['CHE'];
// The weather (Open-Meteo, CC BY 4.0) and the postcodes (swisstopo) come from others.
const CONTENT_RIGHTS = 'USES_THIRD_PARTY_CONTENT';

// Answers App Review's "Information Needed" questions (1.0 rejection, 2026-12-15), so a
// later review finds them here too. Max 4000 characters.
const REVIEW_NOTES = `No account, no login, no purchases, no ads.

1. SCREEN RECORDING
Attached to our reply in App Store Connect (iPhone, latest iOS).

2. PURPOSE AND AUDIENCE
GetReady! is a morning routine timer for families with young kids (kindergarten and primary school) in Switzerland. Getting small kids out of the door on time is a daily struggle: they can't read the clock, dawdle, and parents end up nagging. The app shows the kid only the next task (a big picture, a clock running down and a green "Fertig" button) and counts back from the time the family has to leave. Finished early: the saved minutes go to the next task. Late: the next tasks get shorter, so the family still leaves on time. At the end the kid gets a sticker. Parents have their own checklist (e.g. pack a snack, fill the water bottle).

3. HOW TO USE IT
- First launch: a short setup (5 steps) asks for an optional Swiss postcode (tap "Überspringen" to skip), the leave time, the kid's tasks with minutes, and the parents' tasks.
- The timer runs in the morning before the leave time. To try it at any time of day: tap "los um 07:30" at the top left and set today's leave time to about 30 minutes from now. The timer starts right away. Outside the morning the screen shows "Bis morgen!" or when the next morning starts.
- Tap "Fertig" when a task is done. When a task's time runs out, the screen turns red and beeps.
- Settings: press and HOLD the gear button (top right) for 2 seconds. This is on purpose, so kids don't open them by accident; a short tap only shows a hint. "Assistent neu starten" in the settings runs the first-launch setup again.
- No login and no sample files needed.

4. EXTERNAL SERVICES
- Open-Meteo (api.open-meteo.com): weather forecast, only if a postcode is set. The app sends the postcode's coordinates rounded to about 1 km, nothing else. Rain adds "Regensachen" (rain gear) to the parents' list.
- The Swiss postcode list (swisstopo) is built into the app; looking up a postcode needs no network.
- No authentication, payment, analytics, advertising or AI services. Without a postcode the app never goes online.

5. REGIONAL DIFFERENCES
Available in Switzerland only. The app is in German and the postcode lookup knows Swiss postcodes only. Apart from that it works the same everywhere; without a postcode it simply shows no weather.

6. REGULATED INDUSTRY / THIRD-PARTY MATERIAL
Not a regulated industry. Third-party data: weather from Open-Meteo under CC BY 4.0, used within its free terms for non-commercial apps (free app, no ads, no subscriptions); postcodes © swisstopo, Swiss open government data. Both are credited in the settings and in the App Store description.

7. IN-APP PURCHASE
None. The app is free and has no in-app purchases.`;

// Age rating 4+: nothing of the kind in the app.
const AGE_LEVELS = [
	'alcoholTobaccoOrDrugUseOrReferences', 'contests', 'gamblingSimulated', 'gunsOrOtherWeapons',
	'horrorOrFearThemes', 'matureOrSuggestiveThemes', 'medicalOrTreatmentInformation',
	'profanityOrCrudeHumor', 'sexualContentGraphicAndNudity', 'sexualContentOrNudity',
	'violenceCartoonOrFantasy', 'violenceRealistic', 'violenceRealisticProlongedGraphicOrSadistic',
];
const AGE_FLAGS = [
	'advertising', 'ageAssurance', 'datingAndRelationships', 'gambling', 'healthOrWellnessTopics', 'lootBox', 'messagingAndChat',
	'parentalControls', 'sharedLocation', 'socialMedia', 'unrestrictedWebAccess', 'userGeneratedContent',
];

const MAX = { name: 30, subtitle: 30, description: 4000, keywords: 100 };

let apply = false;
const changes = [];

/** Compare wanted with current attributes; PATCH the difference (on --apply). */
async function sync(label, type, id, current, wanted, path = `/${type}/${id}`) {
	const diff = Object.fromEntries(Object.entries(wanted).filter(([k, v]) => current?.[k] !== v));
	if (!Object.keys(diff).length) return console.log(`= ${label}`);
	for (const [k, v] of Object.entries(diff)) {
		const show = typeof v === 'string' && v.length > 60 ? `${v.slice(0, 57).replace(/\n/g, ' ')}...` : v;
		console.log(`~ ${label}.${k}: ${JSON.stringify(current?.[k] ?? null).slice(0, 40)} -> ${JSON.stringify(show)}`);
	}
	changes.push(label);
	if (apply) await api('PATCH', path, { data: { type, id, attributes: diff } });
}

function check(texts) {
	for (const [k, v] of Object.entries(texts))
		if (MAX[k] && v.length > MAX[k]) throw new Error(`${k} is ${v.length} characters, max ${MAX[k]}`);
}

run(async () => {
	const argv = process.argv.slice(2);
	const versionString = argv.includes('--version') ? argv[argv.indexOf('--version') + 1] : undefined;
	apply = argv.includes('--apply');
	if (!versionString) throw new Error('--version <x.y> is required');
	check({ ...INFO, ...VERSION_TEXT });
	console.log(`app ${APP_ID} · version ${versionString} · ${apply ? 'APPLY' : 'plan only'}\n`);

	const version = await findVersion(versionString);
	if (!version) throw new Error(`no iOS version ${versionString}; create it in App Store Connect`);

	// the app: content rights
	const app = (await api('GET', `/apps/${APP_ID}`)).data;
	await sync('app', 'apps', APP_ID, app.attributes, { contentRightsDeclaration: CONTENT_RIGHTS });

	// app info (the one still being edited): category, name, subtitle, privacy URL, age rating
	const infos = (await api('GET', `/apps/${APP_ID}/appInfos?include=primaryCategory`)).data;
	const info = infos.find((i) => i.attributes.state !== 'READY_FOR_DISTRIBUTION') ?? infos[0];
	const category = info.relationships.primaryCategory?.data?.id;
	if (category === CATEGORY) console.log('= category');
	else {
		console.log(`~ category: ${category ?? null} -> ${CATEGORY}`);
		changes.push('category');
		if (apply)
			await api('PATCH', `/appInfos/${info.id}`, {
				data: {
					type: 'appInfos', id: info.id,
					relationships: { primaryCategory: { data: { type: 'appCategories', id: CATEGORY } } },
				},
			});
	}
	const infoLoc = (await api('GET', `/appInfos/${info.id}/appInfoLocalizations`)).data.find(
		(l) => l.attributes.locale === LOCALE
	);
	await sync('appInfo', 'appInfoLocalizations', infoLoc.id, infoLoc.attributes, INFO);

	const age = (await api('GET', `/appInfos/${info.id}/ageRatingDeclaration`)).data;
	await sync('ageRating', 'ageRatingDeclarations', age.id, age.attributes, {
		...Object.fromEntries(AGE_LEVELS.map((k) => [k, 'NONE'])),
		...Object.fromEntries(AGE_FLAGS.map((k) => [k, false])),
	});

	// the version: copyright, release type, texts
	await sync('version', 'appStoreVersions', version.id, version.attributes, VERSION);
	const loc = (await api('GET', `/appStoreVersions/${version.id}/appStoreVersionLocalizations`)).data.find(
		(l) => l.attributes.locale === LOCALE
	);
	await sync('versionText', 'appStoreVersionLocalizations', loc.id, loc.attributes, VERSION_TEXT);

	// review details: the contact from ios/.env (git-ignored), and the notes
	const review = {
		contactFirstName: process.env.REVIEW_FIRST_NAME,
		contactLastName: process.env.REVIEW_LAST_NAME,
		contactPhone: process.env.REVIEW_PHONE,
		contactEmail: process.env.REVIEW_EMAIL,
		demoAccountRequired: false,
		notes: REVIEW_NOTES,
	};
	if (Object.values(review).some((v) => v === undefined))
		throw new Error('Set REVIEW_FIRST_NAME, REVIEW_LAST_NAME, REVIEW_PHONE, REVIEW_EMAIL in ios/.env');
	const detail = (await api('GET', `/appStoreVersions/${version.id}/appStoreReviewDetail`).catch(() => ({}))).data;
	if (detail) await sync('review', 'appStoreReviewDetails', detail.id, detail.attributes, review);
	else {
		console.log('+ review details');
		changes.push('review');
		if (apply)
			await api('POST', '/appStoreReviewDetails', {
				data: {
					type: 'appStoreReviewDetails', attributes: review,
					relationships: { appStoreVersion: { data: { type: 'appStoreVersions', id: version.id } } },
				},
			});
	}

	// price: free, set once
	// (the schedule itself always exists; its prices answer 404 until one is set)
	const prices = await api('GET', `/appPriceSchedules/${APP_ID}/manualPrices?limit=1`).catch(() => null);
	if (prices?.data?.length) console.log('= price (set already; change it in App Store Connect)');
	else {
		const points = (await api('GET', `/apps/${APP_ID}/appPricePoints?filter[territory]=CHE&limit=200`)).data;
		const free = points.find((p) => Number(p.attributes.customerPrice) === 0);
		if (!free) throw new Error('no free price point found');
		console.log('+ price: free');
		changes.push('price');
		if (apply)
			await api('POST', '/appPriceSchedules', {
				data: {
					type: 'appPriceSchedules',
					relationships: {
						app: { data: { type: 'apps', id: APP_ID } },
						baseTerritory: { data: { type: 'territories', id: 'CHE' } },
						manualPrices: { data: [{ type: 'appPrices', id: '${free}' }] },
					},
				},
				included: [{
					type: 'appPrices', id: '${free}', attributes: { startDate: null },
					relationships: { appPricePoint: { data: { type: 'appPricePoints', id: free.id } } },
				}],
			});
	}

	// countries: Switzerland and Liechtenstein, set once
	const avail = await api('GET', `/apps/${APP_ID}/appAvailabilityV2`).catch(() => null);
	if (avail?.data) console.log('= countries (set already; change them in App Store Connect)');
	else {
		console.log(`+ countries: ${TERRITORIES.join(', ')}`);
		changes.push('countries');
		// Apple wants every territory in the request, each with yes or no.
		const all = (await api('GET', '/territories?limit=200')).data.map((t) => t.id);
		if (apply)
			await api('POST', '/v2/appAvailabilities', {
				data: {
					type: 'appAvailabilities',
					attributes: { availableInNewTerritories: false },
					relationships: {
						app: { data: { type: 'apps', id: APP_ID } },
						territoryAvailabilities: {
							data: all.map((t) => ({ type: 'territoryAvailabilities', id: `\${${t}}` })),
						},
					},
				},
				included: all.map((t) => ({
					type: 'territoryAvailabilities', id: `\${${t}}`,
					attributes: { available: TERRITORIES.includes(t) },
					relationships: { territory: { data: { type: 'territories', id: t } } },
				})),
			});
	}

	if (!changes.length) console.log('\nNothing to change.');
	else console.log(apply ? `\n✅ Written: ${changes.join(', ')}` : '\nPlan only: re-run with --apply.');
});
