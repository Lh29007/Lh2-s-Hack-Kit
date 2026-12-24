#!/data/data/com.termux/files/usr/bin/bash
# LH2's Hack Kit - Service Discovery
# Uses mdns-scan to list DNS-SD services announced on the local network.

set -u

CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
RESET='\033[0m'

fail() {
    printf '%b[!] %s%b\n' "$RED" "$1" "$RESET" >&2
    exit 1
}

DURATION="${1:-12}"
case "$DURATION" in
    ''|*[!0-9]*) fail "Usage: $0 [duration-seconds: 1-60]" ;;
esac
(( DURATION >= 1 && DURATION <= 60 )) || fail "Duration must be between 1 and 60 seconds."

command -v mdns-scan >/dev/null 2>&1 || fail "mdns-scan is missing. Run: pkg install mdns-scan"
command -v timeout >/dev/null 2>&1 || fail "timeout is missing. Run: pkg install coreutils"

printf '%b\n' "$CYAN"
printf '%s\n' "  LH2'S HACK KIT"
printf '%s\n' "  SERVICE DISCOVERY v0.1.0"
printf '%b\n' "$RESET"
printf '%s\n' '----------------------------------------'
printf '%b[+] Method:%b mDNS / DNS-SD\n' "$GREEN" "$RESET"
printf '%b[+] Duration:%b %s seconds\n' "$GREEN" "$RESET" "$DURATION"
printf '%b[+] Scope:%b local multicast discovery only\n\n' "$GREEN" "$RESET"

TMP_DIR="$(mktemp -d 2>/dev/null)" || fail "Could not create temporary directory."
trap 'rm -rf "$TMP_DIR"' EXIT HUP INT TERM
RAW_FILE="$TMP_DIR/mdns.txt"
RESULT_FILE="$TMP_DIR/services.tsv"

printf '%s\n' '[*] Listening for services...'
scan_status=0
timeout --signal=INT --kill-after=2s "${DURATION}s" mdns-scan >"$RAW_FILE" 2>/dev/null || scan_status=$?

# mdns-scan normally runs until interrupted. Exit status 124/130 is expected
# when the requested listening window ends.
awk '
/^\+ / {
    entry = substr($0, 3)
    if (entry == "" || seen[entry]++) next

    instance = entry
    sub(/\._.*/, "", instance)

    suffix = entry
    if (instance != entry) {
        sub("^" instance, "", suffix)
        sub(/^\._/, "", suffix)
    } else {
        suffix = "(service announcement)"
    }

    if (suffix == "") suffix = "(unknown service)"
    printf "%s\t%s\n", instance, suffix
}
' "$RAW_FILE" > "$RESULT_FILE"

if [ ! -s "$RESULT_FILE" ]; then
    printf '%b[!] No mDNS services were discovered during this scan.%b\n' "$YELLOW" "$RESET"
    printf '%s\n' '[i] This does not mean that no devices are connected.'
    exit 0
fi

count=0
while IFS="$(printf '\t')" read -r instance service; do
    [ -n "$instance" ] || instance="Service announcement"
    count=$((count + 1))
    printf '\n%bSERVICE %02d%b\n' "$CYAN" "$count" "$RESET"
    printf '  Instance : %s\n' "$instance"
    printf '  Type     : %s\n' "$service"
done < "$RESULT_FILE"

printf '\n%b[+] Discovery complete.%b %d unique service announcement(s).\n' "$GREEN" "$RESET" "$count"
printf '%b[i] mDNS lists advertised services, not a complete list of devices or proof that a service is reachable.%b\n' "$YELLOW" "$RESET"
