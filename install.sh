#!/usr/bin/env bash
set -euo pipefail

PLUGIN_ID="org.manueldev.onlyclock"
ICON_DIR="${HOME}/.local/share/icons/hicolor/scalable/apps"
ICON_PATH="${ICON_DIR}/only-clock.svg"

mkdir -p "${ICON_DIR}"
cp contents/icons/only-clock.svg "${ICON_PATH}"

if command -v gtk-update-icon-cache &>/dev/null; then
    gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" &>/dev/null || true
fi

if kpackagetool6 -t Plasma/Applet -s "${PLUGIN_ID}" &>/dev/null; then
    kpackagetool6 -t Plasma/Applet -u .
else
    kpackagetool6 -t Plasma/Applet -i .
fi

echo "Only Clock ES v1.6.0 installed successfully."
