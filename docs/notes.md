# Notes — Realme Note 50 GKI / SUSFS LKM

## 2026-12-27 — KernelSU-Next v3.4.2 SUSFS LKM vs issue #218 "fixed"

### Short version

- The SUSFS guard LKM **embedded in KernelSU-Next v3.4.2** (`android13-5.15_susfs_guard_lkm.ko`,
  v2.3.0, synchronous init) is **broken on this phone** (RMX3834 / Unisoc T612):
  its `init_module` exceeds the vendor `native_hang_monitor` 2000 ms limit, so
  the Unisoc watchdog deliberately panics (`susfs_guard_lkm.ko loads too long time,
  panic timeout = 2000 ms`). It may load fine on other devices without this watchdog.
- **Issue #218 being "fixed" does not mean the LKM shipped in KernelSU-Next v3.4.2 is fixed.**
  The fix is in `inforcqb/susfs4ksu-for-lkm` branch `fix/218-async-init`
  (`e1cdd68` / branch head `3dd5db3`; artifact from Actions run `46255693139`):
  only the fast core runs in `module_init`; remaining layers are deferred to a
  workqueue and early commands are staged.
- When checked on 2026-12-27:
  - KernelSU-Next v3.4.2 embedded LKM: old synchronous init — panics on this phone.
  - `inforcqb/susfs4ksu-for-lkm` release `v2.4.0-r9` prebuilt: still had the
    synchronous layer loop — not used.
  - KernelSU-Next `dev` `020e308`: has faster kallrecon resolver, but still
    synchronous init.
  - `fix/218-async-init` artifact: loaded and worked on this device.

### What is installed on the phone

- Fixed module: `/data/adb/susfs_guard_lkm-fix218.ko`
  - 9,519,912 bytes, SHA256 `9df65a5d47ed42be231dc58e183eb8c4f9c4c41572c225c66426ed5a149db951`
  - From Actions run `46255693139`, artifact `susfs_guard_lkm.ko-android13-5.15`
    (ID `15307928017`); zip SHA256 `19f38072edc1481532497be8c5ea17125a70b8154924c8d2fb5276e07a9baf56`
  - Reports `v2.3.0`, variant `GKI-LKM` (same SUSFS ABI; async init is the change)
- Boot loader: `/data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh`
  - Runs at post-fs-data before KernelSU's built-in SUSFS autoload.
  - Writes marker `/data/adb/susfs_guard_lkm.loading` before `ksud insmod` and
    removes it after success; if a load ever crashes/hangs, the next boot skips
    loading once (no boot loop).
  - Logs to `/data/adb/susfs_guard_lkm-load.log`.
  - `ksud susfs autoload status` stays `disabled`.
- Nothing was flashed; the known-good KernelSU-Next-only boot image is unchanged.

### Verified across reboot

After reboot on 2026-12-27 05:25:57:

```text
=== Sun Dec 27 05:25:57 EET 2026 post-fs-data: SUSFS guard LKM loader ===
loading /data/adb/susfs_guard_lkm-fix218.ko (9519912 bytes, sha256 9df65a5d...)
Loaded kernel module: /data/adb/susfs_guard_lkm-fix218.ko
loaded: version=v2.3.0 variant=GKI-LKM
```

`ksud susfs support` returned `Supported`; uptime confirmed the phone had
rebooted; the safety marker was absent.

### Cautions / next checks

- Keep the post-fs-data.d loader in place. Do not remove it and rely on
  KernelSU-Next v3.4.2's built-in "Load SUSFS"/AutoLoad path, which uses the old
  embedded synchronous LKM.
- The loader runs before the built-in autoload; once the fixed LKM is loaded,
  `ksud susfs load` sees the existing v2.3.0 supercall and skips the embedded LKM.
- Only drop the loader after a future KernelSU-Next (ksud/Manager) release is
  confirmed to embed an async-init LKM.
- SUSFS rules/module layer and long doze testing with this LKM are still untested.

Detailed issue/evidence: `docs/ISSUES.md` ISS-005 and
`docs/evidence/2026-12-27-iss-005-susfs-lkm.txt`.
