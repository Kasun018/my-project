#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

VERSION="$(node -p "JSON.parse(require('fs').readFileSync('manifest.json','utf8')).version")"
OUT_DIR="$ROOT/release"
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"

echo "==> Validating manifest.json..."
node -e "
const fs = require('fs');
const m = JSON.parse(fs.readFileSync('manifest.json', 'utf8'));
if (m.manifest_version !== 3) throw new Error('Expected MV3');
for (const p of Object.values(m.icons)) {
  if (!fs.existsSync(p)) throw new Error('Missing icon: ' + p);
}
if (!fs.existsSync(m.action.default_popup)) throw new Error('Missing popup');
if (!fs.existsSync(m.background.service_worker)) throw new Error('Missing service worker');
if (!fs.existsSync(m.options_page)) throw new Error('Missing options page');
console.log('Manifest valid: ' + m.name + ' v' + m.version);
"

echo "==> Running unit tests..."
node --test tests/*.test.js

echo "==> Checking Python companion syntax..."
python3 -m py_compile companion/pulseremind_host.py

echo "==> Packaging extension zip..."
EXT_ZIP="$OUT_DIR/pulseremind-extension-v${VERSION}.zip"
zip -r "$EXT_ZIP" \
  manifest.json \
  background.js \
  content \
  lib \
  popup \
  alarm \
  options \
  styles \
  icons \
  LICENSE \
  README.md \
  -x "*.DS_Store" "*__pycache__*"

echo "==> Packaging optional OS companion zip..."
COMP_ZIP="$OUT_DIR/pulseremind-companion-v${VERSION}.zip"
zip -r "$COMP_ZIP" \
  companion \
  LICENSE \
  -x "*.DS_Store" "*__pycache__*"

echo ""
echo "Release artifacts created:"
ls -lh "$OUT_DIR"
