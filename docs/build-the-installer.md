# How to build the installer

This produces the installer image and tests it in a virtual machine before it goes out to the MacBook Air.

The image is an `x86_64-linux` build. Build it on an x86_64 Linux machine with Nix, or from a Mac that hands the work to a remote `x86_64-linux` builder. If you build from a Mac, first follow [Set up a remote builder on a Mac](#set-up-a-remote-builder-on-a-mac).

## Requirements

- Nix with the `nix-command` and `flakes` features enabled.
- About 15 GB of free disk on the machine that builds.
- When building from a Mac, about 10 GB free in the Mac's Nix store. The Mac downloads the whole system (6.6 GB) as well as the finished image (3 GB); only the packages missing from the binary cache are built remotely.
- For the install test, a builder that offers the `kvm` and `nixos-test` features and plenty of memory. The test's virtual disk lives in the build's scratch space; on a builder where that space is memory-backed, 14 GB was not enough.

## Make it yours

This step is optional. The image builds and installs as it is, and the username and password are chosen during the install.

To change the defaults, edit the `settings` block at the top of `flake.nix`: keyboard layout and time zone. The [Reference](reference.md#settings) lists them.

Nix only sees files that Git tracks. After adding or renaming a file, stage it:

```sh
git add --all
```

## Build

1. Build the installed system. This is the step that compiles the `wl` driver and the camera driver, so a failure here means the image cannot work:

   ```sh
   nix build .#air --print-build-logs
   ```

2. Run the install test. It boots the installer in a virtual machine, installs to a blank disk with no network, reboots, unlocks the disk and waits for the login screen:

   ```sh
   nix build .#checks.x86_64-linux.install --print-build-logs
   ```

3. Build the image:

   ```sh
   nix build .#iso --print-build-logs
   ls -lh result/iso/
   ```

The test cannot cover Wi-Fi, because a virtual machine has no Broadcom chip. That part is first proven on the real hardware.

If a build fails with `wl.ko.cer: No such file or directory`, the nixpkgs input has moved off `nixos-26.05`. See [Troubleshooting](troubleshooting.md).

## Set up a remote builder on a Mac

Skip this section when building on Linux.

A Mac cannot build Linux packages itself. The Nix daemon can send them to a remote builder over SSH: your own Linux machine, or a build service.

1. Choose the builder and the SSH key the daemon will use. The daemon runs as root, so the key must be readable by root:

   ```sh
   BUILDER_HOST="builder.example.org"
   BUILDER_USER="builder"
   BUILDER_KEY="/var/root/.ssh/id_builder"
   ```

2. Check that root can reach the builder:

   ```sh
   sudo ssh -i "${BUILDER_KEY}" "${BUILDER_USER}@${BUILDER_HOST}" true
   ```

   Accept the host key when asked, so that it lands in root's `known_hosts`. A build service may reject a plain shell command; in that case follow its own connection check.

3. Register the builder with the daemon:

   ```sh
   echo "builders = ssh-ng://${BUILDER_USER}@${BUILDER_HOST} x86_64-linux ${BUILDER_KEY} 8 1 big-parallel,kvm,nixos-test" | sudo tee -a /etc/nix/nix.conf
   echo "builders-use-substitutes = true" | sudo tee -a /etc/nix/nix.conf
   sudo launchctl kickstart -k system/org.nixos.nix-daemon
   ```

   `builders-use-substitutes` lets the builder download the kernel and desktop from the binary cache itself, instead of receiving gigabytes through the Mac. List `kvm` and `nixos-test` only if the builder really offers them.

4. On your own builder, the SSH user must be trusted by its Nix daemon. On NixOS that is `nix.settings.trusted-users`.

5. Confirm that builds go to the builder. `--max-jobs 0` forbids building locally, so this only succeeds remotely:

   ```sh
   nix build --max-jobs 0 --rebuild "nixpkgs#legacyPackages.x86_64-linux.hello"
   ```

   If it reports that `hello` is not in the store yet, run it once without `--rebuild`.

## Related

- Previous step: [Prepare the Mac](prepare-the-mac.md)
- Next step: [Install NixOS](install.md)
- [Reference](reference.md)
