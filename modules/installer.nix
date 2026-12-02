# Installer-only bits: carries the pre-built system closure and the flake source,
# plus an `install-air` helper that partitions and installs with no network.
{ pkgs, lib, airSystem, flakeSrc, ... }:
let
  install-air = pkgs.writeShellApplication {
    name = "install-air";
    runtimeInputs = with pkgs; [ parted dosfstools e2fsprogs cryptsetup util-linux systemd coreutils getent ];
    runtimeEnv.AIR_SYSTEM = "${airSystem}";
    text = builtins.readFile ../scripts/install-air.bash;
  };
in
{
  nix.settings.experimental-features = [ "nix-command" "flakes" ];

  # No ZFS on this machine: smaller ISO, and one less out-of-tree module to build.
  boot.supportedFilesystems.zfs = lib.mkForce false;

  # Put the whole target system in the ISO's /nix/store → offline install.
  isoImage.storeContents = [ airSystem ];
  environment.etc."air-system".text = "${airSystem}";

  # Ship the flake itself so /etc/nixos on the new machine is the same config.
  isoImage.contents = [ { source = flakeSrc; target = "/air-flake"; } ];

  environment.systemPackages = [ install-air ] ++ (with pkgs; [ pciutils usbutils git ]);

  # The minimal ISO already ships wpa_supplicant (stopped by default):
  #   sudo systemctl start wpa_supplicant && wpa_cli
  # Optional: pre-seed your network so it just connects in the live env.
  # (The PSK ends up world-readable in the store — only do this for a throwaway/home ISO.)
  # networking.wireless.networks."MySSID".psk = "my-passphrase";
  # systemd.services.wpa_supplicant.wantedBy = lib.mkForce [ "multi-user.target" ];
}
