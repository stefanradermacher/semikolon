#!/bin/zsh
# Builds the release archive for the App Store, as Xcode's Organizer shows it:
# ~/Library/Developer/Xcode/Archives/<date>/Semikolon <version> (<build>).xcarchive
# Runs the tests first, if there are any, and checks version, architectures, team, and entitlements of the result.
# Uploading stays with Xcode's Organizer.
name=Semikolon
set -euo pipefail
cd "${0:A:h}/.."

# The tests first, where the project has them.
[[ -x ./test.sh ]] && ./test.sh

destination='generic/platform=macOS'
platform=Mac

# Version and build number as Xcode reads them for the release.
settings=$(xcodebuild -project "$name.xcodeproj" -scheme "$name" -configuration Release \
    -destination "$destination" -showBuildSettings 2>/dev/null)
version=$(print -r -- "$settings" | awk '$1 == "MARKETING_VERSION" { print $3; exit }')
build=$(print -r -- "$settings" | awk '$1 == "CURRENT_PROJECT_VERSION" { print $3; exit }')
archive="$HOME/Library/Developer/Xcode/Archives/$(date +%Y-%m-%d)/$name $version ($build).xcarchive"
if [[ -e "$archive" ]]; then
    echo "Das Archiv gibt es schon: $archive" >&2
    echo "Für einen neuen Upload erst ./scripts/bump-build.sh ausführen." >&2
    exit 1
fi

mkdir -p .build
log=.build/archive.log
if ! xcodebuild -project "$name.xcodeproj" -scheme "$name" -configuration Release \
    -destination "$destination" -archivePath "$archive" -allowProvisioningUpdates archive > "$log" 2>&1; then
    grep -E "error:" "$log" >&2 || tail -20 "$log" >&2
    echo "Archiv fehlgeschlagen, vollständiges Protokoll: $PWD/$log" >&2
    exit 1
fi

app="$archive/Products/Applications/$name.app"
# The app in the archive must not show up in "Open With" next to the installed app.
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
"$lsregister" -u "$app" 2>/dev/null || true

# A Mac app keeps its files in Contents, an iPad app directly in the bundle.
info="$app/Contents/Info.plist"; binary="$app/Contents/MacOS/$name"
[[ -e "$info" ]] || { info="$app/Info.plist"; binary="$app/$name"; }
echo "Archiv ($platform): $archive"
echo "Version: $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$info")" \
     "($(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$info"))," \
     "$(lipo -archs "$binary")," \
     "Team $(codesign -dv "$app" 2>&1 | sed -n 's/^TeamIdentifier=//p')"
echo "Berechtigungen:"
codesign -d --entitlements - "$app" 2>/dev/null | grep -oE "com\.apple\.[a-z.-]+" | sed 's/^/  /'
if [[ -n "$(find "$app" -name '*.xctest' -print -quit)" ]]; then
    echo "Achtung: Das Archiv enthält Tests." >&2
    exit 1
fi
