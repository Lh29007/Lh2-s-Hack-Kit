#!/data/data/com.termux/files/usr/bin/bash
set -eu

command -v pkg >/dev/null 2>&1 || {
    printf '%s\n' "This installer must be run inside Termux."
    exit 1
}

printf '%s\n' "[*] Installing requirements..."
pkg install -y nmap iproute2 curl mdns-scan coreutils

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)"
chmod +x "$ROOT/lh2-hack-kit" \
    "$ROOT/modules/os-discovery/os-discovery.sh" \
    "$ROOT/modules/service-discovery/service-discovery.sh"

printf '\n%s\n' "[+] LH2's Hack Kit is ready."
printf '%s\n' "Run OS Discovery: bash \"$ROOT/lh2-hack-kit\""
printf '%s\n' "Run Service Discovery: bash \"$ROOT/lh2-hack-kit\" services"
