<h1 align="center">
  <img src="./assets/hulk-gki-logo.png" alt="hulk-gki logo" width="96" height="96"><br>
  hulk-gki
</h1>

<p align="center">Custom Android GKI 2.0 kernel builds for the Realme Note 50 (<code>RMX3834</code>, Unisoc T612).</p>

The `main` branch provides this repository overview. Device-specific
kernel sources, documentation, workflows, and setup instructions are
maintained on separate branches.

## Branches

| Branch | Purpose |
| --- | --- |
| [`main`](https://github.com/erm47/hulk-gki/tree/main) | Repository overview and entry point. |
| [`realme-note50-gki-ksu`](https://github.com/erm47/hulk-gki/tree/realme-note50-gki-ksu) | Realme Note 50 GKI 2.0 kernel builds with KernelSU-Next and an external SUSFS guard loadable kernel module. |

## Releases

Published builds are available on the
[Releases](https://github.com/erm47/hulk-gki/releases) page.

The current Realme Note 50 release is
[`android13-5.15.178_r00-KernelSU-Next`](https://github.com/erm47/hulk-gki/releases/tag/android13-5.15.178_r00-KernelSU-Next).
It includes KernelSU-Next, the SUSFS loadable kernel module, the Manager
APK, loader script, configuration, and checksums.

## Getting started

- **Realme Note 50:** Review the
  [`realme-note50-gki-ksu` README](https://github.com/erm47/hulk-gki/blob/realme-note50-gki-ksu/README.md)
  for release contents, flashing instructions, SUSFS setup, verification
  steps, and limitations.
- **Documentation:** Browse the
  [`realme-note50-gki-ksu/docs`](https://github.com/erm47/hulk-gki/tree/realme-note50-gki-ksu/docs)
  directory for setup notes and test records.

## Status

These are experimental custom kernel builds. Test them only on an
appropriate device and retain a stock `boot_a` backup for recovery.
The repository does not perform any flashing automatically.
