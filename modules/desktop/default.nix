# The desktop: one Wayland session, chosen by `air.desktop`, behind a text
# login screen (greetd + tuigreet). A second desktop can be kept as a boot
# menu entry (`air.fallbackDesktop`) while the first one is being tried out.
{ config, lib, pkgs, ... }:
let
  cfg = config.air;
  desktops = [ "niri" "lxqt" ];
  xkb = config.services.xserver.xkb;
in
{
  imports = [
    ./niri.nix
    ./lxqt.nix
  ];

  options.air = {
    desktop = lib.mkOption {
      type = lib.types.enum desktops;
      default = "niri";
      description = ''
        The desktop session started after login.

        - `niri`: the niri scrolling-tiling compositor with the Noctalia shell.
        - `lxqt`: LXQt in its Wayland session, on the labwc compositor.
      '';
    };

    fallbackDesktop = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum desktops);
      default = null;
      description = ''
        A second desktop, built as a specialisation: it gets its own boot menu
        entry and its whole closure stays on disk. `null` builds none.
      '';
    };

    desktopSession = lib.mkOption {
      type = lib.types.str;
      internal = true;
      description = "Command the login screen runs to start the session.";
    };
  };

  config = lib.mkMerge [
    {
      assertions = [{
        assertion = cfg.fallbackDesktop != cfg.desktop;
        message = "air.fallbackDesktop must differ from air.desktop (or be null).";
      }];

      # A text greeter: no X server, no toolkit, and nothing to draw before
      # the user logs in. The Wayland session starts only after login.
      services.greetd = {
        enable = true;
        useTextGreeter = true;
        settings.default_session.command = lib.concatStringsSep " " [
          (lib.getExe pkgs.tuigreet)
          "--time"
          "--remember"
          "--asterisks"
          "--cmd"
          cfg.desktopSession
        ];
      };

      # The layout setting is also read without an X server: by the console
      # (console.useXkbConfig), by systemd-localed, which niri asks when its
      # own config names no layout, and, through these variables, by labwc.
      environment.sessionVariables = lib.filterAttrs (_: v: v != "") {
        XKB_DEFAULT_LAYOUT = xkb.layout;
        XKB_DEFAULT_VARIANT = xkb.variant;
        XKB_DEFAULT_OPTIONS = xkb.options;
      };

      # Power profiles over the power-profiles-daemon D-Bus API, served by
      # TLP itself, so the desktop's power-profile switch works with TLP.
      services.tlp.pd.enable = true;
      services.upower.enable = true;

      environment.systemPackages = with pkgs; [
        wl-clipboard
        wlr-randr
      ];
    }

    (lib.mkIf (cfg.fallbackDesktop != null) {
      specialisation.${cfg.fallbackDesktop}.configuration = {
        air.desktop = lib.mkForce cfg.fallbackDesktop;
        air.fallbackDesktop = lib.mkForce null;
      };
    })
  ];
}
