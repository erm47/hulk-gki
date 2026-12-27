# hulk-gki

Custom Android GKI 2.0 kernel builds for **Realme Note 50** (`RMX3834` / Unisoc T612, board `ums9230_hulk`) and related experiments.

This `main` branch is the repository entry page only. Kernel sources, documentation, CI workflows and setup notes live on the device/flavor branches.

---

## Branches

| Branch | Purpose |
|--------|---------|
| [`realme-note50-gki-ksu`](https://github.com/erm47/hulk-gki/tree/realme-note50-gki-ksu) | **Active** — Realme Note 50 (`RMX3834`) GKI 2.0 kernel: KernelSU-Next + external SUSFS guard LKM. In-kernel SUSFS support was stripped out because it was buggy; SUSFS is provided by the external async-init guard LKM (`GKI-LKM`). |
| [`main`](https://github.com/erm47/hulk-gki/tree/main) | General repository entry point (this page). |

---

## Releases

Published builds are on the [Releases](https://github.com/erm47/hulk-gki/releases) page.

- **Current Realme Note 50 build:** [`android13-5.15.178_r00-KernelSU-Next`](https://github.com/erm47/hulk-gki/releases/tag/android13-5.15.178_r00-KernelSU-Next) — KernelSU-Next + SUSFS LKM (`boot-kernelsu-next.img`, matching Manager APK, `susfs_guard_lkm-fix218.ko`, loader script, config, checksums).

---

## Getting started

- **Realme Note 50:** see the [`realme-note50-gki-ksu` README](https://github.com/erm47/hulk-gki/blob/realme-note50-gki-ksu/README.md) for release contents, fastbootd flashing, SUSFS LKM setup and verification, and limitations.
- **Detailed notes / test log:** [`realme-note50-gki-ksu/docs/`](https://github.com/erm47/hulk-gki/tree/realme-note50-gki-ksu/docs)

---

## Status

Experimental custom kernel builds. Test on your own device and keep a stock `boot_a` backup for recovery. Nothing is flashed automatically.
