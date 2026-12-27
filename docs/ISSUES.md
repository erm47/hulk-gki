# Issue tracker & experiment log

Statuses: `open` / `repro-needed` / `diagnosed` / `fixed` / `wontfix`.

Rules:
- Record every device experiment here (date, kernel variant, result, logs).
- One variable changed per test.
- `README.md` / `BUGFIX_LOG.md` claims are history, not proof.
- Old recollections are marked unverified until reproduced.

---

## ISS-001 — Bootloop around doze / deep sleep

- **Status**: open; reproduces on KernelSU+SUSFS + Android 17 GSI; vanilla ACK
  build passed doze per user report; next test is KernelSU-Next-only.
- **Reported**: phone bootlooped when entering doze mode; user is not sure it
  was really doze-specific. Environment (stock ROM vs GSI, which kernel build)
  was not recorded.
- **Prior attempts**: `BUGFIX_LOG.md` "Doze Mode & Deep Sleep Reboot Fix" added
  `CONFIG_ARCH_SPRD`, PSCI CPUIDLE domain options, `CONFIG_SUSPEND_SKIP_SYNC`,
  permissive `magisk`/`su` SELinux domains, and replaced `BUG()` in
  `selinux_hide.c`. The config options are already `=y` in stock
  `config/stock_defconfig`, so no causal proof exists; the SELinux domain /
  `BUG()` changes are unrelated to suspend.
- **Hypotheses (unranked)**:
  1. Kernel config drift from stock (CI builds `gki_defconfig` + injected
     options, `LTO=thin` vs stock `CONFIG_LTO_CLANG_FULL=y`) breaks
     suspend/resume when Unisoc vendor modules are loaded.
  2. Kernel-side KSU/SUSFS/SELinux hooks misbehave during suspend/resume.
  3. Genuine suspend/PM driver mismatch (missing PM options vs stock).
- **Next steps**:
  1. Build the vanilla ACK kernel via the workflow's `root_flavor=Vanilla`
     path (see `docs/BUILD.md`).
  2. Diff the built `kernel.config` against `config/stock_defconfig`; resolve
     meaningful deltas.
  3. Test per `docs/TESTING.md` (screen off 10+ min, force-idle, uptime check,
     pstore/dmesg capture after).
- **Evidence log (2026-12-27, logs in `logs/doze-reboot-20261227/`)**:
  - Device was running Android 17 GSI (`tdgsi_arm64_ab` CP2A.260605.016) on slot `_b`
    with a CI-built KernelSU 4.2.1-r2 + SUSFS kernel (`boot_b`, kernel_size 42,143,232;
    dmesg contains `KernelSU: susfs:`); `boot_a` is stock (payload hash matches stock
    prebuilt). The vanilla image (kernel_size 41,941,504, SHA256 `a27a1fc6…`) was on
    neither slot, so this was **not** a vanilla-kernel test.
  - Doze reset reproduced on that rooted kernel: kernel boot ~23:22:18; 23:23:00.607
    `PowerManagerService: Going to sleep`; 23:23:00.789 keyguard transition to DOZING
    finished; last kernel log 23:23:00.834; logs stop abruptly (~45 ms after DOZING)
    with no panic/suspend/shutdown line; next boot log 23:23:41.771, `SYSTEM_BOOT`
    23:24:32. `SYSTEM_LAST_KMSG` only 942 B (349 B console), `Last boot reason: reboot`
    (clean reboots show `reboot,` plus `reboot: Restarting system`).
  - Previous boot (from 22:55:48) ended the same way (~23:22:10, no clean shutdown
    message); the 23:22 boot never reached boot completion before resetting at doze.
  - Current boot stays awake on USB (`mStayOn=true`, `stay_on_while_plugged_in=15`, battery
    9% and discharging at -51 mA), so doze cannot be triggered while tethered as-is.
  - `boot_b` backup saved at `logs/doze-reboot-20261227/boot_b-current-ksu.img`
    (SHA256 `556793087ca3a0230dfc95d1c24f634738ad7fae5cb41459659f4b4d0185e6eb`).
  - Outcome at that point: ISS-001 reproduced on KernelSU+SUSFS + GSI; a real
    vanilla-kernel run was still needed (flash `boot-vanilla.img`, verify no
    `KernelSU` in dmesg and config.gz shows `LTO_CLANG_THIN` /
    `TRIM_UNUSED_KSYMS` before testing).
  - **User report (2026-12-27)**: after flashing the vanilla ACK build
    (`boot-vanilla.img`, run `52000001511`), the phone no longer rebooted when
    entering doze. This clears the vanilla baseline for doze (V1); no uptime or
    log capture was attached to this report. Next layer to test is
    KernelSU-Next-only (V3).

- **KernelSU-Next-only build evidence (run `52038639497`, commit `be7ab80`,
  GitHub Actions completed success)**:
  - Artifact `Realme-Note-50-GKI2.0-android13-5.15.178_r00-KernelSU-Next`
    (artifact ID `17947937876`) contains `boot-kernelsu-next.img`,
    `KernelSU_Next_v3.4.2_33355-release.apk`, `kernel.config`, and checksums.
  - `boot-kernelsu-next.img`: 42,147,840 B; header v4, kernel only
    (kernel_size 42,142,208; ramdisk 0); SHA256
    `00cbe946b25d5e8e6994fda49f45530736759c8e5f0bbbaacfcd021be4672eb6`.
  - Banner/vermagic match stock/vanilla:
    `Linux version 5.15.178-android13-8-g0ff3dab2ed1b-ab36` … `#1 SMP PREEMPT Thu Mar 12 04:26:13 UTC 2026`;
    vermagic `5.15.178-android13-8-g0ff3dab2ed1b-ab36 SMP preempt mod_unload modversions aarch64`.
  - `kernel.config`: `CONFIG_KSU=y`; zero `CONFIG_*SUSFS*` entries; differs from
    vanilla config only by the 8-line KernelSU block. SHA256
    `cf9891f30151115f185dbb30498e3dda6084a8959f7e5c50db10491f653393c5`.
  - Image has no real SUSFS content: raw `strings | grep -i susfs` = 1,197
    matches, all from the checkout path `realme-note50-gki-susfs` embedded in
    source path strings; after stripping that path component the count is 0.
    CI verification passed with `CONFIG_KSU=y`, no `CONFIG_*SUSFS*`, and zero
    `susfs` strings.
  - Manager APK is the standard non-spoofed release for KernelSU-Next `v3.4.2`
    (version `33355`), SHA256
    `774a5511f7034a4930e881114e202319cbdc34c5aaaa5c7c6b6d2902364e4c58`;
    the APK v2 signing certificate SHA256 matches KernelSU-Next's expected
    Manager signature hash
    `79e590113c4c4c0c222978e413a5faa801666957b1212a328e46c00c69821bf7`.
  - No SUSFS tool/module zip is packaged in this artifact. Not flashed yet.

---

## ISS-002 — SUSFS on stock ROM → launcher crash-loop

- **Status**: open, needs reproduction.
- **Reported**: on stock ROM, SUSFS caused the app launcher to get stuck in a
  crash-loop. Reproduced on an unspecified older kernel build (months ago).
- **Suspects**:
  1. `susfs4ksu-module.zip` runtime rules in `post-fs-data.sh` / `service.sh`
     (`add_sus_path`, `add_sus_path_loop`, `resetprop` props, bootconfig spoof,
     AVC log spoofing, uname spoof).
  2. SUSFS kernel hooks (`SUS_MOUNT`, `OPEN_REDIRECT`, `SUS_PATH`, `SUS_MAP`,
     `SUS_KSTAT`) interfering with launcher/AppZygote/overlay mounts.
  3. Extra workflow hacks beyond upstream SUSFS: `magisk`/`su` permissive
     SELinux domains (`rules.c`), `selinux_hide`, `mount_hide` patch,
     `/proc/cmdline` spoof, `kheaders` strip, banner spoof.
- **Next steps**:
  1. Bisect with `docs/TESTING.md` layering: vanilla → KSU-Next only → SUSFS
     kernel patches only → SUSFS module/rules one at a time.
  2. When it reproduces, capture `adb logcat -b crash -d`, full `logcat`,
     `dmesg`, and `pstore` if rebooted.
  3. Record which exact layer/rule triggers it before changing anything.
- **Evidence log**: none yet.

---

## ISS-003 — Gemini app missing some buttons

- **Status**: open; may not be kernel-related.
- **Reported**: Gemini app did not display some buttons; the same behavior also
  happens with a broken microG build of Gemini. Environment (stock ROM vs GSI)
  not recorded (tests months ago).
- **Notes**: the microG reproduction suggests something outside the kernel
  (Play Services / Play Integrity / app gating / GSI environment) may be
  involved. Needs a control test on the stock kernel.
- **Next steps**:
  1. On stock ROM + stock kernel, check whether buttons appear (control).
  2. Compare vanilla → KSU-Next → SUSFS layer results.
  3. Capture logcat around Gemini launch if it reproduces.
- **Evidence log**: none yet.

---

## ISS-004 — Root still detectable (banking apps; AI apps via adb)

- **Status**: open.
- **Reported**: root was still easily detectable even with SUSFS:
  - Banking apps.
  - AI apps ("AI models") when probed with adb (no root) access.
  - Exact app names/versions, ROM (stock vs GSI), and displayed messages were
    not recorded.
- **Hypotheses (unranked)**:
  1. Incomplete hiding coverage — see inventory/gaps in `docs/ROOT_HIDING.md`.
  2. Workflow still injects `magisk`/`su` permissive SELinux domains into the
     kernel policy (contradicts `BUGFIX_LOG.md` audit #3); policy-based
     detectors can flag `DirtySepolicy`.
  3. Detector is not "root" per se (e.g. Play Integrity verdict, unlocked
     bootloader via other channels, adb/developer settings, SELinux policy
     reads).
  4. `adb` (non-root shell) probing: app checks adb-related props/state or
     runs shell probes — need the exact check.
- **Next steps**:
  1. Fill the detector checklist in `docs/ROOT_HIDING.md` with the actual apps
     and messages.
  2. Establish a baseline: what do the same detectors report on stock kernel
     and on KSU-Next-only?
  3. Fix only verified gaps, one at a time.
- **Evidence log**: none yet.

---

## Experiment log

| Date | Kernel variant | Change / test | Doze | Launcher | Gemini | Bank/AI detector | Notes |
|------|----------------|---------------|------|----------|--------|------------------|-------|
| 2026-12-27 | KernelSU 4.2.1-r2 + SUSFS CI build (`boot_b`, not vanilla) | Android 17 GSI, screen off → DOZING | **reset** (~45 ms after DOZING, 2+ silent resets) | untested | untested | untested | `logs/doze-reboot-20261227/`; vanilla image was not flashed |
| 2026-12-27 | Vanilla ACK build (52000001511) | Android 17 GSI, flashed by user | **pass** (user report: no reboot entering doze) | - | - | - | kernel_size 41,941,504; SHA256 `a27a1fc6…`; cleared V1 baseline |
| 2026-12-27 | KernelSU-Next-only ACK build (52038639497) | Built & artifact checked | not tested | - | - | - | `boot-kernelsu-next.img` 42,147,840 B; SHA256 `00cbe946…`; `CONFIG_KSU=y`, zero SUSFS config/strings; matching standard Manager APK; not flashed yet |
