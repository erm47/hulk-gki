# Migration to KernelSU-Next — deferred

Status: **deferred** (user wants stability/debug work first; do not start the
migration until asked).

## Why

SukiSU-Ultra is deprecated / slow to receive updates. KernelSU-Next is the
target root provider, keeping SUSFS for hiding.

## What the workflow already has

- `root_flavor=KernelSU-Next` installs KernelSU-Next via
  `https://raw.githubusercontent.com/KernelSU-Next/KernelSU-Next/next/kernel/setup.sh`
  with branch argument `next` (or `ksu_branch`).
- For any flavor other than `SukiSU-Ultra`, the SUSFS step applies
  `susfs4ksu`'s `kernel_patches/KernelSU/10_enable_susfs_for_ksu.patch` inside
  the provider directory (`KernelSU-Next/` when present).
- SUSFS kernel patch/files and config options are shared.

## Gaps / things to handle at migration

1. **SukiSU-only patch steps**: the python block patches `mount_hide.c`,
   `selinux_hide.c`, `selinux/rules.c`; these files/hooks differ or may not
   exist in KernelSU-Next. Make each patch conditional and validate the built
   tree (no silent skips).
2. **Manager APK**: the "Fetch Matching Root Manager APK" step only downloads
   the SukiSU-Ultra spoofed APK. Add KernelSU-Next Manager APK download
   (e.g. its GitHub releases) — spoofed/randomized package name is a separate
   decision.
3. **Release title/body** hardcode SukiSU; parameterize for the flavor.
4. **Module compatibility**: confirm `susfs4ksu-module.zip` paths/scripts work
   with KernelSU-Next (e.g. `/data/adb/ksu/bin/ksu_susfs`), and that the
   SUSFS userspace tools match the SUSFS version.
5. **SUSFS patch compatibility**: verify the `susfs4ksu` branch
   (`gki-android13-5.15`) and `10_enable_susfs_for_ksu.patch` apply cleanly to
   KernelSU-Next's `next` branch; pin both commits for reproducibility.
6. **Config options**: check `CONFIG_KSU` naming/options required by
   KernelSU-Next (same Kconfig symbol expected — verify in setup.sh/Kconfig).
7. **README/release docs** update.

## Verification when the migration happens

Run the full `docs/TESTING.md` matrix on the KernelSU-Next build:

- vanilla baseline already exists → compare behavior
- KernelSU-Next only (no SUSFS) → boot, doze, launcher, detectors baseline
- + SUSFS kernel patches → same
- + SUSFS module → same
- Release packaging: APK + module + both enforcing/permissive images.

Keep a working SukiSU-Ultra release as fallback until KernelSU-Next passes all
checks.
