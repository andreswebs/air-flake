{
  description = "NixOS for a 2017 MacBook Air (MacBookAir7,2) + offline installer ISO with Broadcom wl baked in";

  inputs = {
    # Stay on stable: broadcom_sta has an open build regression on unstable/26.11 (nixpkgs#575192).
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.05";
    nixos-hardware.url = "github:NixOS/nixos-hardware";
    nixos-hardware.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = { self, nixpkgs, nixos-hardware, ... }:
    let
      system = "x86_64-linux";
      buildHosts = [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" "x86_64-darwin" ];
      # Defaults that a fork edits here, and that a configuration extending
      # this one overrides in its own module.
      settings = {
        keyboardLayout = "us";
        # "intl": US International, where ' " ` ~ ^ are dead keys that combine
        # with the next letter. "" for the plain layout.
        keyboardVariant = "intl";
        # null: UTC until set on the machine with `timedatectl set-timezone`
        timeZone = null;
        # "niri" (niri + Noctalia shell) or "lxqt" (LXQt on labwc)
        desktop = "niri";
        # a second desktop as an extra boot menu entry; null for none
        fallbackDesktop = "lxqt";
      };

      mkAir = extraModules: nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit settings; };
        modules = [
          nixos-hardware.nixosModules.apple-macbook-air-7
          ./modules/bcm4360.nix
          ./modules/desktop
          ./hosts/air/hardware.nix
          ./hosts/air/configuration.nix
        ] ++ extraModules;
      };

      # The installer carries whichever built system it is given.
      mkInstaller = airSystem: extraModules: nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit airSystem; flakeSrc = self.outPath; };
        modules = [
          "${nixpkgs}/nixos/modules/installer/cd-dvd/installation-cd-minimal.nix"
          ./modules/bcm4360.nix
          ./modules/installer.nix
        ] ++ extraModules;
      };

      toplevel = nixos: nixos.config.system.build.toplevel;
      testInstrumentation = "${nixpkgs}/nixos/modules/testing/test-instrumentation.nix";
    in
    {
      nixosConfigurations.air = mkAir [ ];
      nixosConfigurations.installer = mkInstaller (toplevel self.nixosConfigurations.air) [ ];

      # Listed under every host system so `nix build .#iso` works from a Mac
      # too. The derivations are x86_64-linux either way; a non-Linux host
      # hands them to its remote builder.
      packages = nixpkgs.lib.genAttrs buildHosts (_: rec {
        iso = self.nixosConfigurations.installer.config.system.build.isoImage;
        air = toplevel self.nixosConfigurations.air;
        default = iso;
      });

      checks.${system}.install = import ./tests/install.nix {
        pkgs = nixpkgs.legacyPackages.${system};
        iso =
          (mkInstaller (toplevel (mkAir [ testInstrumentation ])) [
            testInstrumentation
            # the default compression takes minutes and the test image is thrown away
            { isoImage.squashfsCompression = "zstd -Xcompression-level 3"; }
          ]).config.system.build.isoImage;
      };
    };
}
