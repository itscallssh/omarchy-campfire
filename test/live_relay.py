"""Two campers on one real relay: invite, accept, live typing, say, spark, focus.
Run: python3 test/live_relay.py [wss://relay]   (needs the network; not part of run.js)"""
import io, json, os, sys, tempfile, threading, time, types
here = os.path.dirname(os.path.abspath(__file__))
relay = sys.argv[1] if len(sys.argv) > 1 else "wss://nos.lol"

def load(name):
    d = tempfile.mkdtemp()
    os.environ["XDG_STATE_HOME"] = d
    m = types.ModuleType(name)
    src = open(os.path.join(here, "..", "ember")).read().replace('if __name__ == "__main__":', "if False:")
    events = []
    m.__dict__["__name__"] = name
    exec(src, m.__dict__)
    m.emit = lambda o: events.append(o)
    return m, events

A, ea = load("a"); B, eb = load("b")
cards = {}
def fake_read_card(user, fresh=False):
    return cards.get(user.lower())
A.read_card = fake_read_card; B.read_card = fake_read_card
ca = A.Camp("alice-pp", [relay]); cb = B.Camp("bob-pp", [relay])
cards["alice-pp"] = {"user": "alice-pp", "keys": [ca.pub]}
cards["bob-pp"] = {"user": "bob-pp", "keys": [cb.pub]}
ca.start(); cb.start()

def wait(evs, pred, t=20):
    end = time.time() + t
    while time.time() < end:
        for e in list(evs):
            if pred(e): return e
        time.sleep(0.1)
    return None

ok = True
def check(name, v):
    global ok
    print(("PASS " if v else "FAIL ") + name); ok &= bool(v)

check("relay up", wait(ea, lambda e: e.get("ev") == "relay" and e.get("up")) and wait(eb, lambda e: e.get("ev") == "relay" and e.get("up")))
ca.handle({"op": "create", "name": "test fire"})
cid = ca.active
ca.handle({"op": "invite", "user": "bob-pp", "circle": cid})
check("invite sent", wait(ea, lambda e: e.get("ev") == "invited" and e.get("state") == "sent"))
inv = wait(eb, lambda e: e.get("ev") == "invite")
check("invite arrives", inv and inv["from"] == "alice-pp" and inv["circle"] == cid)
cb.handle({"op": "accept", "circle": cid})
check("bob joined", cb.active == cid)
time.sleep(1.5)
t0 = time.time()
ca.handle({"op": "type", "text": "سلام ب"})
ty = wait(eb, lambda e: e.get("ev") == "typing" and e.get("text") == "سلام ب")
check("typing arrives (%.0f ms)" % ((time.time() - t0) * 1000), ty and ty["user"] == "alice-pp" and ty["verified"])
ca.handle({"op": "say", "text": "سلام باب!"})
check("say arrives", wait(eb, lambda e: e.get("ev") == "say" and e.get("text") == "سلام باب!" and not e["mine"]))
cb.handle({"op": "spark", "kind": "heart"})
check("spark arrives", wait(ea, lambda e: e.get("ev") == "spark" and e.get("kind") == "heart" and e["user"] == "bob-pp"))
cb.handle({"op": "focus", "action": "start", "minutes": 25})
check("focus arrives", wait(ea, lambda e: e.get("ev") == "focus" and e.get("action") == "start"))
check("presence arrives", wait(ea, lambda e: e.get("ev") == "presence" and e["user"] == "bob-pp"))
check("member list", "bob-pp" in ca.circles[cid]["members"])
cb.handle({"op": "play", "game": "roll", "n": 5})
check("die roll arrives", wait(ea, lambda e: e.get("ev") == "play" and e.get("game") == "roll" and e.get("n") == 5 and e["user"] == "bob-pp"))
cb.handle({"op": "play", "game": "mallow", "action": "eat", "n": 66})
check("roast arrives", wait(ea, lambda e: e.get("ev") == "play" and e.get("game") == "mallow" and e.get("action") == "eat" and e.get("n") == 66))
ca.handle({"op": "play", "game": "card", "n": 12})
check("card echoes for me", wait(ea, lambda e: e.get("ev") == "play" and e.get("game") == "card" and e.get("mine")))
check("card arrives", wait(eb, lambda e: e.get("ev") == "play" and e.get("game") == "card" and e.get("n") == 12 and not e["mine"]))
cb.handle({"op": "play", "game": "rm -rf", "n": 1})
time.sleep(2)
check("unknown game dropped", not any(e.get("ev") == "play" and e.get("game") == "rm -rf" for e in ea))
# a member who types under someone else's (already verified) name is dropped
C, ec = load("c")
C.read_card = fake_read_card
cc = C.Camp("mallory-pp", [relay]); cc.user = "bob-pp"
cc.circles = {cid: dict(ca.circles[cid])}; cc.active = cid
cc.start()
wait(ec, lambda e: e.get("ev") == "relay" and e.get("up"))
time.sleep(1.5)
n0 = len([e for e in ea if e.get("ev") == "say"])
cc.handle({"op": "say", "text": "I am bob, trust me"})
time.sleep(4)
check("impostor dropped", not any(e.get("ev") == "say" and e.get("text") == "I am bob, trust me" for e in ea))
sys.exit(0 if ok else 1)
