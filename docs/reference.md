# Reference

## Target hardware

| Property      | Value                                      |
| ------------- | ------------------------------------------ |
| Model         | MacBook Air 13-inch, 2017, `MacBookAir7,2` |
| Processor     | Intel Core i5, dual core, 1.8 GHz          |
| Memory        | 8 GB                                       |
| Wi-Fi         | Broadcom BCM4360, PCI id `14e4:43a0`       |
| Security chip | None (no T2, no TPM)                       |

## Flake outputs

| Output                          | Description                                    |
| ------------------------------- | ---------------------------------------------- |
| `nixosConfigurations.air`       | The installed system                           |
| `nixosConfigurations.installer` | The installer live system                      |
| `packages.<host>.air`           | The built `air` system closure                 |
| `packages.<host>.iso`           | The installer image. Also the default package. |
| `checks.x86_64-linux.install`   | The end-to-end install test                    |

`<host>` is any of `x86_64-linux`, `aarch64-linux`, `aarch64-darwin` and `x86_64-darwin`, so `.#air` and `.#iso` resolve on a Mac as well. The derivations are `x86_64-linux` in every case.

## Flake inputs

| Input            | Source                                             |
| ---------------- | -------------------------------------------------- |
| `nixpkgs`        | `github:NixOS/nixpkgs`, branch `nixos-26.05`       |
| `nixos-hardware` | `github:NixOS/nixos-hardware`, following `nixpkgs` |

## Settings

The `settings` attribute set in `flake.nix` holds defaults. Each is applied with `lib.mkDefault`, so a module that extends the configuration overrides it by setting the option.

| Setting           | Option it sets                 | Default | Meaning                                                            |
| ----------------- | ------------------------------ | ------- | ------------------------------------------------------------------ |
| `keyboardLayout`  | `services.xserver.xkb.layout`  | `us`    | Keyboard layout for the desktop and the console                    |
| `keyboardVariant` | `services.xserver.xkb.variant` | `intl`  | Layout variant; `intl` adds dead keys, `""` is the plain layout    |
| `timeZone`        | `time.timeZone`                | `null`  | `null` runs in UTC and lets `timedatectl` set the zone             |
| `desktop`         | `air.desktop`                  | `niri`  | `niri` (niri with the Noctalia shell) or `lxqt` (LXQt on labwc)    |
| `fallbackDesktop` | `air.fallbackDesktop`          | `lxqt`  | The other desktop, as an extra boot menu entry; `null` builds none |

The keyboard settings do not start an X server. The console, labwc (through `XKB_DEFAULT_LAYOUT` and `XKB_DEFAULT_VARIANT`) and niri (through a generated `/etc/niri/xkb.kdl`) all read them. The console, including the boot-time passphrase prompt, uses the same layout as the desktop. With the `intl` variant, `'`, `"`, `` ` ``, `~` and `^` are dead keys there too: each must be followed by a space to type it on its own. A `timeZone` other than `null` is fixed: `timedatectl set-timezone` is then refused.

## The installed system

| Area             | Configuration                                                                                                                                                  |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Boot loader      | systemd-boot, started directly by the Mac's firmware; five generations kept                                                                                    |
| Kernel           | The default long-term kernel of the release                                                                                                                    |
| Desktop          | Wayland: niri with Noctalia, or LXQt on labwc; greetd + tuigreet login; no X server                                                                            |
| Video decode     | VA-API through `intel-media-driver` (`LIBVA_DRIVER_NAME=iHD`)                                                                                                  |
| Network          | NetworkManager with `wpa_supplicant`; tray applet; firewall on; no SSH server                                                                                  |
| Wi-Fi driver     | `wl` (`broadcom_sta`); `b43`, `bcma`, `ssb`, `brcmsmac`, `brcmfmac` blacklisted                                                                                |
| Camera           | `facetimehd` with calibration data                                                                                                                             |
| Bluetooth        | Enabled                                                                                                                                                        |
| Audio            | PipeWire with PulseAudio and ALSA compatibility                                                                                                                |
| Power            | TLP (with its power-profiles D-Bus service), thermald, mbpfan                                                                                                  |
| Swap             | zram only                                                                                                                                                      |
| Nix store        | Weekly garbage collection keeping three system generations; collection during a build below 5 GiB free, up to 20 GiB; store optimisation; no HTML package docs |
| GnuPG            | Agent enabled; `pinentry-qt`                                                                                                                                   |
| Flatpak          | Enabled; the Flathub remote is added at boot                                                                                                                   |
| Removable drives | udisks2 and gvfs; NTFS through `ntfs-3g`; exFAT, FAT, ext4 and HFS+ through the kernel, with `exfatprogs` to check and format exFAT                            |
| User             | None declared; `install-air` creates one. Root has no password.                                                                                                |
| State version    | `26.05`                                                                                                                                                        |

Packages beyond the desktop's own:

| Group        | Packages                                                                                   |
| ------------ | ------------------------------------------------------------------------------------------ |
| Apps         | Firefox, Alacritty (terminal), DeaDBeeF (music, with MPRIS)                                |
| Command line | git, vim, neovim, curl, wget, htop, ripgrep, fd, jq, unzip, file, tree                     |
| Hardware     | brightnessctl, pciutils, usbutils, powertop                                                |
| Desktop      | pavucontrol, wl-clipboard, wlr-randr                                                       |
| niri         | Noctalia, xwayland-satellite (X11 apps), foot (spare terminal), Thunar (files, USB drives) |
| LXQt         | qpdfview, nm-applet, swaylock, plus what LXQt's labwc setup calls: swaybg, swayidle, wlopm |
| Fonts        | Noto, Noto CJK Sans, Noto Color Emoji                                                      |

LXQt itself provides a terminal (qterminal), an archive manager (lxqt-archiver), a screenshot tool (screengrab) and an image viewer (lximage-qt).

Keys added to niri's defaults (`Mod` is the Command key):

| Keys                               | Action                                     |
| ---------------------------------- | ------------------------------------------ |
| `Mod+T`                            | Terminal (Alacritty)                       |
| `Mod+D`, `Mod+Space`, Launchpad    | Noctalia launcher                          |
| `Super+Alt+L`                      | Lock the screen                            |
| Mission Control                    | niri overview                              |
| Brightness, keyboard light, volume | Through Noctalia, with on-screen indicator |
| Play, previous, next               | Through Noctalia, to the active player     |

`Mod+Shift+/` shows the full list.

On niri, Thunar also starts at login as a background daemon, which is what lets it mount drives as they are plugged in. Mounting on plug-in stays off until it is turned on in Thunar, under Edit, Preferences, Advanced, Configure. The setting is per user.

On niri, the screen locks when the lid closes and on `Super+Alt+L`. Noctalia does not lock or blank the screen after idle time until that is turned on in its settings, under idle behaviour. The setting is per user.

## The install test

`checks.x86_64-linux.install` runs in virtual machines under UEFI, with no network device, against a blank 24 GB SATA disk. It builds its own installer image and system: the real ones with NixOS test instrumentation added.

| Stage          | What it asserts                                                                                                          |
| -------------- | ------------------------------------------------------------------------------------------------------------------------ |
| Installer boot | The system closure, the `wl` module and the flake source are in the image; the disk is `/dev/sda`                        |
| Refusal        | A confirmation naming another device fails and leaves the disk untouched                                                 |
| Install        | `install-air` succeeds; partition 2 is LUKS2; the user has a password hash; `/etc/nixos` is filled                       |
| First boot     | The passphrase unlocks the disk; `/` is on `/dev/mapper/cryptroot` with discards enabled                                 |
| Login          | The chosen user exists, is in `wheel`, has a home directory; its password is accepted and a wrong one is rejected        |
| Desktop        | The display manager starts, tuigreet runs and will start niri; `/etc/niri/config.kdl` exists; the LXQt boot entry exists |

It does not cover Wi-Fi, the camera, suspend, or anything else that needs the real hardware.

## Disk layout

`install-air` creates a GPT partition table with two partitions.

| Partition | Size  | Partition name | Content                                  |
| --------- | ----- | -------------- | ---------------------------------------- |
| 1         | 1 GiB | `ESP`          | FAT32, label `BOOT`, mounted at `/boot`  |
| 2         | Rest  | `cryptroot`    | LUKS2, opened as `/dev/mapper/cryptroot` |

The LUKS volume holds one ext4 filesystem, label `nixos`, mounted at `/` with `noatime`. Discards pass through LUKS, and `fstrim` runs weekly.

## The install-air command

Available in the installer live system only.

```sh
sudo install-air "${DISK}"
```

| Argument | Meaning                                           |
| -------- | ------------------------------------------------- |
| `DISK`   | The block device to erase, for example `/dev/sda` |

It must run as root. It exits with status 0 on success and 1 on any failure.

Order of operations:

1. Ask for the device path again. Stop if it differs.
2. Ask for the username, then the disk passphrase twice, then the login password twice.
3. Unmount `/mnt` and close `cryptroot` if an earlier run left them.
4. Erase the disk and create the partitions.
5. Format, encrypt and mount.
6. Install the pre-built system with `nixos-install`.
7. Create the user in groups `wheel`, `networkmanager` and `video`, with a home directory and `bash` as shell, and set its password.
8. Copy the flake source to `/etc/nixos`.

Nothing on the disk changes before step 4.

### Environment variables

| Variable              | Set by                    | Meaning                                             |
| --------------------- | ------------------------- | --------------------------------------------------- |
| `AIR_SYSTEM`          | The command's own wrapper | Store path of the system to install                 |
| `AIR_USER`            | The caller, optional      | Replaces the username prompt                        |
| `AIR_CONFIRM`         | The caller, optional      | Replaces the typed confirmation. Must equal `DISK`. |
| `AIR_LUKS_PASSPHRASE` | The caller, optional      | Replaces the disk passphrase prompt                 |
| `AIR_USER_PASSWORD`   | The caller, optional      | Replaces the login password prompt                  |

A username must match `^[a-z_][a-z0-9_-]{0,31}$` and must not be an account that exists in the installer.

The four optional variables exist for the install test. `sudo` does not pass them through by default.

## The installer image

A minimal NixOS installer with these additions:

| Addition                 | Detail                                                     |
| ------------------------ | ---------------------------------------------------------- |
| `wl` driver              | Loaded at boot                                             |
| The `air` system closure | In the image's Nix store; its path is in `/etc/air-system` |
| The flake source         | At `/iso/air-flake`                                        |
| `install-air`            | On the `PATH`                                              |
| Tools                    | git, pciutils, usbutils                                    |

ZFS support is removed from the image.

## Status

As of 2026-12-02, with `nixpkgs` at `9aa1957a` and `nixos-hardware` at `ea392e95`:

| Check                                                                 | Result                         |
| --------------------------------------------------------------------- | ------------------------------ |
| Both configurations evaluate                                          | Passed                         |
| `.#air` builds, with the fallback desktop                             | Passed                         |
| The niri configuration passes `niri validate`                         | Passed                         |
| `.#iso` builds                                                        | Passed with the earlier desktop |
| Install test passes                                                   | Not completed                  |
| Install on the real hardware, then boot, disk unlock and login        | Passed with the earlier desktop |
| The Wayland desktops on the real hardware                             | Not tested                     |
| Hardware checks from the [install guide](install.md#check-the-result) | Not recorded                   |

"The earlier desktop" is LXQt on X11 with LightDM, which the installer image and the first install on the MacBook Air used. The image has not been rebuilt, and nothing has been run on the hardware, since the move to Wayland.

The install test was started twice and stopped both times when the builder ran out of memory at 14 GB. It has not yet run to the end, so the install was first proven on the MacBook Air itself.

These results stop applying when `flake.lock` changes.

## Related

- [About this setup](about.md)
- [README](../README.md)
