#!/usr/bin/env bash
set -e
PLUGIN_ID="org.manueldev.onlyclock"
mkdir -p ~/.local/share/icons/hicolor/scalable/apps
cp contents/icons/only-clock.svg ~/.local/share/icons/hicolor/scalable/apps/only-clock.svg
if kpackagetool6 -t Plasma/Applet -s "$PLUGIN_ID" &>/dev/null; then
    kpackagetool6 -t Plasma/Applet -u .
else
    kpackagetool6 -t Plasma/Applet -i .
fi
echo "Only Clock ES v1.1.0 installed successfully."
