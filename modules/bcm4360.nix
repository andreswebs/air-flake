# Broadcom BCM4360 (14e4:43a0) — proprietary `wl` driver.
# Shared by the installer ISO and the installed system, so both have Wi-Fi.
{ config, lib, ... }:
{
  # broadcom_sta and facetimehd firmware are unfree.
  nixpkgs.config.allowUnfree = true;

  # broadcom-sta is marked insecure (CVE-2019-9501/9502). Match by name, not by
  # version, so kernel bumps (which change the version string) don't break eval.
  nixpkgs.config.allowInsecurePredicate = pkg:
    builtins.elem (lib.getName pkg) [ "broadcom-sta" ];

  boot.extraModulePackages = [ config.boot.kernelPackages.broadcom_sta ];
  boot.kernelModules = [ "wl" ];
  # If wl doesn't claim the card at boot, try loading it from the initrd instead:
  # boot.initrd.kernelModules = [ "wl" ];

  # Keep the open drivers from grabbing the chip first.
  boot.blacklistedKernelModules = [ "b43" "bcma" "ssb" "brcmsmac" "brcmfmac" ];
}
