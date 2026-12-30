<h1 align="center">
  <img src="./assets/hulk-gki-logo.png" alt="hulk-gki logo" width="96" height="96"><br>
  Realme Note 50 GKI 2.0 Kernel
</h1>

<p align="center">Android GKI 2.0 kernel builds for the Realme Note 50 (<code>RMX3834</code>, Unisoc T612).</p>

> **Branch:** `realme-note50-gki-ksu`
> The [`main`](https://github.com/erm47/hulk-gki/tree/main) branch provides
> the repository overview.

The current release uses KernelSU-Next and loads SUSFS through an external
SUSFS guard loadable kernel module (`GKI-LKM`) from `post-fs-data.d`.
In-kernel SUSFS support is not included in this build.

> **Update 2026-12-28:** the MTE-tagged-pointer Oops found on 2026-12-27 in `sus_mount_keep_proc_write` (`susfs_copyin()`) is fixed in `susfs_guard_lkm-mte.ko` (branch `fix/218-async-init-mte` on `erm47/susfs4ksu-for-lkm`, Actions run `52253591705`), and the module is loaded at boot on the test device for long doze/reset observation. See [susfs-lkm/README.md](susfs-lkm/README.md). The published release assets below still contain the previous `susfs_guard_lkm-fix218.ko` until the test finishes. Details: [docs/ISSUES.md](docs/ISSUES.md) ISS-005 and `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt`.

Project notes, test records, and issue history are available in
[AGENTS.md](AGENTS.md) and [docs/](docs/).

---

## Current release

Release tag: `android13-5.15.178_r00-KernelSU-Next`

| File | Description |
|------|-------------|
| **`boot-kernelsu-next.img`** | KernelSU-Next kernel image (header v4, kernel only — matches stock `boot_a` shape), SELinux Enforcing. Stock vermagic/banner, `CONFIG_KSU=y`, no `CONFIG_KSU_SUSFS*` and no in-kernel SUSFS. |
| **`KernelSU_Next_v3.4.2_33355-release.apk`** | Matching standard (non-spoofed) KernelSU-Next Manager APK. |
| **`susfs_guard_lkm-fix218.ko`** | Superseded external SUSFS guard LKM (`v2.3.0`, `GKI-LKM`) from [`inforcqb/susfs4ksu-for-lkm`](https://github.com/inforcqb/susfs4ksu-for-lkm) `fix/218-async-init` (Actions run `46255693139`, artifact `15307928017`, SHA256 `9df65a5d47ed42be231dc58e183eb8c4f9c4c41572c225c66426ed5a149db951`). Its `susfs_copyin()` misclassifies MTE-tagged user pointers and Oopses in `sus_mount_keep_proc_write`; use `susfs_guard_lkm-mte.ko` (see [susfs-lkm/README.md](susfs-lkm/README.md)) once the release assets are refreshed. |
| **`10-load-susfs-guard-lkm.sh`** | Boot loader script for `/data/adb/post-fs-data.d/`. Preloads the LKM at boot, logs to `/data/adb/susfs_guard_lkm-load.log`, and keeps a one-shot safety marker so a failed load cannot boot-loop. |
| **`kernel.config`** | Built kernel `.config`. |
| **`SHA256SUMS.txt`** / **`MD5SUMS.txt`** | Checksums for the release payload files. |

The LKM and loader script are also documented in [susfs-lkm/README.md](susfs-lkm/README.md).

---

## How to flash

> [!IMPORTANT]
> - Always use **`adb reboot fastboot`** to enter **`fastbootd`**. Do **NOT** use `adb reboot bootloader`.
> - This bootloader has **no `fastboot boot`**.
> - The Realme Note 50 unlock exploit already handles AVB. You do **not** need to flash `vbmeta` or disable verity.

1. Reboot into **fastbootd**:
   ```bash
   adb reboot fastboot
   ```
2. Flash the boot image:
   ```bash
   fastboot flash boot boot-kernelsu-next.img
   ```
3. Reboot back to Android:
   ```bash
   fastboot reboot
   ```

Recovery: reflash the stock `boot_a` from your Realme Note 50 backup.

---

## Setup after flashing

1. Install **`KernelSU_Next_v3.4.2_33355-release.apk`** and open it once so KernelSU-Next sets up root and `/data/adb`.
2. Push the SUSFS guard LKM and loader script to the phone, then install them with root:
   ```bash
   adb push susfs_guard_lkm-fix218.ko /data/local/tmp/
   adb push 10-load-susfs-guard-lkm.sh /data/local/tmp/
   adb shell su -c 'mkdir -p /data/adb/post-fs-data.d && cp /data/local/tmp/susfs_guard_lkm-fix218.ko /data/adb/ && cp /data/local/tmp/10-load-susfs-guard-lkm.sh /data/adb/post-fs-data.d/ && chmod 600 /data/adb/susfs_guard_lkm-fix218.ko && chmod 755 /data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh && rm -f /data/local/tmp/susfs_guard_lkm-fix218.ko /data/local/tmp/10-load-susfs-guard-lkm.sh'
   ```
3. Reboot the phone. At `post-fs-data`, the loader preloads the LKM before KernelSU's built-in SUSFS autoload.
4. Verify:
   ```bash
   adb shell su -c '/data/adb/ksud susfs support; /data/adb/ksud susfs version; /data/adb/ksud susfs variant; cat /data/adb/susfs_guard_lkm-load.log'
   ```
   Expected: `Supported`, `v2.3.0`, `GKI-LKM`, and a log entry showing the LKM loaded.

Notes:
- Keep `ksud susfs autoload` disabled (`/data/adb/ksud susfs autoload status` → `disabled`). The loader script is the single place that loads the fixed LKM.
- Once the guard LKM is loaded, `ksud susfs load` detects the existing `v2.3.0` supercall and skips the older LKM embedded in KernelSU-Next v3.4.2.
- The SUSFS rules / userspace module layer is **not** configured by this loader and has not been packaged/tested yet.

---

## Features

- **KernelSU-Next root** — `CONFIG_KSU=y`, standard KernelSU-Next v3.4.2 Manager, SELinux Enforcing.
- **SUSFS via external guard LKM** — runtime SUSFS core (`SUS_PATH`, `SUS_MOUNT`, `SUS_KSTAT`, `SPOOF_UNAME`, `ENABLE_LOG`, `HIDE_KSU_SUSFS_SYMBOLS`, `SPOOF_CMDLINE_OR_BOOTCONFIG`, `OPEN_REDIRECT`, `SUS_MAP`). No in-kernel SUSFS patches, config options, strings, or module/rules.
- **Stock-compatible kernel identity** — stock suffix `-android13-8-g0ff3dab2ed1b-ab36`, stock banner timestamp/compiler string, so stock vendor modules from `vendor_boot` load cleanly.
- **Unisoc T612 suspend/idle config** — keeps the stock Unisoc platform and suspend/CPU-idle options.
- **Boot-persistent LKM loader** — preloads the fixed LKM at `post-fs-data` with a bootloop safety marker and log.

---

## Known issues and limitations

1. **In-kernel SUSFS is excluded** — the kernel-side SUSFS implementation had unresolved stability issues. This build uses the external SUSFS guard LKM instead of the legacy SukiSU-Ultra + in-kernel SUSFS configuration.
2. **SUSFS rules layer not tested** — the guard LKM exposes SUSFS support, but no rules/module zip is loaded by default.
3. **Detector coverage is incomplete (ISS-004)** — banking apps and adb-based AI app checks could still detect root; measure and fix verified gaps only.
4. **`/proc/config.gz` and kheaders are not spoofed** in the KernelSU-Next-only build (unlike the legacy SukiSU-Ultra + SUSFS builds).
5. **Legacy releases** — older `SukiSU-Ultra-SUSFS` and `KernelSU-SUSFS` releases remain on the Releases page for reference. They use the legacy in-kernel SUSFS integration and SukiSU-Ultra (deprecated).

---

## Triggering a build

1. Open the **Actions** tab on GitHub.
2. Select **Build Realme Note 50 GKI 2.0 (SUSFS + Enforcing & Permissive)**.
3. Click **Run workflow** with:
   - `root_flavor`: **`KernelSU-Next`**
   - `enable_susfs`: **`false`** (KernelSU-Next-only; no in-kernel SUSFS)
   - leave `kernel_tag` at `android13-5.15.178_r00`
4. Click **Run workflow**.

The workflow still supports `SukiSU-Ultra`, `KernelSU`, `KernelSU-Next`, and `Vanilla`; see [docs/BUILD.md](docs/BUILD.md) for inputs and per-flavor behavior.

---

## Credits

- [Google Android Common Kernel (ACK)](https://android.googlesource.com/kernel/common)
- [KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next)
- [SUSFS guard LKM (`inforcqb/susfs4ksu-for-lkm`)](https://github.com/inforcqb/susfs4ksu-for-lkm)
- [SUSFS (`simonpunk/susfs4ksu`)](https://gitlab.com/simonpunk/susfs4ksu)
