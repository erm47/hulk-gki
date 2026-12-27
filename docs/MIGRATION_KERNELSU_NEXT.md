# Migration to KernelSU-Next

Status: **KernelSU-Next-only kernel is now the current release path**
(`android13-5.15.178_r00-KernelSU-Next`, build run `52038639497`). In-kernel
SUSFS support was stripped out because it had unresolved stability issues; SUSFS is supplied by the
external fixed **SUSFS guard LKM** (`V3-LKM`, separate runtime implementation). Remaining work:
test the SUSFS rules/module layer and root-detection gaps.

## Done

- **KernelSU-Next-only workflow path**: `root_flavor=KernelSU-Next` with
  `enable_susfs=false` (also `IS_KSU_NEXT_ONLY=1`). Installs KernelSU-Next
  (`next`/latest tag), skips SukiSU-only patches, all in-kernel SUSFS steps
  (including cmdline/bootconfig spoof and dual SELinux tag), stock-config spoof,
  and kheaders sanitization. CI verifies `CONFIG_KSU=y`, no `CONFIG_*SUSFS*`,
  and no `susfs` strings in `Image`.
- **Packaging**: `boot-kernelsu-next.img` (header v4, kernel only), matching
  standard (non-spoofed) KernelSU-Next Manager APK auto-downloaded from
  `KernelSU-Next/KernelSU-Next`, `kernel.config`, `SHA256SUMS.txt`,
  `MD5SUMS.txt`.
- **Release metadata**: dedicated release name/tag/body for KernelSU-Next-only,
  updated to state in-kernel SUSFS was stripped out because it had unresolved stability issues and
  SUSFS is provided by the external SUSFS guard LKM (separate runtime implementation).
- **External SUSFS guard LKM**: fixed async-init LKM from
  `inforcqb/susfs4ksu-for-lkm` `fix/218-async-init` verified on device; boot
  loader (`/data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh`) verified across
  reboot on 2026-12-27 (`Supported`, `v2.3.0`, `GKI-LKM`). LKM binary and loader
  are attached to the current release and documented in `README.md` /
  `susfs-lkm/`.
- **Legacy fallback preserved**: SukiSU-Ultra + in-kernel SUSFS builds and other
  workflow paths remain functional; current work avoids regressing them.

## Legacy / not current

- In-kernel SUSFS patch integration for KernelSU-Next still exists in the
  workflow under `enable_susfs=true`, but is **not the current path** (it had
  unresolved stability issues on this device and was removed from the current release kernel).
- SukiSU-specific python patches, `magisk`/`su` SELinux domain injection, dual
  Enforcing/Permissive images, stock-config spoof and kheaders sanitization
  remain for legacy flavors only; the KernelSU-Next-only path skips them.

## Remaining gaps

1. SUSFS rules/userspace module layer on top of the LKM: no module zip packaged
   or tested yet; test one feature at a time.
2. Long doze/deep-sleep stability with the fixed LKM still needs a recorded test
   (kernel-only baseline and LKM reboot persistence are verified).
3. Root detection (ISS-004) still open: fill detector checklist, measure baseline
   on current build, fix only verified gaps.
4. Optional CI improvement: attach the fixed LKM + loader (or fetch/build them
   in CI) so future workflow releases include the assets automatically. Currently
   they are attached manually to the release and stored in `susfs-lkm/`.
5. `/proc/config.gz` and kheaders are intentionally unspoofed in the
   KernelSU-Next-only path; decide later whether to add spoofing if detectors
   care.
