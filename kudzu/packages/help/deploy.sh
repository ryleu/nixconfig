# puts the help page in front of every name under the domain that has no dns
# record of its own. safe to run again
#
#   nix run .#kudzu-help-deploy -- [domain]
#
# run by hand from a dev machine when worker.js changes, and after adding a
# dns record that goes through cloudflare (the orange cloud): until then the
# new name shows the help page. a trellis's own token is dns only and cannot
# do this
#
# needs a cloudflare api token in ~/.config/cloudflare/token that can edit the
# zone's dns (Zone > DNS > Edit), workers scripts (Account > Workers Scripts >
# Edit) and workers routes (Zone > Workers Routes > Edit), and the account id
# in ~/.config/cloudflare/id. KUDZU_HELP_WORKER is the worker to upload, which
# the package sets

domain=${1:-holymike.com}
script=kudzu-help
worker=$KUDZU_HELP_WORKER
token=$(cat ~/.config/cloudflare/token)
account=$(cat ~/.config/cloudflare/id)
api=https://api.cloudflare.com/client/v4

cf() {
  local out
  out=$(curl -sS -m 30 -H "Authorization: Bearer $token" "$@")
  if [ "$(jq -r .success <<<"$out")" != true ]; then
    echo "cloudflare said no: $(jq -c .errors <<<"$out")" >&2
    return 1
  fi
  jq -c .result <<<"$out"
}
json() { cf -H "Content-Type: application/json" "$@"; }

zone=$(cf "$api/zones?name=$domain" | jq -r '.[0].id')

echo "uploading the worker"
cf -X PUT "$api/accounts/$account/workers/scripts/$script" \
  -F 'metadata={"main_module":"worker.js","compatibility_date":"2026-01-01"};type=application/json' \
  -F "worker.js=@$worker;filename=worker.js;type=application/javascript+module" >/dev/null

# the wildcard has to go through cloudflare for the worker to see it. 100::
# is the usual stand-in for "there is no server behind this"
wildcard=$(jq -nc --arg name "*.$domain" \
  '{type: "AAAA", name: $name, content: "100::", proxied: true, ttl: 1, comment: "kudzu: help page for names not reached through a runner"}')
current=$(cf "$api/zones/$zone/dns_records?name=%2A.$domain")
if [ "$(jq -r 'length' <<<"$current")" = 1 ] \
  && [ "$(jq -r '.[0] | "\(.type) \(.content) \(.proxied)"' <<<"$current")" = "AAAA 100:: true" ]; then
  echo "the wildcard record is already in place"
else
  for id in $(jq -r '.[].id' <<<"$current"); do
    echo "removing the old wildcard record: $(jq -r --arg id "$id" '.[] | select(.id == $id) | "\(.type) \(.content)"' <<<"$current")"
    cf -X DELETE "$api/zones/$zone/dns_records/$id" >/dev/null
  done
  echo "adding the wildcard record"
  json -X POST "$api/zones/$zone/dns_records" --data "$wildcard" >/dev/null
fi

# the worker takes every name under the domain, except names that have their
# own record going through cloudflare. those keep doing what they did
routes=$(cf "$api/zones/$zone/workers/routes")
# route <pattern> [worker]: with no worker, the pattern is left alone
route() {
  local pattern=$1 worker=${2:-}
  if jq -e --arg p "$pattern" 'any(.[]; .pattern == $p)' <<<"$routes" >/dev/null; then
    return
  fi
  echo "adding the route $pattern"
  json -X POST "$api/zones/$zone/workers/routes" \
    --data "$(jq -nc --arg p "$pattern" --arg w "$worker" '{pattern: $p} + if $w == "" then {} else {script: $w} end')" >/dev/null
}
route "*.$domain/*" "$script"
records=$(cf "$api/zones/$zone/dns_records?per_page=500")
for name in $(jq -r --arg w "*.$domain" --arg d "$domain" '.[] | select(.proxied and .name != $w and .name != $d) | .name' <<<"$records" | sort -u); do
  route "$name/*"
done

echo "done. try https://anything.$domain/"
