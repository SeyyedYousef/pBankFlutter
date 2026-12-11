#!/usr/bin/env bash
set -euo pipefail

# PBank Hardened Production Android APK & Play Store AAB Builder (Android 16 / API 36 / 16KB ELF)
# Usage:
#   PBANK_API_BASE_URL="https://api.pbank.af" \
#   PBANK_PRIMARY_SPKI_PIN="sha256/..." \
#   PBANK_BACKUP_SPKI_PIN="sha256/..." \
#   ./pbank/scripts/build_release_apk.sh [apk|aab|both]

MODE="${1:-both}"
API_URL="${PBANK_API_BASE_URL:-https://api.pbank.af}"
PRIMARY_PIN="${PBANK_PRIMARY_SPKI_PIN:-}"
BACKUP_PIN="${PBANK_BACKUP_SPKI_PIN:-}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MOBILE_DIR="${SCRIPT_DIR}/../mobile"
SYMBOLS_DIR="${MOBILE_DIR}/build/obfuscation-symbols"

mkdir -p "${SYMBOLS_DIR}"

DART_DEFINES=(
  "--dart-define=PBANK_API_BASE_URL=${API_URL}"
)
if [[ -n "${PRIMARY_PIN}" ]]; then
  DART_DEFINES+=("--dart-define=PBANK_PRIMARY_SPKI_PIN=${PRIMARY_PIN}")
fi
if [[ -n "${BACKUP_PIN}" ]]; then
  DART_DEFINES+=("--dart-define=PBANK_BACKUP_SPKI_PIN=${BACKUP_PIN}")
fi

cd "${MOBILE_DIR}"
flutter pub get

if [[ "${MODE}" == "apk" || "${MODE}" == "both" ]]; then
  echo "Building hardened release APK (arm64-v8a, R8 full mode, Dart obfuscation)..."
  flutter build apk --release \
    --target-platform android-arm64 \
    --obfuscate \
    --split-debug-info="${SYMBOLS_DIR}" \
    "${DART_DEFINES[@]}"
  echo "APK ready: ${MOBILE_DIR}/build/app/outputs/flutter-apk/app-release.apk"
fi

if [[ "${MODE}" == "aab" || "${MODE}" == "both" ]]; then
  echo "Building Google Play App Bundle (AAB, API 36, 16KB page aligned)..."
  flutter build appbundle --release \
    --target-platform android-arm64 \
    --obfuscate \
    --split-debug-info="${SYMBOLS_DIR}" \
    "${DART_DEFINES[@]}"
  echo "AAB ready: ${MOBILE_DIR}/build/app/outputs/bundle/release/app-release.aab"
fi
