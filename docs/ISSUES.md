# Issue tracker & experiment log

Statuses: `open` / `repro-needed` / `diagnosed` / `fixed` / `wontfix`.

Rules:
- Record every device experiment here (date, kernel variant, result, logs).
- One variable changed per test.
- `README.md` / `BUGFIX_LOG.md` claims are history, not proof.
- Old recollections are marked unverified until reproduced.

---

## ISS-001 — Bootloop around doze / deep sleep

- **Status**: open, needs reproduction (last seen months ago).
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
- **Evidence log**: none yet.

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
| (none yet) | | | | | | | |
