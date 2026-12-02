# How to install NixOS on the MacBook Air

This writes the installer image to a USB stick, boots the MacBook Air from it, and installs the system. It assumes you have [prepared the Mac](prepare-the-mac.md) and [built the installer](build-the-installer.md).

**The install erases the whole internal disk.**

## Flash the USB stick

Both commands overwrite the disk they are given. Check the device name twice.

On macOS:

```sh
diskutil list
USB_DISK="disk4"
diskutil unmountDisk "/dev/${USB_DISK}"
sudo /bin/dd if="$(echo result/iso/nixos-*.iso)" of="/dev/r${USB_DISK}" bs=4m
diskutil eject "/dev/${USB_DISK}"
```

Set `USB_DISK` to the external disk that `diskutil list` shows. Writing to the `r` (raw) device is much faster. The command names `/bin/dd`, the one that ships with macOS, because it and GNU `dd` spell the block size differently: `4m` for the former, `4M` for the latter. Press Ctrl+T to see progress. Afterwards macOS may say the disk is not readable. That is expected: click **Ignore** or **Eject**.

On Linux:

```sh
lsblk --nodeps --output NAME,SIZE,MODEL
USB_DISK="/dev/sdX"
sudo dd if="$(echo result/iso/nixos-*.iso)" of="${USB_DISK}" bs=4M status=progress oflag=sync
```

Do not use Ventoy. It has boot problems on Apple firmware.

## Verify the stick

Read the stick back and compare it with the image before using it. A worn or counterfeit stick accepts the whole write without an error and silently keeps only part of it; the installer then starts to boot and stops in emergency mode.

On macOS, with `USB_DISK` set as above:

```sh
ISO="$(echo result/iso/nixos-*.iso)"
diskutil unmountDisk "/dev/${USB_DISK}"
shasum -a 256 "${ISO}"
sudo head -c "$(wc -c < "${ISO}")" "/dev/${USB_DISK}" | shasum -a 256
```

On Linux, with `USB_DISK` set as above:

```sh
ISO="$(echo result/iso/nixos-*.iso)"
sha256sum "${ISO}"
sudo head -c "$(wc -c < "${ISO}")" "${USB_DISK}" | sha256sum
```

The two checksums must be identical. If they differ, flash again. If they differ a second time, replace the stick.

## Boot the installer

1. Shut the Mac down and plug in the stick.
2. Power on while holding **Option** (⌥).
3. Choose **EFI Boot**.

## Install

1. Optional: confirm the Wi-Fi driver loaded. An interface whose name starts with `wl` should be listed:

   ```sh
   ip link
   ```

   The install itself does not use the network.

2. Find the internal disk. It is usually `/dev/sda`:

   ```sh
   lsblk --nodeps --output NAME,SIZE,MODEL
   DISK="/dev/sda"
   ```

3. Run the installer:

   ```sh
   sudo install-air "${DISK}"
   ```

   It asks you to:
   - type the device path again, to confirm the wipe
   - choose a **username**: lowercase letters, digits, `_` or `-`
   - choose a **disk passphrase**, typed twice. You will type it at every boot.
   - choose a **login password**, typed twice

   Nothing on the disk changes until all four are entered. The rest runs unattended and takes a few minutes.

4. When it prints `Done`, reboot, and pull the stick out when the screen goes black:

   ```sh
   sudo reboot
   ```

   Do not pull the stick or cut the power before that. The new system is still mounted, and the reboot is what writes the last of it to the disk.

5. Type the disk passphrase at the boot prompt, then log in with the username and login password you chose.
6. The clock is in UTC. Set your time zone:

   ```sh
   timedatectl list-timezones
   TIME_ZONE="Europe/Lisbon"
   sudo timedatectl set-timezone "${TIME_ZONE}"
   ```

   Set `TIME_ZONE` to a name from the list. Names have the form `Region/City`: pick a city that shares your clock.

If the installer is interrupted or fails, run the same command again. It cleans up after the earlier attempt by itself.

## Check the result

Connect to Wi-Fi from the network panel in the bar, or with `nmtui` in a terminal (`Mod+T` opens one). Then check the hardware:

```sh
lsmod | grep wl
nmcli device wifi
ls /dev/video0
systemctl status mbpfan tlp thermald
brightnessctl --device "smc::kbd_backlight" set 50%
```

Close the lid and open it again a few times to confirm that suspend and resume work.

If something is missing, see [Troubleshooting](troubleshooting.md).

## Related

- [Update the system](update.md)
- [Reference: the install-air command](reference.md#the-install-air-command)
