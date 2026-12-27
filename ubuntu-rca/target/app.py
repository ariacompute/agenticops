#!/usr/bin/env python3
"""Minimal local Ubuntu service used by the RCA fault-injection target.

Modes (RCA_APP_MODE env, read at startup):
  healthy   - respond 200 quickly (default)
  slow      - sleep 6s before responding (triggers nginx proxy_read_timeout)
  crashloop - exit 1 immediately so a supervisor can observe repeated restarts
  leak      - keep allocating 1 MiB blocks until stopped
"""

import http.server
import os
import sys
import time

MODE = os.environ.get("RCA_APP_MODE", "healthy")
LOG = "/var/log/rca-app.log"
CACHE = []


def log(msg):
    line = f"{time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())} ubuntu-rca-target app[pid={os.getpid()}]: {msg}\n"
    with open(LOG, "a", encoding="utf-8") as fh:
        fh.write(line)
    sys.stderr.write(line)
    sys.stderr.flush()


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        if MODE == "slow":
            log(f"ERROR slow query 6.0s on {self.path}")
            time.sleep(6)
        if MODE == "leak":
            CACHE.append(bytearray(1024 * 1024))
            log(f"INFO cache dict size={len(CACHE)} entries, gc collected=0")
        body = b'{"status":"ok","mode":"' + MODE.encode() + b'"}'
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt, *args):
        log("request " + (fmt % args))


if __name__ == "__main__":
    log(f"starting in mode={MODE}")
    if MODE == "crashloop":
        log("ERROR failed to bind 0.0.0.0:8080: Address already in use")
        sys.exit(1)
    if MODE == "leak":
        CACHE.append(bytearray(1024 * 1024))
        log("WARNING background cache growth started")
    http.server.ThreadingHTTPServer(("0.0.0.0", 8080), Handler).serve_forever()
