# Local fake of the GitHub App API endpoints github-app-token calls (ADR-007).
# Usage: fake-api.py <app public key> <request log>; prints the port it listens on.
import base64, json, subprocess, sys, tempfile, time
from http.server import BaseHTTPRequestHandler, HTTPServer
pub, log = sys.argv[1], sys.argv[2]
INSTALLED = {"/repos/acme/app/installation": 42, "/repos/acme/lib/installation": 42, "/users/acme/installation": 42}
def b64d(s): return base64.urlsafe_b64decode(s + "=" * (-len(s) % 4))
def jwt_ok(h):
    if not h.startswith("Bearer "): return False
    try:
        head, body, sig = h[7:].split(".")
        claims = json.loads(b64d(body))
        if json.loads(b64d(head)) != {"alg": "RS256", "typ": "JWT"} or claims["iss"] != "12345": return False
        if not (claims["iat"] <= time.time() < claims["exp"]) or claims["exp"] - claims["iat"] > 600: return False
        with tempfile.NamedTemporaryFile() as d, tempfile.NamedTemporaryFile() as s:
            d.write(f"{head}.{body}".encode()); d.flush(); s.write(b64d(sig)); s.flush()
            return subprocess.run(["openssl", "dgst", "-sha256", "-verify", pub, "-signature", s.name, d.name], capture_output=True).returncode == 0
    except Exception:
        return False
class H(BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def send(self, code, obj):
        b = json.dumps(obj).encode(); self.send_response(code)
        self.send_header("Content-Type", "application/json"); self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_GET(self):
        if not jwt_ok(self.headers.get("Authorization", "")): return self.send(401, {"message": "A JSON web token could not be decoded"})
        if self.path in INSTALLED: return self.send(200, {"id": INSTALLED[self.path]})
        self.send(404, {"message": "Not Found"})
    def do_POST(self):
        if not jwt_ok(self.headers.get("Authorization", "")): return self.send(401, {"message": "A JSON web token could not be decoded"})
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        open(log, "a").write(self.path + " " + body.decode() + "\n")
        if self.path == "/app/installations/42/access_tokens": return self.send(201, {"token": "ghs_FAKEtoken0123456789", "expires_at": "2099-01-01T00:00:00Z"})
        self.send(404, {"message": "Not Found"})
srv = HTTPServer(("127.0.0.1", 0), H)
print(srv.server_port, flush=True)
srv.serve_forever()
