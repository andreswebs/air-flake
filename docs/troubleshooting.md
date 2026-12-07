# Troubleshooting

Find the symptom, apply the fix. Fixes that change the configuration follow [Update the system](update.md).

## Building

| Symptom                                                             | Fix                                                                                                                          |
| ------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| `Refusing to evaluate package 'broadcom-sta...'` as insecure        | `modules/bcm4360.nix` is not imported in the configuration being built. Add it to that configuration's modules.              |
| `wl.ko.cer: No such file or directory`                              | The nixpkgs input is on a release with the kernel module regression. Set it back to `nixos-26.05` and run `nix flake lock`.  |
| `path '...' does not exist` for a file that is there                | The file is not tracked by Git. Run `git add --all`.                                                                         |
| The build tries to run locally on a Mac and fails                   | No remote builder is taking the job. See [Set up a remote builder](build-the-installer.md#set-up-a-remote-builder-on-a-mac). |
| The install test fails with a missing `kvm` or `nixos-test` feature | The builder does not offer virtual machines. Run the test on a builder that does.                                            |

## Booting the installer

| Symptom                                 | Fix                                                                                                  |
| --------------------------------------- | ---------------------------------------------------------------------------------------------------- |
| A padlock instead of the boot picker    | A firmware password is set. See [Prepare the Mac](prepare-the-mac.md#check-for-a-firmware-password). |
| Emergency mode, `Failed to mount /sysroot/nix/.ro-store` | The stick does not hold a complete copy of the image. [Verify the stick](install.md#verify-the-stick); replace it if the check fails twice. |
| The stick does not appear in the picker | Flash it again with `dd`. Images written through Ventoy do not boot on Apple firmware.               |

## Installing

| Symptom                                           | Fix                                                                                                          |
| ------------------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| `aborted: nothing was changed`                    | The device path typed at the confirmation did not match the argument. Run the command again.                 |
| The installer stopped part-way                    | Run the same command again. It unmounts and closes what the earlier attempt left open.                       |
| The disk passphrase is rejected at the first boot | The boot prompt uses the layout in `settings.keyboardLayout`, while the installer session uses US. If the two differ, type the passphrase as its keys would produce it on the other layout, then change it with `cryptsetup luksChangeKey`. With `settings.keyboardVariant` set to `intl`, type a space after each `'`, `"`, `` ` ``, `~` or `^` in it. |

## Running the system

| Symptom                                                              | Fix                                                                                                                                                                                                                  |
| -------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| No `wl` interface                                                    | Run `lspci -nnk -d 14e4:`. If another driver is bound, check the blacklist in `modules/bcm4360.nix`. Otherwise load `wl` from the initrd by uncommenting `boot.initrd.kernelModules` there.                          |
| NetworkManager shows Wi-Fi as unavailable                            | Keep NetworkManager on its default `wpa_supplicant` backend and on the default kernel. `wl` does not work with `iwd`.                                                                                                |
| Wi-Fi broke after an update                                          | Boot the previous generation. See [Roll back](update.md#roll-back).                                                                                                                                                  |
| Black screen after resume                                            | Add `acpi_backlight=vendor` to `boot.kernelParams` in `hosts/air/configuration.nix`. If that does not help, try `acpi_backlight=video`.                                                                              |
| Camera dead after suspend                                            | Reload the driver: `sudo modprobe --remove facetimehd && sudo modprobe facetimehd`.                                                                                                                                  |
| An NTFS drive fails with `wrong fs type, bad option, bad superblock` | The volume is marked dirty, which `dmesg` confirms. Run `chkdsk /f` on it from Windows and eject it safely there. Without Windows, `sudo ntfsfix -d` on the partition clears the flag, after a less thorough repair. |
| Function keys act as media keys, or the reverse                      | Change `hid_apple.fnmode` in `hosts/air/configuration.nix`: `2` makes F1 to F12 primary, `1` makes the media keys primary.                                                                                           |

## Related

- [Reference](reference.md)
- [About this setup](about.md)
