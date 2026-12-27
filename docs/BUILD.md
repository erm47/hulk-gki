# Build notes — CI kernel build

The kernel is built on GitHub Actions by `.github/workflows/build-kernel.yml`.
This host has no toolchain and `/` has ~1.6 GB free — do not attempt a local
kernel build or full ACK clone.

## Workflow inputs (defaults)

| Input | Default | Notes |
|-------|---------|-------|
| `kernel_tag` | `android13-5.15.178_r00` | ACK manifest tag; must stay compatible with stock `5.15.178` |
| `kernel_release_suffix` | `-android13-8-g0ff3dab2ed1b-ab36` | forced release string (stock vermagic) |
| `android_version` | `android13` | |
| `kernel_version` | `5.15` | |
| `root_flavor` | `SukiSU-Ultra` | options: `SukiSU-Ultra`, `KernelSU`, `KernelSU-Next`, `Vanilla`; `KernelSU-Next` + `enable_susfs=false` = KernelSU-Next-only path |
| `ksu_branch` | `''` → `builtin` / `main` / latest tag | per flavor; empty KernelSU-Next installs the latest tagged release |
| `enable_susfs` | `true` | gates legacy in-kernel SUSFS patch/config/module steps (ignored for Vanilla); current release path is `KernelSU-Next` + `enable_susfs=false` + external SUSFS guard LKM |
| `susfs_branch` | `gki-android13-5.15` | branch in `simonpunk/susfs4ksu` |
| `spoof_stock_config` | `true` | makes `/proc/config.gz` show `config/stock_defconfig` (skipped for Vanilla and KernelSU-Next-only) |
| `create_release` | `true` | publishes a GitHub release |

## What the workflow does (in order)

1. **Sync ACK**: `repo init` with the tag; removes `common-modules/virtual-device`
   and `kernel/tests`; checks out the `common` project at the tag.
2. **Root provider**: runs the flavor's `kernel/setup.sh` (`SukiSU-Ultra` →
   `builtin` branch; `KernelSU-Next` → latest tagged release unless
   `ksu_branch` is set; `KernelSU` → `main`).
3. **SukiSU/Custom patches** (python, in-place; skipped for KernelSU-Next-only):
   - injects `magisk` and `su` permissive SELinux domains into
     `selinux/rules.c` and enables `ksu_selinux_hide_enabled` after
     `backup_sepolicy`;
   - replaces raw `BUG()` calls in `selinux_hide.c`;
   - disables the `-ENOENT` `mount_hide` hook in `mount_hide.c` (so SUSFS
     filters mountinfo instead).
   - Note: `BUGFIX_LOG.md` claims the `magisk`/`su` injection was removed, but
     the workflow still does it. Files only exist for SukiSU-Ultra (`builtin`);
     the other flavors may not have `mount_hide.c`/`selinux_hide.c`.
4. **In-kernel SUSFS** (legacy; if `enable_susfs`; skipped for KernelSU-Next-only;
   removed from the current path because it had unresolved stability issues on this device):
   - clones `susfs4ksu` at `susfs_branch`;
   - for non-SukiSU flavors applies `kernel_patches/KernelSU/10_enable_susfs_for_ksu.patch`
     into the root provider dir (`KernelSU` or `KernelSU-Next`);
   - copies `kernel_patches/fs/*` and `include/linux/*`, patches `susfs.c`
     defaults (log off, mount hiding + AVC log spoofing on), applies
     `50_add_susfs_in_gki-<android>-<kernel>.patch` with fallback handling,
     fails on leftover `.rej`;
   - patches `fs/proc/cmdline.c` spoof and the dual SELinux
     Enforcing/Permissive tag.
5. **Config**:
   - appends `CONFIG_KSU=y` for non-Vanilla builds, SUSFS options only when
     `enable_susfs=true`, and the "doze/Unisoc" options unconditionally;
   - forces SELinux options;
   - if `spoof_stock_config` (skipped for Vanilla and KernelSU-Next-only):
     copies `config/stock_defconfig` to `arch/arm64/configs/stock_defconfig`
     and makes `kernel/Makefile` embed it as `config_data` (so
     `/proc/config.gz` shows stock);
   - patches `kernel/gen_kheaders.sh` to drop `susfs*.h` / `include/config/ksu*`
     / `CONFIG_KSU` lines from `kheaders.tar.xz` (skipped for Vanilla and
     KernelSU-Next-only);
   - spoofs banner/timestamp/compile user (`VERSION=1`, `Thu Mar 12 04:26:13 UTC 2026`,
     `build-user@build-host`), release suffix, drops `-dirty`;
   - removes `check_defconfig` in `build.config.gki` and ABI export files.
6. **Compile**: `build/build.sh` with `BUILD_CONFIG=common/build.config.gki.aarch64`,
   `LTO=thin`, `SKIP_VENDOR_BOOT=1`, `SKIP_EXT_MODULES=1`,
   `SKIP_CP_KERNEL_HDR=1`, `BUILD_SYSTEM_DLKM=0`. Output `Image` under
   `/home/runner/out`.
7. **SUSFS userspace** (if `enable_susfs`): packages `ksu_susfs_tools.zip` and
   configures `susfs4ksu-module.zip` scripts (ACV log spoofing, bootconfig
   spoof, uname timestamp, `enable_log 0`, resetprop verified-boot props,
   sus paths for recovery/loop paths, …).
8. **Manager APK**: downloads the SukiSU-Ultra spoofed APK for `SukiSU-Ultra`,
   and the standard (non-spoofed) latest-release APK for `KernelSU-Next`.
   Other flavors get no APK step (KernelSU-Next fails if its APK cannot be
   fetched).
9. **Package**: builds `boot-enforcing.img` and `boot-permissive.img`
   (header v4, kernel only — same shape as stock `boot_a`) from the same
   `Image` by flipping the embedded `RMX3834_SELINUX_MODE` tag; for
   KernelSU-Next-only builds instead builds a single
   `boot-kernelsu-next.img`; writes `SHA256SUMS.txt` / `MD5SUMS.txt`.
10. Uploads artifact and (optionally) creates a release tagged
    `<kernel_tag>-<slug>` (e.g. `-SUSFS`, `-vanilla`, `-KernelSU-Next`).

## Vanilla path (`root_flavor=Vanilla`)

Select `root_flavor=Vanilla` when dispatching the workflow (leave
`enable_susfs` as-is; it is ignored for Vanilla).

What is **skipped** for Vanilla:

- root provider install and the SukiSU python patches (`rules.c`,
  `selinux_hide.c`, `mount_hide.c`);
- SUSFS patch/files and the `cmdline.c` spoof + dual SELinux
  Enforcing/Permissive tag patch (those live in the SUSFS step);
- KSU/SUSFS config lines (`CONFIG_KSU*`);
- stock-config spoof (`/proc/config.gz` shows the real built config instead)
  and kheaders sanitization;
- userspace SUSFS tools/module zip and the Manager APK step.

What is **kept** for Vanilla:

- stock release suffix and banner/timestamp spoof (`build-user@build-host`,
  `Thu Mar 12 04:26:13 UTC 2026`, `VERSION=1`) so stock vendor modules load;
- SELinux config tweaks and the "Unisoc Tiger T612 platform & suspend" config
  block (all already `=y` in stock config);
- `LTO=thin` (still a delta vs stock `CONFIG_LTO_CLANG_FULL=y`, visible in
  `kernel.config`).

Output artifacts: `boot-vanilla.img` (header v4, kernel only — same shape as
stock `boot_a`), `kernel.config` (the built `.config`), `SHA256SUMS.txt`,
`MD5SUMS.txt`. Artifact/release slug: `Realme-Note-50-GKI2.0-<tag>-vanilla`.

After the build: run `scripts/compare_config.sh /path/to/kernel.config` to diff
against `config/stock_defconfig`, record results in `docs/ISSUES.md`, then test
per `docs/TESTING.md` (V1).

## KernelSU-Next-only path (current release)

Select `root_flavor=KernelSU-Next` with `enable_susfs=false`. Leave
`ksu_branch` empty to install the latest tagged KernelSU-Next release, or pass
a tag/commit to pin it. **In-kernel SUSFS support was stripped out because it
had unresolved stability issues; SUSFS is provided by the external SUSFS guard LKM instead**
(separate runtime implementation — see `susfs-lkm/` and `README.md`).

What is **skipped** for KernelSU-Next-only:

- SukiSU-specific python patches (`rules.c`, `selinux_hide.c`,
  `mount_hide.c`);
- the entire SUSFS step (kernel patch/files, config options, cmdline/bootconfig
  spoof, dual SELinux Enforcing/Permissive tag) and userspace SUSFS
  module/tools;
- stock-config spoof (`/proc/config.gz` shows the real built config) and
  kheaders sanitization.

What is **kept**:

- `CONFIG_KSU=y` (and no `CONFIG_KSU_SUSFS*`);
- stock release suffix/banner/timestamp spoof for stock vendor module
  compatibility;
- SELinux config tweaks and the Unisoc suspend config block;
- `LTO=thin`.

CI verification fails if the built `.config` lacks `CONFIG_KSU=y`, has any
`CONFIG_*SUSFS*` option, or the `Image` contains `susfs` strings. The string
check strips the checkout path first, because the repository/checkout name is
embedded in kernel source-path strings (the original build was made when the
repo was named `realme-note50-gki-susfs`, which itself contains `susfs`; the
repo has since been renamed to `hulk-gki`).

Output artifacts: `boot-kernelsu-next.img` (header v4, kernel only),
matching `KernelSU_Next_*-release.apk` (standard, non-spoofed latest-release
Manager APK fetched from `KernelSU-Next/KernelSU-Next`; the job fails if it
cannot be downloaded), `kernel.config`, `SHA256SUMS.txt`, `MD5SUMS.txt`.
Artifact/release tag: `Realme-Note-50-GKI2.0-<tag>-KernelSU-Next` /
`<tag>-KernelSU-Next`; release name:
`Realme Note 50 GKI 2.0 (<tag>) — KernelSU-Next + SUSFS LKM`.

The release body is the dedicated KernelSU-Next-only text: it states that
in-kernel SUSFS support was stripped out because it had unresolved stability issues and that SUSFS
is provided by the external SUSFS guard LKM (`GKI-LKM`) as the separate runtime implementation;
it lists `boot-kernelsu-next.img`, the matching KernelSU-Next Manager APK,
`kernel.config` and checksums, and gives fastbootd-only flashing
(`adb reboot fastboot`) plus the stock `boot_a` recovery note. It points to
`README.md` / `susfs-lkm/` for LKM setup and does not claim in-kernel SUSFS or
Enforcing/Permissive dual images.

Current published release: `android13-5.15.178_r00-KernelSU-Next` (built by run
`52038639497`). That release additionally attaches
`susfs_guard_lkm-fix218.ko`, `10-load-susfs-guard-lkm.sh`, and checksums
covering all payload files; CI builds themselves still produce only the
kernel/APK/config/checksums.

Then test per `docs/TESTING.md` (V3 or V3-LKM, or V1 + KernelSU-Next-only if
config deltas are not aligned yet).

## Known pitfalls / drift

- **Swallowed failures**: several patch calls end in `|| echo` / `|| true`;
  inspect CI logs for rejects even when the job is green.
- **`LTO=thin` vs stock `CONFIG_LTO_CLANG_FULL=y`** — candidate delta for
  `ISS-001`.
- **Non-vanilla release metadata** for flavors other than KernelSU-Next-only
  still describes SUSFS artifacts even when `enable_susfs=false` (slug/name
  adapt, body text does not).
- **Manager APK fetch** covers SukiSU-Ultra and KernelSU-Next only.
- **LKM assets are not built by CI**: the KernelSU-Next-only workflow uploads
  only kernel/APK/config/checksums. The fixed guard LKM and loader script are
  attached to the current release manually and live in `susfs-lkm/` (loader
  script) / the release assets (`.ko` binary).
- **`config/stock_defconfig`** is a full `.config` extracted from the stock
  kernel image (byte-identical to the embedded one). It is not a minimal
  defconfig; using it directly as an ACK build input needs validation.

## Helper scripts

- `scripts/stock_kernel_info.sh` — unpack stock `boot_a` to a temp dir, print
  header info, banner, vermagic, and verify the embedded config matches
  `config/stock_defconfig`.
- `scripts/compare_config.sh <built-.config>` — list config lines that differ
  between a built `.config` and stock.
