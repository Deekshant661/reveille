#!/usr/bin/env bash
# The single command that proves a task is done. Never weaken a check here to
# make something pass — fix the code instead.
set -euo pipefail

echo "==> Formatting"
dart format --set-exit-if-changed .

echo "==> Analyzing"
# --fatal-warnings --fatal-infos is how CLAUDE.md's "zero issues, not zero
# errors" is actually enforced. Without them `flutter analyze` exits 0 while
# still printing warnings and infos.
flutter analyze --fatal-warnings --fatal-infos

echo "==> No print() in lib/ (P0-6 — everything goes through AppLog)"
if grep -rn --include='*.dart' -E '(^|[^a-zA-Z0-9_.])print\(' lib/; then
  echo "FAIL: use AppLog, not print."
  exit 1
fi

echo "==> Design tokens (P0-9 — no hardcoded colours, styles or sizes in lib/ui/)"
dart run tool/check_tokens.dart

echo "==> Copy (P0-11 — user-facing strings live in lib/l10n/strings.dart)"
dart run tool/check_strings.dart

echo "==> Privacy"
bash tool/check_privacy.sh

echo "==> Tests"
flutter test

# The Kotlin suite (P1-6, and the rep-engine parity port in P2-7) only runs if
# a JDK is reachable. Gradle does not inherit one from flutter's config, so
# JAVA_HOME is resolved here; if there is none, say so loudly rather than
# skipping in silence and reporting "all checks passed".
echo "==> Kotlin unit tests"
if [ -z "${JAVA_HOME:-}" ] && [ -d "/Applications/Android Studio.app/Contents/jbr/Contents/Home" ]; then
  export JAVA_HOME="/Applications/Android Studio.app/Contents/jbr/Contents/Home"
fi
if [ -z "${JAVA_HOME:-}" ]; then
  echo "FAIL: no JAVA_HOME; cannot run the Kotlin tests."
  exit 1
fi
(cd android && ./gradlew --quiet :app:testDebugUnitTest)

echo "All checks passed."
