"""Server voor proef.ps1 die, net als GitHub, een deel van een bestand kan sturen.  python proefserver.py <map>"""
import http.server
import os
import re
import sys
import time


class Antwoord(http.server.SimpleHTTPRequestHandler):
    def do_GET(self):
        pad = self.translate_path(self.path)
        if not os.path.isfile(pad):
            self.send_error(404)
            return
        with open(pad, "rb") as f:
            inhoud = f.read()
        deel = re.match(r"bytes=(\d+)-(\d+)", self.headers.get("Range", ""))
        if deel:
            inhoud = inhoud[int(deel[1]):int(deel[2]) + 1]
        self.send_response(206 if deel else 200)
        self.send_header("Content-Length", str(len(inhoud)))
        self.end_headers()
        try:
            for i in range(0, len(inhoud), 1 << 20):
                self.wfile.write(inhoud[i:i + (1 << 20)])
                if os.path.exists("traag"):
                    time.sleep(0.4)
        except OSError:      # de starter stopt halverwege
            pass


os.chdir(sys.argv[1])
http.server.ThreadingHTTPServer(("127.0.0.1", 8765), Antwoord).serve_forever()
