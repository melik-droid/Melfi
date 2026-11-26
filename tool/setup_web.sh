#!/usr/bin/env bash
# Drift'in web'de çalışması için gereken sqlite3.wasm ve drift_worker.js dosyalarını
# pubspec.lock'taki sürümlerle eşleşecek şekilde web/ klasörüne indirir.
set -euo pipefail
cd "$(dirname "$0")/.."

lock_version() {
  awk -v pkg="  $1:" '$0==pkg {f=1} f && /version:/ {gsub(/"/,"",$2); print $2; exit}' pubspec.lock
}

SQLITE3_VERSION="$(lock_version sqlite3)"
DRIFT_VERSION="$(lock_version drift)"
echo "sqlite3 $SQLITE3_VERSION · drift $DRIFT_VERSION"

curl -fL -o web/sqlite3.wasm \
  "https://github.com/simolus3/sqlite3.dart/releases/download/sqlite3-${SQLITE3_VERSION}/sqlite3.wasm"
curl -fL -o web/drift_worker.js \
  "https://github.com/simolus3/drift/releases/download/drift-${DRIFT_VERSION}/drift_worker.js"

echo "Tamam: web/sqlite3.wasm ve web/drift_worker.js hazır."
