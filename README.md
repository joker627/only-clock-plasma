<div align="center">
  <img src="contents/icons/only-clock.svg" alt="Only Clock ES Logo" width="110" height="110" />
  <h1>Only Clock ES — KDE Plasma 6</h1>
  <p><strong>A minimalist geometric desktop clock in Spanish with live weather, built-in Pomodoro timer, and MPRIS audio pulse for KDE Plasma 6.</strong></p>
  <p>Built 100% in native QML and Canvas 2D—zero external background daemons and near-zero CPU usage.</p>
</div>

---

## Features
- **Geometric Stencil Day Display:** Oversized Spanish weekday header (`LUNES`, `MARTES`, `MIÉRCOLES`...) rendered natively via Qt Canvas 2D with diagonal stencil cuts (toggleable to solid typography).
- **Live Minimalist Weather:** Displays current temperature next to the date (`14 DIC 2026  •  28°C`) using **Open-Meteo** (no API key required).
- **Built-in Pomodoro Focus Timer:** Left-click the time readout (`- 12:46 AM -`) to start or pause a customizable countdown; Right-Click or Shift+Click to reset.
- **MPRIS Audio Visualizer Pulse:** Subtle equalizer bars beneath the clock that animate only while music is actively playing.
- **Fluid Auto-Scaling:** Automatically adapts typography scale when resizing the widget on your desktop.

## Installation

### Option 1: KDE Store / `.plasmoid` Package
1. Download `only-clock-es-v1.1.0.plasmoid` from the **Releases** page (or install directly from **Get New Widgets...** in KDE Plasma).
2. Or install via terminal:
    kpackagetool6 -t Plasma/Applet -i only-clock-es-v1.1.0.plasmoid

### Option 2: From Source
    git clone https://github.com/joker627/only-clock-plasma.git
    cd only-clock-plasma && chmod +x install.sh && ./install.sh

## Uninstall
    kpackagetool6 -t Plasma/Applet -r org.manueldev.onlyclock
    rm -f ~/.local/share/icons/hicolor/scalable/apps/only-clock.svg

## License
GNU General Public License v3.0 (GPL-3.0)
