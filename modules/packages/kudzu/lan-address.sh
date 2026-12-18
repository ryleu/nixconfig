# prints "<address> <interface> <gateway>" for the route out to the lan, or
# nothing when there is none. the lan address is the one the default route
# leaves from, and the tailnet does not count

ip -4 -j route get 1.1.1.1 2>/dev/null \
  | jq -r '.[0] | select(.dev != "tailscale0" and .prefsrc != null) | "\(.prefsrc) \(.dev) \(.gateway // "")"' \
  || true
