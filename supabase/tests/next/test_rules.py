"""Checks the rules of the new Gecko system (rules.sql) on a throwaway database. Never point it at a real one.

The same rules are written here a second time, in plain Python, from the plan's wording. The database and this model must
agree on every press: allowed or refused, why, where the reel ends up, and what the other side may open.

Needs PostgreSQL 16 and `pip install "psycopg[binary]"`. On an empty database load stub.sql (a stand-in for Supabase sign-in),
then rules.sql, then: DSN="host=... dbname=..." python3 test_rules.py [every|life N|write N|all N]
"""
import copy, hashlib, json, os, random, sys, threading, time, uuid
from collections import Counter, deque
import psycopg

DSN = os.environ.get("DSN", "host=/tmp/gk/pg port=5439 user=postgres dbname=neo2")
ROAD = {"reel": ["idea", "script", "shoot", "edit", "ready", "live"], "carousel": ["idea", "script", "edit", "ready", "live"], "photos": ["idea", "shoot", "edit", "ready", "live"]}
SCRIPT = {"see", "say", "screen", "slide"}
CORE = ("step", "stand", "maker", "table", "scope", "if_done", "rounds", "gone", "with")


class No(Exception):
    pass


# ---------- the plan in words, as code ----------
def page(r, scope):
    rows = [(i, l) for i, l in r["lines"].items() if not l["gone"] and l["kind"] != "note" and l["text"].strip() and (scope == "all" or l["kind"] in ("title", "idea", "hook"))]
    rows.sort(key=lambda x: (x[1]["kind"] != "title", x[1]["pos"], x[0]))
    return [(i, l["kind"], l["text"]) for i, l in rows]


def mark(pg):
    return hashlib.md5("\n".join(f"{k}:{t}" for _, k, t in pg).encode()).hexdigest()


def differs(a, b, asked):
    A, B = {i: (k, t) for i, k, t in a}, {i: (k, t) for i, k, t in b}
    n = sum(1 for i in {*A, *B} if A.get(i) != B.get(i) and i not in asked)
    return n + ([i for i, _, _ in a if i in B] != [i for i, _, _ in b if i in A])


def turn(r):
    if r["gone"] or r["step"] == "live": return "nobody"
    return ({"gecko": "client", "client": "gecko"}[r["maker"]] if r["stand"] == "sent" else r["maker"])


def pen(r): return r["maker"] if r["step"] in ("idea", "script") else "gecko"
def what(step): return {"idea": "words", "script": "words", "edit": "cut", "ready": "final"}.get(step)
def last(r, w, scope="any"): return max((v for (x, v), z in r["vers"].items() if x == w and (scope == "any" or (z["scope"] == scope and z["given"]))), default=None)


def give(r, w, scope, content, who, kept=False):
    """Hands a version over. The same words taken back and sent again are the same version, not a new one."""
    v = last(r, w)
    if v and r["vers"][w, v]["content"] == content and r["vers"][w, v]["scope"] == scope and not r["vers"][w, v]["given"]:
        r["vers"][w, v].update(given=True, kept=kept)
    else:
        v = (v or 0) + 1; r["vers"][w, v] = dict(scope=scope, content=content, side=who["side"], given=True, kept=kept)
    r["touch"]["given"] = (w, v, False)
    return v


def model(r0, who, act, seen, data, gates):
    side, role = who["side"], who["role"]; boss = role in ("founder", "producer")
    if who["id"] is None: raise No("sign_in")
    if not boss and not who["seat"]: raise No("not_found")
    may = boss or (side == "client" and who["decides"]); r = copy.deepcopy(r0); r["touch"] = {}; road = ROAD[r["kind"]]; step, stand = r["step"], r["stand"]; w = what(step)
    if act in ("drop", "restore"):
        if not boss: raise No("not_you")
        if r["gone"] == (act == "drop"): raise No("not_now")
        r["gone"] = act == "drop"; return r
    if r["gone"]: raise No("not_now")
    talk = step in ("idea", "script", "edit")
    if not {"send": talk, "take_back": talk and stand == "sent", "yes": talk and stand == "sent", "answer": talk and stand == "sent", "noted_yes": talk and stand == "sent", "handle": talk and stand == "change", "close": talk and stand == "change",
            "fix": step in ("shoot", "edit", "ready"), "ask_again": step in ("shoot", "edit") and stand == "making", "reopen": step in ("shoot", "edit") and stand == "making", "filmed": step == "shoot", "refilm": step == "edit" and stand != "sent",
            "deliver": step == "ready" and stand in ("making", "sent"), "posted": step == "ready" and stand == "sent", "hand": step != "live" and stand != "sent"}[act]: raise No("not_now")
    mine = side == r["maker"]; cutter = role == "editor" and step == "edit" and who["id"] in (r["editor"], r["with"])
    if not {"send": may and mine, "take_back": may and mine, "close": may and mine, "yes": may and not mine, "answer": may and not mine, "noted_yes": role == "founder", "handle": (may and mine) or cutter,
            "hand": side == "gecko" and ((may and mine) or cutter), "fix": boss, "ask_again": boss, "filmed": boss, "refilm": boss, "deliver": boss, "reopen": may and side == "client", "posted": may}[act]: raise No("not_you")

    said = bool((data.get("text") or "").strip()); table = r["vers"].get((w, r["table"])) if r["table"] else None
    def look(scope):
        """The page as it would go, if it is worth sending and it's the one on this person's screen."""
        if scope not in ("idea", "all"): raise No("bad_call")
        pg = page(r, scope)
        if not any(k == "title" for _, k, _ in pg) or len(pg) < 2 or (scope == "all" and ("script" not in road or not any(k in SCRIPT for _, k, _ in pg))): raise No("needs_content")
        if seen != mark(pg): raise No("changed_since")
        return pg
    def fresh(kind, scope, content):
        v = last(r, kind, scope)
        if not said and v and r["vers"][kind, v]["content"] == content: raise No("nothing_new")
    def files():
        if not data.get("content"): raise No("needs_content")
        return data["content"]
    def unfilmed():
        if step == "edit" and ("shoot" in road or any(x == "cut" and z["given"] for (x, _), z in r["vers"].items())): raise No("not_now")
    def hooks():
        if step != "script" or r["kind"] != "reel": return None
        h = [i for i, k, _ in table["content"] if k == "hook"]; p = set(data.get("picks") or [])
        if len(h) > r["hooks"]:
            if len(p) != r["hooks"] or not p <= set(h): raise No("needs_picks")
            return sorted(p)
        return sorted(h)
    def asked(ver, kind):
        it = data.get("items") or []
        if not 1 <= len(it) <= 200: raise No("needs_items")
        for i in it:
            if i.get("kind") not in ("words", "note") or not (i.get("text") or "").strip(): raise No("needs_items")
            if kind == "words" and i.get("line") and i["line"] not in {x for x, _, _ in ver["content"]}: raise No("needs_items")
            if i["kind"] == "words" and (kind != "words" or not i.get("line")): raise No("needs_items")
        return it
    def move(to, maker=None, st="making", keep=False):
        if to != r["step"]:
            if not keep: r.update(table=None, scope=None, if_done=False)
            r["step"] = to; r["with"] = r["editor"] if to == "edit" else None
        r.update(stand=st, maker=maker or ({"script": r["writer"]}.get(to, "gecko")))
    def agree(v, h):
        r["ok"][step] = v
        if step == "script": r["ok"]["idea"] = v
        if h is not None: r["ok"]["hooks"] = h
        move(road[road.index(step) + 1])
    def forget(scope):
        for k in ("script", "hooks") + (("idea",) if scope == "idea" else ()): r["ok"].pop(k, None)
    def now_open(): return [i for i in r["items"].values() if i["what"] == w and i["v"] == r["table"] and i["state"] in ("open", "left")]
    def lines_asked(): return [i["line"] for i in r["items"].values() if i["what"] == "words" and i["v"] == r["table"] and i["state"] == "taken"]

    if act == "send" and w == "words" or act == "ask_again":
        if act == "ask_again": unfilmed()
        scope = data.get("scope") or "idea"; pg = look(scope); fresh("words", scope, pg)
        v = give(r, "words", scope, pg, who); forget(scope); r.update(table=v, scope=scope, if_done=False)
        move("script" if scope == "all" else "idea", "gecko" if act == "ask_again" else r["maker"], "sent", keep=True); r["with"] = None
    elif act == "send":
        c = files(); fresh("cut", None, c); r.update(table=give(r, "cut", None, c, who), scope=None, if_done=False, stand="sent"); r["with"] = None
    elif act == "take_back":
        r["vers"][w, r["table"]]["given"] = False; r["touch"]["given"] = (w, r["table"], True); r.update(table=None, scope=None, stand="making")
    elif act == "yes":
        if seen != str(r["table"]): raise No("changed_since")
        agree(r["table"], hooks())
    elif act == "noted_yes":
        if turn(r) != "client": raise No("not_now")
        if not said: raise No("needs_words")
        agree(r["table"], hooks())
    elif act == "answer":
        if seen != str(r["table"]): raise No("changed_since")
        for i in asked(table, w): r["items"][i["id"]] = dict(what=w, v=r["table"], line=i.get("line"), kind=i["kind"], text=i["text"], state="open"); r["touch"].setdefault("new", []).append(i["id"])
        r.update(stand="change", if_done=bool(data.get("if_done"))); r["rounds"] += step == "edit"
    elif act == "reopen":
        unfilmed(); v = r["ok"].get("script") or r["ok"].get("idea"); ver = r["vers"]["words", v]
        for i in asked(ver, "words"): r["items"][i["id"]] = dict(what="words", v=v, line=i.get("line"), kind=i["kind"], text=i["text"], state="open"); r["touch"].setdefault("new", []).append(i["id"])
        forget(ver["scope"]); r.update(table=v, scope=ver["scope"], if_done=bool(data.get("if_done"))); d = r["if_done"]; move("script" if "script" in road else "idea", "gecko", "change", keep=True); r["if_done"] = d
    elif act == "handle":
        i = r["items"].get(data.get("item")); how = data.get("how")
        if not i or i["what"] != w or i["v"] != r["table"] or i["state"] == "withdrawn" or how not in ("taken", "left", "open"): raise No("not_found")
        if i["state"] == how: raise No("not_now")
        r["touch"]["item"] = (data["item"], i["state"]); i["state"] = how
        if i["kind"] == "words" and how == "taken":
            l = r["lines"][i["line"]]
            if l["text"] != i["text"] or l["gone"]: s = uuid.uuid4().hex; r["touch"]["line"] = (i["line"], l["text"], l["gone"], s); l.update(text=i["text"], gone=False, stamp=s)
        if w == "words" and mine and may and r["if_done"] and not now_open():
            pg = page(r, r["scope"]); a = lines_asked(); good = any(k == "title" for _, k, _ in pg) and len(pg) > 1 and (r["scope"] == "idea" or any(k in SCRIPT for _, k, _ in pg))
            if good and (None in a or not differs(table["content"], pg, a)): agree(give(r, "words", r["scope"], pg, who), sorted(x for x, k, _ in pg if k == "hook") if step == "script" and r["kind"] == "reel" else None)
    elif act == "close":
        if not r["if_done"] or now_open(): raise No("not_now")
        if w == "cut": agree(give(r, "cut", None, files(), who), None)
        else:
            pg = look(r["scope"]); a = lines_asked(); kept = None not in a and differs(table["content"], pg, a) > 0
            agree(give(r, "words", r["scope"], pg, who, kept), sorted(x for x, k, _ in pg if k == "hook") if step == "script" and r["kind"] == "reel" else None)
    elif act == "fix":
        pg = look("all" if "script" in road else "idea"); key = "script" if "script" in r["ok"] else "idea"
        if r["vers"]["words", r["ok"][key]]["content"] == pg: raise No("nothing_new")
        r["ok"][key] = give(r, "words", "all" if "script" in road else "idea", pg, who, True)
    elif act == "filmed":
        if not gates[0]: raise No("deposit_first")
        move("edit")
    elif act == "refilm":
        if "shoot" not in road: raise No("not_now")
        move("shoot")
    elif act == "deliver": r.update(table=give(r, "final", None, files(), who), scope=None, if_done=False, stand="sent"); r["with"] = None
    elif act == "posted":
        if not gates[1]: raise No("balance_first")
        move("live")
    elif act == "hand":
        if turn(r) != "gecko": raise No("not_now")
        if data.get("to") not in who["team"]: raise No("not_found")
        r["with"] = data["to"]
    return r


def opens(r, side, w, v, gates):
    """May this side open that version?"""
    x = r["vers"].get((w, v))
    if not x or (x["side"] != side and not x["given"]): return "not_found"
    return "balance_first" if w == "final" and side == "client" and not gates[1] else "opens"


# ---------- the database ----------
HELP = """
create or replace function public.tries(p_reel uuid, p jsonb) returns jsonb language plpgsql as $$
declare x jsonb; o jsonb := '[]'; one jsonb; t text;
begin
  for x in select e from jsonb_array_elements(p) e loop
    perform set_config('request.jwt.claim.sub', coalesce(x->>'uid', ''), true);
    begin
      one := g.act(gen_random_uuid(), x->>'act', p_reel, x->>'seen', x->'data');
      raise exception using errcode = 'P0999', message = one::text;
    exception when sqlstate 'P0999' then o := o || jsonb_build_array(jsonb_build_object('ok', sqlerrm::jsonb));
      when others then o := o || jsonb_build_array(jsonb_build_object('no', sqlerrm)); end;
  end loop; return o;
end $$;"""


class Base:
    def __init__(self):
        self.c = psycopg.connect(DSN, autocommit=True); self.calls = 0

    def one(self, q, *a): return self.c.execute(q, a).fetchone()[0]

    def as_(self, uid, c=None): (c or self.c).execute("select set_config('request.jwt.claim.sub', %s, false)", (str(uid or ""),))

    def act(self, uid, act, reel, seen=None, data=None, id=None, conn=None):
        c = conn or self.c; self.calls += 1
        try: self.as_(uid, c); return True, c.execute("select g.act(%s,%s,%s,%s,%s)", (id or uuid.uuid4(), act, reel, seen, json.dumps(data or {}))).fetchone()[0]
        except psycopg.Error as e: return False, e.diag.message_primary

    def write(self, uid, ops, id=None, conn=None):
        c = conn or self.c
        try: self.as_(uid, c); return True, c.execute("select g.write(%s,%s)", (id or uuid.uuid4(), json.dumps(ops))).fetchone()[0]
        except psycopg.Error as e: return False, e.diag.message_primary


def setup(b):
    b.c.execute("truncate g.events, g.items, g.versions, g.line_log, g.lines, g.writes, g.reels, g.money, g.months, g.seats, g.brands, g.people cascade"); b.c.execute(HELP)
    A, B = (str(b.one("insert into g.brands(name) values (%s) returning id", n)) for n in ("Brand A", "Brand B")); P = {}
    for key, side, role in [("founder", "gecko", "founder"), ("producer", "gecko", "producer"), ("editor", "gecko", "editor"), ("editor2", "gecko", "editor"), ("editor_elsewhere", "gecko", "editor"), ("client", "client", None), ("client_reads", "client", None), ("other_client", "client", None)]:
        uid = str(uuid.uuid4()); P[key] = dict(uid=uid, id=str(b.one("insert into g.people(user_id, name, side, role) values (%s,%s,%s,%s) returning id", uid, key, side, role)), side=side, role=role, seat=False, decides=False)
    for key, brand, dec in [("editor", A, True), ("editor2", A, True), ("client", A, True), ("client_reads", A, False), ("other_client", B, True), ("editor_elsewhere", B, True)]:
        b.c.execute("insert into g.seats(person_id, brand_id, decides) values (%s,%s,%s)", (P[key]["id"], brand, dec))
        if brand == A: P[key].update(seat=True, decides=dec)
    P["signed_out"] = dict(uid=None, id=None, side=None, role=None, seat=False, decides=False)
    team = {P[k]["id"] for k in ("founder", "producer", "editor", "editor2")}
    for p in P.values(): p["team"] = team
    return A, B, P


def month(b, brand, writer="gecko", gates=(True, True), hooks=2):
    m = str(b.one("insert into g.months(brand_id, name, price, writer, hooks) values (%s,'Month',2999,%s,%s) returning id", brand, writer, hooks))
    for label, opens_, paid in (("Deposit", "shoot", gates[0]), ("Balance", "files", gates[1])):
        b.c.execute("insert into g.money(month_id, dir, label, amount, opens, paid_on) values (%s,'in',%s,1499.5,%s,%s)", (m, label, opens_, "2026-12-22" if paid else None))
    return m


U = lambda n: str(uuid.uuid5(uuid.NAMESPACE_OID, str(n)))
def blank(kind, writer, editor, hooks=2): return dict(kind=kind, writer=writer, hooks=hooks, step="idea", stand="making", maker="gecko", table=None, scope=None, if_done=False, ok={}, rounds=0, gone=False, editor=editor, lines={}, vers={}, items={}, touch={}); 
def new(kind, writer, editor, hooks=2): r = blank(kind, writer, editor, hooks); r["with"] = None; return r


def same(r, core):
    ok = dict(core["ok"]); mine = dict(r["ok"])
    if "hooks" in ok: ok["hooks"] = sorted(ok["hooks"])
    return ok == mine and core["turn"] == turn(r) and all(core[k] == r[k] for k in CORE)


# ---------- 1. every situation, every person, every button ----------
def explore(P, kind, writer, cap=100000):
    """Walks every situation a reel can reach, with a path to each. Situations that differ only in wording count once."""
    F, C = P["founder"], P["client"]; tag = f"{kind}{writer}"
    ids = {k: U(tag + k) for k in ("title", "idea", "h1", "h2", "h3", "say")}
    def key(r):
        its = tuple(sorted((i["kind"], i["state"], bool(i["line"])) for i in r["items"].values() if i["what"] == what(r["step"]) and i["v"] == r["table"] and i["state"] != "withdrawn"))
        pa, pi = page(r, "all"), page(r, "idea"); tab = r["vers"].get((what(r["step"]), r["table"])) if r["table"] else None; g = r["ok"].get("script") or r["ok"].get("idea")
        return (r["step"], r["stand"], r["maker"], r["scope"], r["if_done"], its, any(k in SCRIPT for _, k, _ in pa), sum(k == "hook" for _, k, _ in pa) > r["hooks"], r["gone"],
                bool(tab and what(r["step"]) == "words" and tab["content"] != page(r, r["scope"])), bool(g and r["vers"]["words", g]["content"] != page(r, r["vers"]["words", g]["scope"])),
                *(bool((v := last(r, "words", s)) and r["vers"]["words", v]["content"] == p) for s, p in (("all", pa), ("idea", pi))), last(r, "cut", None) is not None, bool(r["with"]))
    def typed(r, i, kind_, text, pos): r = copy.deepcopy(r); r["lines"][i] = dict(kind=kind_, text=text, pos=pos, gone=False, stamp=uuid.uuid4().hex); return r
    start = new(kind, writer, P["editor"]["id"])
    for k, kd, t, pos in (("title", "title", "Name", "a"), ("idea", "idea", "The idea", "b"), ("h1", "hook", "One", "c"), ("h2", "hook", "Two", "d")): start = typed(start, ids[k], kd, t, pos)
    seen, todo, n = {key(start): (start, [])}, deque([key(start)]), 0
    while todo:
        k = todo.popleft(); r, path = seen[k]; nxt = []
        holder = F if pen(r) == "gecko" else C
        if kind != "photos" and ids["say"] not in r["lines"]: nxt.append(("type", holder, [(ids["say"], "slide" if kind == "carousel" else "say", "Hello", "f")]))
        elif len(r["vers"]) < 7:
            n += 1; nxt.append(("type", holder, [(ids["idea"], "idea", f"The idea {n}", "b")]))
            if kind == "reel" and ids["h3"] not in r["lines"]: nxt.append(("type", holder, [(ids["h3"], "hook", "Three", "e")]))
        for who in (F, C):
            for a, s, d in buttons(r, who, P, n):
                nxt.append(("press", who, (a, s, d)))
        for how, who, x in nxt:
            if how == "type":
                t = r
                for i, kd, tx, pos in x: t = typed(t, i, kd, tx, pos)
            else:
                try: t = model(r, who, x[0], x[1], x[2], (True, True))
                except No: continue
            kk = key(t)
            if kk not in seen and len(seen) < cap: seen[kk] = (t, path + [(how, who, x)]); todo.append(kk)
    return seen


def buttons(r, who, P, n, wide=False):
    """Everything a screen could possibly send for this reel, right and wrong."""
    t = str(r["table"]); w = what(r["step"]); ma, mi = mark(page(r, "all")), mark(page(r, "idea")); tab = r["vers"].get((w, r["table"])) if r["table"] else None
    ln = next((i for i, k, _ in tab["content"] if k == "idea"), None) if tab and w == "words" else None; hk = [i for i, k, _ in tab["content"] if k == "hook"] if tab and w == "words" else []
    g = r["ok"].get("script") or r["ok"].get("idea"); gl = next((i for i, k, _ in r["vers"]["words", g]["content"] if k == "idea"), None) if g else None
    I = lambda *k: [dict(id=str(uuid.uuid4()), **x) for x in k]; words = lambda l: dict(kind="words", line=l, text=f"Her words {n}"); note = dict(kind="note", text="shorter"); onl = lambda l: dict(kind="note", line=l, text="this one")
    out = [("send", ma, {"scope": "all"}), ("send", mi, {"scope": "idea"}), ("send", None, {"content": {"a": f"file{n}"}}), ("take_back", None, {}), ("yes", t, {"picks": hk[:r["hooks"]]}),
           ("answer", t, {"items": I(words(ln)) if ln else I(note), "if_done": True}), ("answer", t, {"items": I(note), "if_done": False}), ("answer", t, {"items": I(onl(ln), words(ln)) if ln else I(note), "if_done": True}),
           ("noted_yes", None, {"text": "on WhatsApp", "picks": hk[:r["hooks"]]}), ("fix", ma if r["kind"] != "photos" else mi, {}), ("ask_again", ma, {"scope": "all"}), ("ask_again", mi, {"scope": "idea"}),
           ("reopen", None, {"items": I(words(gl)) if gl else I(note), "if_done": True}), ("filmed", None, {}), ("refilm", None, {}), ("deliver", None, {"content": {"f": 1}}), ("posted", None, {}), ("hand", None, {"to": P["editor"]["id"]}), ("hand", None, {"to": P["founder"]["id"]}), ("drop", None, {}), ("restore", None, {}),
           ("close", mark(page(r, r["scope"])) if r["scope"] else None, {"content": {"a": f"closing{n}"}})]
    for i, it in r["items"].items():
        if it["what"] == w and it["v"] == r["table"] and it["state"] != "withdrawn": out += [("handle", None, {"item": i, "how": h}) for h in ("taken", "left")]
    if wide:  # and everything a stale, empty or broken screen could send
        out += [("send", ma, {"scope": "all", "text": "here's why"}), ("send", mi, {"scope": "idea", "text": "here's why"}), ("send", "old", {"scope": "all"}), ("send", None, {}), ("yes", "0", {}), ("yes", None, {}), ("yes", t, {}), ("answer", t, {}), ("answer", "0", {"items": I(note)}), ("answer", t, {"items": I(dict(kind="words", text="x", line=str(uuid.uuid4())))}),
                ("answer", t, {"items": I(dict(kind="note", text=" "))}), ("noted_yes", None, {}), ("noted_yes", None, {"text": "on the phone"}), ("fix", "old", {}), ("ask_again", "old", {"scope": "all"}), ("ask_again", ma, {"scope": "all", "text": "please"}), ("reopen", None, {}), ("reopen", None, {"items": I(note)}), ("deliver", None, {}), ("close", None, {}), ("close", "old", {"content": {"a": 1}}),
                ("hand", None, {}), ("hand", None, {"to": P["client"]["id"]}), ("hand", None, {"to": P["editor_elsewhere"]["id"]}), ("handle", None, {"item": str(uuid.uuid4()), "how": "taken"})]
        for i, it in r["items"].items():
            if it["what"] == w: out += [("handle", None, {"item": i, "how": h}) for h in ("open", "burnt")]
    return out


def ops_for(r, rid, m, line, kd, text, pos): return {"line": line, "reel": rid, "kind": kd, "text": text, "pos": pos, "base": 999999}


def every_press(kinds=tuple(ROAD), writers=("gecko", "client")):
    b = Base(); A, B, P = setup(b); tot = agree = allowed = situations = stuck = noway = 0; bad = []; t0 = time.time()
    for kind in kinds:
        for writer in writers:
            M = {g: month(b, A, writer, g) for g in ((False, False), (True, False), (True, True))}
            seen = explore(P, kind, writer); situations += len(seen); back = {k: set() for k in seen}
            for k, (r, path) in seen.items():
                b.c.execute("begin"); rid = str(uuid.uuid4()); F, C = P["founder"], P["client"]; m = M[True, True]
                b.as_(F["uid"]); b.c.execute("select g.write(%s,%s)", (uuid.uuid4(), json.dumps([{"reel": rid, "month": m, "kind": kind}, *[{"line": U(kind + writer + x), "reel": rid, "kind": kd, "text": t, "pos": pos} for x, kd, t, pos in (("title", "title", "Name", "a"), ("idea", "idea", "The idea", "b"), ("h1", "hook", "One", "c"), ("h2", "hook", "Two", "d"))]])))
                b.c.execute("update g.reels set editor_id = %s where id = %s", (P["editor"]["id"], rid))
                for how, who, x in path:
                    b.as_(who["uid"])
                    if how == "type": b.c.execute("select g.write(%s,%s)", (uuid.uuid4(), json.dumps([ops_for(r, rid, m, *l) for l in x])))
                    else: b.c.execute("select g.act(%s,%s,%s,%s,%s)", (uuid.uuid4(), x[0], rid, x[1], json.dumps(x[2])))
                got = b.one("select g.core(r) from g.reels r where id = %s", rid)
                if not same(r, got): bad.append(("path", kind, writer, k, got)); b.c.execute("rollback"); continue
                for gates, mm in M.items():
                    b.c.execute("update g.reels set month_id = %s where id = %s", (mm, rid)); tries = [(name, a) for name, who in P.items() for a in buttons(r, who, P, 777, wide=True) if gates == (True, True) or a[0] in ("filmed", "posted", "deliver")]
                    res = b.one("select public.tries(%s,%s)", rid, json.dumps([dict(uid=P[n]["uid"], act=a, seen=s, data=d) for n, (a, s, d) in tries]))
                    for (n, (a, s, d)), g in zip(tries, res):
                        tot += 1
                        try: want = model(r, P[n], a, s, d, gates); ok = "ok" in g and same(want, g["ok"]); says = {x: want[x] for x in CORE + ("ok",)}
                        except No as e: ok = g.get("no") == str(e); says = str(e)
                        agree += ok; allowed += "ok" in g
                        if not ok and len(bad) < 12: bad.append((kind, writer, k, gates, n, a, s, {x: y for x, y in d.items() if x != "items"}, "db", g, "model", says))
                b.c.execute("rollback")
                # the one who holds the move can always do something with it
                holder = {"gecko": F, "client": C}.get(turn(r))
                if holder:
                    can = False
                    for a, s, d in buttons(r, holder, P, 778):
                        if a in ("drop", "restore", "hand"): continue
                        try: model(r, holder, a, s, d, (True, True)); can = True; break
                        except No: pass
                    typing = pen(r) == holder["side"] and r["step"] in ("idea", "script")
                    if not can and not typing: stuck += 1; bad.append(("stuck", kind, writer, k))
    print(f"every press: {situations:,} situations, {tot:,} presses tried, {allowed:,} allowed, {tot-allowed:,} refused, agree on {agree:,}; stuck: {stuck}; {time.time()-t0:.0f} s")
    for x in bad[:12]: print("  WRONG", x)
    return tot == agree and not bad


# ---------- 2. ordinary life, sped up ----------
def life(count, seed=7):
    """Random people type and press on many reels, with double taps, lost answers, undos, stale screens and money moving."""
    rnd = random.Random(seed); b = Base(); A, B, P = setup(b); t0 = time.time(); c = Counter(); wrong = []
    months = [(month(b, A, w, g), w, list(g)) for w in ("gecko", "client") for g in ((False, False), (True, False), (True, True), (True, True))]
    lines = {m: dict(b.c.execute("select opens, id from g.money where month_id = %s", (m,)).fetchall()) for m, _, _ in months}; reels = []
    for i in range(240):
        m, w, g = rnd.choice(months); kind = rnd.choice(["reel"] * 6 + ["carousel", "photos"]); rid = str(uuid.uuid4()); r = new(kind, w, P["editor"]["id"])
        b.write(P["founder"]["uid"], [{"reel": rid, "month": m, "kind": kind}]); b.c.execute("update g.reels set editor_id = %s where id = %s", (P["editor"]["id"], rid)); start = [("title", "Name", "a"), ("idea", "Idea", "b"), ("hook", "One", "c")] + ([("slide" if kind == "carousel" else "say", "Hello", "d")] if kind != "photos" else []); ops = [dict(line=str(uuid.uuid4()), reel=rid, kind=k, text=t, pos=q) for k, t, q in start]; b.write(P["founder"]["uid"], ops)
        for o in ops: r["lines"][o["line"]] = dict(kind=o["kind"], text=o["text"], pos=o["pos"], gone=False, stamp=uuid.uuid4().hex)
        reels.append(dict(id=rid, r=r, g=g, hist=[], gave={}))
    names = ["founder"] * 5 + ["client"] * 5 + ["producer", "producer", "editor", "editor2", "client_reads", "other_client", "editor_elsewhere", "signed_out"]
    while b.calls < count:
        x = rnd.choice(reels); r = x["r"]; name = rnd.choice(names); p = P[name]; z = rnd.random()
        if z < .30:  # somebody types on the page
            b.calls += 1; have = [i for i, l in r["lines"].items()]; i = rnd.choice(have) if have and rnd.random() < .6 else str(uuid.uuid4()); l = r["lines"].get(i)
            kd = l["kind"] if l else ("title" if not any(q["kind"] == "title" for q in r["lines"].values()) else rnd.choice(["idea", "hook", "hook", "see", "say", "say", "screen", "slide", "note"])); op = dict(line=i, reel=x["id"], kind=kd, base=10**6)
            if not l or rnd.random() < .8: op["text"] = rnd.choice(["One", "Two words", "", "كلمة", "Le même", "l'été", "a:b"]) + rnd.choice(["", " " + str(b.calls)])
            if not l or rnd.random() < .3: op["pos"] = rnd.choice("abcdefghij") + str(rnd.randint(0, 9))
            if l and rnd.random() < .12: op["gone"] = rnd.random() < .7
            sees = p["role"] in ("founder", "producer") or p["seat"]; may = p["role"] in ("founder", "producer") or (p["side"] == "client" and p["decides"])
            want = "sign_in" if not p["uid"] else "not_found" if not sees else "not_you" if not may or p["side"] != pen(r) else None; pid = uuid.uuid4(); ok, got = b.write(p["uid"], [op], pid)
            if ok != (want is None) or (not ok and got != want): wrong.append(("typing", name, want, got)); continue
            if ok:
                c["typed"] += 1; n = r["lines"].setdefault(i, dict(kind=kd, text="", pos="m", gone=False, stamp="")) 
                if "text" in op and op["text"] != n["text"]: n.update(text=op["text"], stamp=uuid.uuid4().hex, gone=False)
                elif not l: n["text"] = op.get("text", "")
                n["pos"] = op.get("pos", n["pos"])
                if "gone" in op and l: n["gone"] = op["gone"] and kd != "title"
                if rnd.random() < .1: b.write(p["uid"], [op], pid); c["repeats"] += 1
            continue
        if z < .37:  # somebody tries to open a version
            b.calls += 1; w = rnd.choice(["words", "words", "cut", "final"]); top = last(r, w) or 0; v = rnd.randint(1, top + 1); q = P[rnd.choice(["client", "client", "founder", "client_reads", "other_client"])]; b.as_(q["uid"])
            try: b.one("select g.read_version(%s,%s,%s)", x["id"], w, v); got = "opens"
            except psycopg.Error as e: got = e.diag.message_primary
            want = opens(r, q["side"], w, v, x["g"]) if q["seat"] or q["role"] else "not_found"; c["opened"] += got == "opens"; c["kept shut"] += got != "opens"
            if got != want: wrong.append(("open", w, v, got, want))
            # and against what was really handed over, remembered separately
            if q is P["client"] and got in ("opens", "balance_first") and (r["vers"].get((w, v)) or {}).get("side") == "gecko" and not x["gave"].get((w, v)): wrong.append(("opened, never given", w, v))
            continue
        if z < .38:  # money moves
            m, w, g8 = rnd.choice(months); k = rnd.randint(0, 1); a = rnd.choice(["paid", "paid", "unpaid"]); can = p["role"] in ("founder", "producer") and (a == "paid") != g8[k]; ok, got = b.act(p["uid"], a, lines[m][("shoot", "files")[k]])
            if ok != can: wrong.append(("money", name, a, got)); continue
            if ok: g8[k] = a == "paid"; c["payments"] += 1
            continue
        if z < .43:  # undo
            ok, got = b.act(p["uid"], "undo", x["id"]); live = [h for h in x["hist"] if not h["undone"]]; sees = p["role"] in ("founder", "producer") or p["seat"]; can = bool(p["uid"] and sees and live and live[-1]["by"] == name and live[-1]["act"] != "undo")
            if ok != can: wrong.append(("undo", name, got, can)); continue
            if ok:
                h = live[-1]; h["undone"] = True; n = copy.deepcopy(r); was, tch = h["was"], h["touch"]
                for k in CORE: n[k] = was[k]
                n["ok"] = copy.deepcopy(was["ok"])
                if "given" in tch: w, v, before = tch["given"]; n["vers"][w, v]["given"] = before; x["gave"][w, v] = before
                for i in tch.get("new", []): n["items"][i]["state"] = "withdrawn"
                if "item" in tch: n["items"][tch["item"][0]]["state"] = tch["item"][1]
                if "line" in tch and n["lines"][tch["line"][0]]["stamp"] == tch["line"][3]: n["lines"][tch["line"][0]].update(text=tch["line"][1], gone=tch["line"][2], stamp=uuid.uuid4().hex)
                n["touch"] = {}; x["hist"].append(dict(by=name, act="undo", was=None, touch={}, undone=False)); x["r"] = n; c["undone"] += 1
                if not same(n, got): wrong.append(("undone to", got, {k: n[k] for k in CORE}))
            continue
        if rnd.random() < .6: name = {"client": "client", "gecko": "founder"}.get(turn(r), "founder"); p = P[name]
        opts = buttons(r, p, P, b.calls, wide=rnd.random() < .15)
        if rnd.random() < .7: opts = [o for o in opts if o[0] not in ("drop", "refilm", "take_back", "ask_again", "reopen")] or opts
        a, s, d = rnd.choice(opts)
        if rnd.random() < .6:  # mostly people press what their screen offers
            rnd.shuffle(opts)
            for o in opts:
                try: model(r, p, *o, tuple(x["g"])); a, s, d = o; break
                except No: pass
        try: want = model(r, p, a, s, d, tuple(x["g"]))
        except No as e: want = str(e)
        pid = uuid.uuid4(); ok, got = b.act(p["uid"], a, x["id"], s, d, pid)
        if ok != isinstance(want, dict) or (not ok and got != want) or (ok and not same(want, got)): wrong.append((name, a, got, want if isinstance(want, str) else {k: want[k] for k in CORE})); break
        c["allowed" if ok else "refused"] += 1
        if ok:
            if a == "posted" and not x["g"][1] or a == "filmed" and not x["g"][0]: c["unpaid"] += 1
            tch = want["touch"]; x["hist"].append(dict(by=name, act=a, was={**{k: r[k] for k in CORE}, "ok": copy.deepcopy(r["ok"])}, touch=tch, undone=False)); x["r"] = want; c["live"] += want["step"] == "live" != r["step"]
            if "given" in tch: x["gave"][tch["given"][0], tch["given"][1]] = a != "take_back"
            if rnd.random() < .15:  # the answer got lost, the phone sends it again
                for _ in range(rnd.randint(1, 3)):
                    ok2, got2 = b.act(p["uid"], a, x["id"], s, d, pid); c["repeats"] += 1
                    if not ok2 or got2 != got: wrong.append(("repeat", got, got2))
    # the page in the database is the page in the model, and the log alone rebuilds where every reel is
    pages = 0
    for x in reels:
        db = b.one("select g.page(%s,'all')", x["id"]); mine = page(x["r"], "all"); pages += [(q["id"], q["kind"], q["text"]) for q in db] == mine
        if b.one("select g.mark(g.page(%s,'all'))", x["id"]) != mark(mine): wrong.append(("mark", x["id"]))
    rows = b.c.execute("select g.core(r), (select e.now from g.events e where e.reel_id = r.id order by n desc limit 1) from g.reels r").fetchall(); rebuilt = sum(1 for z, y in rows if y is None or z == y)
    if pages != len(reels) or rebuilt != len(rows): wrong.append(("pages", pages, "log", rebuilt))
    print(f"ordinary life: {b.calls:,} actions on {len(reels)} reels: {c['typed']:,} typed, {c['allowed']:,} presses allowed, {c['refused']:,} refused, {c['repeats']:,} repeats ignored, {c['undone']:,} undone, {c['payments']} payments, {c['live']} went live; "
          f"opened {c['opened']:,}, kept shut {c['kept shut']:,}; filmed or handed over unpaid: {c['unpaid']}; pages equal {pages}/{len(reels)}, log rebuilds {rebuilt}/{len(rows)}, disagreements {len(wrong)}, {1000*(time.time()-t0)/b.calls:.2f} ms each")
    for w in wrong[:6]: print("  WRONG", str(w)[:1200])
    return not wrong and not c["unpaid"]


# ---------- 3. several people, one page, bad signal ----------
def writing(edits, seed=11):
    """Four devices, three people, one month. They type, move, delete and add lines, lose signal, come back, and send things twice."""
    rnd = random.Random(seed); b = Base(); A, B, P = setup(b); b.c.execute("insert into g.people(user_id, name, side, role) values (%s,'second producer','gecko','producer')", (uuid.uuid4(),)); m = month(b, A); t0 = time.time(); c = Counter()
    uid3 = str(b.one("select user_id from g.people where name = 'second producer'")); reels = [str(uuid.uuid4()) for _ in range(5)]
    b.write(P["founder"]["uid"], [{"reel": r, "month": m} for r in reels] + [{"line": str(uuid.uuid4()), "reel": r, "kind": "title", "text": f"Reel {i}", "pos": "a"} for i, r in enumerate(reels)])
    fetch = lambda: {str(i): dict(reel=str(r), kind=k, text=t, pos=p, gone=g, rev=v) for i, r, k, t, p, g, v in b.c.execute("select id, reel_id, kind, text, pos, gone, rev from g.lines").fetchall()}
    class Device:
        def __init__(s, name, uid): s.name, s.uid, s.on, s.seen, s.queue, s.gave_up = name, uid, True, fetch(), [], 0
        def now(s):  # what this person sees: the last copy, with everything they typed on top
            v = copy.deepcopy(s.seen)
            for _, ops in s.queue:
                for o in ops:
                    l = v.setdefault(o["line"], dict(reel=o["reel"], kind="say", text="", pos="m", gone=False, rev=0))
                    for k in ("kind", "text", "pos", "gone", "reel"):
                        if k in o: l[k] = o[k]
                    if "text" in o: l["gone"] = False
            return v
    D = [Device("Heni, Mac", P["founder"]["uid"]), Device("Heni, phone", P["founder"]["uid"]), Device("Mohamed", P["producer"]["uid"]), Device("another producer", uid3)]
    typed = []  # (person, line, text, when)
    beside = {}  # what surrounds each line, in the order it reached the database, key by key
    def push(d):
        while d.queue:
            pid, ops = d.queue[0]; base = [{**o, "base": o.get("base", 0)} for o in ops]
            if rnd.random() < .12: b.write(d.uid, base, pid); c["answers lost"] += 1  # it arrived, but the phone never heard
            ok, got = b.write(d.uid, base, pid)
            if not ok: raise SystemExit(("refused", got, ops))
            for o in ops:
                for k, x in o.get("about", {}).items(): beside.setdefault(o["line"], {})[k] = x
            c["clashes"] += got.get("clashes", 0) if isinstance(got, dict) else 0; d.queue.pop(0)
            for i, v in (got.get("lines") or {}).items():
                for _, later in d.queue:
                    for o in later:
                        if o["line"] == i: o["base"] = max(o.get("base", 0), v)
        d.seen = fetch()
    n = 0
    while n < edits:
        d = rnd.choice(D)
        if rnd.random() < .04: d.on = not d.on; c["lost signal"] += not d.on
        if d.on and rnd.random() < .35: push(d)
        v = d.now(); live = [i for i, l in v.items() if not l["gone"]]; z = rnd.random(); n += 1; i = rnd.choice(live) if rnd.random() < .7 else rnd.choice(live[-6:]); l = v[i]; base = d.seen.get(i, {}).get("rev", 0)
        if z < .62: t = f"{d.name} {n} " + rnd.choice(["كلمة", "un mot", "a word"]); ops = [{"line": i, "reel": l["reel"], "text": t, "base": base}]; typed.append((d.uid, i, t, n)); c["typed"] += 1
        elif z < .80: i = str(uuid.uuid4()); t = f"{d.name} new {n}"; ops = [{"line": i, "reel": rnd.choice(reels), "kind": rnd.choice(["say", "see", "hook"]), "text": t, "pos": rnd.choice("bcdefghijklmnop") + str(rnd.randint(0, 99)), "base": 0}]; typed.append((d.uid, i, t, n)); c["new lines"] += 1
        elif z < .90 and l["kind"] != "title": ops = [{"line": i, "reel": rnd.choice(reels), "moves": True, "pos": rnd.choice("bcdefghijklmnop") + str(rnd.randint(0, 99)), "base": base}]; c["moved"] += 1
        elif z < .925 and l["kind"] != "title": ops = [{"line": i, "reel": l["reel"], "about": {k: rnd.choice([None, f"{d.name} {n}"]) for k in rnd.sample(["size", "lens", "light", "where", "seconds"], 2)}, "base": base}]; c["shots designed"] += 1
        elif z < .95 and l["kind"] != "title": ops = [{"line": i, "reel": l["reel"], "kind": rnd.choice(["say", "see", "screen", "note"]), "base": base}]; c["changed kind"] += 1
        elif l["kind"] != "title" and len(live) > 20: ops = [{"line": i, "reel": l["reel"], "gone": True, "base": base}]; c["deleted"] += 1
        else: continue
        d.queue.append((str(uuid.uuid4()), ops))
    for d in D: d.on = True; push(d)
    for d in D: d.seen = fetch()
    final = fetch(); equal = all({k: v for k, v in d.now().items()} == final for d in D)
    log = {}; [log.setdefault(str(i), set()).add(t) for i, t in b.c.execute("select line_id, text from g.line_log").fetchall()]
    # Every text anyone typed is on the page, in the line's history, or was typed over by the same person on the same line.
    lost = 0; later = {}
    for u, i, t, n_ in reversed(typed):
        if not (final[i]["text"] == t or t in log.get(i, ()) or later.get((u, i))): lost += 1
        later[u, i] = True
    # Typed over by the same person is only fine if their later text made it too.
    held = {str(i): a for i, a in b.c.execute("select id, about from g.lines").fetchall()}; wrong = sum(held[i] != {k: x for k, x in a.items() if x is not None} for i, a in beside.items())
    dup = b.one("select count(*) from (select id from g.lines group by id having count(*) > 1) x"); order = b.one("select count(*) from (select reel_id, pos, id from g.lines group by 1, 2, 3 having count(*) > 1) x")
    print(f"several people, one page: {n:,} edits on {len(D)} devices ({c['typed']:,} typed over a line, {c['new lines']:,} new lines, {c['moved']:,} moved, {c['shots designed']:,} shots designed, {c['deleted']:,} deleted), signal lost {c['lost signal']:,} times, {c['answers lost']:,} answers lost and sent again; "
          f"same line at once: {c['clashes']:,}, both kept; words lost: {lost}; shot details lost: {wrong}; every device shows the same page: {equal}; {1000*(time.time()-t0)/n:.2f} ms an edit")
    return not lost and not wrong and equal and not dup and not order


def same_second(rounds=300):
    """Two people press at the same moment, or type on the same reel at the same moment. Nothing is half done, nobody waits forever."""
    b = Base(); A, B, P = setup(b); m = month(b, A); conns = [psycopg.connect(DSN, autocommit=True) for _ in range(8)]; res = Counter(); F, C = P["founder"], P["client"]
    def ready():
        rid = str(uuid.uuid4()); t, i, s = (str(uuid.uuid4()) for _ in range(3)); b.write(F["uid"], [{"reel": rid, "month": m}, *[{"line": x, "reel": rid, "kind": k, "text": k, "pos": p} for x, k, p in ((t, "title", "a"), (i, "idea", "b"), (s, "say", "c"))]])
        ok, got = b.act(F["uid"], "send", rid, b.one("select g.mark(g.page(%s,'all'))", rid), {"scope": "all"}); assert ok, got; return rid, i
    for _ in range(rounds):
        rid, _i = ready(); out = [None, None]; gate = threading.Barrier(2)
        def go(k, uid, a, s): gate.wait(); out[k] = b.act(uid, a, rid, s, {}, conn=conns[k])
        ts = [threading.Thread(target=go, args=(0, C["uid"], "yes", "1")), threading.Thread(target=go, args=(1, F["uid"], "take_back", None))]; [t.start() for t in ts]; [t.join() for t in ts]; res[sum(o[0] for o in out)] += 1
    dup = 0
    for _ in range(60):
        rid, _i = ready(); pid = uuid.uuid4(); gate = threading.Barrier(8); out = []
        def go(k): gate.wait(); out.append(b.act(C["uid"], "yes", rid, "1", {}, id=pid, conn=conns[k]))
        ts = [threading.Thread(target=go, args=(k,)) for k in range(8)]; [t.start() for t in ts]; [t.join() for t in ts]; dup += b.one("select count(*) from g.events where reel_id = %s and what = 'yes'", rid) != 1 or not all(o[0] for o in out)
    # eight connections type on the same three reels at once, in every order, with presses in between
    R = [ready() for _ in range(3)]; errs = []; done = Counter()
    def typist(k):
        rnd = random.Random(k); u = (F, P["producer"])[k % 2]["uid"]
        for n in range(150):
            pick = rnd.sample(R, 2); ok, got = b.write(u, [{"line": str(uuid.uuid4()) if rnd.random() < .5 else i, "reel": r, "kind": "say", "text": f"{k} {n}", "pos": "d", "base": 0} for r, i in pick], conn=conns[k]); done[ok] += 1
            if not ok: errs.append(got)
            if n % 10 == 0: b.act(u, "take_back", pick[0][0], None, {}, conn=conns[k])
    ts = [threading.Thread(target=typist, args=(k,)) for k in range(8)]; t0 = time.time(); [t.start() for t in ts]; [t.join(60) for t in ts]
    print(f"same second: {rounds} collisions, exactly one winner in {res[1]}; one press sent by 8 connections at once, 60 times: counted twice {dup} times; 8 people typing at once: {done[True]:,} writes in, {done[False]} refused, nobody stuck, {time.time()-t0:.1f} s")
    return res[1] == rounds and not dup and not errs


def second_month():
    b = Base(); A, B, P = setup(b); out = {}
    for name, g in (("January, paid", (True, True)), ("February, not yet", (True, False))):
        m = month(b, A, gates=g); rid = str(uuid.uuid4()); b.write(P["founder"]["uid"], [{"reel": rid, "month": m}]); b.c.execute("update g.reels set step = 'ready' where id = %s", (rid,)); assert b.act(P["founder"]["uid"], "deliver", rid, None, {"content": {"file": name}})[0]; b.as_(P["client"]["uid"])
        try: out[name] = b.one("select g.read_version(%s,'final',1)", rid)["file"] and "opens"
        except psycopg.Error as e: out[name] = e.diag.message_primary
    print("two months:", out); return list(out.values()) == ["opens", "balance_first"]


def private():
    """A signed-in person can't touch a table, a client never opens our draft or our notes, and what is taken back is gone for them."""
    b = Base(); A, B, P = setup(b); m = month(b, A); F, C = P["founder"], P["client"]; rid = str(uuid.uuid4()); b.write(F["uid"], [{"reel": rid, "month": m}, *[{"line": str(uuid.uuid4()), "reel": rid, "kind": k, "text": t, "pos": p} for k, t, p in (("title", "Name", "a"), ("idea", "Idea", "b"), ("say", "Hello", "c"), ("note", "she talks too much", "d"))]])
    b.as_(C["uid"]); b.c.execute("set role authenticated"); closed = 0; tables = [t for t, in b.c.execute("select tablename from pg_tables where schemaname = 'g'").fetchall()]
    for t in tables:
        for q in (f"select * from g.{t} limit 1", f"delete from g.{t}"):
            try: b.c.execute(q)
            except psycopg.errors.InsufficientPrivilege: closed += 1
    def tr(q, *a):
        try: return b.one(q, *a)
        except psycopg.Error as e: return e.diag.message_primary
    draft = tr("select g.read_page(%s)", rid); b.c.execute("reset role"); b.act(F["uid"], "send", rid, b.one("select g.mark(g.page(%s,'idea'))", rid), {"scope": "idea"}); b.as_(C["uid"]); got = tr("select g.read_version(%s,'words',1)", rid); kinds = [x["kind"] for x in got]
    b.act(F["uid"], "take_back", rid); b.as_(C["uid"]); back = tr("select g.read_version(%s,'words',1)", rid); b.as_(P["other_client"]["uid"]); other = tr("select g.read_version(%s,'words',1)", rid)
    print(f"private: {closed} of {2*len(tables)} direct table attempts refused; our draft: {draft}; sent, only the idea: she gets {kinds}; taken back: {back}; another brand's client: {other}")
    return closed == 2 * len(tables) and draft == back == other == "not_found" and kinds == ["title", "idea"]


def beside_the_words():
    """Designing a shot never touches the words, never costs a yes, and the client never receives it."""
    b = Base(); A, B, P = setup(b); m = month(b, A); F, C, M = P["founder"], P["client"], P["producer"]; rid = str(uuid.uuid4()); t, i, s = (str(uuid.uuid4()) for _ in range(3))
    b.write(F["uid"], [{"reel": rid, "month": m, "format": "one-take", "seconds": 24, "job": "Sale", "code": "FACE"}, *[{"line": x, "reel": rid, "kind": k, "text": k, "pos": p} for x, k, p in ((t, "title", "a"), (i, "idea", "b"), (s, "see", "c"))]])
    mk = lambda: b.one("select g.mark(g.page(%s,'all'))", rid); before = mk(); assert b.act(F["uid"], "send", rid, before, {"scope": "all"})[0] and b.act(C["uid"], "yes", rid, "1")[0]
    ok = [b.write(u, [{"line": s, "reel": rid, "about": a, "base": 1}])[0] for u, a in ((F["uid"], {"lens": 50, "light": "Window"}), (M["uid"], {"size": "Close", "light": None}), (F["uid"], {"where": "Bathroom"}))]
    held = b.one("select about from g.lines where id = %s", s); same_words = mk() == before; still = b.one("select step || ' ' || (ok->>'script') from g.reels where id = %s", rid); fix = b.act(F["uid"], "fix", rid, before)[1]
    b.as_(C["uid"]); got = b.one("select g.read_version(%s,'words',1)", rid); hers = b.write(C["uid"], [{"line": s, "reel": rid, "about": {"lens": 24}, "base": 1}])[1]
    meta = b.c.execute("select format, seconds, job, code from g.reels where id = %s", (rid,)).fetchone(); b.write(F["uid"], [{"reel": rid, "month": m, "seconds": 20}]); meta2 = b.c.execute("select format, seconds, job, code from g.reels where id = %s", (rid,)).fetchone()
    print(f"beside the words: two people set {held}; the words are the same: {same_words}; still agreed: {still}; a fix with nothing new: {fix}; she receives only {sorted(got[0])}; she can't design: {hers}; reel: {meta} then {meta2}")
    return all(ok) and held == {"lens": 50, "size": "Close", "where": "Bathroom"} and same_words and still == "shoot 1" and fix == "nothing_new" and sorted(got[0]) == ["id", "kind", "text"] and hers == "not_you" and meta == ("one-take", 24, "Sale", "FACE") and meta2 == ("one-take", 20, "Sale", "FACE")


if __name__ == "__main__":
    which = sys.argv[1] if len(sys.argv) > 1 else "all"; num = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2].isdigit() else 0; ok = []
    if which in ("every", "all"): ok.append(every_press(*(([sys.argv[2]], [sys.argv[3]]) if len(sys.argv) > 3 else ())))
    if which in ("life", "all"): ok.append(life(num or 100000))
    if which in ("write", "all"): ok += [writing((num or 20000) // 4, s) for s in (11, 12, 13, 14)]
    if which in ("rest", "all"): ok += [same_second(), second_month(), private(), beside_the_words()]
    print("ALL HOLD" if ok and all(ok) else "SOMETHING FAILED", ok)
