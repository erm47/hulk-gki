#!/usr/bin/env bash
# Dump baseline facts from the stock Realme Note 50 boot image (read-only).
# Usage: scripts/stock_kernel_info.sh [path-to-dump-dir]
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEFAULT_DUMP="/mnt/core_jade/android_snapshot/realme note 50 backup (A15) (ERM phone)"
DUMP="${1:-$DEFAULT_DUMP}"
BOOT="$DUMP/boot_a"
STOCK_CFG="$REPO/config/stock_defconfig"

if [[ ! -f "$BOOT" ]]; then
  echo "error: boot image not found: $BOOT" >&2
  exit 1
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/stock-kernel-info.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

echo "== boot image =="
unpack_bootimg --boot_img "$BOOT" --out "$TMP"

echo
echo "== kernel banner =="
strings -a "$TMP/kernel" | grep -m1 -E '^Linux version 5\.15' || true

echo
echo "== vermagic =="
strings -a "$TMP/kernel" | grep -m1 -E ' SMP (preempt|mod_unload).* (aarch64|arm64)$' || true

echo
echo "== embedded config (IKCONFIG) =="
python3 - "$TMP/kernel" "$STOCK_CFG" <<'PY'
import gzip, hashlib, sys

kernel_path, stock_cfg_path = sys.argv[1], sys.argv[2]
data = open(kernel_path, "rb").read()
start = data.find(b"IKCFG_ST")
end = data.find(b"IKCFG_ED")
if start < 0 or end < 0 or end <= start:
    print("no embedded IKCONFIG found")
    sys.exit(0)

blob = data[start + 8:end]
try:
    cfg = gzip.decompress(blob)
except Exception as exc:
    print(f"could not decompress embedded config: {exc}")
    sys.exit(0)

print(f"IKCFG_ST offset: {start}, IKCFG_ED offset: {end}")
print(f"config bytes: {len(cfg)}")
lines = cfg.decode("utf-8", "replace").splitlines()
if len(lines) > 2:
    print(f"header: {lines[2]}")
try:
    stock = open(stock_cfg_path, "rb").read()
except FileNotFoundError:
    print(f"stock config file missing: {stock_cfg_path}")
    sys.exit(0)

h_emb = hashlib.sha256(cfg).hexdigest()
h_stk = hashlib.sha256(stock).hexdigest()
print(f"embedded sha256: {h_emb}")
print(f"repo     sha256: {h_stk}")
print("match: YES" if cfg == stock else "match: NO")
PY
