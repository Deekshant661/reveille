#!/usr/bin/env bash
# Fails if the app has gained the ability to talk to the network, or picked up
# a dependency that phones home. Run as part of tool/verify.sh on every task.
set -uo pipefail
fail=0

echo "==> Checking for INTERNET permission"
if grep -rn "android.permission.INTERNET" android/ 2>/dev/null; then
  echo "FAIL: INTERNET permission present. Reveille must have no network access."
  fail=1
fi

echo "==> Checking for network code in lib/"
if grep -rnE "https?://|HttpClient|dart:io.*Socket|package:http" lib/ 2>/dev/null \
   | grep -v "schemas.android.com" ; then
  echo "FAIL: network usage found in lib/"
  fail=1
fi

echo "==> Checking for banned dependencies"
BANNED="firebase|sentry|amplitude|mixpanel|segment|crashlytics|appsflyer|onesignal|posthog"
if grep -inE "$BANNED" pubspec.yaml 2>/dev/null; then
  echo "FAIL: analytics or crash-reporting dependency found."
  fail=1
fi

echo "==> Checking for AGPL dependencies"
if grep -in "ultralytics" pubspec.yaml android/ 2>/dev/null; then
  echo "FAIL: AGPL dependency would force open-sourcing the whole app."
  fail=1
fi

if [ "$fail" -eq 0 ]; then echo "Privacy checks passed."; fi
exit $fail
