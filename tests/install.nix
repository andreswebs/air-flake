# End-to-end install test: boot the installer image under UEFI with no network,
# run install-air against a blank SATA disk, then boot the result, unlock LUKS
# and reach the login screen.
#
# The image and the system under test are the real ones plus NixOS test
# instrumentation (serial console and a root shell for the driver). A VM has no
# BCM4360, so Wi-Fi is not covered.
{ pkgs, iso }:
let
  qemu-common = import "${pkgs.path}/nixos/lib/qemu-common.nix" { inherit (pkgs) lib stdenv; };
  qemu = qemu-common.qemuBinary pkgs.qemu_test;

  username = "tester";
  passphrase = "test-disk-passphrase";
  password = "test-login-password";
in
pkgs.testers.runNixOSTest {
  name = "air-install";
  nodes = { };

  testScript = ''
    import glob
    import os
    import shutil
    import subprocess

    workdir = os.environ["TMPDIR"]
    disk = f"{workdir}/target.qcow2"
    efi_vars = f"{workdir}/efi-vars.fd"

    subprocess.run(
        ["${pkgs.qemu_test}/bin/qemu-img", "create", "-f", "qcow2", disk, "24G"],
        check=True,
    )
    # a writable copy, so the boot entry that nixos-install registers survives
    # into the second boot as it does on real firmware
    shutil.copyfile("${pkgs.OVMF.variables}", efi_vars)
    os.chmod(efi_vars, 0o644)

    iso_file = glob.glob("${iso}/iso/*.iso")[0]

    # SATA, not virtio: the disk shows up as /dev/sda and the installed system
    # boots with the same initrd modules it uses on the MacBook Air
    base = " ".join([
        "${qemu}",
        "-m 4096 -smp 2 -nic none",
        "-drive if=pflash,format=raw,unit=0,readonly=on,file=${pkgs.OVMF.firmware}",
        f"-drive if=pflash,format=raw,unit=1,file={efi_vars}",
        "-device ahci,id=ahci",
        f"-drive id=target,if=none,format=qcow2,file={disk}",
        "-device ide-hd,drive=target,bus=ahci.0",
    ])

    secrets = "AIR_USER='${username}' AIR_LUKS_PASSPHRASE='${passphrase}' AIR_USER_PASSWORD='${password}'"

    installer = create_machine(f"{base} -cdrom {iso_file}", name="installer")
    installer.start()
    installer.wait_for_unit("multi-user.target")

    with subtest("installer carries the system, the driver and the flake"):
        installer.succeed("test -d \"$(cat /etc/air-system)\"")
        installer.succeed("modinfo wl")
        installer.succeed("test -f /iso/air-flake/flake.nix")
        installer.succeed("test -b /dev/sda")

    with subtest("a wrong confirmation changes nothing"):
        installer.fail(f"AIR_CONFIRM=/dev/sdb {secrets} install-air /dev/sda")
        installer.succeed("test -z \"$(lsblk --noheadings --output FSTYPE /dev/sda | tr -d '[:space:]')\"")
        installer.fail("test -e /dev/sda1")

    with subtest("install with no network"):
        installer.succeed(
            f"AIR_CONFIRM=/dev/sda {secrets} install-air /dev/sda >&2",
            timeout=3600,
        )
        installer.succeed("test -b /dev/disk/by-partlabel/cryptroot")
        installer.succeed("cryptsetup isLuks --type luks2 /dev/sda2")
        installer.succeed("grep --quiet '^${username}:\\$' /mnt/etc/shadow")
        installer.succeed("test -f /mnt/etc/nixos/flake.nix")

    installer.shutdown()

    target = create_machine(base, name="target")
    target.start()

    with subtest("unlock the disk at boot"):
        target.wait_for_console_text("passphrase for")
        target.send_console("${passphrase}\n")
        target.wait_for_unit("multi-user.target")
        target.succeed("findmnt --noheadings --output SOURCE / | grep --quiet /dev/mapper/cryptroot")
        target.succeed("cryptsetup status cryptroot | grep --quiet discards")

    with subtest("the chosen user exists and its password was set"):
        target.succeed("id --name --groups ${username} | grep --quiet wheel")
        target.succeed("test -d /home/${username}")
        target.succeed("printf '%s\\0' '${password}' | /run/wrappers/bin/unix_chkpwd ${username} nonull")
        target.fail("printf '%s\\0' 'not-the-password' | /run/wrappers/bin/unix_chkpwd ${username} nonull")

    with subtest("reach the login screen"):
        target.wait_for_unit("display-manager.service")
        # the greeter is up and starts niri after login
        target.wait_until_succeeds("pgrep --exact --list-full tuigreet | grep --quiet -- '--cmd niri-session'")
        target.succeed("test -f /etc/niri/config.kdl")

    with subtest("the fallback desktop is a boot entry"):
        target.succeed("test -d /run/current-system/specialisation/lxqt")
        target.succeed("ls /boot/loader/entries | grep --quiet specialisation-lxqt")

    target.shutdown()
  '';
}
