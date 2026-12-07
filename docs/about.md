# About this setup

This page explains why the configuration is built the way it is. It contains no steps. For those, start from the [README](../README.md).

## The problem with this laptop

The 2017 MacBook Air is a good Linux machine in every respect but one. Its Wi-Fi chip, the Broadcom BCM4360, has no working open-source driver. The only driver is `wl`, a proprietary module that Broadcom stopped maintaining years ago. Every Linux distribution that supports this chip uses the same module.

That creates a circular problem. The driver has to be downloaded, the laptop has no Ethernet port, and the installer has no Wi-Fi until the driver is present.

## Why NixOS

Any distribution can be made to work with a USB network adapter and some patience. NixOS is better in that it removes the circular problem instead of working around it:

- The driver can be built into the installer image itself, so Wi-Fi works in the live session.
- The complete target system can be built ahead of time, on another machine, and carried inside the image. The laptop never has to download or compile anything.
- The whole thing can be test-built before it touches the laptop. If the driver does not compile against a kernel, that is discovered at a desk and not halfway through an install.
- Every update is a new generation alongside the old one. When a kernel update breaks the driver, the previous generation is still in the boot menu.

The last point matters more than usual on this hardware, because an out-of-tree, unmaintained driver is exactly the kind of thing that breaks on update.

## An installer that carries the finished system

The usual NixOS install evaluates a configuration on the target machine and downloads what it needs. This one does neither. The image contains the already-built system, and `install-air` hands that exact system to `nixos-install`.

Two consequences follow. The install is offline and fast. And what gets installed is byte for byte what was built and tested, not a fresh evaluation that might differ.

It also puts a constraint on the configuration: nothing in it may depend on facts that are only known at install time. That is why the disk is referred to by names that `install-air` creates (a partition named `cryptroot`, a filesystem labelled `BOOT`) and never by UUIDs, which do not exist until the disk is formatted.

## Encryption, and where the password comes from

A laptop that travels can be lost. The root partition is therefore encrypted with LUKS, and only the small boot partition is left readable. The passphrase is typed at each boot. There is no hardware key store to tie it to: this model has no TPM and no T2 chip.

TRIM commands are allowed through the encryption layer. That tells someone who images the disk which blocks are unused, though nothing about their content. On an SSD of this age the benefit to speed and lifespan was judged worth it.

There is no swap partition and no hibernation. Swap is compressed memory only. Hibernation would need encrypted swap sized to the RAM, and it is unreliable on Apple hardware of this period, so the simpler layout won. The cost is that a suspended laptop that runs out of battery loses its session.

The user account is created by the installer, on the target disk, and appears nowhere else: neither the name nor the password is in the configuration. This follows from publishing the repository. A password or its hash in the configuration would be public and would be baked into every image built from it. A username would tie the image to one person. Leaving both out means one image installs for anyone.

The cost is that the account is not declared in the configuration. NixOS allows this: accounts it did not create are left alone across rebuilds. A configuration that later declares a user with the same name adopts the existing account, with its files and user id.

## Why the release is pinned

The flake tracks `nixos-26.05` and commits its lock file. Newer nixpkgs has a regression in how out-of-tree kernel modules are collected (nixpkgs issue 575192), and `wl` fails to build there.

This has a real cost. Support for 26.05 ends on 2026-12-31, and after that date the system stops receiving security updates until the move to a newer release is possible. The move is made only when the system builds and the install test passes on the new release. Staying on a working, slightly stale system was preferred over carrying a private patch to the kernel module machinery.

For the same reason the configuration uses the default long-term kernel and not the latest one. New kernels are where `wl` breaks first.

## Updates go through the repository

The MacBook Air is a dual-core machine running on a battery, and it has no builder to fall back on. If it updated itself, it would compile the driver on its own, and a failure would be found on the one machine that depends on the result.

So updates are prepared elsewhere: the lock file is bumped and the system is built where a builder is available, and only a version that builds is pushed. The laptop then applies what the repository says. Nothing changes on it unattended.

## The Wi-Fi driver and its risk

`wl` has publicly known remote-code-execution flaws in how it parses the Wi-Fi handshake (CVE-2019-9501 and CVE-2019-9502). They will not be fixed. An attacker within radio range, operating a malicious access point, may be able to run code in the kernel. Disk encryption does not help against this.

For now the risk is accepted and stated plainly, and the configuration does nothing special about it beyond the NixOS defaults: the firewall is on and no network services listen.

Hardening that is planned but not done:

- Turning Wi-Fi off with `rfkill` as a habit in places where the networks are not trusted.
- Randomising the MAC address while scanning and per network, if `wl` tolerates it.
- Limiting automatic connection to known networks.
- The real fix: a small USB Wi-Fi adapter with a driver that is part of the kernel, used day to day, with `wl` kept only for installation and emergencies. That would remove both the security exposure and the reason the release is pinned.

## The desktop

The desktop runs on Wayland, with no X server. A text login screen (greetd with tuigreet) starts one of two sessions, chosen by `settings.desktop`:

- **niri with Noctalia** (the default). niri is a scrolling-tiling compositor: windows sit in columns on a strip that scrolls sideways, and opening a window never shrinks the others. That suits a 1440×900 screen better than classic tiling. Noctalia is a desktop shell written in C++ without Qt or GTK. In one process it provides the bar, launcher, notifications, lock screen, idle handling, on-screen indicators, and the Wi-Fi, Bluetooth, audio and power panels. That removes the usual objection to a tiling compositor: nothing is left to assemble by hand.
- **LXQt on labwc**. The previous desktop, moved from X11 to LXQt's own Wayland session, with labwc, an Openbox-like stacking compositor. It is the conservative choice: floating windows, a classic panel and LXQt's settings applications.

By default, the other desktop is built too (`settings.fallbackDesktop`) and gets its own boot menu entry. It is a safety net while the default one is being tried, and it costs disk space and installer image size. Set it to `null` once it is no longer wanted.

GNOME and Plasma work on this hardware but are heavy for 8 GB of memory and a dual-core processor.

The niri configuration lives in `/etc/niri/config.kdl`: niri's own defaults for the packaged version, then the keyboard layout generated from the settings (`xkb.kdl`), then `modules/desktop/niri/air.kdl`. The layout is written into the configuration rather than left to `systemd-localed`, so niri does not depend on reaching it at startup. niri uses it only while `~/.config/niri/config.kdl` does not exist. To customise, create that file with `include "/etc/niri/config.kdl"` as its first line and put your changes after it. The build runs `niri validate` on the system configuration, so a broken one fails the build rather than the login.

## A public base and a private layer

The system is deliberately bare: a desktop, a browser and enough tools to get going. Nothing in it is personal. The time zone is unset, the keyboard layout is a default, and there is no user.

Personal configuration belongs in a separate, private flake that takes this one as an input and extends its finished configuration:

```nix
{
  inputs.air-flake.url = "github:${GITHUB_OWNER}/${GITHUB_REPO}";

  outputs = { air-flake, ... }: {
    nixosConfigurations.air = air-flake.nixosConfigurations.air.extendModules {
      modules = [ ./private.nix ];
    };
  };
}
```

The private module declares the user, sets the time zone, and adds packages. The settings in this flake are applied as defaults, so the private module overrides them by simply setting the option.

The dependency runs one way: the private flake knows about the public one, never the reverse. The private flake also inherits this flake's nixpkgs pin, so the kernel and the `wl` driver stay the pair that was built together.

## Related

- [Reference](reference.md)
- [Troubleshooting](troubleshooting.md)
