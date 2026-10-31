# Troubleshooting

Stop `fprintd` before running any direct USB probe:

```sh
sudo systemctl stop fprintd
# ... probe ...
sudo systemctl start fprintd
```

The sensor exposes one USB interface. Two processes opening it produce `Resource busy` or permission errors.

## First checks

```sh
lsusb | grep -i 27c6
systemctl status fprintd
journalctl -u fprintd -b --no-pager | tail -200
fprintd-list "$USER"
```

The fork's debug build logs `OTP image window` and `capture keypoints`. Arch does not add `G_MESSAGES_DEBUG=all` by default; create a local `fprintd` drop-in if you need those messages. See [02-linux-driver.md](02-linux-driver.md#debugging).

## Symptom table

| Symptom | Likely cause | Action |
| --- | --- | --- |
| `Resource busy` | `fprintd` or another probe has the device | Stop `fprintd`; close other probes |
| `Access denied` running a probe | Not root | Run with `sudo` |
| Sensor absent after hibernate | USB autosuspend/wake | Check the udev rule; power cycle |
| No match but no error | Finger placement, dry finger, window/calibration | Re-enroll twice; check `capture keypoints` |
| “Not matched” with no finger | Empty-platen keypoint outlier | Ensure the keypoint-gate patch is applied |
| `fprintd-list` shows no device | Wrong library/package or udev | Check `pacman -Q libfprint-goodix-538d`; `ldd`/restart |
| TLS handshake error | Sensor was provisioned by another OS | This repository covers Linux-only use; see the [README](../README.md) |

## Enrollment and matching

- Enroll twice. The first session is not enough for FPN calibration.
- Use the same finger but move it slightly between presses.
- If the driver rejects a sample as too similar, move the finger; do not press the same spot repeatedly.
- `fprintd-list` shows the finger label stored at enrollment. An old manual test may have enrolled `right-middle-finger`; that label is not set by this driver. Delete the print and re-enroll if you want a clean set.
- Check `capture keypoints` in the journal. Empty platen should be mostly 0; a genuine press should be well above 30.
- If a different unit matches poorly, check the `OTP image window` line. The offset is per-unit.

A single `verify-no-match` is not proof of a broken driver. Retry with a clean, dry, centered finger.

## Hibernate/resume

```sh
systemctl status goodix-538d-resume.service
journalctl -u goodix-538d-resume.service -b --no-pager
journalctl -u fprintd -b --no-pager | tail -100
```

The resume unit should only wait for the USB device and log its presence. If you see device writes, a reset, or firmware upload in the journal, an older local hook is still installed. Replace it with the read-only unit from `packaging/`.

If the sensor does not wake, check:

```sh
cat /sys/bus/usb/devices/*/power/control
```

The udev rule sets `power/control=on` and `autosuspend=-1` for `27c6:538d`. Reconnect the device or reboot after installing the rule.

## Package/driver not loaded

```sh
pacman -Q libfprint-goodix-538d
pacman -Ql libfprint-goodix-538d | grep goodixtls
systemctl restart fprintd
journalctl -u fprintd -b --no-pager | grep -i goodix
```

If `fprintd` was built against a different `libfprint`, it may load the distribution library instead of the fork. Ensure the fork package replaces `libfprint`, or set the loader path for testing. A missing `goodixtls` driver shows no `27c6:538d` device in `fprintd-list`.
