# niri (scrolling-tiling Wayland compositor) with the Noctalia shell.
#
# Noctalia provides the bar, launcher, notifications, lock screen, idle
# handling, OSDs and the Wi-Fi, Bluetooth, audio and power panels in one
# native process, so nothing else has to be wired up by hand.
#
# The system config is /etc/niri/config.kdl. niri reads it only while
# ~/.config/niri/config.kdl does not exist. To customise, create that file
# with `include "/etc/niri/config.kdl"` at the top and your changes below it.
{ config, lib, pkgs, ... }:
let
  niri = config.programs.niri.package;
  xkb = config.services.xserver.xkb;

  # The keyboard layout, written into niri's config so niri does not depend
  # on reaching systemd-localed at startup, which it does only when its
  # config names no layout and which has left it on the plain layout.
  xkbSettings = lib.filterAttrs (_: v: v != "") {
    inherit (xkb) layout variant options;
  };
  xkbKdl = pkgs.writeText "xkb.kdl" ''
    // Generated from services.xserver.xkb.
    input {
        keyboard {
            xkb {
    ${lib.concatStrings (lib.mapAttrsToList (k: v: "            ${k} \"${v}\"\n") xkbSettings)}        }
        }
    }
  '';

  # niri's own default config for the packaged version, minus the waybar
  # autostart (Noctalia replaces it), followed by this flake's additions.
  # `niri validate` fails the build, not the login, on a bad config.
  niriConfig = pkgs.runCommand "niri-config" { nativeBuildInputs = [ niri ]; } ''
    mkdir -p $out
    sed '/^spawn-at-startup "waybar"$/d' \
      ${niri.src}/resources/default-config.kdl > $out/defaults.kdl
    if grep -q '^spawn-at-startup "waybar"' $out/defaults.kdl; then
      echo "waybar autostart still present in niri's default config" >&2
      exit 1
    fi
    cp ${./niri/air.kdl} $out/air.kdl
    cp ${xkbKdl} $out/xkb.kdl
    cat > $out/config.kdl <<'EOF'
    // Managed by air-flake. Do not edit: changes are lost on rebuild.
    // To customise, create ~/.config/niri/config.kdl starting with
    //   include "/etc/niri/config.kdl"
    // and add your settings after that line.
    include "defaults.kdl"
    include "xkb.kdl"
    include "air.kdl"
    EOF
    export HOME=$TMPDIR XDG_CONFIG_HOME=$TMPDIR
    niri validate -c $out/config.kdl
  '';
in
lib.mkIf (config.air.desktop == "niri") {
  programs.niri = {
    enable = true;
    # Nautilus is registered only to serve the file chooser of the GNOME
    # portal. The GTK portal's chooser is far smaller.
    useNautilus = false;
  };

  air.desktopSession = "niri-session";

  # File manager. gvfs gives it the removable-drive, trash and network
  # locations; thunar-volman mounts a drive when it is plugged in.
  programs.thunar = {
    enable = true;
    plugins = [ pkgs.thunar-volman ];
  };
  services.gvfs.enable = true;

  environment.etc = lib.genAttrs [ "niri/config.kdl" "niri/defaults.kdl" "niri/xkb.kdl" "niri/air.kdl" ]
    (name: { source = "${niriConfig}/${baseNameOf name}"; });

  environment.systemPackages = with pkgs; [
    noctalia
    xwayland-satellite # started by niri on demand for X11 apps
    foot # spare terminal, Wayland-native
    adwaita-icon-theme
  ];
}
