# LH2's Hack Kit

A small, modular Android toolkit built around Termux.

## Current module

### OS Discovery

Discovers active devices on the **private Wi-Fi subnet of the phone** and displays:

- Local IPv4 address
- Hostname, when advertised
- MAC address, when Android/Nmap exposes it
- Manufacturer, using the local Nmap database plus optional IEEE MA-L, MA-M and MA-S registries
- Estimated operating system, when Nmap can obtain a usable fingerprint

OS and manufacturer identification are best-effort. Devices may hide their hostname or MAC address, and OS fingerprinting may be unavailable on stock Android because it requires raw-packet privileges and enough TCP responses. The module reports unknown rather than inventing a result.

## Requirements

- Android with Termux
- Termux packages: `nmap`, `iproute2` and `curl`
- Wi-Fi connection to the network you are authorized to inspect

## Install

Clone the repository in Termux, then run:

```sh
pkg update
pkg install git
git clone https://github.com/Lh29007/Lh2-s-Hack-Kit.git
cd Lh2-s-Hack-Kit
bash install.sh
```

## Update manufacturer data (optional)

The module works offline with Nmap's bundled OUI database. To add the official IEEE MA-L, MA-M and MA-S registries for more complete offline lookups, run this once while connected to the Internet:

```sh
bash ./modules/os-discovery/update-oui.sh
```

The downloaded registries are stored under Termux's shared data directory and reused offline. They are not written into Nmap's package files.

## Run

```sh
bash ./lh2-hack-kit
```

The scan is restricted to the phone's detected private IPv4 subnet. It does not scan public IP ranges.

## Shizuku

Shizuku is not required for basic local discovery. It does not automatically grant root or raw-packet capabilities to Termux, so Nmap OS fingerprinting can still be unavailable on an unrooted device.

## Project status

Early development. Current module: **OS Discovery 0.1.1**.
