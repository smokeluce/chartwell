#!/bin/sh
# Stamps the git commit count and short SHA into the built app.
PB=/usr/libexec/PlistBuddy
PLIST="$TARGET_BUILD_DIR/$INFOPLIST_PATH"
COUNT=$(git -C "$SRCROOT" rev-list --count HEAD 2>/dev/null || echo 1)
SHA=$(git -C "$SRCROOT" rev-parse --short HEAD 2>/dev/null || echo dev)
$PB -c "Set :CFBundleVersion $COUNT" "$PLIST"
$PB -c "Delete :GitSHA" "$PLIST" 2>/dev/null
$PB -c "Add :GitSHA string $SHA" "$PLIST"
RES="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
mkdir -p "$RES" && echo "$COUNT $SHA" > "$RES/build_stamp.txt"
echo "$(date '+%Y-%m-%d %H:%M:%S') stamp_build ran: build=$COUNT sha=$SHA dir=$TARGET_BUILD_DIR" >> /tmp/chartwell_stamp.log
exit 0
