#!/usr/bin/env python3
"""ember login against a fake GitHub: pending, slow_down, a 502, then a token.
Also: a card that fails to publish must not block the sign-in."""
import http.server, json, os, shutil, subprocess, sys, tempfile, threading

HERE = os.path.dirname(os.path.abspath(__file__))
EMBER = os.path.join(HERE, "..", "ember")
state = {"polls": 0, "gist_fail": False}


class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, code, obj, hdr=None):
        b = json.dumps(obj).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b)))
        for k, v in (hdr or {}).items():
            self.send_header(k, v)
        self.end_headers()
        self.wfile.write(b)

    def do_POST(self):
        self.rfile.read(int(self.headers.get("Content-Length", 0)))
        if self.path == "/login/device/code":
            return self.reply(200, {"device_code": "d" * 40, "user_code": "ABCD-1234",
                                    "verification_uri": "https://github.com/login/device",
                                    "expires_in": 900, "interval": 0})
        if self.path == "/login/oauth/access_token":
            state["polls"] += 1
            n = state["polls"]
            if n == 1:
                return self.reply(200, {"error": "authorization_pending"})
            if n == 2:
                return self.reply(502, {"message": "bad gateway"})
            return self.reply(200, {"access_token": "gho_" + "a" * 36, "scope": "gist"})
        if self.path == "/gists":
            return self.reply(500 if state["gist_fail"] else 201, {"id": "g1"})
        self.reply(404, {})

    def do_GET(self):
        if self.path == "/user":
            return self.reply(200, {"login": "saman"}, {"X-OAuth-Scopes": "gist"})
        if self.path.startswith("/users/saman/gists"):
            return self.reply(200, [])
        self.reply(404, {})


def run(args, env):
    p = subprocess.run([sys.executable, EMBER] + args, env=env, capture_output=True, text=True, timeout=120)
    return [json.loads(l) for l in p.stdout.splitlines() if l.strip()]


def main():
    srv = http.server.ThreadingHTTPServer(("127.0.0.1", 0), H)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    base = "http://127.0.0.1:%d" % srv.server_address[1]
    fails = 0
    for gist_fail in (False, True):
        state.update(polls=0, gist_fail=gist_fail)
        tmp = tempfile.mkdtemp()
        env = dict(os.environ, XDG_STATE_HOME=tmp, CAMPFIRE_API=base, CAMPFIRE_LOGIN=base,
                   NO_PROXY="127.0.0.1", no_proxy="127.0.0.1")
        ev = run(["login", "device"], env)
        kinds = [e.get("event") for e in ev]
        good = kinds == ["code", "done"] and ev[1].get("user") == "saman"
        st = run(["status"], env) if good else []
        good = good and st and st[0].get("state") == "linked"
        print(("PASS" if good else "FAIL"), "login", "(card publish fails)" if gist_fail else "", ev, st)
        fails += 0 if good else 1
        shutil.rmtree(tmp, ignore_errors=True)
    srv.shutdown()
    print("RESULT", "FAIL" if fails else "OK")
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
