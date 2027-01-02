#!/usr/bin/env bash
set -euo pipefail

EXT_ID="${1:-}"
if [[ -z "$EXT_ID" ]]; then
  echo "Usage: ./install_linux.sh <CHROME_EXTENSION_ID>"
  echo "Find your extension ID at chrome://extensions (enable Developer Mode)."
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOST_SCRIPT="$SCRIPT_DIR/pulseremind_host.py"
chmod +x "$HOST_SCRIPT"

MANIFEST_JSON=$(cat <<EOF
{
  "name": "com.pulseremind.host",
  "description": "PulseRemind optional OS app detector and launcher",
  "path": "$HOST_SCRIPT",
  "type": "stdio",
  "allowed_origins": [
    "chrome-extension://$EXT_ID/"
  ]
}
EOF
)

for TARGET_DIR in \
  "$HOME/.config/google-chrome/NativeMessagingHosts" \
  "$HOME/.config/chromium/NativeMessagingHosts" \
  "$HOME/.config/microsoft-edge/NativeMessagingHosts" \
  "$HOME/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts"
do
  mkdir -p "$TARGET_DIR"
  echo "$MANIFEST_JSON" > "$TARGET_DIR/com.pulseremind.host.json"
  echo "Installed manifest -> $TARGET_DIR/com.pulseremind.host.json"
done

echo ""
echo "Done! Open PulseRemind Settings -> Click 'Check App Helper' to verify."
