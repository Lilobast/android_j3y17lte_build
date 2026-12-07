#!/sbin/sh
# Root cause (TWRP kernel, exynos7570): at USB start the USB PLL clock is
# requested from the WLBT (Wi-Fi/BT) chip, whose firmware lives in
# /system/etc/wifi. TWRP has not mounted /system, so the clock driver retries
# for ~10 s, then hands the USB PLL to the AP ("USBPLL_CON1 assigned to AP").
# Until then the controller runs on a bad clock and the host fails to
# enumerate it (Windows: "USB device not recognized"). After the handover
# every new connection is clean, which is why a cable replug works.
#
# So: keep the pull-up off while the clock is bad, wait for the handover,
# then power-cycle the controller once (same kernel path as a replug).
S=/sys/class/android_usb/android0
N=/sys/class/usb_notify/usb_control/disable
log() { echo "usb_reconnect: $*" > /dev/kmsg; }

echo 0 > $S/enable

t=0
while [ $t -lt 30 ]; do
    dmesg | grep -q "USBPLL_CON1 assigned to AP" && break
    sleep 1
    t=$((t + 1))
done
log "USB PLL handover wait ${t}s"

echo 1 > $S/enable
i=0
while [ $i -lt 3 ]; do
    echo ON_ALL_BUS > $N
    sleep 1
    echo OFF > $N
    sleep 8
    if [ "$(cat $S/state)" = "CONFIGURED" ]; then
        log "configured after $((i + 1)) power cycle(s)"
        exit 0
    fi
    i=$((i + 1))
done
log "not configured (no host?)"
