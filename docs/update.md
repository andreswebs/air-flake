# How to update the system

The Git repository is the source of truth. Changes are made and test-built on the machine that has a builder, pushed, and then applied on the MacBook Air. The reason for this split is in [About this setup](about.md#updates-go-through-the-repository).

## Update packages

1. On the machine you build from, update the lock file and build the system:

   ```sh
   nix flake update
   nix build .#air --print-build-logs
   ```

   If the `wl` driver fails to compile against a new kernel, stop here. Restore `flake.lock` and try again later.

2. Commit and push `flake.lock`.

3. On the MacBook Air, build first, then switch:

   ```sh
   FLAKE_REF="github:${GITHUB_OWNER}/${GITHUB_REPO}#air"
   nixos-rebuild build --flake "${FLAKE_REF}"
   sudo nixos-rebuild switch --flake "${FLAKE_REF}"
   ```

   Set `GITHUB_OWNER` and `GITHUB_REPO` to where your copy of this repository lives.

   A `github:` reference downloads the repository over HTTPS and ignores your Git and SSH configuration, so it only works for a public repository. For a private one, fetch over SSH with a `git+ssh` reference, and pass `--sudo` instead of running the command under `sudo`:

   ```sh
   FLAKE_REF="git+ssh://git@github.com/${GITHUB_OWNER}/${GITHUB_REPO}#air"
   nixos-rebuild build --flake "${FLAKE_REF}"
   nixos-rebuild switch --flake "${FLAKE_REF}" --sudo
   ```

   Under `sudo`, Nix fetches as root, which has no SSH key for GitHub. With `--sudo`, the fetch and the build run as you, with your key, and only the activation runs as root.

## Change the configuration

Edit the files, build `.#air` as above, commit, push, and apply on the MacBook Air with the same `nixos-rebuild` commands.

## Roll back

If an update breaks something, reboot and choose the previous generation in the boot menu. Once booted, make it the default again:

```sh
sudo nixos-rebuild switch --rollback
```

## Move to a newer NixOS release

1. Change the `nixpkgs` input in `flake.nix` to the new release branch.
2. Run `nix flake update` and build `.#air`.
3. Run the install test described in [Build the installer](build-the-installer.md#build).
4. Only if both pass, commit, push and apply.

Do not move to `nixos-26.11` until `.#air` builds on it. See [About this setup](about.md#why-the-release-is-pinned).

## Work offline

The installer leaves a copy of the flake in `/etc/nixos` on the MacBook Air. It is a snapshot from install time and is not updated. Use it only when the repository is unreachable:

```sh
sudo nixos-rebuild switch --flake "/etc/nixos#air"
```

## Related

- [Troubleshooting](troubleshooting.md)
- [Reference](reference.md)
