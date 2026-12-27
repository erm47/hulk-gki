# Testing protocol — device experiments

## Golden rules

- **Never flash without explicit user approval.**
- **One variable per test** (kernel layer). Record the result in
  `docs/ISSUES.md` immediately after.
- There is **no `fastboot boot`** on this bootloader. Every test is a flash.
- Always have the stock `boot_a` path ready for recovery:
  `"/mnt/core_jade/android_snapshot/realme note 50 backup (A15) (ERM phone)/boot_a"`
- Only fastbootd is supported: `adb reboot fastboot`, **not**
  `adb reboot bootloader`. Do not flash `vbmeta` (unlock exploit handles AVB).
- `/mnt/core_jade` is fragile: don't run heavy I/O during device work.

## Flash procedure

```bash
adb devices
adb reboot fastboot
fastboot devices
fastboot flash boot /path/to/boot-<variant>.img
fastboot reboot
```

## Recovery from a bootloop / no-boot

1. If the device still reaches Android/adb, capture logs first (below).
2. Force into fastbootd (button combo / `adb reboot fastboot` if available).
   Record the working button combo here once confirmed: `TBD`.
3. Reflash stock kernel and reboot:

```bash
fastboot flash boot "/mnt/core_jade/android_snapshot/realme note 50 backup (A15) (ERM phone)/boot_a"
fastboot reboot
```

If fastbootd is unreachable, use the Unisoc download/flasher flow in
`/mnt/core_jade/android_snapshot/flasher/` (ask the user first).

## Logs to capture

- While booted (debuggable/root adb):
  - `adb shell dmesg > dmesg.txt`
  - `adb logcat -b all -d > logcat.txt`
  - `adb shell cat /proc/uptime`
  - `adb shell ls -la /sys/fs/pstore` (copy files if present)
  - `adb shell getprop | sort > getprop.txt`
- After a crash/reboot: `/sys/fs/pstore/*` (ramoops — dump before another
  reset if possible), `uboot_log` partition
  (`dd if=/dev/block/by-name/uboot_log of=/sdcard/uboot_log.bin` — 16 MiB).
- When a user app crashes or misbehaves:
  - `adb logcat -b crash -d`
  - `adb logcat -d | grep -E 'FATAL EXCEPTION|AndroidRuntime'`
- Keep evidence under `docs/evidence/` (small text files only; don't commit
  multi-MB dumps).

## Test matrix

Layers (in order; do not skip):

| Variant | What it is |
|---------|-----------|
| V0 | Stock kernel prebuilt (reference) |
| V1 | Vanilla ACK kernel (`root_flavor=Vanilla`, no KSU, no SUSFS) → `boot-vanilla.img` |
| V2 | V1 with config deltas aligned to stock (e.g. LTO) |
| V3 | V2 + KernelSU-Next only (no in-kernel SUSFS) — current release kernel |
| V3-LKM | V3 + external SUSFS guard LKM (fixed async-init LKM + post-fs-data loader) — current release SUSFS path |
| V4 | Legacy: V3 + in-kernel SUSFS kernel patches (unstable; not the current path) |
| V5 | Legacy: V4 + SUSFS module/rules; current path uses LKM + rules (not yet tested) |

Checks per variant:

- [ ] Boots to home screen; `uname -r` matches stock vermagic
- [ ] Doze test passes (below)
- [ ] Stock launcher stable for 10+ min (no crash-loop)
- [ ] Gemini app opens and shows its buttons
- [ ] Banking app behavior recorded (message, if any)
- [ ] AI app / adb-based detector behavior recorded

Record each run in the experiment-log table in `docs/ISSUES.md`.

## Doze / deep-sleep test

1. Note start: `adb shell cat /proc/uptime` (record first number).
2. Unplug charger, turn screen off (`adb shell input keyevent 26`), optionally
   force idle: `adb shell dumpsys deviceidle force-idle`.
3. Wait 10–20 minutes without touching the device.
4. Check: `adb shell cat /proc/uptime` (must be ≥ start + wait, i.e. no reboot),
   `adb shell dmesg | tail -50`, look for resume errors, check `/sys/fs/pstore`.
5. If the device rebooted by itself, note the symptom (bootloop vs single
   reboot) and capture `uboot_log` + `pstore` right away.

## Launcher crash-loop reproduction (ISS-002)

1. After flashing V4/V5, stay on the home screen / launch the launcher.
2. Capture `adb logcat -b crash -d` and full logcat.
3. Note which SUSFS layer was present; narrow to the exact rule if V5.

## Root-detection / detector checks (ISS-004)

- Open the banking app and record exact screen/message (and app version).
- Run the AI app check over adb (non-root) and record the check/result.
- Optionally run Play Integrity checker, Momo, etc. for a comparable signal.
- Logcat around the detection attempt; record in `docs/ROOT_HIDING.md`
  checklist table.

## Submission checklist for each experiment

- [ ] Variant + exact build link/run ID
- [ ] Checks above filled
- [ ] Logs saved (or noted as unavailable)
- [ ] `docs/ISSUES.md` updated (experiment log row + relevant issue)
