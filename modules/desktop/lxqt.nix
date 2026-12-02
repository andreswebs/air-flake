# LXQt in its Wayland session, on the labwc compositor.
#
# The nixpkgs LXQt module only registers the X11 session. This starts
# `startlxqtwayland` (from lxqt-wayland-session, part of LXQt's core
# packages) with two things the NixOS layout needs:
#
# - LXQt keeps its default configuration (panel, session, appearance) in
#   share/lxqt, not etc/xdg. The X11 session adds the system's share
#   directory to XDG_CONFIG_DIRS for that reason; this does the same.
# - Without a compositor named in session.conf, the first login opens a
#   picker and asks to log in again. A copy of LXQt's default session.conf
#   naming labwc is placed ahead of the original, so the first login works.
#   Another compositor can still be picked in Session Settings.
{ config, lib, pkgs, ... }:
let
  lxqtDefaults = pkgs.runCommand "lxqt-air-defaults" { } ''
    mkdir -p $out/lxqt
    sed '/^\[General\]$/a compositor=labwc' \
      ${pkgs.lxqt.lxqt-session}/share/lxqt/session.conf > $out/lxqt/session.conf
    grep -qx 'compositor=labwc' $out/lxqt/session.conf
  '';

  startLxqtWayland = pkgs.writeShellScript "start-lxqt-wayland" ''
    export XDG_CONFIG_DIRS="''${XDG_CONFIG_DIRS:+$XDG_CONFIG_DIRS:}${lxqtDefaults}:/run/current-system/sw/share"
    exec ${pkgs.lxqt.lxqt-wayland-session}/bin/startlxqtwayland
  '';
in
lib.mkIf (config.air.desktop == "lxqt") {
  services.xserver.desktopManager.lxqt.enable = true;
  # The compositor; also enables XWayland, polkit and the wlroots portal.
  programs.labwc.enable = true;

  air.desktopSession = toString startLxqtWayland;

  # XDG_CURRENT_DESKTOP is "LXQt:labwc:wlroots", so the portal reads the
  # LXQt portal config first. The LXQt portal has no screen capture; the
  # wlroots one does.
  xdg.portal.config.lxqt = {
    "org.freedesktop.impl.portal.ScreenCast" = "wlr";
    "org.freedesktop.impl.portal.Screenshot" = "wlr";
  };

  programs.nm-applet.enable = true; # Wi-Fi in the panel's tray

  environment.systemPackages = with pkgs; [
    # called from LXQt's default labwc autostart
    swaybg
    swayidle
    wlopm
    # a Wayland screen locker, for Session Settings
    swaylock
    # LXQt ships an archiver and a screenshot tool, but no PDF viewer
    qpdfview
  ];
}
