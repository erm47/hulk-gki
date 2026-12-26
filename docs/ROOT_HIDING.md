# Root hiding — inventory, gaps, detector checklist

Principle: **measure first, patch only verified gaps, document each change.**
Over-hiding has already broken stock-ROM behavior (ISS-002).

## What the current kernel/package claims to hide

From `README.md`, `BUGFIX_LOG.md`, and the workflow (treat as claims until
re-verified on device):

- **SUSFS kernel features enabled**: `SUS_PATH`, `SUS_MOUNT`, `SUS_KSTAT`,
  `SPOOF_UNAME`, `ENABLE_LOG` (logging defaulted off), `HIDE_KSU_SUSFS_SYMBOLS`,
  `SPOOF_CMDLINE_OR_BOOTCONFIG`, `OPEN_REDIRECT`, `SUS_MAP`.
- **Boot state spoofing**:
  - `/proc/cmdline`: `verifiedbootstate` orange/yellow→green,
    `vbmeta.device_state` unlocked→locked, `flash.locked` 0→1,
    `veritymode` disabled→enforcing.
  - `/proc/bootconfig` spoof via module scripts (`green`/`locked`/`reboot`).
  - `/proc/config.gz` shows stock `config/stock_defconfig`.
  - `kheaders.tar.xz` stripped of `susfs*.h`, `include/config/ksu*`,
    `CONFIG_KSU*` lines.
- **Mount/SELinux**:
  - SukiSU `-ENOENT` `mount_hide` hook disabled; SUSFS
    `hide_sus_mnts_for_non_su_procs` + AVC log spoofing enabled by default.
  - `selinux_hide` enabled after `backup_sepolicy` snapshot.
- **Module runtime rules** (`susfs4ksu-module.zip`): `enable_log 0`, resetprop
  verified-boot props, `add_sus_path /system/bin/install-recovery.sh`,
  `add_sus_path_loop` for `/sdcard/TWRP` and `/data/media/0/TWRP`, etc.
- **Build/props**: kernel banner/timestamp spoofed to stock, release suffix
  matches stock vermagic, SukiSU manager uses a randomized package name.

## Known gaps / things that may still expose root

- **SELinux domain injection drift**: the workflow still injects permissive
  `magisk` and `su` domains into `selinux/rules.c`, although `BUGFIX_LOG.md`
  claims it was removed. `/sys/fs/selinux/policy` binary reads are not hooked
  by `selinux_hide` — a policy-based detector can see `DirtySepolicy`.
- **`/sys/fs/selinux/policy`** reads (per BUGFIX_LOG audit) — verify.
- **Only listed sus paths are hidden**; other artifacts (`/data/adb` contents,
  manager app, module dirs, leftover files) may be visible depending on
  detector checks.
- **Kallsyms** (`CONFIG_KALLSYMS_ALL=y` in stock): verify
  `HIDE_KSU_SUSFS_SYMBOLS` actually hides all relevant symbols.
- **Verified-boot / Play Integrity**: root hiding alone does not pass Play
  Integrity verdicts (needs fingerprint/key attestation/props beyond kernel).
  Banking/AI apps may rely on this rather than raw root checks.
- **ADB-based probes** (ISS-004): check adb-related props/state or shell
  probes (`adb_enabled`, `ro.debuggable`, shell commands). Need the exact check
  from the user/reproduction before deciding if it is kernel-related at all.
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
