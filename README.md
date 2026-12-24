# LH2's Hack Kit

A small, modular Android toolkit built around Termux.

## Modules

### OS Discovery

Discovers active devices on the **private Wi-Fi subnet of the phone** and displays:

- Local IPv4 address
- Hostname, when advertised
- MAC address, when Android/Nmap exposes it
- Manufacturer, using the local Nmap database plus optional IEEE MA-L, MA-M and MA-S registries
- Estimated operating system, when Nmap can obtain a usable fingerprint
- Cached IPv4 neighbours from Android's Wi-Fi neighbour table, including their state (`STALE`, `REACHABLE`, etc.)

Nmap-discovered devices are marked `ACTIVE`. Cached neighbours are listed separately and are not treated as confirmed online: a `STALE` entry only means Android has a cached neighbour record. Cached neighbours are not OS-fingerprinted.

OS and manufacturer identification are best-effort. Devices may hide their hostname or MAC address, and OS fingerprinting may be unavailable on stock Android because it requires raw-packet privileges and enough TCP responses. The module reports unknown rather than inventing a result.

### Service Discovery

Uses the Termux `mdns-scan` package to listen for DNS-SD/mDNS service announcements on the local network.

- Lists service instance names and advertised service types
- Removes duplicate announcements during the same scan
- Uses a bounded listening window (12 seconds by default, configurable up to 60)
- Does not require root, Python, or raw packet privileges

mDNS announcements are not a complete device inventory and do not prove that an advertised service is reachable. Several services may belong to the same device.

## Requirements

- Android with Termux
- Termux packages: `nmap`, `iproute2`, `curl`, `mdns-scan` and `coreutils`
- Wi-Fi connection to a network you are authorized to inspect

## Install

Clone the repository in Termux, then run:

```sh
pkg install git
git clone https://github.com/Lh29007/Lh2-s-Hack-Kit.git
cd Lh2-s-Hack-Kit
bash install.sh
```

## Run

Run OS Discovery (default):

```sh
bash ./lh2-hack-kit
```

Run Service Discovery:

```sh
bash ./lh2-hack-kit services
```

Choose a scan duration in seconds (1-60):

```sh
bash ./lh2-hack-kit services 20
```

The service scan listens for local multicast DNS announcements. It does not scan public IP ranges.

## Update manufacturer data (optional)

The OS Discovery module works offline with Nmap's bundled OUI database. To add the official IEEE MA-L, MA-M and MA-S registries for more complete offline lookups, run this once while connected to the Internet:

```sh
bash ./modules/os-discovery/update-oui.sh
```

The downloaded registries are stored under Termux's shared data directory and reused offline. They are not written into Nmap's package files.

## Shizuku

Shizuku is not required for basic local discovery. It does not automatically grant root or raw-packet capabilities to Termux, so Nmap OS fingerprinting can still be unavailable on an unrooted device.

## Project status

Early development.

- OS Discovery: **0.2.0**
- Service Discovery: **0.1.0**
