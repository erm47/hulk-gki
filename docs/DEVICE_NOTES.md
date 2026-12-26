# Device notes — Realme Note 50 (RMX3834)

Facts about the device, stock firmware, and the stock kernel baseline.
"Verified" lines were checked against the stock backup on 2026-12-26.

## Identity

- Device / model / board: `RMX3834` / `RE5C9F` / `ums9230_hulk`
- SoC: Unisoc UMS9230 (Tiger T612), 2× Cortex-A75 + 6× Cortex-A55
- Stock ROM: Android 15 (SDK 35), build `RMX3834export_15.H.05`
- Stock fingerprint:
  `realme/RMX3834/RE5C9F:15/AP3A.240905.015.A2/T.R4T2.1777915073:user/release-keys`
- Partition scheme: virtual A/B, dynamic partitions (`super` = 8,388,608,000 B),
  slots `a`/`b`
- Recovery layout: vendor_boot recovery fragment (see sibling OrangeFox tree
  `/home/erm/android/realme_note50/device/realme/RMX3834`)

## Stock backup (read-only)

- Dump: `/mnt/core_jade/android_snapshot/realme note 50 backup (A15) (ERM phone)/`
- Flasher tools: `/mnt/core_jade/android_snapshot/flasher/`
- Already-unpacked reference copies (under `/mnt/core_jade/rmx3834-work/unpack/`):
  - `boot_a/kernel` — 49,789,440 B raw uncompressed ARM64 Image
  - `vendor_boot_a/{dtb,vendor_ramdisk00,bootconfig}`
  - `boot_a.info.txt`, `vendor_boot_a.info.txt`
- `boot_a` is the stock kernel image used for recovery reflashing.

## Critical quirks

### EROFS is a false report
The phone/ROM reports EROFS support, but the device does **not** actually
support EROFS: EROFS-built ROMs bootloop. Never trust the reported capability;
do not produce EROFS images for this device.

### `fastboot boot` is not supported
The bootloader does not support `fastboot boot`. Flash via fastbootd only:

```bash
adb reboot fastboot          # fastbootd — NOT `adb reboot bootloader`
fastboot flash boot <img>
fastboot reboot
```

Per repo README, the unlock exploit handles AVB, so `vbmeta`/verity flash is
not needed (not re-verified recently). Recovery from a bad kernel = flash the
stock `boot_a` back.

## Stock kernel baseline (verified 2026-12-26)

- Banner / `uname -v`:

  ```
  Linux version 5.15.178-android13-8-g0ff3dab2ed1b-ab36 (build-user@build-host) (Android (8508608, based on r450784e) clang version 14.0.7 (https://android.googlesource.com/toolchain/llvm-project 4c603efb0cca074e9238af8b4106c30add4418f6), LLD 14.0.7) #1 SMP PREEMPT Thu Mar 12 04:26:13 UTC 2026
  ```

- Vermagic (required by stock vendor modules):

  ```
  5.15.178-android13-8-g0ff3dab2ed1b-ab36 SMP preempt mod_unload modversions aarch64
  ```

- Embedded config (`IKCONFIG=y`, gzip `IKCFG_ST`..`IKCFG_ED` at offsets
  25,248,928..25,293,061 in the raw kernel) is **byte-identical** to
  `config/stock_defconfig` (7,485 lines, 201,841 B).
- Stock vendor modules: `/lib/modules` inside the `vendor_boot_a` ramdisk
  (171 files incl. `modules.load`; e.g. `agdsp_pd.ko`, `apsys-dvfs.ko`, …).
- Notable stock config values (all `=y` unless noted):
  - `CONFIG_ARCH_SPRD=y`
  - `CONFIG_SUSPEND=y`, `CONFIG_SUSPEND_SKIP_SYNC=y`, `CONFIG_HIBERNATION=y`,
    `CONFIG_PM_SLEEP=y` (`CONFIG_PM_AUTOSLEEP` not set)
  - `CONFIG_CPU_IDLE=y`, `CONFIG_CPU_IDLE_MULTIPLE_DRIVERS=y`,
    `CONFIG_DT_IDLE_STATES=y`, `CONFIG_ARM_PSCI_CPUIDLE=y`,
    `CONFIG_ARM_PSCI_CPUIDLE_DOMAIN=y`
  - `CONFIG_LTO=y`, `CONFIG_LTO_CLANG=y`, `CONFIG_LTO_CLANG_FULL=y`
    (note: CI builds with `LTO=thin` — a known delta)
  - `CONFIG_CFI_CLANG=y`, `CONFIG_CFI_CLANG_SHADOW=y`
  - `CONFIG_MODULE_SIG=y` (not forced), `CONFIG_MODULE_SIG_PROTECT=y`,
    `CONFIG_MODULE_SIG_SHA1=y`
  - `CONFIG_KALLSYMS=y`, `CONFIG_KALLSYMS_ALL=y`
  - `CONFIG_PSTORE=y`, `CONFIG_PSTORE_CONSOLE=y`, `CONFIG_PSTORE_PMSG=y`,
    `CONFIG_PSTORE_RAM=y`
  - `CONFIG_IKCONFIG=y`, `CONFIG_IKCONFIG_PROC=y`
  - `CONFIG_RANDOMIZE_BASE=y`, `CONFIG_DEBUG_INFO=y` (DWARF4)

Note: the "doze/deep-sleep fix" options injected by CI (`CONFIG_ARCH_SPRD`,
`CONFIG_SUSPEND_SKIP_SYNC`, PSCI CPUIDLE domains, …) are already `=y` in the
stock config. Injecting them aligns with stock; it is not evidence of a fix.

## Where logs live after a failed boot

- Running system: `dmesg`, `logcat`.
- `pstore`: `CONFIG_PSTORE_RAM=y` + console/pmsg — inspect `/sys/fs/pstore`
  after the next boot (ramoops DT node on this device still to be confirmed).
- `uboot_log` partition (16 MiB in backup) — bootloader log.
- `sysdumpdb` partition (10 MiB in backup).
- `/proc/last_kmsg` does not exist on 5.15; use pstore.

## Host constraints

- `/mnt/core_jade` is an external USB disk; its connection drops under load and
  requires a user reboot to recover. Keep I/O there minimal and sequential.
- `/` (where `/home/erm/android` lives) has ~1.6 GB free: no kernel source
  checkouts locally.
