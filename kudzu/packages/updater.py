"""Keeps each kudzu runner's wildcard dns record on its current lan address.

A runner posts its address to /v1/report over the tailnet. Which runner is asking
comes from tailscale, not from the request, so a runner can only move its own
record. /v1/status shows the last report from every runner.
"""

import ipaddress
import json
import os
import subprocess
import threading
import time
import urllib.parse
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

API = os.environ["KUDZU_API_BASE"].rstrip("/")
TOKEN = os.environ["CLOUDFLARE_API_TOKEN"]
DOMAIN = os.environ["KUDZU_DOMAIN"]
RUNNERS = set(os.environ["KUDZU_RUNNERS"].split())
# a runner called runner-01 is runner-01.<tailnet>. on this tailnet, and no other
TAILNET = os.environ["KUDZU_TAILNET"].strip(".")
LISTEN = os.environ.get("KUDZU_LISTEN", "0.0.0.0")
PORT = int(os.environ["KUDZU_PORT"])
TTL = 60
# how long to take a record on trust before asking cloudflare again. something
# else can change it: another trellis, or a person
RECHECK = int(os.environ.get("KUDZU_RECHECK", "600"))

lock = threading.Lock()
zone_id = None
# runner -> {"address", "rebind", "reported", "changed", "checked"}
runners = {}


def log(message):
    print(message, flush=True)


def cloudflare(method, path, body=None):
    request = urllib.request.Request(
        API + path,
        method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={
            "Authorization": f"Bearer {TOKEN}",
            "Content-Type": "application/json",
        },
    )
    with urllib.request.urlopen(request, timeout=20) as response:
        data = json.load(response)
    if not data.get("success"):
        raise RuntimeError(f"cloudflare: {data.get('errors')}")
    return data["result"]


def set_record(runner, address):
    """Point *.<runner>.<domain> at address. Returns whether it had to change."""
    global zone_id
    if zone_id is None:
        zones = cloudflare("GET", "/zones?name=" + urllib.parse.quote(DOMAIN, safe=""))
        if not zones:
            raise RuntimeError(f"cloudflare: no zone called {DOMAIN}")
        zone_id = zones[0]["id"]

    name = f"*.{runner}.{DOMAIN}"
    record = {
        "type": "A",
        "name": name,
        "content": address,
        "ttl": TTL,
        "proxied": False,
        "comment": f"kudzu runner {runner}: lan address",
    }
    records = f"/zones/{zone_id}/dns_records"
    found = cloudflare(
        "GET", f"{records}?type=A&name=" + urllib.parse.quote(name, safe="")
    )
    if not found:
        cloudflare("POST", records, record)
        return True
    current = found[0]
    if current["content"] == address and not current.get("proxied"):
        return False
    cloudflare("PUT", f"{records}/{current['id']}", record)
    return True


def runner_at(source):
    """The runner behind a source address, or None.

    Only a machine on this tailnet counts. One shared in from another tailnet
    can have a runner's name, and tailscale gives a second machine with a
    taken name a suffix (runner-01-1), which is not that runner either.
    """
    try:
        out = subprocess.run(
            ["tailscale", "whois", "--json", source],
            capture_output=True,
            check=True,
            timeout=10,
        ).stdout
        name = json.loads(out)["Node"]["Name"]
    except (subprocess.SubprocessError, OSError, ValueError, KeyError):
        return None
    runner, _, tailnet = name.rstrip(".").partition(".")
    return runner if tailnet == TAILNET else None


def lan_address(text):
    """A private ipv4 address as text, or None."""
    try:
        address = ipaddress.IPv4Address(text)
    except (ValueError, TypeError):
        return None
    if not address.is_private or address.is_loopback or address.is_link_local:
        return None
    return str(address)


class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body):
        data = (json.dumps(body) + "\n").encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass

    def do_GET(self):
        if self.path != "/v1/status":
            return self.reply(404, {"error": "not found"})
        with lock:
            self.reply(200, {"domain": DOMAIN, "runners": runners})

    def do_POST(self):
        if self.path != "/v1/report":
            return self.reply(404, {"error": "not found"})

        runner = runner_at(self.client_address[0])
        if runner not in RUNNERS:
            log(f"refused a report from {self.client_address[0]} ({runner})")
            return self.reply(403, {"error": "not a kudzu runner"})

        try:
            length = int(self.headers.get("Content-Length", "0"))
            report = json.loads(self.rfile.read(min(length, 4096)))
            address = lan_address(report.get("address"))
            rebind = str(report.get("rebind", "unknown"))[:16]
        except (ValueError, AttributeError):
            return self.reply(400, {"error": "bad report"})
        if address is None:
            return self.reply(400, {"error": "address is not a private ipv4 address"})

        with lock:
            previous = runners.get(runner, {})
            changed = False
            now = int(time.time())
            checked = previous.get("checked", 0)
            # cloudflare is asked when the address moves, on the first report
            # after a start, and every so often in case the record was changed
            # from somewhere else
            if previous.get("address") != address or now - checked >= RECHECK:
                try:
                    changed = set_record(runner, address)
                except Exception as error:  # report it to the runner, keep serving
                    log(f"{runner}: could not set {address}: {error}")
                    return self.reply(502, {"error": "dns update failed"})
                checked = now
                if changed or previous.get("address") != address:
                    log(
                        f"{runner}: *.{runner}.{DOMAIN} -> {address}"
                        + ("" if changed else " (already set)")
                    )
            if previous.get("rebind") != rebind:
                log(f"{runner}: rebind check is {rebind}")
            runners[runner] = {
                "address": address,
                "rebind": rebind,
                "reported": now,
                "changed": now if changed else previous.get("changed"),
                "checked": checked,
            }
        self.reply(200, {"runner": runner, "address": address, "changed": changed})


if __name__ == "__main__":
    log(f"kudzu updater for {DOMAIN}, runners: {' '.join(sorted(RUNNERS)) or '(none)'}")
    ThreadingHTTPServer((LISTEN, PORT), Handler).serve_forever()
