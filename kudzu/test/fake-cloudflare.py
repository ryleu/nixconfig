"""A stand-in for the three cloudflare api calls the dns updater makes.

Only for the vm test. Keeps records in memory.
"""

import json
import sys
import urllib.parse
from http.server import BaseHTTPRequestHandler, HTTPServer

ZONE = "z1"
records = []


class Handler(BaseHTTPRequestHandler):
    def reply(self, result):
        data = json.dumps({"success": True, "errors": [], "result": result}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def body(self):
        return json.loads(self.rfile.read(int(self.headers["Content-Length"])))

    def log_message(self, *args):
        pass

    def do_GET(self):
        url = urllib.parse.urlparse(self.path)
        query = urllib.parse.parse_qs(url.query)
        if url.path == "/zones":
            return self.reply([{"id": ZONE, "name": query["name"][0]}])
        if url.path == f"/zones/{ZONE}/dns_records":
            name = query.get("name", [None])[0]
            return self.reply([r for r in records if name in (None, r["name"])])
        self.send_error(404)

    def do_POST(self):
        record = self.body() | {"id": f"r{len(records) + 1}"}
        records.append(record)
        self.reply(record)

    def do_DELETE(self):
        record_id = self.path.rsplit("/", 1)[1]
        records[:] = [r for r in records if r["id"] != record_id]
        self.reply({"id": record_id})

    def do_PUT(self):
        record_id = self.path.rsplit("/", 1)[1]
        for index, record in enumerate(records):
            if record["id"] == record_id:
                records[index] = self.body() | {"id": record_id}
                return self.reply(records[index])
        self.send_error(404)


if __name__ == "__main__":
    HTTPServer(("127.0.0.1", int(sys.argv[1])), Handler).serve_forever()
