#!/usr/bin/env bash
set -euo pipefail

# every host in the flake, substituted in by modules/installer/default.nix
HOSTS=(@hosts@)

# the flake source and revision this ISO was built from, also substituted in.
# installing from the copy on the ISO means the installer provisions exactly
# the code it shipped with, even if that revision was never pushed.
BUILD_SRC="@src@"
BUILD_REF="@ref@"

FLAKE_REF="${NIXCONFIG_FLAKE_REF:-$BUILD_SRC}"
GIT_URL="${NIXCONFIG_GIT_URL:-https://github.com/ryleu/nixconfig.git}"
GIT_REF="${NIXCONFIG_GIT_REF:-$BUILD_REF}"

while [[ $# -gt 0 ]]; do
  case "$1" in
  --flake)
    FLAKE_REF="$2"
    shift 2
    ;;
  --git-url)
    GIT_URL="$2"
    shift 2
    ;;
  --git-ref)
    GIT_REF="$2"
    shift 2
    ;;
  -h | --help)
    cat <<EOF
Usage: host-install [--flake <flake-ref>] [--git-url <url>] [--git-ref <ref>]

Installs a host onto the selected disk and clones the flake source into
/etc/nixos so future \`nixos-rebuild\`s work out of the box.

  --flake <ref>     Flake reference to install from (default: $FLAKE_REF).
                    Set NIXCONFIG_FLAKE_REF to override the default.
  --git-url <url>   Git URL to clone into /etc/nixos (default: $GIT_URL).
                    Set NIXCONFIG_GIT_URL to override the default.
  --git-ref <ref>   Git branch/tag/sha to check out (default: $GIT_REF).
                    Set NIXCONFIG_GIT_REF to override the default.

This installer ISO was built from $BUILD_REF
EOF
    exit 0
    ;;
  *)
    echo "unknown argument: $1" >&2
    exit 2
    ;;
  esac
done

echo "nixconfig installer"
echo "  built from: $BUILD_REF"
echo "  flake:   $FLAKE_REF"
echo "  git url: $GIT_URL"
echo "  git ref: $GIT_REF"
echo
echo "select a host:"
for i in "${!HOSTS[@]}"; do
  printf "  %d) %s\n" $((i + 1)) "${HOSTS[$i]}"
done
echo

read -rp "host number: " host_index
if ! [[ $host_index =~ ^[0-9]+$ ]] || ((host_index < 1)) || ((host_index > ${#HOSTS[@]})); then
  echo "invalid choice" >&2
  exit 1
fi
HOST="${HOSTS[$((host_index - 1))]}"
echo "selected host: $HOST"
echo

echo "available devices:"
lsblk -dno NAME,SIZE,MODEL
echo

read -rp "target disk [/dev/nvme0n1]: " DEVICE
DEVICE="${DEVICE:-/dev/nvme0n1}"

if [[ ! -b $DEVICE ]]; then
  echo "$DEVICE is not a block device" >&2
  exit 1
fi

echo
echo "about to erase $DEVICE and install $HOST from $FLAKE_REF."
lsblk "$DEVICE"
echo
read -rp "type 'yes' to continue: " confirm
if [[ $confirm != "yes" ]]; then
  echo "aborted"
  exit 1
fi

# the disk layout is part of the host's own config, with the device left for
# install time. build the host's disko script with the device filled in
echo
echo "==> building the disk layout for $HOST..."
format_pkg="$(
  sudo nix build --no-link --print-out-paths --impure \
    --argstr flake "$FLAKE_REF" --argstr host "$HOST" --argstr device "$DEVICE" \
    --expr '
      { flake, host, device }:
      ((builtins.getFlake flake).nixosConfigurations.${host}.extendModules {
        modules = [ { disko.devices.disk.main.device = device; } ];
      }).config.system.build.destroyFormatMount
    '
)"

# an encrypted host asks for its LUKS passphrase here
echo
echo "==> partitioning $DEVICE with disko..."
sudo "$format_pkg/bin/disko-destroy-format-mount" --yes-wipe-all-disks

echo
echo "==> installing NixOS for host $HOST..."
sudo nixos-install \
  --flake "${FLAKE_REF}#${HOST}" \
  --no-root-passwd

echo
echo "==> populating /mnt/etc/nixos..."
sudo rm -rf /mnt/etc/nixos

# prefer a real clone so future updates can just be `git pull`. checkout rather
# than `clone --branch` so that a bare commit sha works too.
if sudo git clone "$GIT_URL" /mnt/etc/nixos &&
  sudo git -C /mnt/etc/nixos checkout "$GIT_REF"; then
  echo "checked out $GIT_REF from $GIT_URL"
else
  # offline, or $GIT_REF was never pushed. fall back to the source on the ISO
  # so /etc/nixos always matches the system we just installed.
  echo "could not check out $GIT_REF from $GIT_URL, using the copy on this ISO" >&2
  sudo rm -rf /mnt/etc/nixos
  sudo cp -rT "$BUILD_SRC" /mnt/etc/nixos
  # the source came from the read-only nix store
  sudo chmod -R u+w /mnt/etc/nixos
  echo "note: /etc/nixos is a plain copy, not a git checkout. to get history back," >&2
  echo "      push $BUILD_REF and re-clone $GIT_URL over it." >&2
fi

echo
echo "next: boot the new system, then set up secure boot and the tpm unlock."
echo "the steps are in /etc/nixos/README.md."
echo
read -rp "install complete. reboot? [y/N]: " reboot_now
if [[ $reboot_now =~ ^[Yy]$ ]]; then
  sudo reboot
fi
