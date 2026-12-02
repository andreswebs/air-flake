# shellcheck shell=bash
# install-air: wipe a disk and install the pre-built "air" system onto an
# encrypted root. No network needed.
#
# Usage: sudo install-air /dev/sda
#
# The shebang, strict mode and AIR_SYSTEM come from the Nix wrapper
# (writeShellApplication). For unattended runs, AIR_CONFIRM, AIR_USER,
# AIR_LUKS_PASSPHRASE and AIR_USER_PASSWORD replace the prompts.

readonly TARGET="/mnt"
readonly MAPPER_NAME="cryptroot"
readonly MAPPER_DEVICE="/dev/mapper/${MAPPER_NAME}"
readonly USER_GROUPS="wheel,networkmanager,video"
readonly TARGET_BIN="/nix/var/nix/profiles/system/sw/bin"

function echo_stderr() {
    echo "${*}" >&2
}

function partition_path() {
    local -r disk="${1}"
    local -r number="${2}"
    if [[ "${disk}" =~ [0-9]$ ]]; then
        echo "${disk}p${number}"
    else
        echo "${disk}${number}"
    fi
}

function confirm_wipe() {
    local -r disk="${1}"
    local answer="${AIR_CONFIRM:-}"
    if [ -z "${answer}" ]; then
        lsblk --output NAME,SIZE,MODEL,FSTYPE,LABEL "${disk}" >&2
        echo_stderr
        echo_stderr "This will ERASE EVERYTHING on ${disk}."
        if ! IFS= read -r -p "Type the device path again to confirm: " answer; then
            return 1
        fi
    fi
    [ "${answer}" = "${disk}" ]
}

# Checked against the installer's own accounts: a clash with a system account
# would otherwise only surface after the disk has been wiped.
function is_valid_username() {
    [[ "${1}" =~ ^[a-z_][a-z0-9_-]{0,31}$ ]] && ! getent passwd "${1}" >/dev/null
}

function read_username() {
    local name
    while true; do
        if ! IFS= read -r -p "Username: " name; then
            echo_stderr
            echo_stderr "no input for: Username"
            return 1
        fi
        if is_valid_username "${name}"; then
            break
        fi
        echo_stderr "use lowercase letters, digits, '_' or '-', starting with a letter or '_',"
        echo_stderr "and not the name of a system account"
    done
    printf '%s' "${name}"
}

function read_secret() {
    local -r label="${1}"
    local first second
    while true; do
        # checked explicitly: errexit is off inside the caller's command
        # substitution, so a failed read at end of input would loop forever
        if ! IFS= read -r -s -p "${label}: " first; then
            echo_stderr
            echo_stderr "no input for: ${label}"
            return 1
        fi
        echo_stderr
        if ! IFS= read -r -s -p "${label} (again): " second; then
            echo_stderr
            echo_stderr "no input for: ${label}"
            return 1
        fi
        echo_stderr
        if [ -z "${first}" ]; then
            echo_stderr "${label} must not be empty"
        elif [ "${first}" != "${second}" ]; then
            echo_stderr "entries do not match, try again"
        else
            break
        fi
    done
    printf '%s' "${first}"
}

# Undoes whatever an interrupted or failed earlier run left behind, so the
# script can simply be run again.
function release_target() {
    if mountpoint --quiet "${TARGET}"; then
        umount --recursive "${TARGET}"
    fi
    if [ -e "${MAPPER_DEVICE}" ]; then
        cryptsetup close "${MAPPER_NAME}"
    fi
}

function partition_disk() {
    local -r disk="${1}"
    wipefs --all "${disk}"
    parted --script "${disk}" -- \
        mklabel gpt \
        mkpart ESP fat32 1MiB 1GiB \
        set 1 esp on \
        mkpart "${MAPPER_NAME}" 1GiB 100%
    udevadm settle
}

function format_disk() {
    local -r boot_part="${1}"
    local -r root_part="${2}"
    local -r passphrase="${3}"

    mkfs.fat -F 32 -n BOOT "${boot_part}"

    # printf without a trailing newline: with --key-file every byte on stdin
    # is key material, and the boot prompt strips the newline
    printf '%s' "${passphrase}" |
        cryptsetup luksFormat --type luks2 --batch-mode --key-file - "${root_part}"
    printf '%s' "${passphrase}" |
        cryptsetup open --allow-discards --key-file - "${root_part}" "${MAPPER_NAME}"

    mkfs.ext4 -F -L nixos "${MAPPER_DEVICE}"
    udevadm settle
}

function mount_target() {
    local -r boot_part="${1}"
    mount "${MAPPER_DEVICE}" "${TARGET}"
    mkdir --parents "${TARGET}/boot"
    mount --options umask=077 "${boot_part}" "${TARGET}/boot"
}

function install_system() {
    nixos-install --root "${TARGET}" --system "${AIR_SYSTEM}" \
        --no-channel-copy --no-root-passwd
}

# The user exists only on the target disk, never in the configuration, so the
# same image installs for anyone. NixOS leaves undeclared users alone, and
# adopts this one by name if a configuration declares it later.
function create_user() {
    local -r user="${1}"
    local -r password="${2}"
    nixos-enter --root "${TARGET}" --command \
        "${TARGET_BIN}/useradd --create-home --groups ${USER_GROUPS} --shell /run/current-system/sw/bin/bash ${user}"
    printf '%s:%s\n' "${user}" "${password}" |
        nixos-enter --root "${TARGET}" --command "${TARGET_BIN}/chpasswd"
}

function copy_flake() {
    mkdir --parents "${TARGET}/etc/nixos"
    cp --recursive --no-target-directory /iso/air-flake "${TARGET}/etc/nixos"
    chmod --recursive u+w "${TARGET}/etc/nixos"
}

function main() {
    local -r disk="${1:-}"
    if [ -z "${disk}" ] || [ ! -b "${disk}" ]; then
        echo_stderr "usage: sudo install-air /dev/sdX   (see: lsblk -d -o NAME,SIZE,MODEL)"
        return 1
    fi
    if [ "${EUID}" -ne 0 ]; then
        echo_stderr "run as root (sudo)"
        return 1
    fi

    if ! confirm_wipe "${disk}"; then
        echo_stderr "aborted: nothing was changed"
        return 1
    fi

    # everything is asked before anything is wiped, so the rest of the run is
    # unattended and a typo costs nothing
    local user="${AIR_USER:-}"
    if [ -z "${user}" ]; then
        user=$(read_username) || return 1
    elif ! is_valid_username "${user}"; then
        echo_stderr "invalid or reserved username in AIR_USER: ${user}"
        return 1
    fi
    local passphrase="${AIR_LUKS_PASSPHRASE:-}"
    if [ -z "${passphrase}" ]; then
        passphrase=$(read_secret "Disk passphrase") || return 1
    fi
    local password="${AIR_USER_PASSWORD:-}"
    if [ -z "${password}" ]; then
        password=$(read_secret "Login password for ${user}") || return 1
    fi

    local boot_part root_part
    boot_part=$(partition_path "${disk}" 1)
    root_part=$(partition_path "${disk}" 2)

    release_target
    partition_disk "${disk}"
    format_disk "${boot_part}" "${root_part}" "${passphrase}"
    mount_target "${boot_part}"
    install_system
    create_user "${user}" "${password}"
    copy_flake

    echo_stderr
    echo_stderr "Done. Remove the USB stick and reboot."
    echo_stderr "Unlock the disk with the passphrase, then log in as '${user}'."
}

if [[ "${BASH_SOURCE[0]:-${0}}" == "${0}" ]]; then
    main "${@}"
fi
