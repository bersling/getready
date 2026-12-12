#!/usr/bin/env bash
# The App Store screenshots: the AppStoreShots UI test on the iPhone 6.9" and iPad 13"
# simulators, into build/shots/{iphone,ipad}. Look at them, then upload with
# node scripts/asc-screenshots.mjs --version <x.y> --apply
set -euo pipefail
cd "$(dirname "$0")"
xcodegen generate --quiet
for pair in "iphone:iPhone 17 Pro Max" "ipad:iPad Pro 13-inch (M5)"; do
	dir=build/shots/${pair%%:*}
	# a simulator that has just booted sometimes refuses the first launch ("Busy"): try twice
	for try in 1 2; do
		rm -rf "$dir" && mkdir -p "$dir"
		if TEST_RUNNER_SHOTS="$PWD/$dir" xcodebuild test -quiet -project GetReady.xcodeproj -scheme GetReady \
			-derivedDataPath build/test -destination "platform=iOS Simulator,name=${pair#*:},OS=26.5" \
			-only-testing:GetReadyUITests/AppStoreShots >build/shots/test.log 2>&1; then break; fi
		echo "!! ${pair#*:}: test failed (try $try), see ios/build/shots/test.log" >&2
		[ "$try" = 1 ] || exit 1
	done
	echo "## $dir: $(ls "$dir" | tr '\n' ' ')"
done
