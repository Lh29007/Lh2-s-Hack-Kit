#!/data/data/com.termux/files/usr/bin/bash
# Download the official IEEE MAC address registries for offline vendor lookup.

set -eu

command -v curl >/dev/null 2>&1 || {
    printf '%s\n' "[!] curl is required. Install it with: pkg install curl" >&2
    exit 1
}

: "${PREFIX:?Run this script inside Termux}"

DEST="$PREFIX/share/lh2-hack-kit/ieee"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT HUP INT TERM

download_registry() {
    name="$1"
    url="$2"
    printf '[*] Downloading %s...\n' "$name"
    curl -fLsS --retry 2 --connect-timeout 15 "$url" -o "$TMP/$name"
    grep -q '^Registry,Assignment,' "$TMP/$name" || {
        printf '[!] Invalid IEEE registry: %s\n' "$name" >&2
        exit 1
    }
}

download_registry oui.csv 'https://standards-oui.ieee.org/oui/oui.csv'
download_registry mam.csv 'https://standards-oui.ieee.org/oui28/mam.csv'
download_registry oui36.csv 'https://standards-oui.ieee.org/oui36/oui36.csv'

mkdir -p "$DEST"
mv -f "$TMP/oui.csv" "$DEST/oui.csv"
mv -f "$TMP/mam.csv" "$DEST/mam.csv"
mv -f "$TMP/oui36.csv" "$DEST/oui36.csv"

printf '\n[+] IEEE registries updated. Offline manufacturer lookup is ready.\n'
printf '[i] Data directory: %s\n' "$DEST"
