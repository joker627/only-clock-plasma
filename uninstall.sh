#!/usr/bin/env bash
set -euo pipefail

PLUGIN_ID="org.manueldev.onlyclock"
ICON_PATH="${HOME}/.local/share/icons/hicolor/scalable/apps/only-clock.svg"
PLASMOID_DIR="${HOME}/.local/share/plasma/plasmoids/${PLUGIN_ID}"

if kpackagetool6 -t Plasma/Applet -s "${PLUGIN_ID}" &>/dev/null; then
    kpackagetool6 -t Plasma/Applet -r "${PLUGIN_ID}"
    echo "Removed Plasma applet ${PLUGIN_ID}."
elif [[ -d "${PLASMOID_DIR}" ]]; then
    rm -rf "${PLASMOID_DIR}"
    echo "Removed leftover applet directory ${PLASMOID_DIR}."
else
    echo "Plasma applet ${PLUGIN_ID} is not installed."
fi

if [[ -f "${ICON_PATH}" ]]; then
    rm -f "${ICON_PATH}"
    if command -v gtk-update-icon-cache &>/dev/null; then
        gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" &>/dev/null || true
    fi
    echo "Removed icon ${ICON_PATH}."
fi

echo "Only Clock ES uninstalled successfully."
