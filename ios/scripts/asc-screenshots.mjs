#!/usr/bin/env node
// Upload the App Store screenshots (made by ios/shots.sh) for one version, replacing
// the ones there. The size of each PNG says where it goes: iPhone 6.9" or iPad 13".
//
//   node ios/scripts/asc-screenshots.mjs --version 1.0            # show what would happen
//   node ios/scripts/asc-screenshots.mjs --version 1.0 --apply    # replace them
//
// Files: ios/build/shots/iphone/*.png and ios/build/shots/ipad/*.png, in name order.

import { createHash } from 'node:crypto';
import { readFile, readdir } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import { LOCALE, api, findVersion, run } from './asc.mjs';

const SHOTS = fileURLToPath(new URL('../build/shots/', import.meta.url));
const TYPES = {
	'1320x2868': 'APP_IPHONE_67', // 6.9" (iPhone 17 Pro Max)
	'2064x2752': 'APP_IPAD_PRO_3GEN_129', // 13" (iPad Pro M5)
};

const size = (png) => `${png.readUInt32BE(16)}x${png.readUInt32BE(20)}`;

async function files() {
	const out = [];
	for (const dir of ['iphone', 'ipad']) {
		const names = (await readdir(SHOTS + dir).catch(() => [])).filter((f) => f.endsWith('.png')).sort();
		for (const name of names) {
			const data = await readFile(`${SHOTS}${dir}/${name}`);
			const type = TYPES[size(data)];
			if (!type) throw new Error(`${dir}/${name}: ${size(data)} is not a size we upload`);
			out.push({ name, data, type });
		}
	}
	return out;
}

async function upload(setId, { name, data }) {
	const shot = (
		await api('POST', '/appScreenshots', {
			data: {
				type: 'appScreenshots',
				attributes: { fileName: name, fileSize: data.length },
				relationships: { appScreenshotSet: { data: { type: 'appScreenshotSets', id: setId } } },
			},
		})
	).data;
	for (const op of shot.attributes.uploadOperations) {
		const res = await fetch(op.url, {
			method: op.method,
			headers: Object.fromEntries(op.requestHeaders.map((h) => [h.name, h.value])),
			body: data.subarray(op.offset, op.offset + op.length),
		});
		if (!res.ok) throw new Error(`upload of ${name} -> ${res.status}`);
	}
	await api('PATCH', `/appScreenshots/${shot.id}`, {
		data: {
			type: 'appScreenshots', id: shot.id,
			attributes: { uploaded: true, sourceFileChecksum: createHash('md5').update(data).digest('hex') },
		},
	});
	return shot.id;
}

run(async () => {
	const argv = process.argv.slice(2);
	const versionString = argv.includes('--version') ? argv[argv.indexOf('--version') + 1] : undefined;
	const apply = argv.includes('--apply');
	if (!versionString) throw new Error('--version <x.y> is required');

	const shots = await files();
	if (!shots.length) throw new Error(`no screenshots in ${SHOTS}; run ios/shots.sh`);
	const version = await findVersion(versionString);
	if (!version) throw new Error(`no iOS version ${versionString}`);
	const loc = (await api('GET', `/appStoreVersions/${version.id}/appStoreVersionLocalizations`)).data.find(
		(l) => l.attributes.locale === LOCALE
	);
	const sets = (await api('GET', `/appStoreVersionLocalizations/${loc.id}/appScreenshotSets?include=appScreenshots`));

	for (const type of new Set(shots.map((s) => s.type))) {
		const mine = shots.filter((s) => s.type === type);
		let set = sets.data.find((s) => s.attributes.screenshotDisplayType === type);
		const old = set?.relationships.appScreenshots.data ?? [];
		console.log(`${type}: ${old.length} there -> ${mine.map((s) => s.name).join(', ')}`);
		if (!apply) continue;

		if (!set)
			set = (
				await api('POST', '/appScreenshotSets', {
					data: {
						type: 'appScreenshotSets',
						attributes: { screenshotDisplayType: type },
						relationships: { appStoreVersionLocalization: { data: { type: 'appStoreVersionLocalizations', id: loc.id } } },
					},
				})
			).data;
		for (const s of old) await api('DELETE', `/appScreenshots/${s.id}`);
		const ids = [];
		for (const s of mine) ids.push(await upload(set.id, s));
		await api('PATCH', `/appScreenshotSets/${set.id}/relationships/appScreenshots`, {
			data: ids.map((id) => ({ type: 'appScreenshots', id })),
		});

		// Apple checks each image after the upload; wait for the verdict.
		for (let tries = 0; ; tries++) {
			const states = await Promise.all(
				ids.map(async (id) => (await api('GET', `/appScreenshots/${id}`)).data.attributes.assetDeliveryState)
			);
			const failed = states.filter((s) => s?.state === 'FAILED');
			if (failed.length) throw new Error(`${type}: ${JSON.stringify(failed[0].errors)}`);
			if (states.every((s) => s?.state === 'COMPLETE')) break;
			if (tries > 30) throw new Error(`${type}: still processing; check App Store Connect`);
			await new Promise((r) => setTimeout(r, 2000));
		}
		console.log(`  ✅ ${ids.length} uploaded`);
	}
	if (!apply) console.log('\nPlan only: re-run with --apply.');
});
