# Issue tracker & experiment log

Statuses: `open` / `repro-needed` / `diagnosed` / `fixed` / `wontfix`.

Rules:
- Record every device experiment here (date, kernel variant, result, logs).
- One variable changed per test.
- `README.md` / `BUGFIX_LOG.md` claims are history, not proof.
- Old recollections are marked unverified until reproduced.

---

## ISS-001 — Bootloop around doze / deep sleep

- **Status**: trigger identified as the external SUSFS guard LKM per user report
  (2027-01-01); exact mechanism still open. Reproduced on KernelSU+SUSFS + Android
  17 GSI (2026-12-27) and on KernelSU-Next + SUSFS guard LKM (2026-12-27, see
  ISS-005). With `/data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh` removed
  and tested, the device never randomly rebooted (user report, 2027-01-01). The
  earlier 2026-12-27 LKM-disabled short check had also passed (277.77 s uptime,
  ~3m51s dozing, no reset).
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
  - **2026-12-27 later — KernelSU-Next-only + fixed SUSFS guard LKM**:
    the doze/silent-reset signature returned. Loader log recorded 129
    post-fs-data runs between 05:19 and 16:11 EET, with bursts of ~78-83 s boot
    cycles (e.g. 14:51:00–15:10:52: 16 boots). Dropbox `SYSTEM_LAST_KMSG`
    entries for these resets are 942 B with only the three early console lines
    and `Last boot reason: reboot` — no panic/shutdown trace, matching the
    earlier doze-reset signature. After disabling the LKM loader at 18:24 EET
    and rebooting, screen-off (`mWakefulness=Dozing` at 18:25:53) stayed up:
    uptime 110.54 s (18:26:57), 174.22 s (18:28:01), 277.77 s (18:29:44), no
    reset, `/sys/module/susfs_guard_lkm` absent. Full evidence:
    `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt` and
    `/home/erm/android/realme_note50/logs/reboot-20261227/`.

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
    matches, all from the checkout path `realme-note50-gki-susfs` (old repo
    name, later renamed to `hulk-gki`) embedded in source path strings; after
    stripping that path component the count is 0. CI verification passed with
    `CONFIG_KSU=y`, no `CONFIG_*SUSFS*`, and zero `susfs` strings.
  - Manager APK is the standard non-spoofed release for KernelSU-Next `v3.4.2`
    (version `33355`), SHA256
    `774a5511f7034a4930e881114e202319cbdc34c5aaaa5c7c6b6d2902364e4c58`;
    the APK v2 signing certificate SHA256 matches KernelSU-Next's expected
    Manager signature hash
    `79e590113c4c4c0c222978e413a5faa801666957b1212a328e46c00c69821bf7`.
  - No SUSFS tool/module zip is packaged in this artifact. The kernel was later
    used on device with the external SUSFS guard LKM (see ISS-005).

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

## ISS-005 — SUSFS guard LKM load → panic / reboot on Unisoc watchdog

- **Status**: MTE-tagged-pointer Oops **fix built and verified on device**
  (2026-12-28), but the external LKM is still the trigger of the silent resets:
  per user report (2027-01-01), pulling `10-load-susfs-guard-lkm.sh` out and
  testing left the device with no random reboots. The exact mechanism is open
  (the Dec 30 reset trace is Unisoc `sprd_wdf` feeder starvation after deep
  resume with no SUSFS Oops). On 2026-12-27 18:24 EET the LKM had been disabled
  after silent resets returned and a real LKM Oops was found; boot persistence
  of the old LKM was verified across reboot at 05:25:57 EET.
- **Environment**: KernelSU-Next-only ACK build (`52038639497`), KernelSU-Next
  `v3.4.2`/`ksud 3.4.2`, Realme Note 50 (RMX3834, Unisoc T612), stock release
  `5.15.178-android13-8-g0ff3dab2ed1b-ab36`.
- **Symptom (2026-12-27)**: loading the KernelSU-Next v3.4.2 embedded SUSFS
  guard LKM (`ksud susfs load`, old synchronous `susfs_guard_lkm`) rebooted the
  phone about 2 s after the module started loading.
- **Root cause**: Unisoc's built-in `native_hang_monitor` vendor module arms a
  2000 ms module-load watchdog and deliberately panics if `init_module` has not
  returned. `pstore-console-ramoops-0`:
  `Kernel panic - not syncing: susfs_guard_lkm.ko loads too long time, panic timeout = 2000 ms, loglevel = 1`;
  stack `ksu_lsm_hook+0x4c0/0xde4 [susfs_guard_lkm]` →
  `sus_path_init+0x150/0x3d0` → `init_module` → `do_init_module` ←
  `__arm64_sys_init_module` (PID 6540 `libksud.so`). `pstore-dmesg-ramoops-0`
  timeline: module init began at 244.787 s; resolving one symbol
  (`ksu_uid_should_umount`) took ~600 ms; each LSM hook install took
  ~150–200 ms because the synchronous init repeatedly walks
  `kallsyms_on_each_symbol`; panic at 246.794 s (~2.007 s after init start).
  This was a deliberate vendor panic, not corruption; pstore survived, the
  phone booted cleanly, and no module state persisted.
- **Upstream match**: `inforcqb/susfs4ksu-for-lkm` issue #218 reports the same
  panic on the same phone model (RMX3834, Unisoc T612). Branch
  `fix/218-async-init` (`3dd5db3`, containing `e1cdd68` "init: arm the layers
  after module_init returns") keeps only the answerable core in `module_init`,
  defers the remaining layers to a workqueue, and stashes commands that arrive
  before the worker finishes. The released `v2.4.0-r9` prebuilt does not
  include the async fix.
- **Fixed LKM tested**: artifact `susfs_guard_lkm.ko-android13-5.15`
  (artifact ID `15307928017`) from Actions run
  `https://github.com/inforcqb/susfs4ksu-for-lkm/actions/runs/46255693139`;
  downloaded zip SHA256
  `19f38072edc1481532497be8c5ea17125a70b8154924c8d2fb5276e07a9baf56`
  (matches the Actions digest); extracted `susfs_guard_lkm.ko` 9,519,912 B,
  SHA256
  `9df65a5d47ed42be231dc58e183eb8c4f9c4c41572c225c66426ed5a149db951`,
  vermagic `5.15.202-android13-5.15.202_r00-dirty SMP preempt mod_unload modversions aarch64`,
  description `SUSFS guard LKM (susfs_guard_lkm) v2.3.0-gki`. All 126 undefined
  symbols are present in the device's `/proc/kallsyms` (334,253 entries).
- **Device verification**:
  - Loaded with `/data/adb/ksud insmod /data/local/tmp/susfs_guard_lkm.ko` →
    `Loaded kernel module`, exit 0, no reboot.
  - dmesg timeline: `init v2.3.0-gki` at 647.721853; kallrecon layout v1 at
    647.864818; supercall armed via `sys_call_table` at 648.515292; module
    `loaded (init in progress)` at 648.518966 (~0.80 s after init start, well
    under the 2000 ms watchdog); `async init complete (all layers armed,
    staged commands replayed)` at 653.431839 (~5.71 s after init start). No
    panic/Oops/WARNING/error lines; uptime continued.
  - `ksud susfs support` → `Supported`; `susfs version` → `v2.3.0`;
    `susfs variant` → `GKI-LKM`; `susfs features` lists `SUSFS_LKM_MODULES`
    and the standard `CONFIG_KSU_SUSFS_*` set (SUS_PATH, SUS_MOUNT, SUS_KSTAT,
    SPOOF_UNAME, ENABLE_LOG, HIDE_KSU_SUSFS_SYMBOLS,
    SPOOF_CMDLINE_OR_BOOTCONFIG, OPEN_REDIRECT, SUS_MAP).
  - `/proc/susfs_*` control nodes exist and are relabeled
    `u:object_r:ksu_file:s0`; `/sys/module/susfs_guard_lkm` exists; the module
    is filtered out of `/proc/modules` by design.
  - KernelSU-Next v3.4.2 Manager compatibility (source inspection): it only
    calls `ksud susfs support/version/variant` and compares `Supported`; no
    SUSFS version/feature parsing.
- **Boot persistence (verified across reboot)**:
  - Fixed module installed at `/data/adb/susfs_guard_lkm-fix218.ko` (same
    SHA256); loader script
    `/data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh` runs before
    KernelSU's built-in `susfsd::load_if_autoload_enabled`, loads the fixed LKM
    with `ksud insmod`, and logs to `/data/adb/susfs_guard_lkm-load.log`.
  - Safety marker `/data/adb/susfs_guard_lkm.loading` is written before
    `insmod` and removed after `susfs support` confirms success; if a load ever
    crashes/hangs, the next boot removes the marker and skips loading once.
  - `ksud susfs autoload status` is `disabled`. If the Manager's Load SUSFS
    action is used after the loader has run, `ksud` detects the existing
    `v2.3.0` supercall and skips the embedded old LKM.
  - Script passes `busybox sh -n`; manual dry-run logged
    `SUSFS already supported; nothing to do`.
  - **Reboot verification (2026-12-27 05:25:57 EET)**: after reboot the loader
    ran at post-fs-data and loaded `/data/adb/susfs_guard_lkm-fix218.ko`
    (`Loaded kernel module`, `loaded: version=v2.3.0 variant=GKI-LKM`).
    `ksud susfs support` returned `Supported`; safety marker was absent;
    `ksud susfs autoload status` remained `disabled`. Uptime confirmed the
    reboot and the device stayed up without panic (checked again at ~584 s
    uptime).
  - Loader script copy kept in repo at `susfs-lkm/10-load-susfs-guard-lkm.sh`
    (SHA256 `09e4e9948f02ac95b9ac4bd2d1e629aa1dd31da4c8ac6c058bb353e9d30499ab`).
- **Later 2026-12-27 — silent resets returned, Oops confirmed, LKM disabled**:
  - Loader log `/data/adb/susfs_guard_lkm-load.log`: 129 post-fs-data runs
    from 05:19:04 to 16:11:02 EET (two with unset 1970 clock), including bursts
    of ~78-83 s boot cycles (11:35–11:53, 12:17–12:40, 12:52–13:04,
    13:21–14:38, 14:51–15:10).
  - Dropbox `SYSTEM_LAST_KMSG` for the abrupt resets: 942 B, three early
    console lines, `Last boot reason: reboot`; no panic or shutdown trace
    (same signature as the earlier doze reset).
  - Confirmed kernel Oops on the 05:25:57 boot at uptime 2262.43 s
    (`SYSTEM_LAST_KMSG@1798344802994.txt.gz`, logged 06:13:22 EET; reset
    ~06:03:39, next loader run 06:03:51):
    `Internal error: Oops: 000000009600000f [#1] PREEMPT SMP`, CPU 6 PID 10388
    `Comm: sh`, `pc : __memcpy+0x24/0x250`,
    `lr : sus_mount_keep_proc_write+0x104/0x14c [susfs_guard_lkm]`,
    call trace `proc_reg_write` → `vfs_write` → `ksys_write` →
    `__arm64_sys_write`, then `Kernel panic - not syncing: Oops: Fatal exception`;
    boot reason `kernel_panic,oops:_fatal_exception`.
  - **Root cause of the Oops**: `/proc/susfs_hide_mounts` (`sus_mount_keep_proc_write`)
    called `susfs_copyin()` from `fix/218-async-init` commit `e1cdd68`
    (`kernel/susfs_stash.c`), which uses raw
    `if ((unsigned long)src < TASK_SIZE) copy_from_user(...) else memcpy(...)`.
    The `sh` write buffer was an MTE-tagged user pointer
    `0xb4000078a5e58408` (tag byte 0xb4; untagged `0x0078a5e58408` = 482.59 GiB).
    With `CONFIG_ARM64_VA_BITS=39`, `TASK_SIZE=0x8000000000` (512 GiB), and the
    raw tagged value is above it, so the helper took the direct `memcpy()`
    branch. PAN was enabled (`pstate=0x20400005`), so the EL1 read of the EL0
    address raised ESR `0x9600000f` (data abort current EL, read, permission
    fault level 3) in `__memcpy`. The other e1cdd68 call sites changed from
    `copy_from_user()` to `susfs_copyin()` (kstat/statx, other `/proc/susfs_*`,
    supercalls) share the same tagged-pointer hazard. Upstream `main` uses
    direct `copy_from_user()` and lacks this stash helper, but also still loads
    all layers synchronously (no #218 watchdog fix). Details in
    `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt` §2b–2c
    (including module disassembly/addr2line confirmation that LR +0x104 is
    the inlined `bl __memcpy` at `susfs_stash.c:99`).
  - Toggled SUSFS off without flashing: moved
    `/data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh` to
    `/data/adb/susfs-guard-lkm.disabled/10-load-susfs-guard-lkm.sh` (chmod 644),
    kept `/data/adb/susfs_guard_lkm-fix218.ko`, `ksud susfs autoload status`
    disabled. Rebooted via `adb reboot` at 18:24:57 EET (online 18:25:26).
  - Post-toggle verification: `/data/adb/post-fs-data.d` empty; loader log
    count still 129; `/sys/module/susfs_guard_lkm` absent;
    `ksud susfs support/version/variant` all report
    `SUSFS operation not supported, please enable it in kernel`; `su` works
    (`uid=0 context=u:r:ksu:s0`); kernel banner stock/unchanged.
  - Screen-off/doze check with SUSFS off (`stay_on_while_plugged_in` 15→0,
    keyevent 223 sleep at 18:25:53): `mWakefulness=Dozing`; uptime 110.54 s
    (18:26:57), 174.22 s (18:28:01), 277.77 s (18:29:44), no reset, SUSFS absent.
  - Raw logs archived at `/home/erm/android/realme_note50/logs/reboot-20261227/`;
    excerpt: `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt`.
- **2026-12-28 — MTE-tagged-pointer fix built and tested on device**:
  - Forked upstream to `erm47/susfs4ksu-for-lkm`; branch
    `fix/218-async-init-mte` commit `6762127d7913ede137f69c422d8e178406f219cf`
    ("stash: untag user pointers in susfs_copyin (fix MTE/PAN Oops)").
    `susfs_copyin()` now computes
    `uaddr = (unsigned long)untagged_addr(src)` and compares `uaddr < TASK_SIZE`;
    tagged user pointers are untagged before `copy_from_user()`, while kernel
    pointers stay sign-extended above `TASK_SIZE` and keep the `memcpy()` replay
    path.
  - Build: fork Actions run
    [`52253591705`](https://github.com/erm47/susfs4ksu-for-lkm/actions/runs/52253591705)
    completed success; artifact `susfs_guard_lkm.ko-android13-5.15` ID
    `18033560806`; zip SHA256
    `a44596a3cc88fa73f4d8efe65ce098cab4bbb904eed628e7d1ca45d3bd5446c7`;
    module 9,539,016 B SHA256
    `e07305711cacc8306a2f124ea5940b390030a5201113f30840392b02caff02f7`.
  - Binary check: `sus_mount_keep_proc_write` (`0x18864`) now does
    `and x22, x20, x11, asr #8` (`untagged_addr(buf)`) before
    `cmp x22, x8; b.hs` to the `memcpy()` branch, and passes the untagged `x22`
    to `copy_from_user`; out-of-line `susfs_copyin` (`0x21aa4`) has the same
    untag at `0x21ae4`. `llvm-addr2line` maps it to `sign_extend64` in
    `susfs_stash.c:103/105`.
  - Deterministic test (`susfs-lkm/tests/mte_write.s`, built freestanding,
    deployed as `/data/adb/mte_write2`): enables
    `PR_SET_TAGGED_ADDR_CTRL` tagged-address ABI, forces top byte `0xb4` on the
    write buffer pointer (same tag as the Oops), writes 23 bytes.
    `/proc/susfs_hide_mounts` add/del returned 23 and changed/restored the
    prefix list; `/proc/susfs_enable_log` and `/proc/susfs_avc_spoof` 1-byte
    copies returned 23; invalid 23-byte writes to hide_mounts/path/kstat/
    open_redirect/map/hide_modules returned EINVAL (22) and opath EIO (5);
    dmesg Oops/panic count 0.
  - Loader re-enabled with `susfs_guard_lkm-mte.ko` (script SHA256
    `64fb8d32a161b05f39b78497af459fd53f6ecc260d148e4b4bbf37eeac65299a`,
    `ksud susfs autoload` still disabled). Reboot at 10:12:29 EET (this happened
    before the user asked to be notified before rebooting the test device;
    no further reboot without notice): loader log shows the new module SHA
    loaded, `Supported / v2.3.0 / GKI-LKM`. Post-boot tagged writes passed
    again at 10:23 EET; doze (`input keyevent 223`, `stay_on_while_plugged_in`
    0) steady at uptime 675–706 s and again at 837 s (10:26:19 EET), no Oops,
    no reset. 40-minute uptime/doze monitor started; long observation ongoing.
  - Evidence: `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt` §5;
    module notes: `susfs-lkm/README.md`.
- **User confirmation (2027-01-01)**: after pulling
  `10-load-susfs-guard-lkm.sh` out and testing, the device never randomly
  rebooted. This attributes the silent resets to the external SUSFS LKM in this
  setup (custom kernel config and custom `vendor_boot` alone did not reproduce
  them). Mechanism remains unknown: the Dec 30 deep-suspend trace stops
  `hang_debug/1..7` feeding while CPU 0 continues, then `sprd_wdt_fiq` resets,
  with no SUSFS Oops or stack.
- **Not yet tested**: long doze/reset observation with the patched LKM (the
  user's LKM-removed test passed; long-doze with the patched LKM still failed
  per the silent resets above); SUSFS rules/module layer (no rules loaded);
  in-kernel SUSFS on this device.
- **Evidence excerpt**: `docs/evidence/2026-12-27-iss-005-susfs-lkm.txt`.

---

## Experiment log

| Date | Kernel variant | Change / test | Doze | Launcher | Gemini | Bank/AI detector | Notes |
|------|----------------|---------------|------|----------|--------|------------------|-------|
| 2026-12-27 | KernelSU 4.2.1-r2 + SUSFS CI build (`boot_b`, not vanilla) | Android 17 GSI, screen off → DOZING | **reset** (~45 ms after DOZING, 2+ silent resets) | untested | untested | untested | `logs/doze-reboot-20261227/`; vanilla image was not flashed |
| 2026-12-27 | Vanilla ACK build (52000001511) | Android 17 GSI, flashed by user | **pass** (user report: no reboot entering doze) | - | - | - | kernel_size 41,941,504; SHA256 `a27a1fc6…`; cleared V1 baseline |
| 2026-12-27 | KernelSU-Next-only ACK build (52038639497) | Built & artifact checked; later used on device | not tested (long doze untested) | - | - | - | `boot-kernelsu-next.img` 42,147,840 B; SHA256 `00cbe946…`; `CONFIG_KSU=y`, zero SUSFS config/strings; matching standard Manager APK; running on device with external SUSFS LKM (see ISS-005) |
| 2026-12-27 | KernelSU-Next-only (52038639497) + embedded KernelSU-Next v3.4.2 SUSFS LKM | `ksud susfs load` on device | - | - | - | - | **panic/reboot** at ~2.0 s from Unisoc `native_hang_monitor` 2000 ms module-load watchdog; pstore captured; device rebooted cleanly, no persistent change; see ISS-005 |
| 2026-12-27 | KernelSU-Next-only (52038639497) + fixed SUSFS LKM (`inforcqb` fix/218-async-init artifact 15307928017) | `ksud insmod` on device | not tested | - | - | - | loaded OK; `init` returned in ~0.8 s, async complete at +5.71 s; `SUSFS v2.3.0 / GKI-LKM / Supported`, standard features; `.ko` SHA256 `9df65a5d…`; boot loader script installed; see ISS-005 |
| 2026-12-27 | KernelSU-Next-only (52038639497) + fixed SUSFS LKM + `post-fs-data.d` loader | Device reboot; boot-time load verified | not tested (long doze untested) | untested | untested | untested | loader loaded fixed LKM at 05:25:57 EET; `ksud susfs support` = Supported; `v2.3.0 / GKI-LKM`; safety marker absent; `autoload` disabled; release `android13-5.15.178_r00-KernelSU-Next` published with LKM + loader; see ISS-005 |
| 2026-12-27 | KernelSU-Next-only (52038639497) + fixed SUSFS LKM + loader, later use | 129 loader boots 05:19–16:11; bursts of ~80 s boot cycles; Oops in `sus_mount_keep_proc_write` | **fail** (abrupt "reboot" resets; 942 B last-kmsg, no panic) | untested | untested | untested | Oops at 2262.43 s uptime on 05:25:57 boot: `pc __memcpy`, `lr sus_mount_keep_proc_write+0x104/0x14c [susfs_guard_lkm]`, panic `Oops: Fatal exception`; evidence `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt` |
| 2026-12-27 | KernelSU-Next-only (52038639497), SUSFS LKM **disabled** (loader moved to `/data/adb/susfs-guard-lkm.disabled/`) | Rebooted 18:24:57; screen off & dozing 18:25:53 | **pass (short)**: 277.77 s uptime, ~3m51s dozing, no reset | untested | untested | untested | `/sys/module/susfs_guard_lkm` absent; `ksud susfs support` = not supported; root works; long doze still pending; `stay_on_while_plugged_in` temporarily 0 |
| 2026-12-28 | KernelSU-Next-only (52038639497) + patched `susfs_guard_lkm-mte.ko` (erm47 fork `fix/218-async-init-mte`, run 52253591705) + loader | Loaded live 10:10:47; tagged-pointer write test; boot loader enabled; reboot 10:12:29 | **pass (so far)**: dozing at uptime 675–781 s and 837 s (10:26 EET), no Oops, no reset | untested | untested | untested | Tagged writes (0xb4 top byte) to hide_mounts/enable_log/avc_spoof return 23; invalid commands EINVAL/EIO; no Oops; long doze/reset observation running |
| 2027-01-01 | KernelSU-Next-only (52038639497), LKM loader removed (`10-load-susfs-guard-lkm.sh` pulled out) | User tested with LKM disabled | **pass (user report)**: device never randomly rebooted | - | - | - | Attributes random reboots to the external SUSFS LKM in this setup; Dec 30 trace shows `sprd_wdf` feeder starvation after deep resume, no SUSFS Oops; mechanism open |
