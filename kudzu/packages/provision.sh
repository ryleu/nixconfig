# writes a runner's sd card: its image, a root partition grown to fill the
# card, and the single-use key it joins the tailnet with on first boot
#
#   kudzu-provision <runner> <device> [--wifi <ssid>]
#
# run from the fleet's flake, or set KUDZU_FLAKE to it. asks for the key (make a
# single-use, pre-approved, tagged one in the tailscale admin console) and,
# with --wifi, for that network's password. TS_AUTHKEY and KUDZU_WIFI_PASSWORD
# answer for a script

usage() {
  echo "usage: kudzu-provision <runner> <device> [--wifi <ssid>]" >&2
  exit 2
}

runner=${1:-}
device=${2:-}
[ -n "$runner" ] && [ -n "$device" ] || usage
shift 2
ssid=
while [ $# -gt 0 ]; do
  case $1 in
    --wifi) ssid=${2:-}; [ -n "$ssid" ] || usage; shift 2 ;;
    *) usage ;;
  esac
done
flake=${KUDZU_FLAKE:-.}

[ -b "$device" ] || { echo "$device is not a block device" >&2; exit 1; }
[ "$(lsblk -dno TYPE "$device")" = disk ] || { echo "$device is a partition. give the whole card" >&2; exit 1; }
# never the disk this machine runs from
if lsblk -no MOUNTPOINTS "$device" | grep -qxE '/|/nix|/nix/store|/boot|/home|\[SWAP\]'; then
  echo "$device holds this machine's own system. refusing" >&2
  exit 1
fi

if ! nix eval --raw "$flake#nixosConfigurations.$runner.config.networking.hostName" >/dev/null 2>&1; then
  echo "there is no runner called $runner in $flake. add it to the fleet first" >&2
  exit 1
fi
if [ -n "$ssid" ] && [ "$(nix eval "$flake#nixosConfigurations.$runner.config.networking.wireless.iwd.enable")" != true ]; then
  echo "$runner does not use wifi. set \`wifi = true\` for it in the fleet first, if its board has wifi" >&2
  exit 1
fi

key=${TS_AUTHKEY:-}
if [ -z "$key" ]; then
  read -rsp "tailscale auth key for $runner: " key
  echo
fi
case $key in
  tskey-auth-* | tskey-client-*) ;;
  *) echo "that does not look like a tailscale auth key (tskey-auth-...)" >&2; exit 1 ;;
esac

password=
if [ -n "$ssid" ]; then
  password=${KUDZU_WIFI_PASSWORD:-}
  if [ -z "$password" ]; then
    read -rsp "password for the wifi network $ssid: " password
    echo
  fi
fi

echo "building $runner's image"
image=$(nix build "$flake#$runner-sd-image" --no-link --print-out-paths)
image=$(echo "$image"/sd-image/*.img)

echo
echo "this erases everything on $device:"
lsblk -o NAME,SIZE,TRAN,MODEL,MOUNTPOINTS "$device"
read -rp "type the device's name ($(basename "$device")) to go ahead: " answer
[ "$answer" = "$(basename "$device")" ] || { echo "stopped, nothing written"; exit 1; }

# a desktop may have mounted the card's old partitions
for mounted in $(lsblk -lnpo NAME,MOUNTPOINTS "$device" | awk '$2 != "" { print $1 }'); do
  sudo umount "$mounted"
done

echo "writing the image"
sudo dd if="$image" of="$device" bs=4M conv=fsync status=progress
sudo partprobe "$device"
sudo udevadm settle

echo "growing the root partition to fill the card"
sudo parted -s "$device" resizepart 2 100%
sudo partprobe "$device"
sudo udevadm settle
root=$(lsblk -lnpo NAME "$device" | sed -n 3p)
# 1 means it fixed something, which is fine
sudo e2fsck -fp "$root" || [ $? -le 1 ]
sudo resize2fs "$root"

mnt=$(mktemp -d)
cleanup() {
  sudo umount "$mnt" 2>/dev/null || true
  rmdir "$mnt" 2>/dev/null || true
}
trap cleanup EXIT
sudo mount "$root" "$mnt"

echo "leaving the tailnet key on the card"
sudo install -d -m 700 "$mnt/var/lib/kudzu"
printf '%s' "$key" | sudo install -m 600 /dev/stdin "$mnt/var/lib/kudzu/tailscale-authkey"

if [ -n "$ssid" ]; then
  echo "leaving the wifi network on the card"
  # iwd names the file after the network, in hex unless the name is plain
  if [[ $ssid =~ ^[A-Za-z0-9\ _-]+$ ]]; then
    name=$ssid
  else
    name="=$(printf '%s' "$ssid" | od -An -tx1 | tr -d ' \n')"
  fi
  sudo install -d -m 700 "$mnt/var/lib/iwd"
  printf '[Security]\nPassphrase=%s\n' "$password" | sudo install -m 600 /dev/stdin "$mnt/var/lib/iwd/$name.psk"
fi

sudo umount "$mnt"
sync
echo
echo "$runner's card is ready. put it in, power it on, and give it a couple of minutes."
echo "it should then answer at http://kudzu.local and as $runner on the tailnet."
