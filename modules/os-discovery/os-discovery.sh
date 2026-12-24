#!/data/data/com.termux/files/usr/bin/bash
# LH2's Hack Kit - OS Discovery
# Version: 0.1.0
# Scope: IPv4 private subnet of the connected Wi-Fi only.

set -u

CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
RESET='\033[0m'

banner() {
    printf '%b\n' "${CYAN}"
    printf '  LH2\047s HACK KIT\n'
    printf '  OS DISCOVERY v0.1.0\n'
    printf '%b\n' "${RESET}"
    printf '%s\n' '----------------------------------------'
}

fail() {
    printf '%b[!] %s%b\n' "$RED" "$1" "$RESET" >&2
    exit 1
}

command -v nmap >/dev/null 2>&1 || fail "Nmap is missing. Run: pkg install nmap"
command -v ip >/dev/null 2>&1 || fail "iproute2 is missing. Run: pkg install iproute2"

# Android often blocks Termux from opening Netlink sockets. If Shizuku's
# Rish shell is available, use it only to READ interface/address/neighbour data.
RISH_BIN="$(command -v rish 2>/dev/null || true)"
run_ip() {
    if [ -n "$RISH_BIN" ]; then
        "$RISH_BIN" -c "ip $*" 2>/dev/null
    else
        ip "$@" 2>/dev/null
    fi
}

banner

# Detect the Wi-Fi interface using its global IPv4 address first.
# On some Android builds, Rish can read addresses but "ip link" is denied.
IFACE=""
WIFI_IFACE=""
if [ -n "$RISH_BIN" ]; then
    WIFI_IFACE="$("$RISH_BIN" -c 'getprop wifi.interface' 2>/dev/null || true)"
elif command -v getprop >/dev/null 2>&1; then
    WIFI_IFACE="$(getprop wifi.interface 2>/dev/null || true)"
fi

find_ipv4_interface() {
    local candidate output
    for candidate in "$@"; do
        [ -n "$candidate" ] || continue
        output="$(run_ip -o -4 addr show dev "$candidate" scope global 2>/dev/null || true)"
        if printf '%s\n' "$output" | grep -qE '[[:space:]]inet[[:space:]]+[0-9]+\.'; then
            IFACE="$candidate"
            ADDR_OUTPUT="$output"
            return 0
        fi
    done
    return 1
}

ADDR_OUTPUT=""
if [ -n "$WIFI_IFACE" ] && printf '%s' "$WIFI_IFACE" | grep -qE '^[a-zA-Z0-9_.:-]+$'; then
    find_ipv4_interface "$WIFI_IFACE" || true
fi

if [ -z "$IFACE" ]; then
    find_ipv4_interface wlan0 wlan1 || true
fi

[ -n "$IFACE" ] || fail "No active Wi-Fi interface with a global IPv4 address found. Check Wi-Fi and Rish/Shizuku permissions."

CIDR="$(printf '%s\n' "$ADDR_OUTPUT" | awk '{for (i=1;i<=NF;i++) if ($i=="inet") {print $(i+1); exit}}')"
[ -n "$CIDR" ] || fail "No IPv4 address found on $IFACE. Make sure Wi-Fi is connected and Rish/Shizuku is running."

# Restrict discovery to RFC1918 private IPv4 ranges.
case "$CIDR" in
    10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[0-1].*) ;;
    *) fail "Refusing to scan non-private address range: $CIDR" ;;
esac

printf '%b[+] Interface:%b %s\n' "$GREEN" "$RESET" "$IFACE"
printf '%b[+] Local range:%b %s\n' "$GREEN" "$RESET" "$CIDR"
printf '%b[+] Scan scope:%b local subnet only\n\n' "$GREEN" "$RESET"

TMP_DIR="$(mktemp -d 2>/dev/null)" || fail "Could not create temporary directory."
trap 'rm -rf "$TMP_DIR"' EXIT HUP INT TERM
DISCOVERY_OUT="$TMP_DIR/discovery.txt"
HOSTS_TSV="$TMP_DIR/hosts.tsv"

printf '%s\n' '[*] Discovering active devices...'
if ! nmap -sn -R "$CIDR" -oN "$DISCOVERY_OUT" >/dev/null 2>&1; then
    # Retry with DNS resolution enabled; some Nmap builds handle -R differently.
    nmap -sn -R "$CIDR" -oN "$DISCOVERY_OUT" >/dev/null 2>&1 ||
        fail "Nmap discovery failed. Check your Wi-Fi connection and permissions."
fi

# Convert Nmap host blocks into: IP<TAB>hostname<TAB>MAC<TAB>manufacturer.
awk '
function flush() {
    if (ip != "") {
        print ip "|" host "|" mac "|" vendor
    }
}
 /^Nmap scan report for / {
    flush()
    line = substr($0, 22)
    ip = line
    host = ""
    mac = ""
    vendor = "Unknown"
    if (line ~ /\([0-9][0-9.]*\)$/) {
        ip = line
        sub(/^.*\(/, "", ip)
        sub(/\)$/, "", ip)
        host = line
        sub(/ \([0-9][0-9.]*\)$/, "", host)
    }
 }
 /^MAC Address:/ {
    mac = $3
    if (index($0, "(") > 0) {
        vendor = substr($0, index($0, "(") + 1)
        sub(/\).*$/, "", vendor)
    }
 }
 END { flush() }
' "$DISCOVERY_OUT" > "$HOSTS_TSV"

if [ ! -s "$HOSTS_TSV" ]; then
    printf '%b[!] No active devices found.%b\n' "$YELLOW" "$RESET"
    exit 0
fi

OUI_DB="$PREFIX/share/nmap/nmap-mac-prefixes"
IEEE_DB_DIR="$PREFIX/share/lh2-hack-kit/ieee"

lookup_vendor() {
    local mac="$1"
    local hex prefix found db
    hex="$(printf '%s' "$mac" | tr -d ':-' | tr '[:lower:]' '[:upper:]')"
    prefix="$(printf '%s' "$hex" | cut -c1-6)"
    [ -n "$prefix" ] || return 1

    # First use the same compact OUI database as Nmap.
    if [ -r "$OUI_DB" ]; then
        found="$(awk -v p="$prefix" 'toupper($1) == p { $1=""; sub(/^[[:space:]]+/, ""); print; exit }' "$OUI_DB")"
        if [ -n "$found" ]; then
            printf '%s\\n' "$found"
            return 0
        fi
    fi

    # IEEE also assigns 28-bit (MA-M) and 36-bit (MA-S) blocks.
    # Nmap's classic file only represents 24-bit MA-L assignments.
    local ieee_files=()
    for db in "$IEEE_DB_DIR"/*.csv; do
        [ -f "$db" ] && ieee_files+=("$db")
    done
    [ "${#ieee_files[@]}" -gt 0 ] || return 1

    awk -F '' -v mac="$hex" '
    function csv_fields(line, fields,    i,c,n,quoted,value) {
        n=1; quoted=0; value=""
        for (i=1; i<=length(line); i++) {
            c=substr(line,i,1)
            if (c=="\\\"") {
                if (quoted && substr(line,i+1,1)=="\\\"") {
                    value=value "\\\""; i++
                } else {
                    quoted=!quoted
                }
            } else if (c=="," && !quoted) {
                fields[n++]=value
                value=""
            } else {
                value=value c
            }
        }
        fields[n]=value
        return n
    }
    FNR > 1 {
        delete f
        csv_fields($0, f)
        assignment=toupper(f[2])
        gsub(/[-:]/, "", assignment)
        if (assignment ~ /^[0-9A-F]+$/ &&
            (length(assignment)==6 || length(assignment)==7 || length(assignment)==9) &&
            substr(mac,1,length(assignment))==assignment &&
            length(assignment)>best_len) {
            best_len=length(assignment)
            best=f[3]
            gsub(/^"|"$/, "", best)
        }
    }
    END {
        if (best!="") print best
    }' "${ieee_files[@]}"
}

identify_os() {
    local target="$1"
    local output detected

    # OS fingerprinting needs raw-packet privileges and enough TCP responses.
    # On stock Android/Termux it may be unavailable; report that honestly.
    output="$(nmap -O -F -Pn --osscan-limit --max-retries 1 --host-timeout 20s -T3 "$target" 2>&1 || true)"

    detected="$(printf '%s\n' "$output" | sed -n -e 's/^OS details: //p' -e 's/^Running: //p' | head -n 1)"
    if [ -z "$detected" ]; then
        detected="$(printf '%s\n' "$output" | sed -n 's/^Aggressive OS guesses: //p' | head -n 1)"
    fi

    if [ -n "$detected" ]; then
        printf '%s' "$detected"
    elif printf '%s\n' "$output" | grep -qiE 'requires root|raw socket|operation not permitted|failed to open'; then
        printf '%s' "Unknown (packet permissions unavailable)"
    else
        printf '%s' "Unknown (insufficient fingerprint)"
    fi
}

count=0
while IFS='|' read -r ip_addr hostname mac vendor; do
    [ -n "$ip_addr" ] || continue
    count=$((count + 1))

    # If Nmap could not expose the MAC, consult Android's neighbour table.
    if [ -z "$mac" ]; then
        neighbour="$(run_ip neigh show "$ip_addr" dev "$IFACE" 2>/dev/null || true)"
        mac="$(printf '%s\n' "$neighbour" | awk '{for (i=1;i<=NF;i++) if ($i=="lladdr") {print $(i+1); exit}}')"
    fi

    if [ -n "$mac" ] && [ "$vendor" = "Unknown" ]; then
        oui_vendor="$(lookup_vendor "$mac" 2>/dev/null || true)"
        [ -n "$oui_vendor" ] && vendor="$oui_vendor"
    fi

    [ -n "$hostname" ] || hostname="Not advertised"
    [ -n "$mac" ] || mac="Unavailable"
    os_name="$(identify_os "$ip_addr")"

    printf '\n%bDEVICE %02d%b\n' "$CYAN" "$count" "$RESET"
    printf '  IP           : %s\n' "$ip_addr"
    printf '  Hostname     : %s\n' "$hostname"
    printf '  MAC          : %s\n' "$mac"
    printf '  Manufacturer : %s\n' "$vendor"
    printf '  OS           : %s\n' "$os_name"
    printf '%s\n' '----------------------------------------'
done < "$HOSTS_TSV"

printf '\n%b[+] Discovery complete.%b Found %d device(s).\n' "$GREEN" "$RESET" "$count"
printf '%b[i] OS names and manufacturers are estimates; unknown is better than a guess.%b\n' "$YELLOW" "$RESET"
