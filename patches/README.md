# Patches

Apply against `lbssousa/libfprint` tag `v1.94.10-goodix538d.2` (commit
`037912c1`), in this order:

1. `fix-tests-foreach.patch` — Meson test-list syntax fix.
2. `goodix53xd-window.patch` — image window from OTP 33/41/42/43 plus a
   per-unit offset, and finger-presence gate 5 → 30.

The patches do not change enrollment logic; the 16-sample enrollment and
duplicate-sample rejection are upstream fork behavior.

The root `PKGBUILD` applies both patches and verifies their SHA-256 sums.
