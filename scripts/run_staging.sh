#!/usr/bin/env bash
#
# Runs the app against the STAGING API.
#
#   ./scripts/run_staging.sh                 # first available device
#   ./scripts/run_staging.sh -d <device-id>
#
# The app does not read .env-staging (or any .env file). Its server address is
# fixed at build time by --dart-define flags, which is what this script passes.
# Without them a build points at the placeholder host in app_config.dart.
set -euo pipefail

STAGING_API="https://dev.bookslane-app-api.concepteurit.com"   # no port: nginx serves 443

exec flutter run \
  --dart-define=ENV=staging \
  --dart-define=API_BASE_URL="$STAGING_API" \
  "$@"
