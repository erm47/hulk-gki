# AGENTS.md — Realme Note 50 GKI Kernel (RMX3834)

Operating notes for agents working on the Realme Note 50 custom GKI 2.0 kernel
(`erm47/hulk-gki`, branch `realme-note50-gki-ksu`). Keep verified facts here;
unverified recollections and experiments belong in `docs/ISSUES.md`.

## Project and goal

- Repo: `https://github.com/erm47/hulk-gki`
- Branch: `realme-note50-gki-ksu` (repo `main` is the general `hulk-gki` entry page).
- Local working tree: `/home/erm/android/realme_note50/kernel` (clone of `realme-note50-gki-ksu`).
- Device: **Realme Note 50** (`RMX3834` / model `RE5C9F` / board
  `ums9230_hulk`), Unisoc UMS9230 / Tiger T612 (2× Cortex-A75 + 6× Cortex-A55),
  stock Android 15, build `RMX3834export_15.H.05`, fingerprint
  `realme/RMX3834/RE5C9F:15/AP3A.240905.015.A2/T.R4T2.1777915073:user/release-keys`.
- Kernel: GKI 2.0 on Android Common Kernel `5.15.178` (`android13-5.15`).
  Stock release string: `5.15.178-android13-8-g0ff3dab2ed1b-ab36`; vermagic:
  `5.15.178-android13-8-g0ff3dab2ed1b-ab36 SMP preempt mod_unload modversions aarch64`.
- Build: GitHub Actions (`.github/workflows/build-kernel.yml`). This host cannot
  build the kernel (no toolchain, `/` has ~1.6 GB free).
- Goal: reliable custom kernel with root hiding. Current stack: **KernelSU-Next-only
  kernel + external SUSFS guard LKM** (fixed async-init LKM preloaded at
  `post-fs-data`). In-kernel SUSFS support was stripped from the kernel because
  it had unresolved stability issues; the external LKM is the separate runtime implementation. SukiSU-Ultra + in-kernel
  SUSFS is legacy/deprecated. See `README.md`, `docs/notes.md`, and
  `docs/MIGRATION_KERNELSU_NEXT.md`.
- Sibling work: OrangeFox recovery device tree at
  `/home/erm/android/realme_note50/device/realme/RMX3834` — read its
  `AGENTS.md` for shared device constraints.

## Hard constraints and working style

- **Do NOT clone full kernel/ACK sources on this host.** `/` has ~1.6 GB free.
  Source sync and builds belong in CI. Only small local files (docs, scripts,
  config diffs).
- **`/mnt/core_jade` is an external USB disk that drops offline under load**
  (requires a user reboot). Keep I/O minimal and sequential; never run bulk
  scans/extractions there.
- Stock dump is **read-only**:
  `"/mnt/core_jade/android_snapshot/realme note 50 backup (A15) (ERM phone)/"`
  (extracted reference copies under `/mnt/core_jade/rmx3834-work/unpack/`).
- **Never run flashing commands without explicit user approval.** This
  bootloader has no `fastboot boot`; recovery from a bad kernel is reflashing
  stock `boot_a` via fastbootd. See `docs/TESTING.md`.
- Preserve unrelated user files; do not create git repos elsewhere.
- **One variable at a time.** Each device experiment changes one layer only
  (vanilla → KernelSU-Next-only kernel → external SUSFS guard LKM → SUSFS
  rules/module) and its result is recorded in `docs/ISSUES.md`.
- `BUGFIX_LOG.md` is a historical legacy-pipeline log, not evidence about the
  current release. Treat claims as verified only when recorded in
  `docs/ISSUES.md` / `docs/notes.md`.

## Device quirks (details: `docs/DEVICE_NOTES.md`)

- **EROFS is a false report**: the phone/ROM claims EROFS support, but EROFS
  does not actually work and EROFS-built ROMs bootloop. Never trust the
  reported capability.
- **No `fastboot boot`**: bootloader does not support booting an image
  directly. Flash only via fastbootd (`adb reboot fastboot`); do **not** use
  `adb reboot bootloader`. Per README the unlock exploit handles AVB, so no
  `vbmeta`/verity flash is needed.
- Stock vendor modules load from `vendor_boot` against the exact vermagic
  above; keep the stock release string or modules stop loading.
- Stock embedded config is saved verbatim as `config/stock_defconfig`
  (verified byte-identical, see `docs/DEVICE_NOTES.md`).
- `CONFIG_KALLSYMS_ALL=y`, `CONFIG_IKCONFIG=y`, `CONFIG_PSTORE_RAM=y`,
  `CONFIG_LTO_CLANG_FULL=y`, `CONFIG_CFI_CLANG=y` in stock config.

## Open issues (details: `docs/ISSUES.md`)

| ID | Summary | Status |
|----|---------|--------|
| ISS-001 | Bootloop around doze/deep sleep (not confirmed doze-specific; tests months old) | open, needs repro |
| ISS-002 | SUSFS on stock ROM → launcher crash-loop | open, needs repro |
| ISS-003 | Gemini app missing some buttons (also with broken microG build) | open, may not be kernel |
| ISS-004 | Root still detectable: banking apps; AI apps via adb (no root) access | open |
| ISS-005 | SUSFS guard LKM load triggers Unisoc 2 s watchdog panic (old synchronous v3.4.2 embedded LKM) | async-init fix verified; `susfs_copyin()` MTE-tagged-pointer Oops fixed 2026-12-28 (`susfs_guard_lkm-mte.ko`, loaded at boot); long doze/reset observation running |

## Debugging strategy (agreed order)

1. Vanilla ACK kernel matching stock tag/config/banner — no KernelSU, no SUSFS.
   Compare `.config` against `config/stock_defconfig`.
2. Test vanilla on device (boot, doze, launcher, Gemini buttons).
3. **KernelSU-Next only** (`root_flavor=KernelSU-Next`, `enable_susfs=false`)
   = current release kernel (no in-kernel SUSFS) → test.
4. Add the **external SUSFS guard LKM** (`V3-LKM`: fixed async-init LKM +
   `post-fs-data.d` loader) = current SUSFS path → test.
5. Add SUSFS rules/module one feature at a time on top of the LKM → test after
   each (untested so far).
6. Root detection: measure real detectors first, fix verified gaps only.
7. (legacy, do not put back on current path) in-kernel SUSFS kernel patches
   had unresolved stability issues; workflow support remains only so existing flavors do not regress.

## Workflow facts and pitfalls

- Inputs/defaults: `kernel_tag=android13-5.15.178_r00`,
  `root_flavor=SukiSU-Ultra` (options: SukiSU-Ultra, KernelSU, KernelSU-Next,
  Vanilla), `enable_susfs=true`, `susfs_branch=gki-android13-5.15`,
  `spoof_stock_config=true`, `create_release=true`.
- **Vanilla path**: `root_flavor=Vanilla` skips root provider install, SUSFS
  patch/config, userspace SUSFS + APK steps, stock-config spoof, kheaders
  strip, and the cmdline/dual-SELinux patches. It keeps the stock banner /
  release suffix, SELinux config, and the Unisoc platform/suspend config
  block (all `=y` in stock config). Output: `boot-vanilla.img` (header v4,
  kernel only) + `kernel.config`. `enable_susfs` is ignored for Vanilla.
- **KernelSU-Next-only path** (current release): `root_flavor=KernelSU-Next`
  with `enable_susfs=false` (also `IS_KSU_NEXT_ONLY=1`). Installs KernelSU-Next
  (empty `ksu_branch` → latest tag), skips the SukiSU python patches, all
  in-kernel SUSFS steps, stock-config spoof, kheaders sanitization, and
  dual-SELinux tag. Output: `boot-kernelsu-next.img` (header v4, kernel only),
  standard KernelSU-Next Manager APK, `kernel.config`. CI verifies `CONFIG_KSU=y`,
  no `CONFIG_KSU_SUSFS`, and no `susfs` strings in `Image`. Current release
  (`android13-5.15.178_r00-KernelSU-Next`) also attaches the fixed external
  `susfs_guard_lkm-fix218.ko`, `10-load-susfs-guard-lkm.sh`, and checksums
  covering them; setup is in `README.md` and `susfs-lkm/README.md`. In-kernel
  SUSFS had unresolved stability issues; external LKM is the separate runtime implementation.
- For non-vanilla flavors: `CONFIG_KSU=y` is always appended; SUSFS configs
  are appended only when `enable_susfs=true`.
- **Workflow ↔ BUGFIX_LOG drift**: `BUGFIX_LOG.md` says the unconditional
  `magisk`/`su` SELinux domain injection was removed, but the workflow still
  injects them (`ksu_permissive(db, "magisk")` / `"su"`) into
  `selinux/rules.c`.
- Many in-place patches swallow failures (`|| echo ... || true`); always
  inspect CI logs for rejects.
- Spoofs baked into builds: stock release suffix and kernel
  banner/timestamp/compile user (all builds); `/proc/config.gz` stock config
  (when `spoof_stock_config=true`) and `kheaders.tar.xz` sanitization
  (non-Vanilla builds except KernelSU-Next-only); `/proc/cmdline`,
  `/proc/bootconfig`, SUSFS log default off, and SELinux enforcing/permissive
  tag images (SUSFS-enabled builds). Vanilla and KernelSU-Next-only leave
  `/proc/config.gz` and kheaders real and omit the cmdline/dual-tag patches.
- CI compiles with `LTO=thin` while stock config has `CONFIG_LTO_CLANG_FULL=y`.

## Local layout

- `README.md` — current release (KernelSU-Next + SUSFS LKM), flash/setup steps.
- `susfs-lkm/` — external SUSFS guard LKM loader script + install notes.
- `docs/DEVICE_NOTES.md` — hardware, stock baseline facts, log sources.
- `docs/ISSUES.md` — issue tracker + experiment log.
- `docs/notes.md` — operational notes (SUSFS guard LKM fix vs KernelSU-Next embedded LKM).
- `docs/BUILD.md` — CI inputs, build steps, config diffing.
- `docs/TESTING.md` — flash/recovery protocol, test matrix, doze test.
- `docs/ROOT_HIDING.md` — what is hidden/exposed, detector checklist.
- `docs/MIGRATION_KERNELSU_NEXT.md` — deferred migration plan.
- `scripts/stock_kernel_info.sh` — dump stock kernel banner/config facts.
- `scripts/compare_config.sh` — diff a built `.config` against stock.
