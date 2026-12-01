#!/bin/sh
# Stamps the git commit count and short SHA into the built app's Info.plist.
PB=/usr/libexec/PlistBuddy
PLIST="$TARGET_BUILD_DIR/$INFOPLIST_PATH"
COUNT=$(git -C "$SRCROOT" rev-list --count HEAD 2>/dev/null || echo 1)
SHA=$(git -C "$SRCROOT" rev-parse --short HEAD 2>/dev/null || echo dev)
$PB -c "Set :CFBundleVersion $COUNT" "$PLIST"
$PB -c "Delete :GitSHA" "$PLIST" 2>/dev/null
$PB -c "Add :GitSHA string $SHA" "$PLIST"
exit 0
