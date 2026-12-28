#!/system/bin/sh
# Load the SUSFS guard LKM with async init (inforcqb fix/218-async-init)
# plus the susfs_copyin() MTE-tagged-pointer fix (erm47 fork
# fix/218-async-init-mte, Actions run 52253591705) on the KernelSU-Next-only
# kernel.
#
# Why here: common post-fs-data.d scripts run before KernelSU's built-in
# susfsd autoload. Once the fixed LKM is loaded, `ksud susfs load` sees the
# v2.3.0 supercall already present and skips the embedded v3.4.2 LKM whose
# synchronous init exceeds the Unisoc native_hang_monitor 2000 ms limit.
#
# Safety: the marker is written before insmod and cleared on success. If the
# load ever panics or hangs, the marker survives and the next boot skips one
# attempt, so the device cannot enter a boot loop.

KSUD=/data/adb/ksud
LKM=/data/adb/susfs_guard_lkm-mte.ko
LOG=/data/adb/susfs_guard_lkm-load.log
MARK=/data/adb/susfs_guard_lkm.loading

exec >>"$LOG" 2>&1
echo "=== $(date) post-fs-data: SUSFS guard LKM loader ==="

if [ -f "$MARK" ]; then
    echo "marker from previous boot found: previous load did not complete; removing marker and skipping this boot"
    rm -f "$MARK"
    exit 0
fi

if [ -d /sys/module/susfs_guard_lkm ] || "$KSUD" susfs support 2>/dev/null | grep -q '^Supported$'; then
    echo "SUSFS already supported; nothing to do"
    exit 0
fi

if [ ! -f "$LKM" ]; then
    echo "missing $LKM; skipping"
    exit 0
fi

echo "loading $LKM ($(wc -c < "$LKM") bytes, sha256 $(sha256sum "$LKM" | cut -d' ' -f1))"
date '+%Y-%m-%d %H:%M:%S' > "$MARK"
if "$KSUD" insmod "$LKM"; then
    if "$KSUD" susfs support 2>/dev/null | grep -q '^Supported$'; then
        rm -f "$MARK"
        echo "loaded: version=$("$KSUD" susfs version 2>/dev/null) variant=$("$KSUD" susfs variant 2>/dev/null)"
    else
        echo "insmod returned success but SUSFS support query failed; keeping marker so the next boot does not retry blindly"
    fi
else
    echo "insmod failed; removing marker"
    rm -f "$MARK"
fi
exit 0
