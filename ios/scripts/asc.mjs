#!/usr/bin/env node
// App Store Connect API: shared helpers for the other scripts here, and a small CLI.
// Zero dependencies: an ES256 JWT + the REST API.
//
//   node ios/scripts/asc.mjs get "/apps/6846095511/appStoreVersions"   # any GET, as JSON
//   node ios/scripts/asc.mjs next-build [--app <id>]                    # next free build number
//
// Credentials: APPSTORECONNECT_KEY_ID and APPSTORECONNECT_ISSUER_ID from ios/.env (git-ignored),
// the key itself from ~/.appstoreconnect/private_keys/AuthKey_<KEY_ID>.p8. Never from this repo:
// it is public.

import { createSign } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { homedir } from 'node:os';
import { fileURLToPath } from 'node:url';

export const APP_ID = '6846095511'; // GetReady!
export const LOCALE = 'de-DE';
const API = 'https://api.appstoreconnect.apple.com';

const b64url = (b) =>
	Buffer.from(b).toString('base64').replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');

async function credentials() {
	try {
		process.loadEnvFile(fileURLToPath(new URL('../.env', import.meta.url)));
	} catch {
		/* fall back to the ambient environment */
	}
	const keyId = process.env.APPSTORECONNECT_KEY_ID;
	const issuerId = process.env.APPSTORECONNECT_ISSUER_ID;
	if (!keyId || !issuerId)
		throw new Error('Set APPSTORECONNECT_KEY_ID and APPSTORECONNECT_ISSUER_ID in ios/.env');
	const p8 = `${homedir()}/.appstoreconnect/private_keys/AuthKey_${keyId}.p8`;
	return { keyId, issuerId, privateKey: await readFile(p8, 'utf8') };
}

let token;
async function bearer() {
	const now = Math.floor(Date.now() / 1000);
	if (token && token.exp > now + 60) return token.jwt;
	const { keyId, issuerId, privateKey } = await credentials();
	const exp = now + 1200;
	const head = b64url(JSON.stringify({ alg: 'ES256', kid: keyId, typ: 'JWT' }));
	const claims = b64url(JSON.stringify({ iss: issuerId, iat: now, exp, aud: 'appstoreconnect-v1' }));
	const s = createSign('SHA256');
	s.update(`${head}.${claims}`);
	token = { exp, jwt: `${head}.${claims}.${b64url(s.sign({ key: privateKey, dsaEncoding: 'ieee-p1363' }))}` };
	return token.jwt;
}

/** `path` is "/v1/..." or "/v2/..."; a bare "/apps/..." means /v1. */
export async function api(method, path, body) {
	const url = path.startsWith('http') ? path : `${API}${/^\/v\d\//.test(path) ? '' : '/v1'}${path}`;
	const res = await fetch(url, {
		method,
		headers: {
			authorization: `Bearer ${await bearer()}`,
			...(body ? { 'content-type': 'application/json' } : {}),
		},
		...(body ? { body: JSON.stringify(body) } : {}),
	});
	const text = await res.text();
	if (!res.ok) throw new Error(`${method} ${path} -> ${res.status}\n${text.slice(0, 2000)}`);
	return text ? JSON.parse(text) : {};
}

/** Every page of a list. */
export async function all(path) {
	const out = [];
	for (let next = path; next; ) {
		const page = await api('GET', next);
		out.push(...page.data);
		next = page.links?.next;
	}
	return out;
}

/** The iOS App Store version with this version string, or undefined. */
export async function findVersion(versionString, appId = APP_ID) {
	const q = `/apps/${appId}/appStoreVersions?filter[versionString]=${versionString}&filter[platform]=IOS&limit=1`;
	return (await api('GET', q)).data[0];
}

/** One more than the highest build number App Store Connect knows for the app (1 if none). */
export async function nextBuildNumber(appId = APP_ID) {
	const builds = await all(`/builds?filter[app]=${appId}&fields[builds]=version&limit=200`);
	const max = Math.max(0, ...builds.map((b) => parseInt(b.attributes.version, 10)).filter(Number.isFinite));
	return max + 1;
}

export function run(main) {
	main().catch((e) => {
		console.error(`\n❌ ${e.message}`);
		process.exit(1);
	});
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	run(async () => {
		const [cmd, ...rest] = process.argv.slice(2);
		const flag = (n) => (rest.includes(n) ? rest[rest.indexOf(n) + 1] : undefined);
		if (cmd === 'get' && rest[0]) console.log(JSON.stringify(await api('GET', rest[0]), null, 2));
		else if (cmd === 'next-build') console.log(await nextBuildNumber(flag('--app') ?? APP_ID));
		else throw new Error('usage: asc.mjs get <path> | next-build [--app <id>]');
	});
}
