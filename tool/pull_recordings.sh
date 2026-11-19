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

# Git Bash rewrites any argument that looks like a Unix path into a Windows
# one, so `ls /data/data/...` reached the phone as `C:/Program Files/Git/data/
# data/...` and the script reported "no recordings" while the files were
# sitting there. These two stop that for the adb calls below.
export MSYS_NO_PATHCONV=1
export MSYS2_ARG_CONV_EXCL='*'

DEST="${1:-test/corpus/device}"
PKG=dev.reveille
DIR=/data/data/$PKG/app_flutter

mkdir -p "$DEST"
# adb's stderr is NOT swallowed. Hiding it once turned "more than one
# device/emulator" into "No recordings on the device", which reads like the
# recordings were lost when they were sitting there untouched.
LISTING=$(adb exec-out run-as $PKG ls -1 "$DIR" 2>&1 | tr -d '\r')

if printf '%s' "$LISTING" | grep -qiE '^(error|adb:|ls:|run-as:)'; then
  echo "adb could not read the app directory:"
  printf '%s\n' "$LISTING"
  echo
  echo "Two entries for one phone? Run: adb devices"
  echo "then drop the ip one:        adb disconnect <ip:port>"
  exit 1
fi

FILES=$(printf '%s\n' "$LISTING" | grep '^corpus-.*[.]json$' || true)

if [ -z "$FILES" ]; then
  echo "No recordings on the device. Run a mission in a debug build first."
  exit 0
fi

for f in $FILES; do
  # Never overwrite: `exercise` and `truthReps` are set by hand after a pull
  # (tool/label_device.py), and re-pulling used to silently throw that away.
  if [ -e "$DEST/$f" ]; then
    echo "skipped (already here)  $DEST/$f"
    continue
  fi
  adb exec-out run-as $PKG cat "$DIR/$f" > "$DEST/$f"
  echo "$(wc -c < "$DEST/$f") bytes  $DEST/$f"
done

echo
echo "Replay them with:  dart run tool/replay.dart $DEST"
echo "Set \"truthReps\" in each file to the count you actually did."
