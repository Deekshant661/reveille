#!/usr/bin/env bash
# The single command that proves a task is done. Never weaken a check here to
# make something pass — fix the code instead.
set -euo pipefail

echo "==> Formatting"
dart format --set-exit-if-changed .

echo "==> Analyzing"
flutter analyze

echo "==> Privacy"
bash tool/check_privacy.sh

echo "==> Tests"
flutter test

echo "All checks passed."
