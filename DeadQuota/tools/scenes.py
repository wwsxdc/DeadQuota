#!/usr/bin/env python3
"""Sound scenes (layered compositions). Single source of truth -> shared/DQ_Scenes.lua + SCENES.md.
Layer: s=sound, m='2d'|'3d', d=delay s, j=random extra delay s, dist=(min,max) tiles from player (3d),
dir=any|ahead|behind|side, g=position group (layers of one group share the spot), v=emitter volume x (3d only).
Run: python3 -I scenes.py
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
from sound_data import DIST, VOL, LOOPS, vol_of, dist_of
def L(s, m="3d", d=0, j=0, dist=None, dir="any", g=None, v=1.0, path=0, pt=0): return dict(s=s, m=m, d=d, j=j, dist=dist, dir=dir, g=g, v=v, path=path, pt=pt)
SCENES = [
 dict(id="night_start", title="Начало ночи", when="21:00, всем игрокам. Четыре дальние «переклички» накладываются друг на друга.",
  layers=[L("DQ_NightStart_1","3d",0,0,(45,75),"any"), L("DQ_NightStart_2","3d",0.5,0,(45,75),"any"), L("DQ_NightStart_3","3d",1.5,0,(45,75),"any"), L("DQ_NightStart_4","3d",3.0,0,(45,75),"any")]),
 dict(id="phantom_rush", title="Фантомный пробег (1-я ночь)", when="Через 25–30 с после night_start, один раз. Невидимый «бегун» пролетает мимо сбоку: из одной стороны в другую, ближайшая точка 14–22 кл. от игрока.",
  layers=[L("DQ_PhantomRush","3d",0,0,(14,22),"side",None,1.0,30,5.0)]),
 dict(id="sterilization", title="Стерилизация (проигрыш)", when="День 10, 24:00, если отряд не улетел. Всё в уши, плюс далёкий рёв.",
  layers=[L("DQ_RadioSurge","2d",0), L("DQ_SterilizationStrike_1","2d",0.5), L("DQ_SterilizationStrike_2","2d",1.0),
          L("DQ_SterilizationStrike_3","2d",2.2), L("DQ_ApexDistant","3d",0.8,0,(55,65),"ahead")]),
 dict(id="screamer_scream", title="Крикуна: набор и крик", when="Заметил игрока ближе 14 клеток: вдох 2.5 с, затем крик из той же точки.",
  shock=dict(at=2.7,hold=4.0,fade=2.5),
  layers=[L("DQ_ScreamerCharge","3d",0,0,(10,14),"ahead","A"), L("DQ_ScreamerRoar","3d",2.5,0,(10,14),"ahead","A"), L("DQ_Tinnitus","2d",2.7)]),
 dict(id="shock", title="Контузия", when="Только звон: остальной мир глохнет на несколько секунд.",
  shock=dict(at=0.0,hold=5.0,fade=2.5), layers=[L("DQ_Tinnitus","2d",0)]),
 dict(id="screamer_idle", title="Крикун: ожидание", when="Раз в 7–9 с, пока стоит.",
  layers=[L("DQ_ScreamerIdle","3d",0,0,(8,20),"any")]),
 dict(id="outbreak_enter", title="Вход в Очаг", when="Игрок зашёл в радиус Очага: луп пульса + далёкая рация.",
  layers=[L("DQ_Outbreak_Pulse","2d",0), L("DQ_Amb_DeadRadio","3d",3,4,(30,45),"any")]),
 dict(id="outbreak_cleared", title="Очаг выжжен", when="Конец обороны Термита: четыре слоя из одной точки.",
  layers=[L("DQ_OutbreakCleared_1","3d",0,0,(5,9),"ahead","A"), L("DQ_OutbreakCleared_2","3d",0.3,0,(5,9),"ahead","A"),
          L("DQ_OutbreakCleared_3","3d",0.8,0,(5,9),"ahead","A"), L("DQ_OutbreakCleared_4","3d",1.5,0,(5,9),"ahead","A")]),
 dict(id="thermite_run", title="Термит работает", when="Луп на установке.", layers=[L("DQ_ThermiteLoop","3d",0,0,(3,6),"ahead")]),
 dict(id="thermite_jam", title="Термит заклинило", when="Только у не-сапёров, один раз.", layers=[L("DQ_ThermiteJam","3d",0,0,(3,6),"ahead")]),
 dict(id="crate_pry", title="Ящик: лом", when="Громкое вскрытие.", layers=[L("DQ_CratePryLoud","3d",0,0,(2,4),"ahead")]),
 dict(id="crate_cut", title="Ящик: резак / Сапёр", when="Тихое вскрытие.", layers=[L("DQ_CrateCutSilent","3d",0,0,(2,4),"ahead")]),
 dict(id="quota_fail", title="Провал квоты: сирена FOB", when="22:00 на FOB, 3 импульса раз в 20 с.",
  layers=[L("DQ_RadioSurge","2d",0), L("DQ_FOBSiren","3d",0,0,(20,40),"any","A"), L("DQ_FOBSiren","3d",20,0,(20,40),"any","A"), L("DQ_FOBSiren","3d",40,0,(20,40),"any","A")]),
 dict(id="siren_pulse", title="Сирена FOB: один импульс", when="Каждый импульс сирены провала, из точки FOB.", layers=[L("DQ_FOBSiren","3d",0,0,(20,40),"any")]),
 dict(id="radio_surge", title="Радио-помехи", when="Выброс / фаза 4: одиночный всплеск помех в уши.", layers=[L("DQ_RadioSurge","2d",0)]),
 dict(id="drop_pod", title="Посадка дроп-пода", when="Через 15–25 клеток от FOB.", layers=[L("DQ_DropPod","3d",0,0,(18,28),"any")]),
 dict(id="sample_beep", title="Био-образец < 1 ч", when="Писк с игрока.", layers=[L("DQ_SampleBeep","3d",0,0,(0,1))]),
 dict(id="sample_spoiled", title="Био-образец испорчен", when="Один раз.", layers=[L("DQ_SampleSpoiled","3d",0,0,(0,1))]),
 dict(id="coop_stress", title="Кооп-стресс", when="Дальше 18 клеток от своих ночью: луп сердцебиения.", layers=[L("DQ_Heartbeat","2d",0)]),
 dict(id="blight_pop", title="Гнойный штамм: взрыв", when="В точке трупа.", layers=[L("DQ_BlightPop","3d",0,0,(1,3),"any")]),
 dict(id="amb_apex", title="Эмбиент: далёкий Apex", when="Улица, ночью/в тумане. Далеко.", layers=[L("DQ_ApexDistant","3d",0,0,(45,55),"any")]),
 dict(id="amb_tower", title="Эмбиент: стон башни", when="Улица, ночью/в тумане.", layers=[L("DQ_Amb_TowerGroan","3d",0,0,(30,50),"any")]),
 dict(id="amb_uncanny", title="Эмбиент: жуткий зов", when="Улица, ночью/в тумане.", layers=[L("DQ_Amb_UncannyCall","3d",0,0,(30,50),"any")]),
 dict(id="amb_wetbreath", title="Эмбиент: мокрое дыхание", when="Игрок в здании и стоит.", layers=[L("DQ_Amb_WetBreath","3d",0,0,(8,14),"any")]),
 dict(id="amb_deadradio", title="Эмбиент: мёртвая рация", when="У границ Очага.", layers=[L("DQ_Amb_DeadRadio","3d",0,0,(25,55),"any")]),
 dict(id="intro", title="Интро высадки", when="Первый спавн: сигнал, «печать» строк, далёкий Apex через ~40 с.",
  layers=[L("DQ_RadioSurge","2d",0), L("DQ_TerminalClick_1","2d",3.0), L("DQ_TerminalClick_2","2d",3.6), L("DQ_TerminalClick_3","2d",4.3),
          L("DQ_TerminalClick_4","2d",5.0), L("DQ_ApexDistant","3d",38,0,(42,48),"ahead")]),
]
def base(name):
    import re
    return re.sub(r"_\d+$", "", name)
def est(name, d):
    lo, hi = dist_of(name); vol = vol_of(name)
    f = 1.0 if d <= lo else 0.0 if d >= hi else (hi - d) / (hi - lo)
    return round(100 * f * vol), lo, hi
def render():
    """-> (DQ_Scenes.lua text, SCENES.md text)"""
    md = ["# Звуковые сцены DeadQuota", "",
          "Громкость «≈» грубая: линейный спад от `distanceMin` (полная) до `distanceMax` (тишина), умноженный на `volume` звука. 2D-слои звучат в уши на полной громкости клипа × `volume`.", ""]
    EN = {'night_start': ('Night start', '21:00, all players. Four distant calls from different directions.'), 'phantom_rush': ('Phantom rush (night 1)', 'Once on night 1, ~25-30s after night start. Invisible runner passes by on one side.'), 'sterilization': ('Sterilization (loss)', 'Day 10, 24:00. All in the ears plus a far roar.'), 'screamer_scream': ('Screamer scream', 'Player within 14 tiles: 2.5s breath, then roar from the same spot.'), 'screamer_idle': ('Screamer idle', 'Every 7-9s while standing.'), 'outbreak_enter': ('Enter outbreak', 'Entering outbreak radius: pulse loop + far dead radio.'), 'outbreak_cleared': ('Outbreak burned', 'End of thermite defence: four layers from one spot.'), 'thermite_run': ('Thermite running', 'Loop at the rig.'), 'thermite_jam': ('Thermite jam', 'Non-engineers, once.'), 'crate_pry': ('Crate: crowbar', 'Loud opening.'), 'crate_cut': ('Crate: cutter', 'Quiet opening.'), 'quota_fail': ('Quota failed: FOB siren', '22:00 at FOB, 3 pulses every 20s.'), 'drop_pod': ('Drop pod landing', '15-25 tiles from FOB.'), 'sample_beep': ('Bio sample < 1h', 'Beep from the player.'), 'sample_spoiled': ('Bio sample spoiled', 'Once.'), 'coop_stress': ('Coop stress', 'More than 18 tiles from squad at night: heartbeat loop.'), 'blight_pop': ('Blight pop', 'At the corpse.'), 'dread_wind': ('Wind (background)', 'Constant loop.'), 'amb_apex': ('Ambient: far Apex', 'Street, night/fog. Far away.'), 'amb_tower': ('Ambient: tower groan', 'Street, night/fog.'), 'amb_uncanny': ('Ambient: uncanny call', 'Street, night/fog.'), 'amb_wetbreath': ('Ambient: wet breath', 'Player indoors, standing still.'), 'amb_deadradio': ('Ambient: dead radio', 'Near outbreak borders.'), 'intro': ('Landing intro', 'First spawn: surge, typing clicks, far Apex ~40s.')}
    EN['siren_pulse'] = ('FOB siren pulse', 'Each failure siren pulse, played at the FOB position.')
    EN['radio_surge'] = ('Radio surge', 'Static burst in the ears (surge, phase 4).')
    EN['shock'] = ('Concussion', 'Only ringing; the rest of the world goes deaf for seconds.')
    lua = ["-- GENERATED by raw_assets/sounds/scenes.py", "DQ = DQ or {}", "DQ.Scenes = {"]
    for sc in SCENES:
        md += [f"## {sc['title']}  (`{sc['id']}`)", "", f"*{sc['when']}*" + (f"  **Контузия:** с {sc['shock']['at']} с мир глохнет на {sc['shock']['hold']} с, возврат за {sc['shock']['fade']} с." if sc.get("shock") else ""), "", "| t, с | звук | режим | дистанция | сторона | ≈ громкость | слышно до |", "|---|---|---|---|---|---|---|"]
        lua.append(f'    {{id="{sc["id"]}",title="{EN[sc["id"]][0]}",when="{EN[sc["id"]][1]}",{('shock={at='+str(sc["shock"]["at"])+',hold='+str(sc["shock"]["hold"])+',fade='+str(sc["shock"]["fade"])+'},') if sc.get("shock") else ''}layers={{')
        for l in sc["layers"]:
            if l["m"] == "2d":
                vol = vol_of(l["s"])
                md.append(f"| {l['d']}{'+'+str(l['j']) if l['j'] else ''} | {l['s']} | 2D | в уши | — | {int(vol*100)}% | везде |")
                dist = ""
            else:
                lo, hi = l["dist"]; mid = (lo + hi) / 2; p, a, b = est(l["s"], mid)
                md.append(f"| {l['d']}{'+'+str(l['j']) if l['j'] else ''} | {l['s']} | 3D | {lo}–{hi} кл. | {l['dir']}{' ['+l['g']+']' if l['g'] else ''}{' пролёт ±'+str(l['path'])+' кл. за '+str(l['pt'])+' с' if l['path'] else ''} | ≈{p}% | {b} кл. |")
                dist = f"dmin={lo},dmax={hi},"
            lua.append(f'        {{s="{l["s"]}",m="{l["m"]}",d={l["d"]},j={l["j"]},{dist}dir="{l["dir"]}",path={l["path"]},pt={l["pt"]},g={chr(34)+l["g"]+chr(34) if l["g"] else "nil"},v={l["v"]}}},')
        md.append(""); lua.append("    }},")
    lua += ["}", "return DQ.Scenes", ""]


    return "\n".join(lua), "\n".join(md)

if __name__ == "__main__":
    l, m = render()
    (Path(__file__).resolve().parent / "SCENES.md").write_text(m)
    print(len(SCENES), "scenes")
