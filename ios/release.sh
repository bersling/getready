#!/usr/bin/env bash
# Archive an iOS app and upload it to App Store Connect, with the next free build number.
#
#   ios/release.sh               # GetReady!
#   ios/release.sh --dry-run     # only print the build number and the archive path
#
# Any other app of ours (same team, same API key), e.g. Toddler Games after its web build
# and `npx cap sync ios`:
#
#   ios/release.sh --app 6447790341 --scheme App \
#     --workspace ~/IT-Projects/toddler-games/client/ios/App/App.xcworkspace
#
# The build number is one more than the highest that App Store Connect has for the app; the
# version (MARKETING_VERSION) comes from the project. Signing and upload use the App Store
# Connect API key: ios/.env (git-ignored) holds APPSTORECONNECT_KEY_ID and
# APPSTORECONNECT_ISSUER_ID, the .p8 stays in ~/.appstoreconnect/private_keys/.
# After the upload, Apple processes the build for about 5-30 minutes before it can be submitted.
set -euo pipefail
cd "$(dirname "$0")"
if [ -f .env ]; then set -a; . ./.env; set +a; fi
: "${APPSTORECONNECT_KEY_ID:?set it in ios/.env}"
: "${APPSTORECONNECT_ISSUER_ID:?set it in ios/.env}"
ASC_KEY=~/.appstoreconnect/private_keys/"AuthKey_${APPSTORECONNECT_KEY_ID}.p8"
AUTH=(-allowProvisioningUpdates
	-authenticationKeyPath "$ASC_KEY"
	-authenticationKeyID "$APPSTORECONNECT_KEY_ID"
	-authenticationKeyIssuerID "$APPSTORECONNECT_ISSUER_ID")

APP_ID=6846095511
SCHEME=GetReady
PROJECT=(-project GetReady.xcodeproj)
DRY_RUN=false
while [ $# -gt 0 ]; do
	case "$1" in
		--app) APP_ID=$2; shift 2 ;;
		--scheme) SCHEME=$2; shift 2 ;;
		--workspace) PROJECT=(-workspace "$2"); shift 2 ;;
		--project) PROJECT=(-project "$2"); shift 2 ;;
		--dry-run) DRY_RUN=true; shift ;;
		*) echo "usage: $0 [--app <id>] [--scheme <name>] [--workspace|--project <path>] [--dry-run]" >&2; exit 2 ;;
	esac
done

BUILD=$(node scripts/asc.mjs next-build --app "$APP_ID")
# A build uploaded minutes ago may not be listed yet: never reuse the last number used here.
LAST_FILE=build/release/last-build-$APP_ID
if [ -f "$LAST_FILE" ] && [ "$(cat "$LAST_FILE")" -ge "$BUILD" ]; then BUILD=$(( $(cat "$LAST_FILE") + 1 )); fi
OUT=build/release/$SCHEME-$BUILD
echo "## $SCHEME, app $APP_ID, build $BUILD -> $OUT"
[ "$DRY_RUN" = false ] || exit 0

if [ "${PROJECT[1]}" = GetReady.xcodeproj ]; then xcodegen generate --quiet; fi
mkdir -p build/release
xcodebuild -quiet "${PROJECT[@]}" -scheme "$SCHEME" \
	-configuration Release -destination "generic/platform=iOS" \
	-archivePath "$OUT.xcarchive" "${AUTH[@]}" \
	CURRENT_PROJECT_VERSION="$BUILD" \
	archive
echo "$BUILD" > "$LAST_FILE"
echo "## archived $OUT.xcarchive"

# ExportOptions.plist: method app-store-connect, destination upload. Exporting uploads.
xcodebuild -quiet -exportArchive -archivePath "$OUT.xcarchive" \
	-exportOptionsPlist ExportOptions.plist -exportPath "$OUT-export" "${AUTH[@]}"
echo "## uploaded build $BUILD; Apple processes it now (about 5-30 min)"
