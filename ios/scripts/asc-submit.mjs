#!/usr/bin/env node
// Attach a processed build to an App Store version and submit it for review.
//
//   node ios/scripts/asc-submit.mjs --version 1.0 --build 3           # show what would happen
//   node ios/scripts/asc-submit.mjs --version 1.0 --build 3 --apply   # do it
//
// Not reversible from here: once Apple approves, the version's releaseType decides
// whether it goes live at once (AFTER_APPROVAL, set by asc-metadata.mjs) or waits (MANUAL).

import { APP_ID, api, findVersion, run } from './asc.mjs';

run(async () => {
	const argv = process.argv.slice(2);
	const arg = (n) => (argv.includes(n) ? argv[argv.indexOf(n) + 1] : undefined);
	const versionString = arg('--version');
	const buildNumber = arg('--build');
	const apply = argv.includes('--apply');
	if (!versionString || !buildNumber) throw new Error('--version and --build are required');

	const version = await findVersion(versionString);
	if (!version) throw new Error(`no iOS version ${versionString}`);
	// filter[version] works on the top-level /builds only, not on the app's builds.
	const build = (
		await api('GET', `/builds?filter[app]=${APP_ID}&filter[version]=${buildNumber}&filter[preReleaseVersion.version]=${versionString}&limit=1`)
	).data[0];
	if (!build) throw new Error(`no build ${buildNumber} of ${versionString}`);

	console.log(`version ${versionString}  ${version.attributes.appStoreState}  release ${version.attributes.releaseType}`);
	console.log(`build ${buildNumber}  ${build.attributes.processingState}`);
	if (build.attributes.processingState !== 'VALID') throw new Error('the build is not VALID yet; wait for processing');

	if (!apply) return console.log('\nWould attach the build and submit for review. Re-run with --apply.');

	await api('PATCH', `/appStoreVersions/${version.id}`, {
		data: {
			type: 'appStoreVersions', id: version.id,
			relationships: { build: { data: { type: 'builds', id: build.id } } },
		},
	});
	console.log(`attached build ${buildNumber}`);

	// reuse a submission that is still being put together, else open one
	const open = (
		await api('GET', `/reviewSubmissions?filter[app]=${APP_ID}&filter[platform]=IOS&filter[state]=READY_FOR_REVIEW`)
	).data[0];
	const submission =
		open ??
		(
			await api('POST', '/reviewSubmissions', {
				data: {
					type: 'reviewSubmissions', attributes: { platform: 'IOS' },
					relationships: { app: { data: { type: 'apps', id: APP_ID } } },
				},
			})
		).data;
	const items = (await api('GET', `/reviewSubmissions/${submission.id}/items`)).data;
	if (!items.length)
		await api('POST', '/reviewSubmissionItems', {
			data: {
				type: 'reviewSubmissionItems',
				relationships: {
					reviewSubmission: { data: { type: 'reviewSubmissions', id: submission.id } },
					appStoreVersion: { data: { type: 'appStoreVersions', id: version.id } },
				},
			},
		});

	const done = await api('PATCH', `/reviewSubmissions/${submission.id}`, {
		data: { type: 'reviewSubmissions', id: submission.id, attributes: { submitted: true } },
	});
	console.log(`\n✅ Submitted for review: ${done.data.attributes.state}`);
});
