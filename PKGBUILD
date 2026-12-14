# Maintainer: joker627 <joker627@users.noreply.github.com>
pkgname=plasma6-applets-only-clock-es-git
pkgver=1.6.0
pkgrel=1
pkgdesc="Minimalist Anurati-style geometric desktop clock in Spanish with top MPRIS equalizer, Open-Meteo weather, battery indicator and modern calendar popup for KDE Plasma 6"
arch=("any")
url="https://github.com/joker627/only-clock-plasma"
license=("GPL-3.0-or-later")
depends=("plasma-workspace" "kirigami")
makedepends=("git" "kpackage")
source=("git+https://github.com/joker627/only-clock-plasma.git")
sha256sums=("SKIP")

package() {
    cd "$srcdir/only-clock-plasma"
    install -d "$pkgdir/usr/share/plasma/plasmoids/org.manueldev.onlyclock"
    cp -r contents metadata.json "$pkgdir/usr/share/plasma/plasmoids/org.manueldev.onlyclock/"
    install -Dm644 contents/icons/only-clock.svg "$pkgdir/usr/share/icons/hicolor/scalable/apps/only-clock.svg"
}
