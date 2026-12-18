# Test script (in-game)

Setup: Host menu -> server profile **dq04** (ready-made: DeadQuota only, Nov 1 09:00, 15-minute days, cold, no power/water,
spawn region Rosewood). Do not change the sandbox. Character: profession "DQ / Сапёр-инженер" (second run: "Био-медик").
Admin: host is admin; otherwise `/setaccesslevel "NAME" admin`. Admin panel: God mode ON, Invisible OFF, NoClip OFF.

1. Spawn: black intro over the survival guide (static, two typed lines, clicks, Apex ~40 s later). Top strip appears once the FOB exists.
2. FOB (auto near 8164,11268 else RMB -> Install FOB): terminal/pod sprites, **cannot walk through them**, amber flickering light, terminal clicks are DeadQuota's (no vanilla click).
3. F10: Check all sounds (0 problems), Play 2D `DQ_Tinnitus`, scenes night_start / phantom_rush / sterilization / shock / siren_pulse.
4. F9 in the open: cases (size, in hand), core glow, burned core, patch, night crate, rig, screamer back + glow; walk into each (collisions).
5. Buy anything in the terminal (+1000 credits button): landing sound at the drop, then a **flare** (red light + hiss) on the landed crate; no text above crates.
6. Night 21:00 (Time 20:55 button or wait ~7.5 min): four far calls, alert; ~25-30 s later phantom rush passes by; fog, desaturation.
7. "Live screamer" button: a real screamer 16-29 tiles away; closer than 14 tiles -> charge (2.5 s), roar, tinnitus + the world goes deaf.
8. Outbreak: `/teleportto 8106,11430,0`, core + biomass + glow; install the thermite (F9 gives one): rig prop, loop, waves; after 120 s burn -> four-layer sound, burned core, +500.
9. Field GPS (in the start kit): equip it in a hand -> LCD bottom-right with X/Y (map/100) and heading, click on equip/unequip, disappears when unequipped; inside an outbreak the screen shows ERR / WEAK SIG every ~2.6 s. No coordinate plate at the top anymore.
10. Night crate: with no crowbar and no cutter the opening is refused ("Нужен лом или резак"); engineer + crowbar = quiet 4 s; cutter = quiet and consumed; crowbar only = loud 8 s.
Send: screenshots (cases next to the player, screamer back, core at night, flare), newest `~/Zomboid/mod_storage/deadquota/DeadQuota_{client,server}_*.log`, console.txt errors.
