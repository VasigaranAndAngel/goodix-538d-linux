#!/bin/bash
# /usr/local/lib/goodix-538d/goodix-538d-resume.sh
#
# Read-only post-resume presence check for the Goodix 27c6:538d.
#
# This does not stop or restart fprintd, reset the MCU, write device state, or
# reflash firmware. It only waits for the USB device to re-enumerate and logs
# whether it came back.
#
# Invoked by goodix-538d-resume.service after resume.
# Override the log path for testing: GOODIX_RESUME_LOG=/tmp/x.log ./this
set -u

LOG=${GOODIX_RESUME_LOG:-/var/log/goodix-538d-resume.log}

# Keep the log bounded.
if [ -f "$LOG" ] && [ "$(stat -c%s "$LOG" 2>/dev/null || echo 0)" -gt 1048576 ]; then
    mv -f "$LOG" "$LOG.1"
fi

exec >>"$LOG" 2>&1
echo "=== $(date -Is) goodix-538d resume (read-only) ==="

# Wait for the sensor to re-enumerate during resume (max 20s).
for _ in $(seq 1 40); do
    lsusb -d 27c6:538d >/dev/null 2>&1 && break
    sleep 0.5
done

if lsusb -d 27c6:538d >/dev/null 2>&1; then
    echo "sensor present: $(lsusb -d 27c6:538d)"
else
    echo "sensor NOT present after 20s"
fi

echo "=== exit 0 ==="
exit 0
