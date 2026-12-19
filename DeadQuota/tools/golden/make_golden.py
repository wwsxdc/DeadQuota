#!/usr/bin/env python3
"""Golden vectors for the Rust port of sim_core (docs/BRIDGE_CONTRACT.md v1.0).

  python tools/golden/make_golden.py            write tools/golden/golden_vectors.json from the pure-Lua reference
  python tools/golden/make_golden.py --check    regenerate in memory and fail if it differs from the stored file (run by test.py)

Needs lupa (see deadquota-dev skill). Every scenario starts with a fresh core; each step records what the reference produced:
  init      {config,state}                       -> Core.new(config,state)
  dispatch  {type,payload}   expect.commands     -> core:dispatch; then pollCommands()
  tick      {dt,snapshot}    expect.commands     -> core:tick; then pollCommands()
  query     {name,payload}   expect.result       -> core:query
  poll      {}               expect.commands     -> pollCommands()
The scenario ends with `final.state` (core:getState(), full State) and `final.rng_s` (State.adapt.rng.s).
"""
import json, sys
from pathlib import Path
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent / "golden_vectors.json"
LIMITS = {"vehicle": [0, 15, 35], "melee": [25, 55, 95], "fire": [15, 35, 65], "firearm": [20, 45, 80], "blood": [20, 45, 80]}
CFG = {"seed": 42, "limits": LIMITS, "center": {"x": 8110, "y": 11600, "z": 0}, "bases": [350, 800, 1400],
       "special": {"2": "BlackBox", "3": "BioSample"}, "sites": [{"x": 8106, "y": 11430, "z": 0}, {"x": 8060, "y": 11708, "z": 0}]}

# ---------- python <-> lua
def to_lua(lua, v):
    if isinstance(v, dict):
        t = lua.table()
        for k, x in v.items():
            if x is not None: t[k] = to_lua(lua, x)
        return t
    if isinstance(v, list):
        t = lua.table()
        for i, x in enumerate(v, 1): t[i] = to_lua(lua, x)
        return t
    return v

def num(v):
    if isinstance(v, float) and v == int(v) and abs(v) < 2 ** 53: return int(v)
    return v

def to_py(t, force_list=False):
    if not hasattr(t, "items"): return num(t) if isinstance(t, (int, float)) and not isinstance(t, bool) else t
    items = list(t.items())
    if not items: return [] if force_list else {}
    keys = [k for k, _ in items]
    if all(isinstance(k, (int, float)) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [to_py(t[k]) for k in range(1, len(keys) + 1)]
    return {str(k) if not isinstance(k, str) else k: to_py(v) for k, v in sorted(items, key=lambda kv: str(kv[0]))}

def scrub(cmds, state_marker="__STATE__"):
    for c in cmds:
        if c.get("cmd") == "SAVE_STATE": c["state"] = state_marker
    return cmds

# ---------- scenario builders (inputs only)
def D(type_, **payload): return {"op": "dispatch", "type": type_, "payload": payload}
def T(dt, snapshot): return {"op": "tick", "dt": dt, "snapshot": snapshot}
def Q(name, **payload): return {"op": "query", "name": name, "payload": payload}
def PATCH(*ops): return D("StatePatch", ops=list(ops))
def player(pid, name, x, y, light=False, z=0): return {"pid": pid, "name": name, "x": x, "y": y, "z": z, "light": light}
def sset(path, value): return {"op": "set", "path": path, "value": value}
def sadd(path, delta): return {"op": "add", "path": path, "delta": delta}

def adapt_flow():
    s = [D("AdaptInit", now_h=0), Q("levels"), Q("points")]
    near = [{"pid": 3, "x": 10, "y": 10, "z": 0, "mask": False, "medic": False}, {"pid": 4, "x": 11, "y": 10, "z": 0, "mask": True, "medic": True}]
    for i in range(30): s.append(D("ZombieKill", branch="fire" if i % 3 == 0 else "firearm", phase=1 + (i > 14)))
    for i in range(40): s.append(D("ZombieKill", branch="melee", phase=2, near=near))
    for i in range(12): s.append(D("VehicleImpact", phase=1, driver=(i % 2 == 0), engine=True, vid=100 + i))
    s += [D("AdaptScan", now_h=3), D("AdaptScan", now_h=7), D("AdaptScan", now_h=1, force=True)]
    s += [D("WeaponShot", pid=1, x=5, y=6, z=0, t_s=1000.0, loud=True), D("WeaponShot", pid=1, x=5, y=6, z=0, t_s=1050.0, loud=True),
          D("WeaponShot", pid=2, x=9, y=9, z=0, t_s=1100.5, loud=True)]
    s += [PATCH(sset("phase", 2)), D("Weaken"), D("Weaken"), Q("levels"), Q("points"), Q("fire_run_s"),
          Q("runner", id=7, night=True, phase=1, localNight=0, fails=0, now_h=48),
          Q("runner", id=7, night=True, phase=4, localNight=3, fails=1, now_h=48), Q("runner", id=7, night=False, phase=1, now_h=48),
          Q("frenzy_at", pos={"x": 1, "y": 1, "z": 0}, t=5), Q("hazard_sound")]
    return s

def screamer_flow():
    base = {"id": 7, "pos": {"x": 100, "y": 100, "z": 0}, "near14": [{"pid": 1, "x": 105, "y": 100, "z": 0, "sees": True}], "near90": [1, 2]}
    def st(t, **kw): d = dict(base); d["t"] = t; d["down"] = False; d["dead"] = False; d.update(kw); return D("ScreamerStep", **d)
    return [D("AdaptInit", now_h=0), st(0.0), Q("scream_state", id=7), st(1.0), st(2.4, down=True), Q("scream_state", id=7), st(3.0), st(5.4),
            st(5.5), Q("scream_state", id=7), Q("frenzy_at", pos={"x": 110, "y": 100, "z": 0}, t=6), Q("hazard_sound"),
            st(6.0), st(30.4), st(30.5), Q("scream_state", id=7),
            st(40.0, near14=[{"pid": 1, "x": 105, "y": 100, "z": 0, "sees": False}]), st(41.0), st(42.0, dead=True), Q("scream_state", id=7),
            D("ScreamerStep", id=8, t=0.0, down=False, dead=False, pos={"x": 0, "y": 0, "z": 0}, near14=[], near90=[]),
            D("ScreamerRemove", id=8), Q("scream_state", id=8), D("ScreamersClear")]

def hazard_flow():
    c = {"x": 8110, "y": 11600, "z": 0}
    def snap(players, night=False, surge=False, now_h=0.0): return {"hazard": {"players": players, "center": c, "radius": 750, "night": night, "surge": surge, "now_h": now_h, "stress_dist": 18}}
    p_in = [player(1, "alice", 8110, 11600), player(2, "bob", 8110, 11610)]
    p_out = [player(1, "alice", 8110, 12500), player(2, "bob", 8110, 11610)]
    return [T(1, snap(p_in)), T(1, snap(p_out)), T(1, snap(p_out)), T(1, snap(p_in)),
            T(1, snap([player(1, "alice", 8110, 11600, light=True), player(2, "bob", 8110, 11700)], night=True)),
            T(1, snap([player(1, "alice", 8110, 11600, light=True), player(2, "bob", 8110, 11700)], night=True, surge=True)),
            Q("hazard_sound"), D("MarkSound", x=3, y=4, z=0), Q("hazard_sound"),
            T(1, snap([player(1, "alice", 8110, 11600)], night=True, surge=True)),
            PATCH({"op": "setk", "path": "crash", "key": "alice", "value": 5.5}),
            T(1, snap([player(1, "alice", 8110, 11600)], now_h=5.0)), T(1, snap([player(1, "alice", 8110, 11600)], now_h=6.0)),
            T(1, snap([player(1, "alice", 8110, 11600, z=1), player(2, "bob", 8110, 11601, z=0)], night=True))]

def campaign_flow():
    return [PATCH(sset("fob", {"x": 8164, "y": 11268, "z": 0, "initialized": True}), sset("finish", 240), sset("credits", 800)),
            D("CycleStart", c=1, t=0, online=1), Q("met"), PATCH(sadd("quotaProgress", 350)), Q("met"),
            D("QuotaScale", now_h=1, online=2), D("QuotaScale", now_h=2, online=3),
            D("Deadline", t=10, hour=9, online=3), D("Deadline", t=150, hour=9, online=3),
            D("CycleClose", early=True, now=20, online=3), Q("met"),
            PATCH(sset("quotaProgress", 0)), D("Deadline", t=92, hour=15.5, online=2),
            D("Deadline", t=170, hour=9, online=2),
            D("Siren", now_h=104, t_s=1000), D("Siren", now_h=104, t_s=1020), D("Siren", now_h=104, t_s=1040), D("Siren", now_h=104, t_s=1060),
            PATCH(sset("quotaProgress", 99999), sset("deliveredSpecialCount", 1), sset("cycleEndHour", 99999)),
            D("CycleClose", early=False, now=30, online=2), D("CycleClose", early=False, now=31, online=2),
            PATCH(sset("cycle", 3), sset("cleared", False), sset("quotaTarget", 10), sset("quotaProgress", 10), sset("requiredSpecialCount", 1), sset("deliveredSpecialCount", 1)),
            D("CycleClose", early=True, now=40, online=1),
            PATCH(sset("beacon", True), sset("hold", 0)), D("Beacon", dt=0.5, held=True), D("Beacon", dt=10, held=True),
            D("Beacon", dt=1, held=False), PATCH(sset("hold", 419.5)), D("Beacon", dt=1, held=True),
            D("Deadline", t=300, hour=9, online=1)]

def outbreak_flow(pro):
    name = "engineer" if pro else "normal"
    s = [D("AdaptInit", now_h=0),
         PATCH(sset("fob", {"x": 1, "y": 2, "z": 0, "initialized": True}), sset("rig", 1), sset("pro", pro), sset("work", 150 if not pro else 120),
               sset("jammed", False), sset("jam", False), sset("wave", 0), sset("quotaProgress", 0), sset("credits", 0), sset("sites.#1.heat", 2),
               sset("nightCrates", [{"id": "night_1", "site": 1, "opened": False}, {"id": "night_2", "site": 2, "opened": False}])),
         D("OutbreakProgress", dt=0.5, near=False, fixing=False), D("OutbreakProgress", dt=0.5, near=True, fixing=False)]
    for _ in range(3): s.append(D("OutbreakProgress", dt=30, near=True, fixing=False))
    s.append(PATCH(sset("work", 75.4)))
    s.append(D("OutbreakProgress", dt=0.5, near=True, fixing=False))
    if not pro:
        s += [PATCH(sset("fix", 5), sset("tech", "bob")), D("OutbreakProgress", dt=2, near=True, fixing=True), D("OutbreakProgress", dt=2, near=True, fixing=False),
              PATCH(sset("fix", 3)), D("OutbreakProgress", dt=2, near=True, fixing=True), D("OutbreakProgress", dt=2, near=True, fixing=True)]
    s += [PATCH(sset("surge", True), sset("wave", 0)), D("OutbreakProgress", dt=1, near=True, fixing=False), PATCH(sset("surge", False)),
          PATCH(sset("work", 0.3)), D("OutbreakProgress", dt=0.5, near=True, fixing=False), Q("levels"), D("OutbreakProgress", dt=0.5, near=True, fixing=False)]
    return s

def adapt_high_flow():
    near = [{"pid": 3, "x": 10.5, "y": 10, "z": 0, "mask": False, "medic": False}, {"pid": 4, "x": 11, "y": 10, "z": 0, "mask": False, "medic": True}]
    s = [Q("levels"), Q("fire_run_s")]
    for i in range(50): s.append(D("ZombieKill", branch="melee", phase=1, near=near))
    for i in range(40): s.append(D("VehicleImpact", phase=3, driver=(i % 4 == 0), engine=(i % 5 != 0), vid=200 + i))
    s += [D("WeaponShot", pid=1, x=5, y=6, z=0, t_s=100.0, loud=True), D("WeaponShot", pid=1, x=7, y=6, z=0, t_s=191.0, loud=True),
          D("AdaptScan", now_h=100), D("AdaptScan", now_h=100, force=True), D("Weaken"), D("Weaken"), D("Weaken"), Q("levels"), Q("points"),
          Q("frenzy_at", pos={"x": 0, "y": 0, "z": 0}, t=1)]
    return s

def loss_flow():
    return [PATCH(sset("fob", {"x": 1, "y": 2, "z": 0, "initialized": True}), sset("finish", 240), sset("cycleEndHour", 5000), sset("surge", True), sset("beacon", True)),
            D("Deadline", t=100, hour=9, online=1), D("Deadline", t=100, hour=9, online=1), D("Deadline", t=150, hour=9, online=1),
            D("Deadline", t=200, hour=9, online=1), D("Deadline", t=240, hour=9, online=1), D("Deadline", t=241, hour=9, online=1),
            Q("met"), D("Beacon", dt=1, held=True)]

def restore_flow():
    return [Q("levels"), Q("scream_state", id=1), PATCH(sadd("credits", 25), {"op": "push", "path": "drops", "value": {"id": 9, "kind": 2, "landed": False}}),
            D("QuotaScale", now_h=60, online=3), D("Siren", now_h=60, t_s=500), D("Siren", now_h=60, t_s=500), D("Deadline", t=61, hour=9, online=3),
            D("AdaptScan", now_h=70), D("ZombieKill", branch="fire", phase=2), Q("points"), D("SaveRequested")]

def patch_flow():
    ops = [sset("a.b.c", 1), sadd("a.b.c", 2), sadd("counter", 5), {"op": "setk", "path": "samples", "key": "12.5", "value": 9}, {"op": "setk", "path": "samples", "key": "user.name", "value": True},
           {"op": "push", "path": "drops", "value": {"id": 1}}, {"op": "push", "path": "drops", "value": {"id": 2}}, {"op": "push", "path": "drops", "value": {"id": 3}},
           sset("drops.#2.landed", True), sadd("drops.#3.cursor", 1), {"op": "remove_at", "path": "drops", "index": 1},
           {"op": "delk", "path": "samples", "key": "12.5"}, {"op": "del", "path": "a.b"}, {"op": "del", "path": "never.existed"}, {"op": "delk", "path": "nothing", "key": "x"},
           sset("nightCrates", [{"id": "n1", "opened": False}]), sset("nightCrates.#1.opened", True), sset("sites.#2.burnt", True)]
    return [PATCH(*ops), D("SaveRequested"), Q("met"), D("NoSuchEvent")]

def full_session():
    s = []
    s += adapt_flow()[:20]
    s += outbreak_flow(False)[:14]
    s += hazard_flow()[:6]
    s += campaign_flow()[:12]
    s += screamer_flow()[:10]
    return s

RESTORED = {
    "campaign": {"fob": {"initialized": True, "x": 8164, "y": 11268, "z": 0}, "cycle": 2, "credits": 310, "quotaTarget": 1120, "quotaProgress": 400, "cycleEndHour": 90.5,
                 "requiredSpecial": "BlackBox", "requiredSpecialCount": 1, "deliveredSpecialCount": 0, "finish": 230, "phase": 2, "fails": 0, "scaling": True,
                 "sites": [{"x": 8106, "y": 11430, "z": 0, "burnt": False, "heat": 2}, {"x": 8060, "y": 11708, "z": 0, "burnt": True, "heat": 1}],
                 "nightCrates": [], "samples": {"77": 12.5}, "values": {"77": 400}, "chilled": {}, "serial": 4, "hold": 0, "localNight": 1, "locked": False},
    "adapt": {"lv": {"vehicle": 1, "melee": 2, "fire": 0, "firearm": 1, "blood": 0}, "points": {"vehicle": 3, "melee": 60, "fire": 1, "firearm": 22, "blood": 0},
              "seed": "melee", "scan": 61.5, "cooldown": 0, "rng": {"s": 987654321}}}
HIGH = {"adapt": {"lv": {"vehicle": 3, "melee": 3, "fire": 3, "firearm": 3, "blood": 3}, "points": {"vehicle": 0, "melee": 0, "fire": 0, "firearm": 0, "blood": 0},
                  "seed": "fire", "scan": 0, "cooldown": 0, "rng": {"s": 1234567}}}

SCENARIOS = [
    ("adapt_flow", "kills, spores, vehicle stalls, firearm echo (cooldown), scan thresholds, weaken, runner/frenzy queries", adapt_flow, {}),
    ("adapt_high_levels", "initial State with level-3 mutations: spore bursts, engine stalls, echo radius 140, weaken from level 3", adapt_high_flow, HIGH),
    ("screamer_fsm", "idle -> charging -> interrupted -> scream (frenzy, shock, lure) -> cooldown -> idle; dead and remove", screamer_flow, {}),
    ("hazard_ticks", "spore wall, stress, light noise, surge lure, crash due time from State.campaign.crash, z-level aware stress", hazard_flow, {}),
    ("campaign_cycles", "quota cycles, scaling, phases, failure protocol, loss, siren pulses, early close, beacon win", campaign_flow, {}),
    ("campaign_loss", "phase changes 2,3,4 then sterilization loss; beacon after loss", loss_flow, {}),
    ("restored_world", "init with a saved State (persisted world): rng continues from State.adapt.rng.s, drops/samples preserved", restore_flow, RESTORED),
    ("outbreak_normal", "thermite defence: waves, jam at 75 s, repair, surge pauses waves, burn reward + weaken + crates", lambda: outbreak_flow(False), {}),
    ("outbreak_engineer", "thermite defence for the engineer: no jam", lambda: outbreak_flow(True), {}),
    ("state_patch_ops", "every StatePatch op, dynamic keys with dots, numeric segments, SaveRequested, unknown event", patch_flow, {}),
    ("mixed_session", "several modules interleaved on one State and one rng stream", full_session, {}),
]

# ---------- reference run (pure Lua core)
def run(name, steps, init_state):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute('package.path="%s/src/shared/?.lua"' % ROOT.as_posix())
    Core = lua.eval('require "sim_core/core"')
    cfg = to_lua(lua, CFG)
    special = lua.table()
    for k, v in CFG["special"].items(): special[int(k)] = v        # cycle numbers are numbers in Lua (JSON object keys are strings)
    cfg["special"] = special
    core = Core.new(cfg, to_lua(lua, init_state))
    out = []
    def poll(): return scrub(to_py(core.pollCommands(core), force_list=True))
    for st in steps:
        rec = dict(st)
        if st["op"] == "dispatch":
            ok = core.dispatch(core, st["type"], to_lua(lua, st["payload"]))
            if isinstance(ok, tuple): ok = ok[0]          # lupa unpacks multiple returns: dispatch returns (false, "unknown event ...")
            rec["expect"] = {"ok": ok is True, "commands": poll()}
        elif st["op"] == "tick":
            core.tick(core, st["dt"], to_lua(lua, st["snapshot"]))
            rec["expect"] = {"commands": poll()}
        elif st["op"] == "query":
            rec["expect"] = {"result": to_py(core.query(core, st["name"], to_lua(lua, st["payload"])))}
        elif st["op"] == "poll":
            rec["expect"] = {"commands": poll()}
        out.append(rec)
    state = core.getState(core)
    return {"name": name, "init": {"config": CFG, "state": init_state}, "steps": out,
            "final": {"state": to_py(state), "rng_s": num(state["adapt"]["rng"]["s"])}}

def build():
    scenarios = []
    for name, desc, fn, init_state in SCENARIOS:
        sc = run(name, fn(), init_state)
        sc["description"] = desc
        scenarios.append(sc)
    return {"contract": 1,
            "format": {"steps": "init->Core.new(config,state); dispatch->core:dispatch then pollCommands; tick->core:tick then pollCommands; query->core:query",
                       "compare": "integers exact; floats equal within 1e-9 relative; [] and {} are the same empty table; object key order is irrelevant; "
                                  "SAVE_STATE.state is replaced by the string __STATE__ (compare getState() instead)",
                       "rng": "Park-Miller: s=(s*48271)%2147483647; first values for seed 1: 48271,182605794,1291394886,1914720637,2078669041"},
            "scenarios": scenarios}

if __name__ == "__main__":
    data = build()
    text = json.dumps(data, indent=1, sort_keys=True, ensure_ascii=False) + "\n"
    if "--check" in sys.argv:
        assert OUT.exists(), "golden_vectors.json missing: run tools/golden/make_golden.py"
        assert OUT.read_text(encoding="utf8") == text, "golden vectors differ from the Lua reference: behaviour of sim_core changed (regenerate only if intended)"
        print("golden vectors OK (%d scenarios, %d steps)" % (len(data["scenarios"]), sum(len(s["steps"]) for s in data["scenarios"])))
    else:
        OUT.write_text(text, encoding="utf8")
        print("wrote", OUT, "-", len(data["scenarios"]), "scenarios,", sum(len(s["steps"]) for s in data["scenarios"]), "steps,", len(text) // 1024, "KB")
