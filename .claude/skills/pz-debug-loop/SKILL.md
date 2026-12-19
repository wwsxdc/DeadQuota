---
name: pz-debug-loop
description: Fast diagnosis playbook for Project Zomboid mod problems (sprites missing, sound silent or "FAILED", model wrong size, Lua errors, nothing happens in game). Use when a DeadQuota feature does not show or sound in game, before changing code.
---

# Debug loop

1. **Read the evidence first** (cheap):
   - `~/Zomboid/console.txt` (current session): `grep -n -i "null texture\|DQ_\|error\|exception\|offset failed" console.txt | tail -30`
   - Mod logs: `~/Zomboid/mod_storage/deadquota/DeadQuota_client_<ms>.log` and `..._server_...log` (newest by `ls -t`). Line format: `epoch|gamehours|role|session|seq|event|detail`. Useful events: `snd.play2d/play3d` (handle=0 means not played), `scene.layer`, `aura.on`, `glow.on`, `collision`, `debug`, `tune.save`, `error.*`.
   - `~/Zomboid/Logs/<date>_DebugLog-server.txt` for server-side script errors.
2. **Match the symptom**
   | Symptom | Likely cause | Check |
   |---|---|---|
   | sound handle=0 / FAILED, `known=true` | character is invisible (admin) | turn Invisible off |
   | sound heard at the player's feet / direction changes | one-shot UI sound or 3D emitter used for a head sound | play via player emitter |
   | volume buttons do nothing | value only saved, not baked; ranges need restart | `apply_tune.py` + build + restart |
   | sprite invisible, `null texture` | wrong sprite name / PNG not in `textures/` | `DQ.Config.sprites` vs file names |
   | sprite offset, big blob shifted | texture offset not applied | `DQ_SpriteOffsets.lua`, `sprite offset failed` in console |
   | walk through props | NoClip on, or solid flag missing | `collision ... =ok` in log, `solid <name>=true` after F9 |
   | model 20-30x too big/small | FBX unit scale | `pz-modding-b42` model section |
   | model not in hand | no `attachment Bip01_Prop1` in the hand model block | items script |
   | Cyrillic garbage in UI | raw UTF-8 in Lua string | use double-quoted one-line strings (build converts) or English |
   | Lua file silently missing | syntax error | `luac -p file.lua`; also on the built copy |
   | event handler never runs | `Events.X` nil or handler threw once | wrap in `D.guard`, look for `error.<label>` |
3. **Measure instead of guessing**: take a screenshot with the player visible (player = 1.8 m) and compute the scale; use `ffmpeg -af volumedetect` for loudness; decompile the one relevant class.
4. **Fix at the source** (`tools/`, `build.py`, `src/`), rebuild, `./tools/install.sh`, restart the world, retest only that symptom.
5. **Record the lesson**: if the cause was a new trap, add one line to `pz-modding-b42` (verified facts only; mark guesses as unverified).

Never claim a fix works without an in-game observation; say "built and syntax-checked, not run in game" otherwise.

| Item shows nothing in the hand | non-weapon items need `primaryAnimMask`/`secondaryAnimMask` + a `_Hand` model with Bip01_Prop1/2 attachments (see `pz-held-items-and-collision`) |
| Walks through a prop that has a blocker | NoClip / ghost on (F10 shows the flags, "Admin flags OFF"); check `block|...` in the server log |
| Join error "File doesn't match the one on the server: media/scripts/deadquota_items.txt /home/.../Zomboid/Workshop/DeadQuota/Contents/mods/DeadQuota/..." | a stale Workshop staging copy (tools/make_workshop.py writes `~/Zomboid/Workshop/DeadQuota`) is loaded instead of `~/Zomboid/mods/DeadQuota`; the game treats `Zomboid/Workshop/*/Contents/mods/*` as a mod source. Move it out of `~/Zomboid/Workshop` (or rerun make_workshop.py right before uploading) |
