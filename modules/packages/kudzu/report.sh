# tells the dns updaters which lan address this runner has, and whether the
# lan's own resolver will hand that address back for the runner's name. leaves
# the result where the kudzu.local page reads it
#
# its settings come from the environment:
#   KUDZU_RUNNER       this runner's name
#   KUDZU_DOMAIN       the domain its names are under
#   KUDZU_UPDATERS     every dns updater, separated by spaces
#   KUDZU_STATUS_FILE  where to leave the result

runner=$KUDZU_RUNNER
domain=$KUDZU_DOMAIN
status=$KUDZU_STATUS_FILE
read -ra updaters <<<"$KUDZU_UPDATERS"

read -r address dev _ < <(kudzu-lan-address) || true
if [ -z "${address:-}" ]; then
  echo "no lan address yet"
  exit 0
fi

# ask a resolver the lan's dhcp handed out for the runner's own name.
#   ok       it answers with this address
#   stale    it answers with another address: dns is behind, or the record
#            has not been made yet
#   blocked  it answers with nothing, which is what dns rebinding protection
#            looks like
#   unknown  dhcp named no resolver, or none of them answered
rebind=unknown
resolvers=$(networkctl status "$dev" --json=short 2>/dev/null \
  | jq -r '.DNS[]? | select(.ConfigSource == "DHCPv4") | .AddressString' || true)

# whether the lan's dhcp hands out this runner as the dns server
handed=false
for resolver in $resolvers; do
  [ "$resolver" != "$address" ] || handed=true
done

for resolver in $resolvers; do
  # dig fails when the resolver does not answer. try the next one
  answer=$(dig +short +time=2 +tries=1 A "probe.$runner.$domain" "@$resolver" 2>/dev/null) || continue
  # the last line that is an address. the lines before are cnames
  answer=$(grep -E '^[0-9.]+$' <<<"$answer" | tail -n1 || true)
  case "$answer" in
    "$address") rebind=ok ;;
    "" | 0.0.0.0) rebind=blocked ;;
    *) rebind=stale ;;
  esac
  break
done

body=$(jq -nc --arg address "$address" --arg rebind "$rebind" '{address: $address, rebind: $rebind}')
sent=0
for updater in "${updaters[@]}"; do
  if curl -fsS -m 10 -X POST -H 'Content-Type: application/json' -d "$body" "$updater/v1/report"; then
    echo
    sent=1
  fi
done

echo "$runner is $address, rebind check: $rebind"

# written whole, then moved into place
jq -nc --arg runner "$runner" --arg address "$address" --arg rebind "$rebind" \
  --argjson reported "$sent" --argjson checked "$(date +%s)" --argjson handed "$handed" \
  '{runner: $runner, address: $address, rebind: $rebind, dns: $handed, reported: ($reported == 1), checked: $checked}' \
  > "$status.new"
chmod 644 "$status.new"
mv "$status.new" "$status"

# not a failure: the runner keeps routing without an updater, and a failed
# unit here would fail a deploy. the updaters' /v1/status shows when each
# runner last got through
[ "$sent" = 1 ] || echo "warning: no updater took the report" >&2
