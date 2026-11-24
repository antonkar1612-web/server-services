#!/bin/bash
set -euo pipefail
TELEGRAM_URL="https://raw.githubusercontent.com/lord-alfred/ipranges/main/telegram/ipv4.txt"
META_URL="https://raw.githubusercontent.com/lord-alfred/ipranges/main/facebook/ipv4.txt"
CHATGPT_FILE="$(dirname "$0")/chatgpt-ips.txt"
OUT="${OUT:-/var/lib/wg-manager/allowed-ips.txt}"
TMP=$(mktemp)
trap 'rm -f "$TMP"' EXIT

curl -fsSL "$TELEGRAM_URL" >> "$TMP"
echo >> "$TMP"
curl -fsSL "$META_URL" >> "$TMP"
echo >> "$TMP"
cat "$CHATGPT_FILE" >> "$TMP"

python3 - "$TMP" "$OUT" <<'PY'
import sys, ipaddress
src, dst = sys.argv[1], sys.argv[2]
nets = []
for line in open(src):
    line = line.strip()
    if not line or line.startswith("#"):
        continue
    nets.append(ipaddress.ip_network(line))
collapsed = list(ipaddress.collapse_addresses(nets))
out = ", ".join(str(n) for n in collapsed)
with open(dst, "w") as f:
    f.write(out)
print(f"before: {len(nets)} prefixes -> after: {len(collapsed)} prefixes, {len(out)} chars")
PY

chmod 600 "$OUT"
echo "[$(date)] updated: $(wc -c < "$OUT") bytes"
