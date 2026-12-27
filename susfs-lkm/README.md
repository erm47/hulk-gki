# External SUSFS guard LKM

This directory documents the userspace side of SUSFS for the
KernelSU-Next-only kernel. In-kernel SUSFS support is excluded because of
unresolved stability issues. SUSFS is provided at runtime by the external
**SUSFS guard LKM** (`susfs_guard_lkm`, variant `GKI-LKM`).

> **Status 2026-12-27 (later):** this fixed LKM is currently **disabled on the
> test device** after the silent doze resets returned and a kernel Oops was
> found in `sus_mount_keep_proc_write` (`susfs_guard_lkm`). The loader script was
> moved to `/data/adb/susfs-guard-lkm.disabled/` and the device rebooted with
> SUSFS unsupported. See `docs/ISSUES.md` ISS-005 and
> `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt`.

## Files

- `10-load-susfs-guard-lkm.sh` — boot loader script installed to
  `/data/adb/post-fs-data.d/`. It preloads the fixed LKM before KernelSU's
  built-in SUSFS autoload, logs to `/data/adb/susfs_guard_lkm-load.log`, and
  writes a marker before loading that is removed on success. If a load ever
  fails/crashes, the marker survives and the next boot skips loading once.
- `susfs_guard_lkm-fix218.ko` — **not committed here** (9.5 MB binary); download
  it from the `android13-5.15.178_r00-KernelSU-Next` release
  (`susfs_guard_lkm-fix218.ko`).

  - Size: 9,519,912 bytes
  - SHA256: `9df65a5d47ed42be231dc58e183eb8c4f9c4c41572c225c66426ed5a149db951`
  - Reports: `v2.3.0`, variant `GKI-LKM`
  - Source: [`inforcqb/susfs4ksu-for-lkm`](https://github.com/inforcqb/susfs4ksu-for-lkm)
    branch `fix/218-async-init` (`3dd5db3`, containing `e1cdd68`), Actions run
    [`46255693139`](https://github.com/inforcqb/susfs4ksu-for-lkm/actions/runs/46255693139),
    artifact `susfs_guard_lkm.ko-android13-5.15` (ID `15307928017`), zip SHA256
    `19f38072edc1481532497be8c5ea17125a70b8154924c8d2fb5276e07a9baf56`.

## Install

After flashing `boot-kernelsu-next.img` and installing/opening the matching
KernelSU-Next Manager APK:

```bash
adb push susfs_guard_lkm-fix218.ko /data/local/tmp/
adb push 10-load-susfs-guard-lkm.sh /data/local/tmp/
adb shell su -c 'mkdir -p /data/adb/post-fs-data.d && cp /data/local/tmp/susfs_guard_lkm-fix218.ko /data/adb/ && cp /data/local/tmp/10-load-susfs-guard-lkm.sh /data/adb/post-fs-data.d/ && chmod 600 /data/adb/susfs_guard_lkm-fix218.ko && chmod 755 /data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh && rm -f /data/local/tmp/susfs_guard_lkm-fix218.ko /data/local/tmp/10-load-susfs-guard-lkm.sh'
```

Reboot once, then verify:

```bash
adb shell su -c '/data/adb/ksud susfs support; /data/adb/ksud susfs version; /data/adb/ksud susfs variant; cat /data/adb/susfs_guard_lkm-load.log'
```

Expected: `Supported`, `v2.3.0`, `GKI-LKM`, and a log entry showing the LKM
loaded.

## Notes / cautions

- Keep `ksud susfs autoload` disabled:
  `ksud susfs autoload status` should report `disabled`.
- The loader runs in `post-fs-data.d` before KernelSU's built-in autoload. Once
  the fixed LKM is loaded, `ksud susfs load` detects the existing `v2.3.0`
  supercall and skips the older bundled LKM.
- Keep the loader installed until a KernelSU-Next release is confirmed to embed
  an async-init guard LKM.
- The SUSFS rules / userspace module layer is not configured by this loader and
  has not been packaged/tested yet.
- Background, evidence and reboot-verification logs: `docs/notes.md` and
  `docs/ISSUES.md` ISS-005.
