# Root hiding — inventory, gaps, detector checklist

Principle: **measure first, patch only verified gaps, document each change.**
Over-hiding has already broken stock-ROM behavior (ISS-002).

## Current approach — KernelSU-Next + external SUSFS guard LKM

The current release (`android13-5.15.178_r00-KernelSU-Next`) is KernelSU-Next-only.
In-kernel SUSFS support was stripped out because it had unresolved stability issues; the external
SUSFS guard LKM is the separate runtime implementation.

- **Kernel**: `CONFIG_KSU=y`; no in-kernel SUSFS patches, config symbols,
  strings, stock-config spoof, kheaders sanitization, cmdline patch, or dual
  Enforcing/Permissive images.
- **SUSFS runtime**: `susfs_guard_lkm` (`v2.3.0`, variant `GKI-LKM`) loaded at
  `post-fs-data` by `/data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh`
  (fixed async-init LKM; boot persistence verified across reboot 2026-12-27).
- **KernelSU-Next Manager**: standard (non-spoofed) `v3.4.2` Manager APK.
- **Feature set reported by `ksud susfs features`**:
  - `SUSFS_LKM_MODULES`
  - `CONFIG_KSU_SUSFS_SUS_PATH`
  - `CONFIG_KSU_SUSFS_SUS_MOUNT`
  - `CONFIG_KSU_SUSFS_SUS_KSTAT`
  - `CONFIG_KSU_SUSFS_SPOOF_UNAME`
  - `CONFIG_KSU_SUSFS_ENABLE_LOG`
  - `CONFIG_KSU_SUSFS_HIDE_KSU_SUSFS_SYMBOLS`
  - `CONFIG_KSU_SUSFS_SPOOF_CMDLINE_OR_BOOTCONFIG`
  - `CONFIG_KSU_SUSFS_OPEN_REDIRECT`
  - `CONFIG_KSU_SUSFS_SUS_MAP`
- **Runtime nodes**: `/proc/susfs_*` control nodes exist and are labeled
  `u:object_r:ksu_file:s0`; `/sys/module/susfs_guard_lkm` exists; the module is
  hidden from `/proc/modules` by design.
- **Not configured yet**:
  - No SUSFS rules/module zip is installed or loaded.
  - Feature availability is verified, but rule-driven hiding (sus paths/maps,
    `cmdline`/`bootconfig` spoof values, kstat/uname spoofs, AVC log spoofing,
    log level) is not enabled/measured yet.
- **Not present in the current kernel build** (legacy features):
  - `/proc/config.gz` is the real built config; kheaders are not sanitized.
  - No in-kernel `/proc/cmdline` spoof or Enforcing/Permissive dual-tag patch.
  - No SukiSU `mount_hide`/`selinux_hide` patches or `magisk`/`su` SELinux
    domain injection.

## Historical build notes (SukiSU-Ultra + in-kernel SUSFS builds)

From the older `README.md` / `BUGFIX_LOG.md` / SUSFS workflow (history, not
current release claims):

- **SUSFS kernel features enabled in legacy builds**: `SUS_PATH`, `SUS_MOUNT`,
  `SUS_KSTAT`, `SPOOF_UNAME`, `ENABLE_LOG` (logging defaulted off),
  `HIDE_KSU_SUSFS_SYMBOLS`, `SPOOF_CMDLINE_OR_BOOTCONFIG`, `OPEN_REDIRECT`,
  `SUS_MAP`.
- **Boot state spoofing (legacy SUSFS builds)**:
  - `/proc/cmdline`: `verifiedbootstate` orange/yellow→green,
    `vbmeta.device_state` unlocked→locked, `flash.locked` 0→1,
    `veritymode` disabled→enforcing.
  - `/proc/bootconfig` spoof via legacy module scripts (`green`/`locked`/`reboot`).
  - `/proc/config.gz` shows stock `config/stock_defconfig`.
  - `kheaders.tar.xz` stripped of `susfs*.h`, `include/config/ksu*`,
    `CONFIG_KSU*` lines.
- **Mount/SELinux (legacy)**:
  - SukiSU `-ENOENT` `mount_hide` hook disabled; SUSFS
    `hide_sus_mnts_for_non_su_procs` + AVC log spoofing enabled by default.
  - `selinux_hide` enabled after `backup_sepolicy` snapshot.
- **Legacy module runtime rules** (`susfs4ksu-module.zip`): `enable_log 0`,
  resetprop verified-boot props, `add_sus_path /system/bin/install-recovery.sh`,
  `add_sus_path_loop` for `/sdcard/TWRP` and `/data/media/0/TWRP`, etc.
- **Build/props**: stock kernel banner/timestamp, stock release suffix/vermagic,
  SukiSU manager randomized package name (legacy).

## Known gaps / things that may still expose root

- **SUSFS rules layer not tested**: current build only loads the guard LKM; no
  SUSFS rules/module are applied, so root traces may still be visible
  (`/data/adb` contents, manager app presence, module dirs, mounts, etc.).
- **SELinux domain injection drift (legacy flavors)**: the workflow still
  injects permissive `magisk` and `su` domains into `selinux/rules.c` for the
  legacy SukiSU-Ultra path, although `BUGFIX_LOG.md` claims it was removed.
  The KernelSU-Next-only path skips those python patches. `/sys/fs/selinux/policy`
  binary reads are not hooked by legacy `selinux_hide` — a policy-based detector
  can see `DirtySepolicy`.
- **`/sys/fs/selinux/policy`** reads (legacy BUGFIX_LOG audit) — verify on LKM
  path.
- **Only listed sus paths are hidden**; other artifacts may be visible depending
  on detector checks.
- **Kallsyms** (`CONFIG_KALLSYMS_ALL=y` in stock): verify
  `HIDE_KSU_SUSFS_SYMBOLS` actually hides all relevant symbols (feature reported
  by LKM; not measured).
- **Verified-boot / Play Integrity**: root hiding alone does not pass Play
  Integrity verdicts (needs fingerprint/key attestation/props beyond kernel).
  Banking/AI apps may rely on this rather than raw root checks.
- **Unspoofed config/kheaders on current build**: `/proc/config.gz` exposes the
  custom build config (`CONFIG_KSU=y`), and kheaders are unsanitized; a detector
  could read these.
- **ADB-based probes** (ISS-004): check adb-related props/state or shell probes
  (`adb_enabled`, `ro.debuggable`, shell commands). Need the exact check from
  the user/reproduction before deciding if it is kernel-related at all.
- **LTO/config/build drift** might change behavior of hooks; verify on device.

## Detector checklist (fill during testing)

| Detector | App/version | ROM | Kernel variant | Result / message | Notes |
|----------|-------------|-----|----------------|------------------|-------|
| Banking app | (record) | (record) | | | |
| AI app via adb (no root) | (record) | (record) | | | |
| Play Integrity checker | (optional) | | | | |
| Momo | (optional) | | | | |

## Verified gaps and fixes

(Record each confirmed leak: signal seen, root cause, change made, retest.)

- (none yet)
