#!/usr/bin/env bash
# Fails if the app has gained the ability to talk to the network, or picked up
# a dependency that phones home. Run as part of tool/verify.sh on every task.
#
# Task P1-14 owns this script. Never weaken a check here to make something pass.
set -uo pipefail
fail=0

NET_PERM="android.permission.INTERNET"

# The single sanctioned exception: Flutter's debug-variant manifest, which the
# tool needs for hot reload and which is never merged into a release build.
# Anything else declaring the network permission is a genuine failure.
ALLOWED_SOURCE="android/app/src/debug/AndroidManifest.xml"

echo "==> Checking source manifests for the network permission"
# A declaration paired with tools:node="remove" is a *removal* directive, not a
# request — it is how we strip the permission ML Kit's transitive dependencies
# inject. Those lines are matched and skipped here; the authoritative check
# below confirms the stripping actually worked.
offenders=$(grep -rn "$NET_PERM" android/ 2>/dev/null \
  | grep -v "^$ALLOWED_SOURCE:" \
  | grep -v 'tools:node="remove"' \
  | grep -v '^\s*<!--' \
  | cut -d: -f1 | sort -u || true)
if [ -n "$offenders" ]; then
  echo "FAIL: network permission requested outside the debug variant:"
  echo "$offenders"
  fail=1
fi

# The authoritative check. Grepping source files misses permissions injected
# transitively by a dependency's manifest; the merged release manifest does not.
# Only runs once a release build has actually been produced — P4-3 and the final
# sweep in P4-6 build one, and this check gates them.
echo "==> Checking the merged RELEASE manifest"
merged=$(find build/app/intermediates -path "*merged_manifest*" -path "*release*" \
  -name AndroidManifest.xml 2>/dev/null | head -1)
if [ -z "$merged" ]; then
  echo "SKIP: no release manifest built yet (run flutter build apk --release)."
else
  if grep -q "$NET_PERM" "$merged"; then
    echo "FAIL: the release build requests the network permission."
    echo "      Offending manifest: $merged"
    fail=1
  else
    echo "OK: release manifest has no network permission."
  fi
fi

echo "==> Checking for network code in lib/"
# Socket is matched on its own rather than only next to a dart:io import, since
# the import is usually on a different line from the use.
if grep -rnE "https?://|HttpClient|WebSocket|[^a-zA-Z]Socket\(|package:http" lib/ 2>/dev/null \
   | grep -v "schemas.android.com" ; then
  echo "FAIL: network usage found in lib/"
  fail=1
fi

echo "==> Checking for banned dependencies"
# pubspec.lock, not pubspec.yaml: the lockfile lists TRANSITIVE dependencies
# too. An analytics SDK pulled in by something else is exactly the case a
# direct-dependency check cannot see, and is how these things actually arrive.
BANNED="firebase|sentry|amplitude|mixpanel|segment|crashlytics|appsflyer|onesignal|posthog|datadog|bugsnag|instabana|newrelic"
for manifest in pubspec.yaml pubspec.lock; do
  [ -f "$manifest" ] || continue
  if grep -inE "$BANNED" "$manifest" 2>/dev/null; then
    echo "FAIL: analytics or crash-reporting dependency found in $manifest."
    fail=1
  fi
done

echo "==> Checking for AGPL dependencies"
if grep -in "ultralytics" pubspec.yaml android/ 2>/dev/null; then
  echo "FAIL: AGPL dependency would force open-sourcing the whole app."
  fail=1
fi

if [ "$fail" -eq 0 ]; then echo "Privacy checks passed."; fi
exit $fail
