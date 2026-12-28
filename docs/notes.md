# Notes — Realme Note 50 GKI / SUSFS LKM

## 2026-12-28 — MTE-tagged-pointer fix built and under device test

- Forked `inforcqb/susfs4ksu-for-lkm` to `erm47/susfs4ksu-for-lkm`, branch
  `fix/218-async-init-mte` commit `6762127` ("stash: untag user pointers in
  susfs_copyin (fix MTE/PAN Oops)"): `susfs_copyin()` classifies
  `untagged_addr(src)` against `TASK_SIZE` and passes the untagged pointer to
  `copy_from_user()`. Kernel-side replay pointers remain sign-extended by
  `untagged_addr()` and stay on the `memcpy()` path.
- Fork Actions run `52253591705` (workflow_dispatch) completed success;
  artifact `susfs_guard_lkm.ko-android13-5.15` ID `18033560806`; module
  9,539,016 B SHA256
  `e07305711cacc8306a2f124ea5940b390030a5201113f30840392b02caff02f7`;
  zip SHA256 `a44596a3cc88fa73f4d8efe65ce098cab4bbb904eed628e7d1ca45d3bd5446c7`.
  Installed on device as `/data/adb/susfs_guard_lkm-mte.ko` (old
  `susfs_guard_lkm-fix218.ko` kept only as history).
- Disassembly of the new module shows `and x22, x20, x11, asr #8` in
  `sus_mount_keep_proc_write` (`0x18918`) and `and x21, x1, x11, asr #8` in
  `susfs_copyin` (`0x21ae4`) before the `TASK_SIZE` comparison; addr2line maps
  it to `sign_extend64` in `susfs_stash.c:103/105`.
- Deterministic test `susfs-lkm/tests/mte_write.s` (prctl tagged-address ABI,
  23-byte write with buffer pointer top byte `0xb4`, same as Oops) passes on
  `/proc/susfs_hide_mounts` (add/del return 23), `/proc/susfs_enable_log` and
  `/proc/susfs_avc_spoof` (1-byte copy handlers return 23); invalid commands to
  hide_mounts/path/kstat/open_redirect/map/hide_modules return EINVAL, opath
  EIO; no Oops in dmesg.
- Loader script updated to `/data/adb/susfs_guard_lkm-mte.ko` (SHA256
  `64fb8d32a161b05f39b78497af459fd53f6ecc260d148e4b4bbf37eeac65299a`), moved
  back to `/data/adb/post-fs-data.d/` (`ksud susfs autoload` stays disabled).
  Reboot 10:12:29 EET loaded the new module at boot (`Supported`, `v2.3.0`,
  `GKI-LKM`); post-boot tagged tests passed again at 10:23 EET; screen-off
  doze test steady (Dozing at uptime 675-781 s, 837 s; no reset/Oops).
  40-minute uptime/doze monitor started; long observation still running.
  Note: this reboot happened before the user asked to be notified before
  rebooting the test device; future reboots will be announced first.
- Details: `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt` §5 and
  `susfs-lkm/README.md`.

## 2026-12-27 later — SUSFS LKM re-triggered silent resets; disabling SUSFS

- With KernelSU-Next-only + fixed SUSFS LKM + loader, the loader log shows
  **129 post-fs-data runs** between 05:19 and 16:11 EET, with bursts of
  ~78–83 s boot cycles (e.g. 14:51–15:10: 16 boots). Dropbox
  `SYSTEM_LAST_KMSG` for those resets is 942 B: three early console lines and
  `Last boot reason: reboot` — no panic/shutdown trace, the same abrupt-reset
  signature as the earlier doze reset (`logs/doze-reboot-20261227/`).
- Found a real kernel panic in the LKM: on the 05:25:57 boot at uptime
  2262.43 s, process `sh` writing a proc file Oopses:
  `Internal error: Oops: 000000009600000f [#1] PREEMPT SMP`,
  `pc : __memcpy+0x24/0x250`,
  `lr : sus_mount_keep_proc_write+0x104/0x14c [susfs_guard_lkm]`
  (`proc_reg_write` → `vfs_write` → `__arm64_sys_write`) →
  `Kernel panic - not syncing: Oops: Fatal exception`
  (`Last boot reason: kernel_panic,oops:_fatal_exception`).
- **Root cause**: that proc file is `/proc/susfs_hide_mounts`
  (`sus_mount_keep_proc_write`). The `fix/218-async-init` branch (commit
  `e1cdd68`) replaced `copy_from_user()` with `susfs_copyin()` in
  `kernel/susfs_stash.c`, which does a raw `src < TASK_SIZE` test and falls
  back to plain `memcpy()`. The `sh` buffer was an MTE-tagged user pointer
  (`0xb4000078a5e58408`, tag byte `0xb4`; untagged `0x0078a5e58408` < 512 GiB
  `TASK_SIZE`), so the raw test failed, the helper took the `memcpy()` branch,
  and PAN-enabled EL1 reading the EL0 address raised ESR `0x9600000f`
  (permission fault) in `__memcpy`. Other e1cdd68 `susfs_copyin()` call sites
  (kstat/statx, other `/proc/susfs_*`, supercalls) share the hazard. Upstream
  `main` still uses direct `copy_from_user()` but has no async-init/#218 fix.
- **Toggled SUSFS off** without flashing at 18:24 EET: moved
  `/data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh` to
  `/data/adb/susfs-guard-lkm.disabled/10-load-susfs-guard-lkm.sh` (chmod 644),
  kept `/data/adb/susfs_guard_lkm-fix218.ko`, `ksud susfs autoload` disabled.
  Rebooted at 18:24:57; after boot `/sys/module/susfs_guard_lkm` is absent,
  `ksud susfs support/version/variant` return
  `SUSFS operation not supported, please enable it in kernel`, loader log count
  remains 129, and `su` works (`uid=0`, `u:r:ksu:s0`).
- Doze check with SUSFS off: set `stay_on_while_plugged_in` 15→0 and screen off
  at 18:25:53 → `mWakefulness=Dozing`; uptime 110.54 s (18:26:57), 174.22 s
  (18:28:01), 277.77 s (18:29:44), no reset. Phone left dozing for long-doze
  observation. Raw logs: `/home/erm/android/realme_note50/logs/reboot-20261227/`;
  evidence: `docs/evidence/2026-12-27-iss-005-susfs-lkm-reboots.txt`.

## 2026-12-27 — Current release: KernelSU-Next + external SUSFS LKM

- **Release tag**: `android13-5.15.178_r00-KernelSU-Next` (kernel from Actions
  run `52038639497`, commit `be7ab80`).
- **Approach**: KernelSU-Next-only kernel (`CONFIG_KSU=y`, no in-kernel SUSFS
  patches/config/strings). In-kernel SUSFS support was stripped out because it
  had unresolved stability issues; SUSFS is provided at runtime by the external **SUSFS guard LKM**
  (`GKI-LKM`, `v2.3.0`) as the separate runtime implementation.
- **Release assets**:
  - `boot-kernelsu-next.img` — 42,147,840 B, SHA256
    `00cbe946b25d5e8e6994fda49f45530736759c8e5f0bbbaacfcd021be4672eb6`
  - `KernelSU_Next_v3.4.2_33355-release.apk` — SHA256
    `774a5511f7034a4930e881114e202319cbdc34c5aaaa5c7c6b6d2902364e4c58`
  - `susfs_guard_lkm-fix218.ko` — 9,519,912 B, SHA256
    `9df65a5d47ed42be231dc58e183eb8c4f9c4c41572c225c66426ed5a149db951`
  - `10-load-susfs-guard-lkm.sh` — SHA256
    `09e4e9948f02ac95b9ac4bd2d1e629aa1dd31da4c8ac6c058bb353e9d30499ab`
  - `kernel.config` — SHA256
    `cf9891f30151115f185dbb30498e3dda6084a8959f7e5c50db10491f653393c5`
  - `SHA256SUMS.txt` / `MD5SUMS.txt` covering all payload files
- **Repo files**: `README.md` (flash + LKM setup), `susfs-lkm/README.md` and
  `susfs-lkm/10-load-susfs-guard-lkm.sh` (loader script copy).
- **Device status (2026-12-27)**: boot loader verified across reboot at
  05:25:57 EET (`Supported`, `v2.3.0`, `GKI-LKM`); `ksud susfs autoload`
  remains `disabled`; safety marker absent. SUSFS rules/module layer and long
  doze test with the LKM are still untested.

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
