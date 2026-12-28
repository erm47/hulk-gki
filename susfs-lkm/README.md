# External SUSFS guard LKM

This directory documents the userspace side of SUSFS for the
KernelSU-Next-only kernel. In-kernel SUSFS support is excluded because of
unresolved stability issues. SUSFS is provided at runtime by the external
**SUSFS guard LKM** (`susfs_guard_lkm`, variant `GKI-LKM`).

> **Status 2026-12-28 (device test in progress):** `susfs_guard_lkm-mte.ko`
> (upstream `fix/218-async-init` + `susfs_copyin()` MTE-tagged-pointer fix) is
> installed on the test device and loaded at boot by the `post-fs-data.d`
> loader. The deterministic tagged-pointer writes that Oopsed the previous
> module now complete normally, and the device survived boot plus initial doze
> checks. Long doze/reset observation is still running; ISS-005 stays open until
> it completes.

## Files

- `10-load-susfs-guard-lkm.sh` — boot loader script installed to
  `/data/adb/post-fs-data.d/`. It preloads the fixed LKM before KernelSU's
  built-in SUSFS autoload, logs to `/data/adb/susfs_guard_lkm-load.log`, and
  writes a marker before loading that is removed on success. If a load ever
  fails/crashes, the marker survives and the next boot skips loading once.
- `susfs_guard_lkm-mte.ko` — **not committed here** (9.5 MB binary); built from
  the `erm47/susfs4ksu-for-lkm` fork, branch `fix/218-async-init-mte`, commit
  `6762127d7913ede137f69c422d8e178406f219cf` (upstream
  `inforcqb/susfs4ksu-for-lkm` `fix/218-async-init` `3dd5db3` plus the
  `susfs_copyin()` MTE-tag untag fix).
  - Size: 9,539,016 bytes
  - SHA256: `e07305711cacc8306a2f124ea5940b390030a5201113f30840392b02caff02f7`
  - Reports: `v2.3.0`, variant `GKI-LKM`
  - Actions run `52253591705`, artifact `susfs_guard_lkm.ko-android13-5.15`
    (ID `18033560806`), zip SHA256
    `a44596a3cc88fa73f4d8efe65ce098cab4bbb904eed628e7d1ca45d3bd5446c7`
- `susfs_guard_lkm-fix218.ko` (previous) — **broken, do not use.** Upstream
  `fix/218-async-init` `3dd5db3` artifact from run `46255693139`; its
  `susfs_copyin()` misclassified MTE-tagged user pointers and Oopsed in
  `sus_mount_keep_proc_write`. Kept only as history reference.

## Install

After flashing `boot-kernelsu-next.img` and installing/opening the matching
KernelSU-Next Manager APK:

```bash
adb push susfs_guard_lkm-mte.ko /data/local/tmp/
adb push 10-load-susfs-guard-lkm.sh /data/local/tmp/
adb shell su -c 'mkdir -p /data/adb/post-fs-data.d && cp /data/local/tmp/susfs_guard_lkm-mte.ko /data/adb/ && cp /data/local/tmp/10-load-susfs-guard-lkm.sh /data/adb/post-fs-data.d/ && chmod 600 /data/adb/susfs_guard_lkm-mte.ko && chmod 755 /data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh && rm -f /data/local/tmp/susfs_guard_lkm-mte.ko /data/local/tmp/10-load-susfs-guard-lkm.sh'
```

Reboot once, then verify:

```bash
adb shell su -c '/data/adb/ksud susfs support; /data/adb/ksud susfs version; /data/adb/ksud susfs variant; cat /data/adb/susfs_guard_lkm-load.log'
```

Expected: `Supported`, `v2.3.0`, `GKI-LKM`, and a log entry showing
`susfs_guard_lkm-mte.ko` loaded with SHA256 beginning `e0730571`.

## Notes / cautions

- Keep `ksud susfs autoload` disabled:
  `ksud susfs autoload status` should report `disabled`.
- The loader runs in `post-fs-data.d` before KernelSU's built-in autoload. Once
  the fixed LKM is loaded, `ksud susfs load` detects the existing `v2.3.0`
  supercall and skips the older bundled LKM.
- Keep the loader installed until a KernelSU-Next release is confirmed to embed
  an async-init guard LKM with the MTE-tag fix.
- The SUSFS rules / userspace module layer is not configured by this loader and
  has not been packaged/tested yet.
- Background, evidence and reboot-verification logs: `docs/notes.md`,
  `docs/ISSUES.md` ISS-005 and
  `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt`.
