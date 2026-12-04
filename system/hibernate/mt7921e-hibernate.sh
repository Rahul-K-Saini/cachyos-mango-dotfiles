#!/bin/sh
# Unload MediaTek mt7921e before S4 hibernation to avoid pci_pm_restore -110 timeout on resume.
ACTION="${SYSTEMD_SLEEP_ACTION:-$2}"
case "$1/$ACTION" in
    pre/hibernate|pre/hybrid-sleep)
        /usr/bin/modprobe -r mt7921e 2>/dev/null || true
        ;;
    post/hibernate|post/hybrid-sleep|post/suspend-after-failed-hibernate)
        /usr/bin/modprobe mt7921e 2>/dev/null || true
        ;;
esac
