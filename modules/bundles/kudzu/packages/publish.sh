# answers for a .local name on the lan with this machine's lan address, until
# the address changes or the name is lost. systemd starts it again then
#
#   kudzu-publish <name>.local
#
# wizardwatch's, from their kudzu branch

name=$1

address() {
  local found
  read -r found _ < <(kudzu-lan-address) || true
  echo "${found:-}"
}

current=$(address)
if [ -z "$current" ]; then
  echo "waiting for a lan address"
  until current=$(address) && [ -n "$current" ]; do sleep 2; done
fi

avahi-publish --address --no-reverse "$name" "$current" &
publisher=$!
trap 'kill "$publisher" 2>/dev/null || true; wait "$publisher" || true' EXIT

while kill -0 "$publisher" 2>/dev/null; do
  if [ "$(address)" != "$current" ]; then
    echo "the lan address is no longer $current"
    exit 0
  fi
  sleep 2
done
echo "$name is no longer published, is another runner using it?"
