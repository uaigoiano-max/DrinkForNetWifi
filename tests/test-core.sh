#!/bin/sh
# Optional OpenWrt smoke test. It skips cleanly when Lua is not installed.
set -eu

LUA="${LUA:-}"
if [ -z "$LUA" ]; then
    for candidate in lua lua5.4 lua5.3 lua5.2 lua5.1 luajit; do
        if command -v "$candidate" >/dev/null 2>&1; then
            LUA="$candidate"
            break
        fi
    done
fi
if [ -z "$LUA" ] || ! command -v sha256sum >/dev/null 2>&1; then
    echo "SKIP: lua and sha256sum are required for the OpenWrt smoke test"
    exit 0
fi

ROOT=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
STATE="$ROOT/tests/.drinkfornet-state"
rm -rf "$STATE"
mkdir -p "$STATE"
export DRINKFORNET_STATE_DIR="$STATE"
export DRINKFORNET_DB="$STATE/vouchers.tsv"
export DRINKFORNET_AUDIT="$STATE/audit.log"
CORE="$ROOT/openwrt/usr/libexec/drinkfornet-core.lua"
trap 'rm -rf "$STATE"' EXIT INT TERM

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

ALPHABET='ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
TOKEN_PATTERN="^DFN-[$ALPHABET]{8}-[$ALPHABET]{8}-[$ALPHABET]{8}$"

generated=$("$LUA" "$CORE" generate 2)
line_count=$(printf '%s\n' "$generated" | wc -l | tr -d ' ')
[ "$line_count" -eq 2 ] || fail "generate 2 did not return two vouchers"

token1=$(printf '%s\n' "$generated" | awk -F '\t' 'NR == 1 { print $1 }')
id1=$(printf '%s\n' "$generated" | awk -F '\t' 'NR == 1 { print $2 }')
token2=$(printf '%s\n' "$generated" | awk -F '\t' 'NR == 2 { print $1 }')
id2=$(printf '%s\n' "$generated" | awk -F '\t' 'NR == 2 { print $2 }')

printf '%s\n' "$token1" | grep -Eq "$TOKEN_PATTERN" || fail "token format is not DFN-XXXXXXXX-XXXXXXXX-XXXXXXXX"
printf '%s\n' "$token2" | grep -Eq "$TOKEN_PATTERN" || fail "second token format is invalid"
[ "$token1" != "$token2" ] || fail "generated tokens are not unique"

"$LUA" "$CORE" activate "$token1" >/dev/null
if "$LUA" "$CORE" activate "$token1" >/dev/null 2>&1; then
    fail "voucher was reusable"
fi
if "$LUA" "$CORE" activate "DFN-INVALID" >/dev/null 2>&1; then
    fail "invalid voucher was accepted"
fi
if "$LUA" "$CORE" generate 0 >/dev/null 2>&1; then
    fail "generate 0 was accepted"
fi
if "$LUA" "$CORE" generate 101 >/dev/null 2>&1; then
    fail "generate 101 was accepted"
fi

"$LUA" "$CORE" status --json | grep -q '"active":1' || fail "status did not report one active voucher"
"$LUA" "$CORE" list --json | grep -q "\"id\":\"$id1\",\"state\":\"ACTIVE\"" || fail "list did not report the active voucher"

"$LUA" "$CORE" revoke "$id1" >/dev/null
if "$LUA" "$CORE" activate "$token1" >/dev/null 2>&1; then
    fail "revoked voucher was accepted"
fi
"$LUA" "$CORE" list --json | grep -q "\"id\":\"$id1\",\"state\":\"REVOKED\"" || fail "list did not report the revoked voucher"

"$LUA" "$CORE" activate "$token2" >/dev/null
awk -F '\t' -v OFS='\t' -v id="$id2" '$1 == id { $6 = 1 } { print }' "$STATE/vouchers.tsv" > "$STATE/vouchers.tmp"
mv "$STATE/vouchers.tmp" "$STATE/vouchers.tsv"
"$LUA" "$CORE" reconcile >/dev/null
"$LUA" "$CORE" list --json | grep -q "\"id\":\"$id2\",\"state\":\"EXPIRED\"" || fail "expired voucher was not reconciled"
if "$LUA" "$CORE" activate "$token2" >/dev/null 2>&1; then
    fail "expired voucher was accepted"
fi

grep -q 'REVOKED' "$STATE/vouchers.tsv" || fail "state file does not contain the revoked record"
grep -q 'EXPIRED' "$STATE/vouchers.tsv" || fail "state file does not contain the expired record"
test -s "$STATE/audit.log" || fail "audit log is empty"
if grep -q "$token1" "$STATE/audit.log" || grep -q "$token2" "$STATE/audit.log"; then
    fail "audit log leaked a voucher value"
fi

echo "OpenWrt core smoke test passed"
