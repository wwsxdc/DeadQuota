#!/usr/bin/env python3
"""Loudness check of the mod sounds against comparable vanilla sounds (integrated LUFS via ffmpeg ebur128).
   python tools/loudness.py            print the table (no files changed)
   python tools/loudness.py --apply    write the proposed volumes into tools/sound_tune.json (backup: sound_tune.json.bak), then run build.py
Vanilla B42 plays most sounds from FMOD banks (not measurable here); the loose OGGs in media/sound are used as references per category."""
import json, math, re, subprocess, statistics, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
ASSETS = HERE.parent / "assets/sound"
PZ = Path.home() / ".steam/steam/steamapps/common/ProjectZomboid/projectzomboid/media/sound"
sys.path.insert(0, str(HERE))
import sound_data as SD

def lufs(path):
    r = subprocess.run(["ffmpeg", "-nostats", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True)
    m = re.findall(r"I:\s+(-?[\d.]+) LUFS", r.stderr)
    p = re.findall(r"Peak:\s+(-?[\d.]+) dBFS", r.stderr)
    return (float(m[-1]) if m else None, float(p[-1]) if p else None)

# category -> (vanilla reference files, our sound base names). Target = median LUFS of the references (+ offset in dB).
CATS = {
 # category: (vanilla reference files, our sound base names, offset dB)
 "voices (zombie / human screams)": (["PZ_Female_zombie_0%d" % i for i in range(1, 10)] + ["fzombierand%d" % i for i in range(1, 8)] + ["scream1", "scream2", "scream3", "fscream1", "fscream2", "fscream3"],
                                     ["DQ_ScreamerRoar", "DQ_ScreamerCharge", "DQ_ScreamerIdle", "DQ_Amb_WetBreath", "DQ_Amb_UncannyCall"], 0),
 "distant screams / far ambience":  (["distscream%d" % i for i in range(1, 10)],
                                     ["DQ_ApexDistant", "DQ_PhantomRush", "DQ_Amb_TowerGroan", "DQ_NightStart"], 0),
 "background radio":                (["distscream%d" % i for i in range(1, 10)], ["DQ_Amb_DeadRadio"], -7),
 "alarm sirens":                    (["vehicle_siren_alarm", "vehicle_siren_wall", "vehicle_siren_yelp", "firealarm", "burgalarm"], ["DQ_FOBSiren"], -1),
 "explosions / heavy impact":       (["bigExplosion", "explode", "explode1"], ["DQ_SterilizationStrike", "DQ_OutbreakCleared", "DQ_DropPod", "DQ_BlightPop"], 0),
 "metal / tools":                   (["breakdoor", "PZ_MetalSnap", "PZ_AnimalTrappedMetal_01", "PZ_AnimalTrappedMetal_02"], ["DQ_CratePryLoud", "DQ_CrateCutSilent", "DQ_ThermiteJam"], 0),
 "machinery / fire loops":          (["generator", "campfire", "PZ_Fire"], ["DQ_ThermiteLoop", "DQ_FlareHiss", "DQ_RadioSurge", "DQ_Outbreak_Pulse"], 0),
 "body (heart / breath)":           (["heart", "female_heavybreathpanic", "male_heavybreathpanic"], ["DQ_Heartbeat"], 0),
 "UI blips (fixed target, vanilla UI is FMOD)": ([], ["DQ_TerminalClick", "DQ_SampleBeep", "DQ_SampleSpoiled"], 0),
}
UI_TARGET = -22.0
CLAMP = (0.15, 3.0)   # keeps single outliers sane; anything that needs more is flagged in the table

def vanilla_lufs(name):
    for ext in (".ogg", ".wav"):
        f = PZ / (name + ext)
        if f.exists(): return lufs(f)[0]
    return None
def base(n): return re.sub(r"_\d+$", "", n)
def main(apply):
    ours = {}
    for f in sorted(ASSETS.glob("*.ogg")):
        ours[f.stem] = lufs(f)
    rows, new = [], {}
    for cat, (refs, names, off) in CATS.items():
        vals = [v for v in (vanilla_lufs(r) for r in refs) if v is not None and v > -70]
        if refs and not vals: print("no references for", cat); continue
        target = (statistics.median(vals) + off) if vals else UI_TARGET
        print(f"\n== {cat}: vanilla median {statistics.median(vals) if vals else float('nan'):.1f} LUFS ({len(vals)} refs), target {target:.1f}")
        for n in names:
            for stem, (L, pk) in ours.items():
                if base(stem) != n or L is None: continue
                vol = SD.vol_of(stem)
                eff = L + 20 * math.log10(max(vol, 1e-3))
                diff = target - eff
                prop = vol * 10 ** (diff / 20)
                prop = round(max(CLAMP[0], min(prop, CLAMP[1])), 2)
                rows.append((stem, L, vol, eff, target, prop))
                new[stem] = prop
                print(f"  {stem:28s} file {L:6.1f} LUFS  vol {vol:4.2f}  effective {eff:6.1f}  diff {diff:+5.1f} dB  ->  vol {prop}")
    if apply:
        tf = HERE / "sound_tune.json"
        tune = json.loads(tf.read_text()) if tf.exists() else {}
        tf.with_suffix(".json.bak").write_text(json.dumps(tune, indent=1))
        for stem, v in new.items():
            e = tune.setdefault(stem, {})
            e["vol"] = v
            e.setdefault("dmin", SD.dist_of(stem)[0]); e.setdefault("dmax", SD.dist_of(stem)[1])
        tf.write_text(json.dumps(tune, indent=1))
        print("\napplied", len(new), "volume changes")
if __name__ == "__main__": main("--apply" in sys.argv)
