# Build of lbssousa/libfprint goodix-538d-sigfm-gtls with the 538d capture
# fixes.
#
# Source: tag v1.94.10-goodix538d.2 (commit 037912c1), the tree that matches
# the SIGFM + FPN calibrated C matcher used by the 27c6:538d.
#
# 1.94.10-4:
#   * use best-of-samples pooling for 1:1 verification; identification keeps
#     second-best pooling so a larger gallery cannot be falsely accepted;
#
# 1.94.10-3:
#   * try up to three frames per verify/identify attempt;
#
# 1.94.10-2:
#   * try two frames per verify/identify attempt, and accept frames weaker
#     than the enrollment finger-presence gate;
#
# 1.94.10-1:
#   * image window from the FDT bytes (OTP 33/41/42/43) + a per-unit offset;
#   * finger-presence keypoint gate 5 -> 30;
#   * fixes the tests/meson.build foreach syntax issue.
pkgname=libfprint-goodix-538d
pkgver=1.94.10
pkgrel=4
pkgdesc="Library for fingerprint readers - Goodix 538d (SIGFM/FPN matcher fork)"
arch=(x86_64)
url="https://github.com/VasigaranAndAngel/goodix-538d-linux"
license=('LGPL-2.1-or-later')
depends=('libgusb>=0.3.0' openssl pixman opencv)
makedepends=(meson cmake pkgconf)
provides=('libfprint' 'libfprint-2.so=2-64')
conflicts=('libfprint' 'libfprint-goodix-521d')
groups=(fprint)

source=("https://github.com/lbssousa/libfprint/archive/refs/tags/v1.94.10-goodix538d.2.tar.gz"
        "fix-tests-foreach.patch::file://$startdir/patches/fix-tests-foreach.patch"
        "goodix53xd-window.patch::file://$startdir/patches/goodix53xd-window.patch"
        "goodix53xd-verify-retry.patch::file://$startdir/patches/goodix53xd-verify-retry.patch"
        "99-fingerprint-goodix.rules::file://$startdir/packaging/99-fingerprint-goodix.rules")
sha256sums=('8e4fccbdd4242faa694d2051431f1f28a576064a98f2d7a48b271df9c5c9e47a'
            '1aa846bd553f232cf1ce4aa0ca18eab357f9f45e588705a3c6ee2062050e1961'
            '46c1b74edda512e4fb34c5ed7c3bcd7f39f2890f1c5ffba5fe2b57a6441cbf05'
            '335bc739320ca1019f2f74669e5da97b26f5dcd496cf860cf24e5a1f215e779e'
            '2d2515c0364a67d4df7d27d5193dc88a626c1394eaa3567584bb844b82e8d598')

_srcdir=libfprint-1.94.10-goodix538d.2

prepare() {
  cd "$srcdir/$_srcdir"
  patch -Np1 -i "$srcdir/fix-tests-foreach.patch"
  patch -Np1 -i "$srcdir/goodix53xd-window.patch"
  patch -Np1 -i "$srcdir/goodix53xd-verify-retry.patch"
}

build() {
  meson setup build "$srcdir/$_srcdir" \
    --prefix=/usr --buildtype=plain \
    -Dintrospection=false -Ddoc=false
  ninja -C build
}

package() {
  DESTDIR="$pkgdir" meson install -C build
  install -Dm644 "$srcdir/99-fingerprint-goodix.rules" \
    "$pkgdir/usr/lib/udev/rules.d/99-fingerprint-goodix.rules"
}
