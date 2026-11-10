"""Serves the web build so you can play it on a phone over Wi-Fi.

    python tools/serve_web.py            # serves ../build/web on port 8060

Then open one of the printed http://<your-pc>:8060 addresses in Safari on
an iPhone connected to the same Wi-Fi. The first run may trigger a Windows
Firewall prompt: allow it on private networks.
"""
import http.server
import os
import socket
import socketserver
import sys

PORT = int(sys.argv[1]) if len(sys.argv) > 1 else 8060
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", "..", "build", "web"))


class Handler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map,
                      ".wasm": "application/wasm", ".pck": "application/octet-stream", ".js": "text/javascript"}

    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=ROOT, **kwargs)

    def end_headers(self):
        # Always fetch the latest build while play-testing.
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


def lan_addresses():
    addrs = set()
    try:
        for info in socket.getaddrinfo(socket.gethostname(), None, socket.AF_INET):
            addrs.add(info[4][0])
    except socket.gaierror:
        pass
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("10.255.255.255", 1))  # no packet is sent; picks the LAN interface
        addrs.add(s.getsockname()[0])
        s.close()
    except OSError:
        pass
    return sorted(a for a in addrs if not a.startswith("127."))


if __name__ == "__main__":
    if not os.path.exists(os.path.join(ROOT, "index.html")):
        sys.exit(f"No web build in {ROOT}. Export the 'Web' preset first.")
    socketserver.ThreadingTCPServer.allow_reuse_address = True
    with socketserver.ThreadingTCPServer(("0.0.0.0", PORT), Handler) as httpd:
        print(f"Serving {ROOT}", flush=True)
        print(f"  on this PC:  http://localhost:{PORT}")
        for a in lan_addresses():
            print(f"  on a phone:  http://{a}:{PORT}", flush=True)
        print("Press Ctrl+C to stop.", flush=True)
        httpd.serve_forever()
