#!/bin/bash
# Publishes a new version of Natya that installed apps pick up by themselves.
#   scripts/release.sh 1.1 "Two more hastas and a calmer coach voice."
#
# 1. Sets the version in Info.plist (and bumps the build number).
# 2. Builds Natya.app, zips it and signs the zip with the update key in this Mac's Keychain.
# 3. Writes appcast.xml, the feed every installed copy reads.
# 4. Creates the GitHub release vVERSION with the zip and appcast.xml attached.
# The repo must be public so apps can read releases/latest/download/appcast.xml.
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="${1:?Usage: scripts/release.sh VERSION \"one line about what is new\"}"
NOTES="${2:?Add one line about what is new, in quotes}"
REPO="connectwithlekha-collab/Natya"
TOOLS=".build/artifacts/sparkle/Sparkle/bin"

if [ -n "$(git status --porcelain)" ]; then
  echo "Commit and push your changes first, so the release matches GitHub." >&2
  exit 1
fi

# Version
BUILD=$(( $(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" Info.plist) + 1 ))
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" Info.plist
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" Info.plist

# Build, zip, sign
scripts/package.sh
ZIP="build/Natya-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent build/Natya.app "$ZIP"
SIG=$("$TOOLS/sign_update" "$ZIP")   # sparkle:edSignature="..." length="..."

# Feed
URL="https://github.com/$REPO/releases/download/v$VERSION/Natya-$VERSION.zip"
NOTES_XML=$(printf '%s' "$NOTES" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')
cat > build/appcast.xml <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Natya</title>
    <item>
      <title>Natya $VERSION</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>14.0</sparkle:minimumSystemVersion>
      <description>$NOTES_XML</description>
      <enclosure url="$URL" type="application/octet-stream" $SIG />
    </item>
  </channel>
</rss>
EOF

# Commit the version bump so main matches the release
git add Info.plist
git commit -q -m "Release $VERSION"
git push -q origin HEAD:main

# GitHub release (token from the Keychain, the same one git push uses)
TOKEN=$(printf 'protocol=https\nhost=github.com\n\n' | git credential fill | sed -n 's/^password=//p')
BODY=$(python3 -c 'import json,sys; print(json.dumps({"tag_name":"v"+sys.argv[1],"target_commitish":"main","name":"Natya "+sys.argv[1],"body":sys.argv[2]}))' "$VERSION" "$NOTES")
RELEASE=$(curl -fsS -X POST -H "Authorization: Bearer $TOKEN" -H "Accept: application/vnd.github+json" \
  "https://api.github.com/repos/$REPO/releases" -d "$BODY")
ID=$(printf '%s' "$RELEASE" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')

for f in "$ZIP" build/appcast.xml; do
  curl -fsS -X POST -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/octet-stream" \
    --data-binary @"$f" "https://uploads.github.com/repos/$REPO/releases/$ID/assets?name=$(basename "$f")" >/dev/null
done

echo "Released Natya $VERSION: https://github.com/$REPO/releases/tag/v$VERSION"
