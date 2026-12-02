# How to prepare the Mac

Do this before installing NixOS. It updates the Mac's firmware for the last time, confirms the hardware matches this configuration, and checks that nothing blocks booting from USB.

## Update macOS to get the final firmware

Apple delivers EFI and SMC firmware only through the macOS installer. Once macOS is gone, the firmware can no longer be updated, so bring it up to date first. macOS Monterey 12.7.6 is the last release for this model and carries its final firmware.

1. Keep the charger plugged in for the whole upgrade.
2. Note the current firmware version: Apple menu, About This Mac, System Report, Hardware, **Boot ROM Version**.
3. Get the Monterey installer. Open its page in the App Store app and click **Get**. Searching the App Store does not show old releases, so open the page directly:

   ```sh
   open "macappstores://apps.apple.com/app/id1576738294"
   ```

   If the page is blank or says "Update not found", install all pending updates for the current macOS, restart, and try again.

4. Run **Install macOS Monterey** from the Applications folder. One of its restarts shows a progress bar with no Apple logo. That is the firmware being written. Do not interrupt it.
5. Open System Preferences, Software Update, and install updates until the version reads **12.7.6**.
6. Check the Boot ROM Version again. It should be higher than the one you noted.

## Check the Wi-Fi chip

This configuration is for the Broadcom BCM4360, PCI id `14e4:43a0`. Confirm that is what the Mac has:

```sh
ioreg -l | grep -i "14e4,43a0"
```

If the command prints nothing, the Mac has a different chip and `modules/bcm4360.nix` does not apply to it.

## Check for a firmware password

1. Shut down, then power on while holding **Option** (⌥).
2. If a boot picker appears, the Mac can boot from USB. Shut down again.
3. If a padlock appears instead, a firmware password is set. You need that password to boot from USB. Only Apple can remove it without the password.

An old macOS login password does not matter here: booting from USB does not need it.

## If the macOS installer fails

These apply when reinstalling an old macOS from Recovery, which you may need to do on a second-hand Mac before the Monterey upgrade is possible.

### "The recovery server could not be contacted"

The cause is usually a wrong clock, or an expired certificate check in old installers.

1. In Recovery, open Utilities, Terminal, and set the clock:

   ```sh
   ntpdate -u time.apple.com
   ```

   If that fails, set it by hand in the form `MMDDhhmmYY`. For 30 November 2026 at 12:00:

   ```sh
   date 1130120026
   ```

2. If the error persists on High Sierra Recovery, point the installer at the update catalog over HTTP:

   ```sh
   nvram IASUCatalogURL="http://swscan.apple.com/content/catalogs/others/index-10.13-10.12-10.11-10.10-10.9-mountainlion-lion-snowleopard-leopard.merged-1.sucatalog"
   ```

3. After macOS is installed, undo that override by resetting NVRAM: restart while holding **Option + Command + P + R** for about 20 seconds. Do this before starting the Monterey upgrade.

## Getting macOS back later

Internet Recovery still works after NixOS is installed: power on while holding **Option + Command + R**. It reinstalls macOS over the network and erases NixOS.

## Related

- Next step: [Build the installer](build-the-installer.md)
- [About this setup](about.md)
