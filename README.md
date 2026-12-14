<div align="center">
  <img src="contents/icons/only-clock.svg" alt="Only Clock ES Logo" width="110" height="110" />
  <h1>Only Clock ES — KDE Plasma 6</h1>
  <p><strong>A minimalist Anurati-style geometric desktop clock in Spanish with top MPRIS equalizer, live Open-Meteo weather, battery indicator, and modern calendar popup for KDE Plasma 6.</strong></p>
  <p>Built in native QML and Canvas 2D with Kirigami adaptive theming and zero external background daemons.</p>
</div>

---

## Features
- **Geometric Stencil Day Display:** Oversized Spanish weekday header (`LUNES`, `MARTES`, `MIÉRCOLES`...) rendered natively via Qt Canvas 2D with diagonal stencil cuts (toggleable to solid typography and optional text shadow/outline).
- **Top MPRIS Audio Equalizer:** 15-bar equalizer positioned above the day header, driven natively via `Mpris2Model` with optional track tooltip and click-to-play/pause control (plus an optional always-visible bar mode).
- **Live Minimalist Weather:** Displays temperature, day/night sky condition, and city (`28°C DESPEJADO  •  VALLEDUPAR`) using **Open-Meteo** (no API key required) with automatic retry backoff and click-to-refresh. Supports `"Ciudad, País"` disambiguation.
- **Native Battery Indicator:** Automatically shows percentage and charging status (`⚡ BAT 85%`) on laptops via Plasma's `powermanagement` engine (hidden on desktops without a battery).
- **Modern Panel & Calendar Popup:** Dynamic panel width with informative tooltip and an interactive Spanish calendar popup featuring light/dark Plasma theme adaptation, configurable Monday/Sunday week start, and relative day countdown (`HOY`, `MAÑANA`, `EN X DÍAS`, `HACE X DÍAS`).
- **Adaptive & Custom Styling:** Follows your Plasma/Kirigami color scheme automatically or lets you pick a custom color, alignment (`Centro`, `Izquierda`, `Derecha`), 12h/24h format, and auto-scaling or manual sizing.

## Installation

### Option 1: KDE Store / Get New Widgets
1. Open **Add or Manage Widgets...** → **Get New...** → **Download New Plasma Widgets** in KDE Plasma 6 and search for **Only Clock ES**.
2. Or download `only-clock-es-v1.6.0.plasmoid` from the **Releases** page / KDE Store and install via terminal:
   ```bash
   kpackagetool6 -t Plasma/Applet -i only-clock-es-v1.6.0.plasmoid
   ```
   (To upgrade an existing installation, replace `-i` with `-u`.)

### Option 2: From Source
```bash
git clone https://github.com/joker627/only-clock-plasma.git
cd only-clock-plasma && chmod +x install.sh uninstall.sh && ./install.sh
```

## Uninstall
If installed from source:
```bash
./uninstall.sh
```
Or if installed from KDE Store / `.plasmoid` package:
```bash
kpackagetool6 -t Plasma/Applet -r org.manueldev.onlyclock
rm -f ~/.local/share/icons/hicolor/scalable/apps/only-clock.svg
```

## License
GNU General Public License v3.0 or later (GPL-3.0-or-later)
