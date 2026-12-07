{ config, pkgs, lib, settings, ... }:
{
  networking.hostName = "air";
  # NetworkManager with its default wpa_supplicant backend — don't switch to iwd with wl.
  networking.networkmanager.enable = true;

  # ── Boot ─────────────────────────────────────────────────────────────
  # Stay on the default LTS kernel (linuxPackages). linuxPackages_latest is where wl breaks first.
  boot.loader.systemd-boot.enable = true;
  boot.loader.systemd-boot.configurationLimit = 5;
  boot.loader.efi.canTouchEfiVariables = true;
  # 2 = F1–F12 are primary keys, media keys need Fn. Use 1 for macOS-style.
  boot.kernelParams = [ "hid_apple.fnmode=2" ];

  # ── Hardware ─────────────────────────────────────────────────────────
  hardware.facetimehd.enable = true;           # also unloads/reloads around suspend
  hardware.facetimehd.withCalibration = true;
  hardware.bluetooth.enable = true;
  # Installs the ntfs-3g mount helper. Without it udisks cannot mount NTFS
  # drives, the format most external disks ship with.
  boot.supportedFilesystems.ntfs = true;
  # The kernel mounts exFAT on its own; this adds exfatprogs so udisks can
  # also check, repair and format it.
  boot.supportedFilesystems.exfat = true;

  services.mbpfan.enable = true;
  services.thermald.enable = true;
  services.tlp.enable = true;
  services.power-profiles-daemon.enable = lib.mkForce false;  # conflicts with TLP

  # ── Desktop: Wayland, no X server (see modules/desktop) ─────────────
  air.desktop = lib.mkDefault settings.desktop;
  air.fallbackDesktop = lib.mkDefault settings.fallbackDesktop;
  # Only the keyboard settings are used; the X server itself stays off.
  services.xserver.xkb.layout = lib.mkDefault settings.keyboardLayout;
  services.xserver.xkb.variant = lib.mkDefault settings.keyboardVariant;
  # The disk passphrase prompt runs on the console, before the desktop. Same
  # layout there, or a passphrase chosen on a non-US keyboard would not unlock.
  console.useXkbConfig = true;
  console.earlySetup = true;
  services.libinput.enable = true;               # trackpad: tap-to-click, palm rejection

  services.pipewire = { enable = true; pulse.enable = true; alsa.enable = true; };
  security.rtkit.enable = true;

  # ── Users ────────────────────────────────────────────────────────────
  # No user is declared on purpose: install-air creates one on the target disk
  # with a name and password chosen at install time, so neither the repo nor
  # the ISO carries an identity or a credential.

  nix.settings.experimental-features = [ "nix-command" "flakes" ];
  nix.settings.auto-optimise-store = true;
  # The disk is 128 GB. When a build leaves less than min-free, Nix collects
  # garbage until max-free is free, between the weekly collections below.
  nix.settings.min-free = lib.mkDefault (5 * 1024 * 1024 * 1024);
  nix.settings.max-free = lib.mkDefault (20 * 1024 * 1024 * 1024);
  # HTML documentation that packages ship; man pages stay.
  documentation.doc.enable = false;
  # Keeps the current system generation and the two before it to roll back
  # to. nix-collect-garbage can only delete by age, so the count-based
  # pruning runs first and the collector then frees what nothing references.
  nix.gc = {
    automatic = true;
    dates = "weekly";
  };
  systemd.services.nix-gc.preStart = ''
    ${config.nix.package}/bin/nix-env --profile /nix/var/nix/profiles/system \
      --delete-generations +3
  '';

  # nixpkgs builds gnupg on Linux without a pinentry, so gpg and pass cannot
  # ask for a passphrase unless the agent names one. Qt, so the prompt also
  # works for gpg calls that have no terminal, such as signing from an editor.
  # Priority 1050, not mkDefault: the LXQt module sets its own mkDefault in
  # that specialisation, and two mkDefault definitions conflict even when
  # equal. 1050 still beats the generic graphical-desktop choice
  # (pinentry-gnome3, 1100) and yields to any plain definition in a layer.
  programs.gnupg.agent = {
    enable = true;
    pinentryPackage = lib.mkOverride 1050 pkgs.pinentry-qt;
  };

  programs.firefox.enable = true;
  programs.neovim.enable = true;
  services.flatpak.enable = true;
  # NixOS cannot declare Flatpak remotes, so Flathub is added at boot. Once it
  # exists, --if-not-exists makes this a no-op.
  systemd.services.flatpak-flathub = {
    description = "Add the Flathub remote to Flatpak";
    wantedBy = [ "multi-user.target" ];
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      ${pkgs.flatpak}/bin/flatpak remote-add --system --if-not-exists \
        flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    '';
  };

  environment.systemPackages = with pkgs; [
    git vim curl wget htop ripgrep fd jq unzip file tree
    brightnessctl pciutils usbutils powertop
    pavucontrol   # audio mixer
    alacritty     # terminal
    # Music player. The MPRIS plugin lets the media keys and Noctalia's
    # media panel control it.
    (deadbeef-with-plugins.override { plugins = [ deadbeefPlugins.mpris2 ]; })
  ];

  fonts.packages = with pkgs; [ noto-fonts noto-fonts-cjk-sans noto-fonts-color-emoji ];

  time.timeZone = lib.mkDefault settings.timeZone;
  i18n.defaultLocale = "en_US.UTF-8";

  system.stateVersion = "26.05";
}
