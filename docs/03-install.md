# Install and enrollment

## Prerequisites

- Arch Linux (the packaging is Arch-specific; the patches themselves are not).
- `base-devel`, `meson`, `cmake`, `pkgconf`.
- Runtime dependencies: `libgusb`, `openssl`, `pixman`, `opencv`.
- `fprintd`.
- The sensor at USB `27c6:538d`. Check:

```sh
lsusb | grep -i 27c6
```

You should see `27c6:538d Goodix Fingerprint Device` (the exact product string varies).

This package is for Linux-only use. If the sensor was previously used by Windows Hello, see the note in the [README](../README.md).

## Build the package

```sh
makepkg -si
```

The package is `libfprint-goodix-538d` `1.94.10-2`. It provides `libfprint`, so it will replace/conflict with the distribution `libfprint`. That is intentional: the fork contains the 538d driver and matcher.

The PKGBUILD applies:

1. `fix-tests-foreach.patch`
2. `goodix53xd-window.patch`
3. `goodix53xd-verify-retry.patch`

It also installs `99-fingerprint-goodix.rules` under `/usr/lib/udev/rules.d/`.

## Manual build (non-Arch)

```sh
git clone https://github.com/lbssousa/libfprint.git
cd libfprint
git checkout v1.94.10-goodix538d.2

patch -Np1 -i /path/to/goodix-538d-linux/patches/fix-tests-foreach.patch
patch -Np1 -i /path/to/goodix-538d-linux/patches/goodix53xd-window.patch
patch -Np1 -i /path/to/goodix-538d-linux/patches/goodix53xd-verify-retry.patch

meson setup build -Ddrivers=goodixtls53xd -Dintrospection=false -Ddoc=false
ninja -C build
sudo ninja -C build install
sudo ldconfig
sudo systemctl restart fprintd
```

The installed library must be the one `fprintd` loads. If your distribution packages `libfprint` separately, make sure the fork's library is first in the loader path, or build a package that replaces it.

## Install the resume presence check

```sh
sudo packaging/install-system-files.sh
```

This installs:

- `/usr/local/lib/goodix-538d/goodix-538d-resume.sh`
- `/etc/systemd/system/goodix-538d-resume.service`
- `/etc/udev/rules.d/99-fingerprint-goodix.rules`

It enables the read-only resume unit and reloads udev. The unit only waits for the USB device and logs whether it is present. It does not erase, write, reset, or reflash anything.

If you prefer to keep the script in a checkout, edit the service `ExecStart` path to point at it.

## Enroll

`fprintd-enroll` is a client of the running daemon, so do **not** stop
`fprintd` for enrollment:

```sh
sudo systemctl start fprintd
fprintd-enroll "$USER"
fprintd-enroll "$USER"
fprintd-verify "$USER"
```

Two sessions are important: the first builds the initial print, the second gives the driver a second calibration session for FPN correction. The calibration file is `/var/lib/fprint/goodixtls53xd-fpn.bin`.

During enrollment, press the same finger in slightly different positions when prompted. If the driver says a sample is too similar, move the finger and press again.

Verify:

```sh
fprintd-verify "$USER"
```

You can also use the PAM integration already configured by your distribution (`system-auth` with `pam_fprintd`). This repository does not change PAM.

## Post-install checks

```sh
# Sensor and driver
lsusb | grep -i 27c6
fprintd-list "$USER"

# Resume unit
systemctl status goodix-538d-resume.service
```

Test a cold reboot and one hibernate/resume after enrollment.

## Uninstall / rollback

Remove the custom package and reinstall the distribution `libfprint`:

```sh
sudo pacman -R libfprint-goodix-538d
sudo pacman -S libfprint
```

Remove the resume unit and udev rule:

```sh
sudo systemctl disable --now goodix-538d-resume.service
sudo rm -f /etc/systemd/system/goodix-538d-resume.service
sudo rm -f /etc/udev/rules.d/99-fingerprint-goodix.rules
sudo systemctl daemon-reload
sudo udevadm control --reload-rules
```
