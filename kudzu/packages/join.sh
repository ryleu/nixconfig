# joins the tailnet with a single-use key that kudzu-provision left on the
# card, then deletes the key. does nothing on a vine that has already joined
#
#   kudzu-join <key file>

key=$1
vine=$(cat /proc/sys/kernel/hostname)

# tailscaled takes a moment to say where it stands
state=
for _ in $(seq 30); do
  state=$(tailscale status --json 2>/dev/null | jq -r '.BackendState // empty' || true)
  [ -z "$state" ] || [ "$state" = NoState ] || break
  sleep 1
done

# tailscale adds a suffix when the name is taken, by this vine's old card
# for one. the crowns only know the vine by its name
named() {
  local name
  name=$(tailscale status --json | jq -r '.Self.DNSName | split(".")[0]')
  [ "$name" = "$vine" ] || echo "warning: the tailnet knows this vine as $name, so crowns will refuse its reports. remove the old $vine from the tailscale admin console and rename this one" >&2
}

if [ "$state" = Running ]; then
  rm -f "$key"
  named
  exit 0
fi
if [ ! -s "$key" ]; then
  echo "not on the tailnet, and there is no key on the card. provision it again, or log in by hand with: tailscale up"
  exit 0
fi

tailscale up --timeout 60s --auth-key "file:$key"
rm -f "$key"
echo "joined the tailnet"
named
