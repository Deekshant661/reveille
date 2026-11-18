#!/usr/bin/env bash
# Pulls the debug build's mission recordings off an attached phone.
#
#   bash tool/pull_recordings.sh [dest]        # default: test/corpus/device
#
# Debug builds record every mission's landmarks (see MissionRoute). The files
# live in the app's private documents directory, which only `run-as` can read,
# and only because a debug build is debuggable — this cannot read anything off
# a release install. Landmarks only: no frame is ever written.
set -euo pipefail

DEST="${1:-test/corpus/device}"
PKG=dev.reveille
DIR=/data/data/$PKG/app_flutter

mkdir -p "$DEST"
FILES=$(adb exec-out run-as $PKG ls "$DIR" 2>/dev/null | tr -d '\r' | grep '^corpus-.*\.json$' || true)

if [ -z "$FILES" ]; then
  echo "No recordings on the device. Run a mission in a debug build first."
  exit 0
fi

for f in $FILES; do
  adb exec-out run-as $PKG cat "$DIR/$f" > "$DEST/$f"
  echo "$(wc -c < "$DEST/$f") bytes  $DEST/$f"
done

echo
echo "Replay them with:  dart run tool/replay.dart $DEST"
echo "Set \"truthReps\" in each file to the count you actually did."
