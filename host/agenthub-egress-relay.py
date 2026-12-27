#!/usr/bin/env python3
"""TCP relay exposing the host-only Clash proxy to Docker containers.

Container traffic to Windows/WSL loopback cannot reach 127.0.0.1:7897, so
the agenthub container dials host.docker.internal:17897 instead.
"""
import socket
import socketserver
import sys
import threading

LISTEN_ADDR = ("0.0.0.0", 17897)
TARGET_ADDR = ("127.0.0.1", 7897)


def pipe(src: socket.socket, dst: socket.socket) -> None:
    try:
        while True:
            data = src.recv(65536)
            if not data:
                break
            dst.sendall(data)
    except OSError:
        pass
    finally:
        try:
            dst.shutdown(socket.SHUT_WR)
        except OSError:
            pass


class Handler(socketserver.BaseRequestHandler):
    def handle(self) -> None:
        try:
            upstream = socket.create_connection(TARGET_ADDR, timeout=5)
        except OSError:
            return
        # create_connection leaves the connect timeout on the socket. A 5s read
        # timeout closes idle SSE streams (model/tool steps can pause longer),
        # which surfaces in agenthub as resource_unreachable.
        upstream.settimeout(None)
        client = self.request
        t = threading.Thread(target=pipe, args=(client, upstream), daemon=True)
        t.start()
        pipe(upstream, client)
        t.join(timeout=5)
        try:
            upstream.close()
        except OSError:
            pass


class Server(socketserver.ThreadingTCPServer):
    allow_reuse_address = True
    daemon_threads = True


def main() -> int:
    with Server(LISTEN_ADDR, Handler) as srv:
        srv.serve_forever()
    return 0


if __name__ == "__main__":
    sys.exit(main())
