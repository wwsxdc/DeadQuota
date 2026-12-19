---
name: pz-modding-b42
description: Project Zomboid Build 42 modding facts that cost real debugging time in DeadQuota - FBX/X models and unit scale, loose-PNG sprites and collision, sound scripts (2D vs 3D, invisible-admin pitfall), static clothing attached to a bone, ModStorage, Lua event guards. Use before touching sounds, models, sprites, clothing, climate or file IO of a PZ mod.
---

# PZ B42 modding: verified facts and traps

Everything below was verified in game (B42.23) or by decompiling `projectzomboid.jar`, unless marked **(unverified)**.
Game folder: `~/.steam/steam/steamapps/common/ProjectZomboid/projectzomboid/` (jar `projectzomboid.jar`, `vineflower.jar`, vanilla scripts in `media/scripts/generated/`, vanilla Lua in `media/lua/`).
User data: `~/Zomboid/` (mods, `console.txt`, `Logs/`, `mod_storage/<modid>/`, `Sandbox Presets/`).

## Inspecting the game (do this instead of guessing)
- Decompile ONE class, never the whole jar (it takes minutes and is useless):
  `unzip -oq projectzomboid.jar 'zombie/audio/GameSound.class' -d cls && java -jar vineflower.jar cls/zombie/audio/GameSound.class dec`
- Method lists: `javap -cp cls -public zombie.SoundManager | grep -i volume`. Absence of a setter means Lua cannot call it.
- Vanilla Lua/scripts are the best examples: `grep -rn "playUISound" media/lua | head`.
- Docs: see `references/links.md`.

See also `pz-held-items-and-collision` (models in hand, collision for custom props).

## Mod layout
`mods/<id>/42/mod.info` + `42/media/...` and an (empty) `common/`. `id` must be alnum with single `-._` separators.
Mod files with a vanilla path (e.g. `media/clothing/clothing.xml`, `media/fileGuidTable.xml`) are logged as "overrides" but are merged by name/GUID in practice (outfit + GUID table additions worked).

## Strings: no Cyrillic in Lua string literals shown in UI
Raw UTF-8 Cyrillic in Lua strings renders as garbage in some UI paths. DeadQuota's `build.py` rewrites every non-ASCII quoted literal in `media/lua/**` to `getText("UI_DQ_<sha1>")` + a translation entry. So: source files may hold Russian strings **in double quotes on one line**; never concatenate across lines or use single-quoted/long strings with Russian text. Debug/dev UI uses English.

## Sprites (2D tiles) without a .pack
- Loose PNG works: `IsoObject.new(square, "media/textures/dq_x.png", tag)` -> `IsoSpriteManager.getSprite(name)` creates the sprite and loads the texture from the mod; clients load it by name when the object arrives. The server has a null texture (fine).
- Anchor: the tile origin is at texture pixel (64,224) of a 128x256 image (2x tiles). Bottom-center aligned props: sprite bottom ~y=244.
- Bigger than 128x256: keep the PNG larger and shift with `Texture.getSharedTexture(name):setOffsetX/Y(-extra)` on every client (generated `DQ_SpriteOffsets.lua`).
- Half-transparent edge pixels render as a white halo. Use hard 1-bit alpha + colour bleed (`finalize()` in `tools/process_assets.py`).
- No collision by default. Give the sprite `props:set(IsoFlagType.solid); props:CreateKeySet()` on server AND client before any object exists (`DQ_Collision.lua`). Do not use `IsoThumpable` for props: zombies treat it as a siege target and containers get awkward. NoClip admins walk through everything - test collisions with NoClip off.

## 3D models
- Ground model: `WorldStaticModel = X`; held in hand: `StaticModel = X_Hand` where the model block has `attachment Bip01_Prop1 { offset=..., rotate=... }`. Without the attachment nothing is shown in hand.
- FBX goes through assimp. Vanilla FBX header says `UnitScaleFactor 30.48`; Blender always writes 1.0. Empirical law (3rd calibration; the 23.5 constant gave 0.3 m instead of 0.5 m, so 13.8 is **(unverified in game)**): on-screen size ~ 13.8 * raw * (scale/0.075) / UnitScale^2 metres. So Blender coordinates must be ~1/930 of vanilla's: raw = metres / 13.8 * (0.075/scale). `tools/blender/glb_to_pz.py` does this; re-measure with a screenshot if a model looks off.
- Texture/UV: vanilla meshes + recoloured vanilla textures keep valid UVs; custom meshes need their own baked texture (`textures/WorldItems/<Name>.png`, referenced as `texture = WorldItems/<Name>`).
- Static `.X` (DirectX ASCII) meshes are in the skeleton's coordinate space. Bone-attached clothing: vertices are in the BONE's local space (origin on the bone). Measure bone frames from a vanilla skinned `.X` (`media/models_X/Female_Skirt.x`, frames accumulate row-vector matrices). Spine1: bone +X = up, +Y = left, +Z = forward, so the BACK is bone -Z. Align a mesh by its core plate, not its farthest tentacle.
- Static clothing on zombies: `clothingItems/<Name>.xml` with `m_Static=true`, `m_AttachBone=Bip01_Spine1`, `m_MaleModel=media\models_X\...\X.X` (backslashes, full path), `textureChoices=<texture name in media/textures>`; register GUID in `media/fileGuidTable.xml`; add `<m_items><itemGUID>` to the outfit in `clothing.xml`; item script `ItemType = base:clothing, BodyLocation = base:zeddmg, ClothingItem = <Name>, hidden = true`.

## Sounds
- Script (`media/scripts/*.txt`): `sound Name { category=..., is3D=true|false, loop=true, clip { file = media/sound/x.ogg, distanceMin=, distanceMax=, volume= } }`. Several clips = random pick; to layer clips define one sound per clip.
- 3D sounds fade linearly-ish from `distanceMin` (full) to `distanceMax` (silent). `volume` may exceed 1.
- `getWorld():getFreeEmitter(x,y,z):playSound(name)` plays at a point; `em:setVolume(id, v)` and `em:setPos()` work live (pass-by sounds move the emitter every tick).
- `player:getEmitter():playSound()` returns 0 **while the character is invisible** (admin debug mode). It looks exactly like a broken sound. Turn invisibility off when testing; the panel reports "FAILED - is the character invisible?".
- `getSoundManager():playUISound(name)` plays a one-shot at the spot where it started (does not follow the player). For "head" sounds use the player emitter (vanilla way).
- Script changes (Sounds/Items/Models) need a game restart; Lua needs at least re-loading the world.
- Keep source files quiet or loud on purpose: check `ffmpeg -af volumedetect` (the tinnitus clip peaked at -28 dB; bake gain into the file with a limiter, not into `volume`).

## UI
- `ISButton` plays the vanilla `UIActivateButton` click; replace it per button with `b:setSound("activate","MySound")`.
- A new character opens the vanilla Survival Guide window, which covers full-screen overlays: use `panel:setAlwaysOnTop(true)` + `bringToTop()` for intros.
- Text drawn in world space (`isoToScreenX/Y`) over objects is noisy; prefer light + sound (flare marker) for markers.

## World settings
- The sandbox preset file in `~/Zomboid/Sandbox Presets` is only used if the player picks it in the creation UI. A hosted world takes its settings from `~/Zomboid/Server/<name>_SandboxVars.lua` - a world created from an existing server profile silently keeps that profile's start date (we got August instead of November). Ship a ready server profile (`<name>.ini`, `_SandboxVars.lua`, `_spawnregions.lua`, `_spawnpoints.lua`).
- Start date/day length only apply to a NEW world.

## Collision follow-up (unverified)
Server-side `isSolid()` was true but the player still walked through props: objects delivered to a client may not refresh that square's collision cache. `DQ_PropGlow.lua` calls `sq:RecalcAllWithNeighbours(true)` + `setCachedIsFree(false)` once per square (log `collision.fix`). If walking still passes through, switch the props to `IsoThumpable` with `setBlockAllTheSquare(true)` (vanilla build code path).

## Climate
`getClimateManager():getClimateFloat(ClimateManager.FLOAT_X)`; layers: admin > modded (`setEnableModded(true); setModdedValue(v); setModdedInterpolate(f)`) > override > internal. Clients see server values; client-side modded values are local visuals only.

## Options / audio volumes
`getCore():setOption{Sound,Ambient,Music}Volume(int 0..10)` are the player's own settings: always restore them (`DQ_Shock.lua`).

## File IO
`getFileReader/getFileWriter/getModFileWriter` are deprecated in 42.23. Use `getModStorage():writer(name)/appender(name)/reader(name)/exists(name)`; files live in `~/Zomboid/mod_storage/<modid>/` (NOT `~/Zomboid/Lua`).

## Lua robustness
- `Events.X` may not exist: `if Events.OnServerStarted then Events.OnServerStarted.Add(f) end`.
- Wrap every handler with `D.guard(label, fn)` (logs once per 10 s instead of spamming).
- Never iterate `getCell():getZombieList()` in `OnTick`; count ticks or use `EveryOneMinute`.
- `isServer()` is false in plain singleplayer: server-side logic only runs in MP/coop host.
- `IsoLightSource.new(x,y,z, r,g,b, radius)` takes integer x/y/z and radius; add with `getCell():addLamppost`, remove with `removeLamppost`.
