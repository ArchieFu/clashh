#!/usr/bin/env python3
"""Short-lived synthetic HTTP fixture. No client address or request is logged."""

import argparse
from http.server import BaseHTTPRequestHandler, HTTPServer
from ipaddress import ip_address
import secrets
import time


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bind", required=True, help="This computer's private LAN IPv4 address")
    parser.add_argument("--seconds", type=int, default=300)
    args = parser.parse_args()
    address = ip_address(args.bind)
    if address.version != 4 or not address.is_private or address.is_unspecified:
        parser.error("bind must be a specific private IPv4 address")
    port = 38089
    path = "/" + secrets.token_hex(8)
    hits = 0

    class Handler(BaseHTTPRequestHandler):
        def setup(self):
            super().setup()
            self.connection.settimeout(2)
        def log_message(self, *args):
            pass
        def do_GET(self):
            nonlocal hits
            if self.path != path:
                self.send_error(404)
                return
            hits += 1
            reply = f"ClashH LAN fixture OK ({hits})\n".encode("ascii")
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(reply)))
            self.end_headers()
            self.wfile.write(reply)
            print(f"Fixture hits: {hits}", flush=True)

    with HTTPServer((str(address), port), Handler) as server:
        server.timeout = 0.5
        deadline = time.monotonic() + min(300, max(1, args.seconds))
        print(f"http://{address}:{port}{path}", flush=True)
        while time.monotonic() < deadline:
            server.handle_request()
    print(f"Fixture stopped; hits: {hits}", flush=True)


if __name__ == "__main__":
    main()
