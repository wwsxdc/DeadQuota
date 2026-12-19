---
name: deadquota-dev
description: How the DeadQuota repo is organised and the exact commands to build, test, install, regenerate assets/sounds, tune sounds in game and use the F9/F10 debug tools. Use at the start of any DeadQuota task, before editing src/, assets/ or tools/.
---

# DeadQuota development workflow

One mod (id `DeadQuota`, B42 only; DQSanitar and DeadQuota 0.2.0 were merged into it, old code is in git history).

## Layout (repo root `/home/codys/zomb/DeadQuota`)
```
DeadQuota/                mod project (run everything from here)
  build.py                -> ../outputs/DeadQuota-B42.zip (+ source zip); generates items, sounds, scenes, clothing, translations
  test.py test.lua stage*.lua   mock-environment tests (compile all src + 4 scenario stages)
  src/{shared,server,client}    all Lua (server-authoritative; see guardrails)
  textures/               ALL game PNGs (tiles dq_*.png, Item_DQ_<Name>.png icons, WorldItems/, DQ_ScreamerBack.png, palette)
  assets/sound/*.ogg + manifest.json     real sounds (53 clips)
  assets/models/          FBX (WorldItems) + static .X clothing mesh
  assets/art/*.glb        Tripo3D sources;  assets/tiles/ tilesheet for TileZed;  assets/sprite_offsets.json
  tools/                  python/blender pipelines (not shipped), sound_tune.json, scenes.py, SCENES.md
.claude/skills/           project skills (this file)
```
Raw art (`raw_*.png`, ~35 MB) is NOT in git: `~/Zomboid/raw_assets` (override with `DQ_RAW`).

## Architecture rules (Rust-ready)
`src/shared/sim_core/*` = pure Lua, NO PZ API (test.py greps for forbidden names), state is plain tables, randomness only via `sim_core/rng`.
`src/shared/backend_facade.lua` = `DQ.Backend` (init/tick/dispatch/pollCommands/query/getState; PzRust if ready, else Lua core).
`src/server/pz_adapter/DQ_Executor.lua` = the only place that turns backend commands into PZ calls (`D.emit(kind,payload)`, `D.flush()`).
The BACKEND OWNS THE STATE ({campaign,adapt}): adapter code never assigns to it (test.py greps for `s.x=`), it calls `D.patch{D.P.set/add/del/push/removeAt/setk/delk(...)}` or dispatches an event; `D.state()` is a read view. Adapter-owned data (roster, field repair, spawn pacing) lives outside State.
Behaviour changes in sim_core must keep `tools/golden/golden_vectors.json` in sync: `python tools/golden/make_golden.py` (test.py runs `--check`). Rust handoff zip: `python tools/make_rust_handoff.py`. Server core = `sim_core/core.lua`, client core (weather, director) = `sim_core/client_core.lua` (never Rust).
New heavy logic goes into sim_core first; the adapter reads the world into plain tables and applies commands. Contract: `docs/BRIDGE_CONTRACT.md`.
Profiler: F10 -> Profile ON/OFF, Profile dump (client + server tables go to the log).

## Everyday commands (from `DeadQuota/`)
```bash
python3 build.py                     # build only
./tools/install.sh                   # build + install into ~/Zomboid/mods (backup in ~/Zomboid/backups)
python3 -m venv .venv && .venv/bin/pip install lupa==2.9      # once (.venv is git-ignored)
.venv/bin/python test.py             # prints stage1..4 OK; creates feedback/ (ignored, delete it)
for f in $(find src -name '*.lua'); do luac -p $f; done       # quick syntax check
```
Run `python3 build.py` (NOT `python3 -I`): build imports `assets.py`/`tools/` relative to cwd.
After building, `luac -p` the BUILT Lua too (unzip into /tmp): the build rewrites string literals.

## Generated, never hand-edit
`DQ_SoundList.lua`, `DQ_Scenes.lua`, `DQ_SpriteOffsets.lua`, `DeadQuota_Sounds.txt`, `DeadQuota_Items.txt`, clothing xml, fileGuidTable, translations - all produced by `build.py`. Change the source instead:
- scenes (layered sounds): `tools/scenes.py` (single source; `python3 tools/scenes.py` also refreshes `tools/SCENES.md`)
- per-sound flags/ranges: `tools/sound_data.py`; in-game tuned values: `tools/sound_tune.json`
- items/models/outfit: `build.py`

## Asset pipelines
- 2D: `python3 tools/process_assets.py` (needs raw PNGs) -> `textures/`, `assets/tiles/`, `assets/sprite_offsets.json`. Big props listed in `BIG` get a texture offset automatically.
- 3D items: `blender -b -P tools/blender/glb_to_pz.py -- in.glb out.fbx tex.png <long side m> <tris> <script scale>` (see `pz-modding-b42` for the unit-scale law); put results in `assets/models/WorldItems` and `textures/WorldItems`.
- Screamer back: `blender -b -P tools/blender/screamer_back_to_x.py -- raw_screamer_back.glb out.X tex.png 0.9 3000 0.02` then `python3 tools/glow_texture.py textures/DQ_ScreamerBack.png`.
- Sounds: add `.ogg` to `assets/sound/`, `python3 tools/sounds.py manifest` (needs ffprobe), rebuild. Mono = world sound, stereo = head sound.

## Tuning sounds in game
F10 panel -> pick a sound -> Vol/Min/Max buttons (3D and head volume are live) -> **SAVE tune** (writes `~/Zomboid/mod_storage/deadquota/DeadQuota_tune.txt`) -> `python3 tools/apply_tune.py && python3 build.py` -> restart game (ranges only change after restart).

## Debug tools (admin or coop host; turn invisibility off for sounds)
- F9 spawn everything near the player (props, items, screamer); F10 panel: sounds/scenes list, spawn buttons, tune, log (client/server), world/ambience toggles, "Mod sounds triggered by the game" switch (`DQ.Audio.enabled`).
- Server log: panel "Log: server" or `~/Zomboid/mod_storage/deadquota/DeadQuota_server_*.log`.

## Test world (ready-made)
Server profile `dq04` in `~/Zomboid/Server/` (mods=DeadQuota, preset settings: Dec 1 09:00, 15-minute days, cold, no power/water; spawn region Rosewood only). Host menu -> pick `dq04`; do not change sandbox. Step-by-step test script: see `DeadQuota/TEST.md`.

## Guardrails from the TZ (keep)
Server-authoritative (clients: UI, sound, lights, intents). No `zombie:getModData()` for synced state. No zombie-list loops in `OnTick`. Zombie cap < 90 before any spawn. No lore/notes. Client ambient sounds never call `addSound()`.

## Git
Commit only when asked. `.gitignore` already excludes outputs, `.venv`, logs, zips, saves.
