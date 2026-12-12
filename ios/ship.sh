#!/usr/bin/env bash
# Build GetReady! and install it on our iPhone. No App Store, no TestFlight.
#
#   ./ship.sh            # the iPhone 15 Pro
#   ./ship.sh <udid>     # any other paired device
#   ./ship.sh --build    # build only, no device needed
#
# ios/.env (git-ignored, this repo is public): APPSTORECONNECT_KEY_ID, APPSTORECONNECT_ISSUER_ID,
# IPHONE_UDID. Signing: the App Store Connect API key (the .p8 in
# ~/.appstoreconnect/private_keys/), same key as babymonitor. Install: pymobiledevice3
# over USB or Wi-Fi (see ~/IT-Projects/babymonitor/README.md for pairing a device).
set -euo pipefail
cd "$(dirname "$0")"
if [ -f .env ]; then set -a; . ./.env; set +a; fi

: "${APPSTORECONNECT_KEY_ID:?set it in ios/.env}"
: "${APPSTORECONNECT_ISSUER_ID:?set it in ios/.env}"
ASC_KEY=~/.appstoreconnect/private_keys/"AuthKey_${APPSTORECONNECT_KEY_ID}.p8"

IPHONE=${IPHONE_UDID:-}   # our iPhone 15 Pro, from ios/.env
PMD=(uvx --quiet --from pymobiledevice3 pymobiledevice3)

case "${1:-iphone}" in
	--build) target="" ;;
	iphone) target=${IPHONE:?set IPHONE_UDID in ios/.env} ;;
	-*) echo "usage: $0 [iphone|<udid>|--build]" >&2; exit 2 ;;
	*) target=$1 ;;
esac

# Wi-Fi discovery flaps, so give the device a few tries before giving up.
if [ -n "$target" ]; then
	found=false
	for _ in 1 2 3 4 5 6; do
		if "${PMD[@]}" usbmux list 2>/dev/null | grep -q "$target"; then found=true; break; fi
		/bin/sleep 5
	done
	if [ "$found" != true ]; then
		echo "!! $target not reachable over USB or Wi-Fi. Same Wi-Fi as the Mac? Unlocked? Else plug it in." >&2
		exit 1
	fi
fi

xcodegen generate --quiet
xcodebuild -quiet -project GetReady.xcodeproj -scheme GetReady \
	-configuration Release -destination "generic/platform=iOS" \
	-derivedDataPath build/dev \
	-allowProvisioningUpdates \
	-authenticationKeyPath "$ASC_KEY" \
	-authenticationKeyID "$APPSTORECONNECT_KEY_ID" \
	-authenticationKeyIssuerID "$APPSTORECONNECT_ISSUER_ID" \
	build

APP=build/dev/Build/Products/Release-iphoneos/GetReady.app
# An incremental build after a profile refresh can embed the new profile without re-signing.
if ! codesign --verify --deep --strict "$APP" 2>/dev/null; then
	echo "!! stale signature, run again after: rm -rf ios/build/dev" >&2
	exit 1
fi
echo "## built $APP"
[ -n "$target" ] || exit 0

# Wrap the .app into an .ipa; installation_proxy is happiest with that.
rm -rf build/ipa && mkdir -p build/ipa/Payload
cp -R "$APP" build/ipa/Payload/
(cd build/ipa && zip -qr GetReady.ipa Payload)
"${PMD[@]}" apps install --udid "$target" build/ipa/GetReady.ipa
echo "## installed on $target"
