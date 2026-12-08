# Goodix 27c6:538d on Linux

A Linux fix for the Goodix `27c6:538d` (`GM168SEC`) fingerprint reader used in many laptops. The sensor is supported by the `goodixtls` driver in the [`lbssousa/libfprint`](https://github.com/lbssousa/libfprint) fork, but on this unit it did not work for me.

This sensor works on Windows out of the box. After multiple attempts to fix it on Linux, I tried to find out how Windows handles the sensor and found the bug.

This repository fixes the Linux-side capture problems that caused those failures:

1. **The image window was built from the wrong calibration fields.** The old code used `OTP[26]` and `OTP[45]` minus 6/4, which read a window shifted by about six rows. The patch uses the four FDT bytes at `OTP[33]`, `OTP[41]`, `OTP[42]`, and `OTP[43]` plus a per-unit offset.
2. **The finger-presence gate was too low.** The old keypoint threshold of 5 accepted an empty-platen outlier, producing a “not matched” result with no finger. The patch raises the threshold to 30, which still accepts genuine presses measured at 34–79 keypoints.
3. **Verification gave each touch only one frame.** A sweaty or slightly misplaced press could fail before a usable frame was captured. The verifier now tries up to three frames per touch and lets the matcher see frames that are weaker than the enrollment gate; the SIGFM score threshold is unchanged.
4. **Verification required two strong template samples.** The matcher compares the probe against all 16 stored enrollment samples, but it returned the *second-best* score. A marginal press often correlates strongly with one stored sample but not two, so a correct finger was rejected while the score was still below the unchanged threshold. Verification now uses the best sample. Identification keeps the second-best rule, so one coincidental high score in a larger gallery cannot accept a wrong print.

The result is a Linux-only fix. It does not add a kernel module, flash firmware, or require vendor software.

## Status

| Area | State |
| --- | --- |
| Linux-only enrollment and verify | Working on the tested unit |
| Image window | Uses the FDT calibration bytes and a per-unit offset |
| Marginal/sweaty presses | Tries up to three frames and uses the best enrollment sample; initial daily check on the test unit ~9/10, multi-day validation in progress |
| False match with no finger | Fixed by the keypoint gate |
| Hibernate/resume | Optional read-only sensor-presence check |
| New kernel module | Not needed; the sensor is USB + `libfprint`/`fprintd` |
| Firmware flashing during normal use | None |


## Tested environment

- Arch Linux, kernel `7.2.9-arch1-1`
- `libfprint-goodix-538d` `1.94.10-4` (the package in this repository)
- Fork tag `v1.94.10-goodix538d.2` (commit `037912c1`)
- `fprintd` `1.94.5-2`
- Sensor: APP `GF5298_GM168SEC_APP_13016`, IAP `MILAN_GM168SEC_IAP_10007`

Other units may have a different per-unit image-window offset. The debug line described in [docs/02-linux-driver.md](docs/02-linux-driver.md) lets you check.

## Quick start

```sh
git clone https://github.com/VasigaranAndAngel/goodix-538d-linux
cd goodix-538d-linux

# Build and install the patched package (Arch example)
makepkg -si

# Install the optional read-only resume check and udev rule
sudo packaging/install-system-files.sh

# fprintd must be running for fprintd-enroll
sudo systemctl start fprintd
fprintd-enroll "$USER"
fprintd-enroll "$USER"
fprintd-verify "$USER"
```

Two enrollment sessions are important: the first builds the initial print, and the second gives the driver a second calibration session for FPN correction. See [docs/03-install.md](docs/03-install.md) for details.

## Manual build (non-Arch) _Not Tested_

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

## Dual-boot with Windows Hello

This repository covers Linux-only use. Dual-boot use with Windows Hello needs additional setup because Windows changes the psk in the hardware. I'm not comfortable with sharing those details publicly due to security reasons. Open an issue in this repository or contact [@VasigaranAndAngel](https://github.com/VasigaranAndAngel) on GitHub if you need help with it.

## Documentation

- [How it works](docs/01-how-it-works.md)
- [Linux driver and build](docs/02-linux-driver.md)
- [Install and enrollment](docs/03-install.md)
- [Troubleshooting](docs/04-troubleshooting.md)

## Licensing and credits

The driver is a patched build of `lbssousa/libfprint`, which is LGPL-2.1-or-later. The patches in `patches/` are derivative works of that project. The original files in this repository are MIT.

No firmware or vendor binaries are included in this repository.
