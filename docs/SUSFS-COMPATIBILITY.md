# SUSFS compatibility research — Realme Note 50 (RMX3834, Unisoc T612 / UMS9230)

Date: 2026-12-31 (updated 2027-01-01 with user test result)
Scope: external SUSFS guard LKM on stock 5.15.178 GKI, plus similar T612/UMS9230
devices and the post-suspend watchdog reset in ISS-001/ISS-005.

## Bottom line

1. **Load-time incompatibility is confirmed and specific to this phone.** Unisoc's
   `native_hang_monitor` panics if module `init_module` takes longer than
   ~2000 ms. The stock synchronous SUSFS LKM takes about 2.0 s on RMX3834 because
   `sus_path_init`/`ksu_lsm_hook` repeatedly resolves symbols, so it panics during
   load. Upstream issue #218 is exactly this device, and its async-init fix is
   still not in the latest release `v2.4.0-r9`.
2. **The post-suspend watchdog reset is attributed to SUSFS in this setup by
   user test (2027-01-01).** With
   `/data/adb/post-fs-data.d/10-load-susfs-guard-lkm.sh` removed, the user tested
   the device and it never randomly rebooted. Custom kernel config and custom
   `vendor_boot` alone therefore do not reproduce the resets. The first doze
   reset on 2026-12-27 was on an earlier CI build with in-kernel SUSFS, so both
   the external LKM and the earlier in-kernel integration have reset on this
   phone, while SUSFS-free kernels did not.
3. **Mechanism is still open.** The Dec 30 trace is a deep-suspend/resume
   followed by Unisoc `sprd_wdf` feeder starvation and `sprd_wdt_fiq`
   timeout/reset; it contains no SUSFS Oops or SUSFS stack. The next engineering
   question is what the LKM changes in the suspend/resume path that stops
   `hang_debug/1..7` feeding while CPU 0 keeps feeding.

## Upstream LKM issue matrix (`inforcqb/susfs4ksu-for-lkm`)

| Issue | Applies here? | Status / relevance |
|---|---|---|
| #218 — 2 s module-load panic on RMX3834/UMS9230 | **Yes, exact device** | Closed 2026-11-29 by async-init commit `e1cdd68` on `fix/218-async-init`; `main` has no async workqueue and `v2.4.0-r9` release notes do not include it. Issue page and GitHub API now return 404; details preserved in `docs/ISSUES.md` and the earlier web cache. |
| #252 / PR #253 (`5a75694`) — 5.15+ `filename_parentat` ABI mismatch | Applies to 5.15 | Fixed in `v2.4.0-r7`. Not present in our `v2.3.0` fork (predates 2.4.0), so it is not exposed to that regression. |
| #257 — errno 61 `kallrecon discovery failed` | Possible on 5.15 | Fixed by syncing KallRecon `861480f`. Included after the fix. |
| #294 — errno 61 on 6.18, `v2.4.0-r9` | No (6.18) | Still open; no 5.15 evidence. |
| #110 (kstat UBSAN 6.12), #235 (lsm_hook 5.10), #271 (6.1 stack-protector), #292 (5.10 putname), #296 (6.12 VFS hidden-dir) | No | Other kernel versions. |
| #267, #238 — bootloops with uname spoofing / boot module | Not used | Avoid uname spoof and boot-time module features. |

### Independent platform corroboration

- `markatsos/android-gki-usb-wifi` documents UMS9230 stock 5.15.178
  (`5.15.178-android13-8-00012-g4ea0fcb5d130-ab13530115`) and the same
  `native_hang_monitor` 2 s module-load watchdog. Its USB Wi-Fi loader avoids the
  panic by disabling autoprobe and binding devices from sysfs. This confirms the
  2 s constraint is a platform behaviour, not an RMX3834-only fluke.

### What this means for our versions

- **Official `v2.4.0-r9` straight from upstream is not safe to load through the
  normal module path on this phone without an async-init workaround** — the 2 s
  Unisoc watchdog still applies, and r9 does not contain the #218 fix.
- **Our fork `fix/218-async-init-mte` (v2.3.0, commit `6762127`, upstream
  `3dd5db3` + MTE untag fix)** is the only artifact verified on device:
  `init_module` returns in ~0.8 s and async init completes ~5.7 s later. It is a
  fork, not an upstream release, and predates the 2.4.0 fixes. Keep that
  distinction in reports and do not present it as equivalent to r9.
- A longer-term clean option is rebasing the async-init + MTE untag changes onto
  `v2.4.0-r9` (or another maintained base), then re-verifying load timing and a
  real untethered doze test. In-kernel SUSFS is a separate build path (no external
  LKM) and has not been tested on this device.

## Sleep / doze evidence

### Our Dec 30 trace

- Deep suspend entry at ~59.57 s; CPUs 1–7 parked; tasks restored at ~60.10 s.
- `hang_debug/1..7` last feed at ~67.96–68.00 s; `hang_debug/0` continued to
  ~85.59 s; `cpu_feed_bitmap=0x1` against mask `0xff`.
- `sprd_wdt_fiq` pretimeout FIQ at ~88 s; reset at ~89.35 s.
- `susfs_guard_lkm(OE)` was loaded; no SUSFS Oops appears in the trace. WLAN
  logging continued to ~79.4 s. The immediate signature is Unisoc `sprd_wdf`
  per-CPU watchdog-feed failure after resume, not a SUSFS fault.
- Source: `docs/ISSUES.md` (ISS-001, ISS-005), decoded log in
  `/tmp/opencode/dec30/recreated/last_kmsg_1331.txt`, minidump
  `020_minidump_extend_sprd_wdt_fiq`.

### External SUSFS sleep reports

- `WildKernels/GKI_KernelSU_SUSFS#262`: OnePlus Ace 3 (Qualcomm, stock 5.15.180,
  in-kernel SUSFS v2.2.0) — deep-sleep immediate bootloop, closed without root
  cause. This is an analogous data point, not Unisoc proof.
- `simonpunk/susfs4ksu` GitLab issue search for Unisoc/suspend/watchdog returns
  nothing relevant.
- Conclusion: there is **no public report linking external SUSFS LKM to Unisoc
  `sprd_wdf` post-suspend reset**. SUSFS's known failures are load-time, hook ABI,
  bootloop, and runtime Oops classes.

## Same-phone / same-SoC community builds

- `dqn480999/rmx3834-aosp15-sukisu`: same RMX3834, custom 5.15.189 boot images
  with built-in SukiSU-Nova v3.0.0 + SUSFS v2.4.0. No kernel source and no
  long-doze test evidence; README notes an MGLRU memory-pressure panic and
  disables `lru_gen`. Not evidence of suspend stability.
- `ZXCPZHatert-RedFox-Dev/RMX3624_KERNEL_5.15.178-BETA-`: experimental GKI
  5.15.178 port for Realme C33 (RMX3624, T612/UMS9230). `/data` F2FS inlinecrypt
  is still a blocker; no SUSFS or doze-stability evidence.
- `ZXCPZHatert-RedFox-Dev/RMX3624-GKI-5.4-Kernel`: 5.4 kernel with SUSFS for the
  same SoC family — different kernel line, not applicable to 5.15.178.
- `waweruc302-gif/gki-susfs-build2`: Tecno Spark 10C (KI5K, T606/UMS9230),
  5.4.254 with SUSFS v1.5.5; notes hide rules do not persist across reboot. No
  deep-sleep report and not 5.15.
- `NTeditor` RMX3834 repos now return 404; an old 4PDA post references a
  5.4.254 `ksun-v3.0.0-susfs` build, which does not match this phone's 5.15.178
  kernel and is not usable as evidence.

## Attribution and next steps

User test (2027-01-01): removing `10-load-susfs-guard-lkm.sh` and testing left
the device with no random reboots. Combined with the earlier LKM-disabled short
pass and the 2026-12-27 in-kernel SUSFS reset, this attributes the resets to
SUSFS on this phone. The confounders (custom kernel config, non-stock
`vendor_boot`, earlier short/tethered checks) are not sufficient on their own.

What remains unknown:

1. Which SUSFS layer causes the post-resume `sprd_wdf` feeder starvation. On the
   LKM side: load-time state (async init workqueue, kprobe/LSM hooks, supercall)
   or runtime hooks. In-kernel SUSFS reset as well, so the trigger may be common
   SUSFS hook logic rather than the LKM wrapper alone.
2. Whether an official rebased LKM (`v2.4.0-r9` + async-init + MTE untag) still
   triggers it.
3. Which individual SUSFS feature/hook (SUS_PATH, SUS_MOUNT, SUS_KSTAT, etc.)
   is responsible.

Candidate paths, in increasing change size:

- **Keep the LKM disabled** — stable device, KernelSU-Next root without SUSFS
  hiding.
- **Instrument the LKM** (debug printk around suspend/resume hooks, or build
  variants with feature groups disabled one at a time) to find the specific
  layer that breaks `hang_debug` feeding.
- **Rebase the LKM fork** onto `v2.4.0-r9` (async-init + MTE untag) and test
  untethered doze again — still external LKM code; the 2.4.0 fixes may or may not
  affect the reset.
- **In-kernel SUSFS** on the KernelSU-Next kernel — was previously unstable on
  this device (see ISS-001), so revisit only with a specific code-level
  hypothesis, not as a clean fix.

No device action without user approval. Builds go through GitHub Actions only.
