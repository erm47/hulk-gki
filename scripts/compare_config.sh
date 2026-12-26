#!/usr/bin/env bash
# Compare a built kernel .config against the stock Realme Note 50 config.
# Usage: scripts/compare_config.sh /path/to/built/.config
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "usage: $0 <built-.config>" >&2
  exit 2
fi

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STOCK="$REPO/config/stock_defconfig"
BUILT="$1"

if [[ ! -f "$BUILT" ]]; then
  echo "error: built config not found: $BUILT" >&2
  exit 1
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/cmp-config.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

norm() {
  grep -E '^(# )?CONFIG_[A-Za-z0-9_]+' "$1" \
    | sed -E 's/^# (CONFIG_[A-Za-z0-9_]+) is not set/\1 is not set/' \
    | sort -u
}

norm "$STOCK" > "$TMP/stock"
norm "$BUILT" > "$TMP/built"

echo "== Only in STOCK (missing or different in built): =="
comm -23 "$TMP/stock" "$TMP/built" | sed 's/^/  /'

echo
echo "== Only in BUILT (added or different vs stock): =="
comm -13 "$TMP/stock" "$TMP/built" | sed 's/^/  /'

echo
echo "stock lines: $(wc -l < "$TMP/stock")  built lines: $(wc -l < "$TMP/built")"
echo "differing lines: $(comm -3 "$TMP/stock" "$TMP/built" | wc -l)"
