"""Shared sound parameters (used by build_sounds.py and scenes.py)."""
LOOPS = {"DQ_FlareHiss", "DQ_Outbreak_Pulse", "DQ_Heartbeat", "DQ_ThermiteLoop"}
DIST = {"DQ_ScreamerIdle": (4, 40), "DQ_ScreamerCharge": (4, 60), "DQ_ScreamerRoar": (6, 90), "DQ_FOBSiren": (8, 90),
        "DQ_DropPod": (6, 80), "DQ_ThermiteLoop": (4, 40), "DQ_ThermiteJam": (4, 35), "DQ_OutbreakCleared": (6, 70),
        "DQ_CratePryLoud": (4, 45), "DQ_CrateCutSilent": (2, 15), "DQ_BlightPop": (3, 25), "DQ_SampleBeep": (2, 15),
        "DQ_SampleSpoiled": (2, 15), "DQ_ApexDistant": (10, 80), "DQ_PhantomRush": (8, 60), "DQ_FlareHiss": (3, 35), "DQ_NightStart": (25, 140), "DQ_Amb_DeadRadio": (20, 120)}
VOL = {}   # per-sound level baked from tools/loudness.py (vs. comparable vanilla sounds) via sound_tune.json; empty = 1.0
WHERE = {'DQ_ScreamerIdle': 'Screamer idle', 'DQ_ScreamerCharge': 'Screamer charge 2.5s', 'DQ_ScreamerRoar': 'Screamer roar', 'DQ_Tinnitus': 'Acoustic shock (ears ring)', 'DQ_CratePryLoud': 'Crate: crowbar', 'DQ_CrateCutSilent': 'Crate: silent cutter', 'DQ_ThermiteLoop': 'Thermite burning', 'DQ_ThermiteJam': 'Thermite jam', 'DQ_OutbreakCleared': 'Outbreak burned', 'DQ_SampleBeep': 'Sample < 1h', 'DQ_SampleSpoiled': 'Sample spoiled', 'DQ_BlightPop': 'Blight spore pop', 'DQ_DropPod': 'Drop pod landing', 'DQ_FOBSiren': 'FOB failure siren', 'DQ_TerminalClick': 'Terminal UI', 'DQ_RadioSurge': 'Static surge / intro', 'DQ_SterilizationStrike': 'Day 10 loss', 'DQ_NightStart': '21:00 night start', 'DQ_PhantomRush': '1st night rush', 'DQ_Night_DreadWind': 'Wind loop', 'DQ_Outbreak_Pulse': 'Outbreak loop', 'DQ_Heartbeat': 'Coop stress loop', 'DQ_FlareHiss': 'Flare hiss loop (drops, night crates)', 'DQ_Amb_WetBreath': 'Amb: inside building', 'DQ_Amb_DeadRadio': 'Amb: near outbreak', 'DQ_Amb_TowerGroan': 'Amb: street', 'DQ_Amb_UncannyCall': 'Amb: street', 'DQ_ApexDistant': 'Amb: far away'}

# overrides written by apply_tune.py from the in-game panel (absolute values per sound / variant name)
import json as _json
from pathlib import Path as _P
_t = _P(__file__).resolve().parent / "sound_tune.json"
TUNE = _json.loads(_t.read_text()) if _t.exists() else {}
def _base(n):
    import re
    return re.sub(r"_\d+$", "", n)
def vol_of(name):
    t = TUNE.get(name) or TUNE.get(_base(name))
    if t and "vol" in t: return t["vol"]
    return VOL.get(_base(name), 1.0)
def dist_of(name):
    t = TUNE.get(name) or TUNE.get(_base(name))
    if t and "dmin" in t: return (t["dmin"], t["dmax"])
    return DIST.get(_base(name), (5, 60))

# extra gain baked into the copied OGG (dB); source files in ~/coding/zomb/ogg stay untouched
GAIN_DB = {}   # kept for reference: DQ_Tinnitus.ogg in assets/sound already carries +24 dB (source was -28 dB peak)

# stereo files that are still played from a point in the world (direction + distance), not in the head
WORLD_STEREO = {"DQ_NightStart"}
