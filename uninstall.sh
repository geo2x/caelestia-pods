#!/usr/bin/env bash
# Remove caelestia-pods. Your Bluetooth pairing is left alone.
set -euo pipefail

units="$HOME/.config/systemd/user"

systemctl --user disable --now caelestia-pods-ui.service caelestia-podsd.service 2>/dev/null || true
rm -rf "$units"/caelestia-podsd.service* "$units"/caelestia-pods-ui.service*
systemctl --user daemon-reload

rm -rf "$HOME/.local/share/caelestia-pods" "$HOME/.config/quickshell/caelestia-pods"
rmdir --ignore-fail-on-non-empty "$HOME/.config/quickshell" 2>/dev/null || true
rm -f "$HOME/.local/bin/caelestia-podsd" "$HOME/.local/bin/pods"

echo ":: caelestia-pods removed"
