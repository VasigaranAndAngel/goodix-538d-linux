# How it works

## Hardware and transport

The `27c6:538d` is a Goodix `GM168SEC` fingerprint sensor. It exposes two firmware modes:

- APP: `GF5298_GM168SEC_APP_13016`, normal matching mode.
- IAP: `MILAN_GM168SEC_IAP_10007`, the bootloader used for firmware maintenance.

The host talks to the sensor over USB. After a short command exchange, the driver starts a TLS session over the USB bulk endpoints. The Linux side creates the TLS server context; the sensor is the TLS client. If the two sides do not agree on the session key, the handshake fails with errors such as `SSL_accept` or cipher failures.

The Linux driver reports the sensor as a 64 × 80 image. The raw frame is packed at 12 bits per pixel, four pixels in six bytes. The driver unpacks it, applies the image window, removes fixed-pattern noise (FPN), and passes the result to SIGFM for keypoint extraction and matching.

## Capture pipeline and the Linux-side fixes

### 1. The image window was shifted

The sensor stores four FDT calibration bytes in its OTP at offsets 33, 41, 42, and 43. The old Linux driver built the window from `OTP[26]` and `OTP[45]` minus 6/4, which read a window shifted by about six rows. The finger was partly outside the useful area, so SIGFM saw fewer reliable keypoints.

The patch derives the window from the four FDT bytes plus a per-unit offset and emits a debug line so another unit can be checked:

```
OTP image window: <four OTP bytes> -> <computed window> (+<offset>)
```

The offset is per-unit, not universal. Do not hard-code this unit's offset for a different sensor without checking the debug line.

### 2. The finger-presence gate accepted empty frames

The driver uses the number of SIGFM keypoints to decide whether a finger is on the platen. An empty platen almost always gives 0 keypoints, but the old gate was 5. One empty frame in the measured set produced 25 keypoints — enough to be treated as a finger, producing a “not matched” result when no finger was present.

### 3. Matching and enrollment

The fork already contains SIGFM matching and FPN calibration. Two details matter for reliability:

- One enrollment session is not enough. The driver needs at least two enrollment sessions to build a useful FPN calibration in `/var/lib/fprint/goodixtls53xd-fpn.bin`.
- The driver asks for 16 enrollment samples, and rejects a sample that is too similar to an earlier sample from the same enrollment (duplicate score threshold 5000). This improves coverage on a small sensor.

These enrollment settings are part of the upstream fork; the runtime changes in this repository are limited to the capture window, the finger-presence gate, the verify/identify retry policy, and verification pooling.

### 4. Verification used only one frame per touch

The verifier used to capture one frame, match it, and then wait for the finger to lift if it failed. A sweaty or slightly misplaced press could produce a weak first frame even when a usable frame was available a moment later. The verifier now tries up to three frames per finger-down attempt and lets the matcher see frames that are weaker than the enrollment gate. The SIGFM score threshold is unchanged, so this is not a blanket threshold reduction.

### 5. Verification counted the second-best template sample

SIGFM compares the probe against each of the 16 stored enrollment samples. The driver used the *second-highest* of those 16 scores, not the highest. That is a reasonable rule for identification, where one coincidental high score against a large gallery should not be enough to accept a wrong print.

For verification it was too strict. The user has already named the finger, so there is no gallery to confuse. A marginal press often correlates strongly with one stored sample but not with a second one, and the second-best score stayed below 24 even though the press was genuine. Verification now uses the best of the 16 samples; identification keeps the second-best rule. The SIGFM threshold remains 24.

Even with all fixes, this is a small sensor with a limited sensing area. A press can still fail if the finger is dry, far off-center, or moving. The retry and best-sample change give the matcher additional looks at the same touch, but they do not make the sensor infallible.

## Suspend and resume

An earlier local resume hook performed unnecessary device writes on every resume, which made the sensor appear to break after hibernation. The current hook is read-only:

1. Wait for the USB device to re-enumerate.
2. Log whether the sensor is present.
3. Exit.

It does not stop `fprintd`, reset the MCU, write device state, or reflash firmware. The `99-fingerprint-goodix.rules` udev rule keeps USB autosuspend disabled for this device so the wake sequence is reliable. See
[02-linux-driver.md](02-linux-driver.md).

## What the fix does not do

- It does not add a new kernel module. The sensor is USB and user-space (`libfprint`/`fprintd`), not a kernel input device.
- It does not flash firmware during normal use.
- It does not make the sensor equal to a good capacitive sensor. It removes specific sources of failure.
- It does not make the sensor suitable for high-security authentication. The keypoint gate is a capture heuristic, not anti-spoofing.
