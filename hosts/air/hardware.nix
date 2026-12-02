# MacBookAir7,2 hardware. Uses partition and filesystem labels, never UUIDs, so
# the system can be built before the disk is ever partitioned (install-air
# creates these names).
{ lib, pkgs, ... }:
{
  boot.initrd.availableKernelModules = [ "xhci_pci" "ahci" "usbhid" "usb_storage" "sd_mod" ];
  boot.kernelModules = [ "kvm-intel" ];

  boot.initrd.luks.devices.cryptroot = {
    device = "/dev/disk/by-partlabel/cryptroot";
    # Reveals which blocks are free to someone imaging the disk; accepted so
    # the SSD keeps receiving TRIM.
    allowDiscards = true;
  };
  services.fstrim.enable = true;

  fileSystems."/" = {
    device = "/dev/mapper/cryptroot";
    fsType = "ext4";
    options = [ "noatime" ];
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/BOOT";
    fsType = "vfat";
    options = [ "fmask=0077" "dmask=0077" ];
  };

  zramSwap.enable = true;   # 8 GB RAM, no swap partition

  nixpkgs.hostPlatform = "x86_64-linux";
  hardware.cpu.intel.updateMicrocode = true;

  # Video decoding on the HD Graphics 6000 (Broadwell). The nixos-hardware
  # Intel profile installs both VA-API drivers plus OpenCL and media runtimes
  # whose defaults target newer GPUs. Only the VA-API driver is used for
  # browser and player video, so keep just that one. If `vainfo` fails with
  # it, add pkgs.intel-vaapi-driver and set LIBVA_DRIVER_NAME to "i965".
  hardware.graphics.extraPackages = lib.mkForce [ pkgs.intel-media-driver ];
  environment.sessionVariables.LIBVA_DRIVER_NAME = "iHD";
  hardware.enableRedistributableFirmware = true;
}
