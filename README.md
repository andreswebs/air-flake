# air-flake

NixOS on a 2017 MacBook Air (MacBookAir7,2).

## What this is

The Wi-Fi chip in this MacBook Air (Broadcom BCM4360) only works with a proprietary driver, `wl`, that no Linux installer ships. A stock installer therefore boots with no network, on a machine that has no Ethernet port.

This flake gets around that by building two things from one configuration:

| Output  | What it is                                                                                                                                  |
| ------- | ------------------------------------------------------------------------------------------------------------------------------------------- |
| `.#air` | The installed system: a Wayland desktop (niri with Noctalia, or LXQt) on an encrypted disk, with the `wl` driver and Apple hardware support |
| `.#iso` | An installer image that carries the `wl` driver and the complete, pre-built `.#air` system                                                  |

Because the installer already holds the finished system, installing needs no network at all. The reasoning behind each choice is in [About this setup](docs/about.md).

The configuration names no user and holds no password: the installer asks for both. Anyone can build the image as it is and install it under their own name. To add your own packages and preferences, fork it, or extend it from a private flake as described in [About this setup](docs/about.md#a-public-base-and-a-private-layer).

## Before you start

- **The install erases the whole internal disk.** Back up anything you want to keep.
- You need a USB stick of 8 GB or more.
- You need Nix with flakes enabled, and a way to build for `x86_64-linux`: a Linux machine, or a remote builder reachable from your Mac.
- The `wl` driver has known, unpatched security flaws. Read the [security note](#security-note) first.

## Install

1. [Prepare the Mac](docs/prepare-the-mac.md): update macOS to get the final firmware, and check the hardware.
2. [Build the installer](docs/build-the-installer.md): build and test the image.
3. [Install NixOS](docs/install.md): flash the USB stick, boot it, run `install-air`, and check the result.

## After the install

- [Update the system](docs/update.md)
- [Troubleshooting](docs/troubleshooting.md)

## Repository layout

```txt
flake.nix                     inputs, default settings, outputs
hosts/air/configuration.nix   the installed system
hosts/air/hardware.nix        disk layout, encryption, initrd, swap
modules/bcm4360.nix           the wl driver, shared by the system and the installer
modules/desktop/              the desktop: niri + Noctalia or LXQt on labwc, greetd login
modules/installer.nix         installer image contents
scripts/install-air.bash      the install-air command that runs inside the installer
tests/install.nix             end-to-end install test in a virtual machine
docs/                         guides, background and reference
```

Details of each part are in the [Reference](docs/reference.md).

## Security note

`wl` is unmaintained and has unpatched remote-code-execution CVEs in its handshake parsing (CVE-2019-9501/9502). Use the Macbook Air only on networks you trust. [About this setup](docs/about.md#the-wi-fi-driver-and-its-risk) covers what that means and what can be done about it.

## Authors

**Andre Silva** - [@andreswebs](https://github.com/andreswebs)

## License

This project is licensed under the [Unlicense](UNLICENSE).
