# keeps the runner's dns server on the runner's current lan address: writes
# the names it answers for, and puts the lan's own router first among the
# resolvers everything else goes to, so names only the router knows still
# resolve
#
# its settings come from the environment:
#   KUDZU_DNS_DIR       where dnsmasq reads `hosts` and `upstream` from
#   KUDZU_DNS_NAMES     names to answer with the lan address, space separated
#   KUDZU_DNS_FALLBACK  resolvers to use after the router, space separated

dir=$KUDZU_DNS_DIR
read -ra names <<<"$KUDZU_DNS_NAMES"
read -ra fallback <<<"$KUDZU_DNS_FALLBACK"

last=
while true; do
  now=$(kudzu-lan-address)
  if [ -n "$now" ] && [ "$now" != "$last" ]; then
    read -r address _ gateway <<<"$now"

    for name in "${names[@]}"; do echo "$address $name"; done > "$dir/hosts.new"
    {
      [ -z "$gateway" ] || echo "nameserver $gateway"
      for server in "${fallback[@]}"; do echo "nameserver $server"; done
    } > "$dir/upstream.new"
    mv "$dir/hosts.new" "$dir/hosts"
    mv "$dir/upstream.new" "$dir/upstream"

    # dnsmasq reads the names again on a hangup, and watches the upstream
    # file by itself
    systemctl kill --signal=HUP dnsmasq.service 2>/dev/null || true
    echo "answering ${#names[@]} names with $address, passing the rest to ${gateway:-the fallbacks}"
    last=$now
  fi
  sleep 2
done
