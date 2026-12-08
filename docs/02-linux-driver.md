# Linux driver and build

## Source tree

The fixes are patches against tag `v1.94.10-goodix538d.2` of [`lbssousa/libfprint`](https://github.com/lbssousa/libfprint), commit `037912c1`. That fork already contains:

- the `goodixtls` transport for Goodix 511/521/538d/5395 devices;
- TLS support for the 538d;
- SIGFM matching;
- FPN calibration across enrollment sessions;
- the 64 × 80 raw frame decoder.

The upstream libfprint tree does not contain this matcher/driver combination. Use the fork, not a random `libfprint` release.

## Patch set

### `fix-tests-foreach.patch`

Fixes a `tests/meson.build` `foreach` syntax issue that prevents Meson from configuring the tree. It does not affect the driver.

### `goodix53xd-window.patch`

Two changes:

1. The image-read window uses OTP bytes 33, 41, 42, and 43 plus a per-unit offset. The old code used `OTP[26]/OTP[45]` minus 6/4, which read a window shifted by about six rows.
2. The finger-presence gate changes from 5 to 30 keypoints. This rejects the observed empty-platen outlier at 25 while accepting genuine presses (34–79 keypoints in the measured set).

The patch also emits a debug line once per device open:

```
OTP image window: <four OTP bytes> -> <computed window> (+<offset>)
```

Use it to check a different unit. The offset is per-unit; do not assume it is universal.

### `goodix53xd-verify-retry.patch`

Changes the verify/identify state machine to try up to three frames per finger-down attempt:

- verification accepts frames with at least 8 keypoints, while enrollment keeps the stricter 30-keypoint gate;
- a failed or weak frame jumps back to capture instead of reporting failure immediately;
- verification uses the best of the 16 stored template samples, while identification keeps the second-best score so a larger gallery cannot be falsely accepted;
- the SIGFM score threshold remains 24.

If every frame was weak, the driver asks for a cleaner press instead of reporting a hard “not matched”. The patch does not change enrollment, the print format, or the matcher threshold; existing prints remain valid.

## Build with the Arch PKGBUILD

The PKGBUILD at the repository root is the tested path:

```sh
makepkg -si
```

It downloads the fork tarball, applies the three patches in order, and installs the udev rule.

## Build manually

```sh
git clone https://github.com/lbssousa/libfprint.git
cd libfprint
git checkout v1.94.10-goodix538d.2

patch -Np1 -i /path/to/patches/fix-tests-foreach.patch
patch -Np1 -i /path/to/patches/goodix53xd-window.patch
patch -Np1 -i /path/to/patches/goodix53xd-verify-retry.patch

meson setup build -Ddrivers=goodixtls53xd -Dintrospection=false -Ddoc=false
ninja -C build
sudo ninja -C build install
sudo ldconfig
```

Restart `fprintd` after installing:

```sh
sudo systemctl restart fprintd
```

## Enrollment and calibration

The sensor is small; one enrollment session is not enough to build a useful FPN calibration. _Do at least two sessions with the same finger in case of failure_:

```sh
# fprintd must be running for the client; stop it only for direct USB probes.
sudo systemctl start fprintd
fprintd-enroll "$USER"
fprintd-verify "$USER"
```

The calibration is stored in
`/var/lib/fprint/goodixtls53xd-fpn.bin`. A reinstall of `fprintd` data (or `fprintd-delete`) removes it; re-enroll afterwards.

The driver asks for 16 samples per enrollment. It rejects a sample that scores too highly against an earlier sample from the same enrollment (duplicate threshold 5000); re-press in a different position when asked. These enrollment settings are part of the upstream fork; the runtime changes in this repository are limited to the capture window, finger-presence gate, verify/identify retry policy, and verification pooling.

## Resume handling

The resume unit is `packaging/goodix-538d-resume.service` and runs `goodix-538d-resume.sh`:

- wait for the USB device to re-enumerate;
- log whether the sensor is present;
- exit.

It never stops `fprintd`, resets the MCU, writes device state, or reflashes firmware. Install it with:

```sh
sudo packaging/install-system-files.sh
```

The installer also installs `99-fingerprint-goodix.rules`, which keeps USB autosuspend off for this device. Without it the sensor can be slow to wake after hibernate.

## Debugging

Arch does not add `G_MESSAGES_DEBUG=all` by default. To see the fork's debug messages, create a local drop-in for `fprintd`:

```sh
sudo systemctl edit fprintd
```

Add:

```ini
[Service]
Environment=G_MESSAGES_DEBUG=all
```

Then reload and restart:

```sh
sudo systemctl daemon-reload
sudo systemctl restart fprintd
```

Check:

```sh
systemctl cat fprintd
journalctl -u fprintd -b --no-pager | tail -200
```

Look for:

```
OTP image window: ...
capture keypoints: N
```

The driver can dump raw/enrolled frames when `GOODIX53XD_DUMP` is set to a path prefix before starting `fprintd`. This is a debugging feature, not needed for normal use. Dumps may contain biometric data; delete them when finished.

## Code map

| File | Role |
| --- | --- |
| `libfprint/drivers/goodixtls/goodix53xd.c` | 538d open state machine, OTP, capture, enroll, match |
| `libfprint/drivers/goodixtls/goodix53xd_match.c` | SIGFM/FPN matching helpers |
| `libfprint/drivers/goodixtls/goodixtls.c` | TLS server context and handshake callback |
| `libfprint/drivers/goodixtls/goodix.c` | USB transport, read loop, shutdown |
| `libfprint/drivers/goodixtls/goodix.h` | shared driver declarations |
| `libfprint/drivers/goodixtls/goodixtls.h` | TLS constants |

## Known limits

- The sensor has a small active area; off-center or dry presses can still fail even with the second-frame retry.
- The keypoint gate is a heuristic. It prevents false captures; it is not an anti-spoofing mechanism.
- The image-window offset is per-unit. Verify the debug line if matching is poor on a different 538d.
