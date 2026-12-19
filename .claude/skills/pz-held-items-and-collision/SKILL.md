---
name: pz-held-items-and-collision
description: How to make a custom Project Zomboid B42 item visible in the character's hand, and how to give a custom (loose-PNG / invisible) world object real collision. Read before touching StaticModel, primaryAnimMask, Bip01_Prop1 attachments, IsoThumpable or setBlockAllTheSquare. Includes the engine code facts (decompiled 42.23), the vanilla Lua to copy, other mods that do it, and what is still unverified in game.
---

# Held-item models and collision (B42.23)

Both problems cost DeadQuota several test rounds because the symptom ("nothing in hand", "walks through the crate") has no log line. Everything below is from the decompiled `projectzomboid.jar` (vineflower, one class at a time, see `pz-modding-b42`), vanilla Lua, or other people's mods. Items marked **(unverified)** have not been seen working in game yet.

## 1. A model in the hand

**Fact (engine):** `ModelManager.addEquippedModelInstance` draws a held item's `StaticModel` only if (a) it is a `HandWeapon`, or (b) the item has an `ItemReplacement` for that hand whose `maskVariableValue` is set and the item has a StaticModel (`addMaskingModel`), or (c) a timed action overrides hand models. A plain `ItemType = base:normal` item with just `StaticModel = X` draws **nothing** in hand. The replacement is built from the item script keys:
- `primaryAnimMask` / `secondaryAnimMask` -> `maskVariableValue` (an animation variable value that poses the arm). `primaryAnimMaskAttachment` / `secondaryAnimMaskAttachment` pick another bone (default `Bip01_Prop1` / `Bip01_Prop2`).
- `ReplaceInPrimaryHand = <ClothingItem> <maskValue>` is the older route for bags (clothing models `Bag_*_RHand`); not needed for static models.

**Recipe (guide "How to make items visible in hand", Steam id 3662153517; Spiffo mod 3662138083):**
```
item MyThing {
    ItemType = base:normal, ...
    primaryAnimMask = HoldingTorchRight,
    secondaryAnimMask = HoldingTorchLeft,
    StaticModel = MyThing_Hand,
    WorldStaticModel = MyThing_World,
}
model MyThing_Hand {            // same mesh/texture/scale as the world model, WITHOUT its "attachment world"
    mesh = WorldItems/MyThing, texture = WorldItems/MyThing, scale = 0.075,
    attachment Bip01_Prop1 { offset = -0.02 -0.06 -0.08, rotate = 60.0 180.0 0.0, scale = 1.0, }
    attachment Bip01_Prop2 { offset =  0.02 -0.06 -0.08, rotate = 60.0 180.0 0.0, scale = 1.0, }   // mirror the first offset value
}
```
- Keep the attachment `scale = 1.0`; the model-level `scale` is the world scale. Offset is not multiplied by the model scale.
- Tune offset (first value = lateral) then rotate then offset again, one value per run; use a new game without zombies. The in-game Attachment Editor (debug mode) edits it live.
- DeadQuota: `build.py` writes `HAND` (the two attachments above as the seed values) and the two mask keys for every item whose `models_txt` has `_Hand`. **(unverified: the seed offsets are for a small plush, expect to tune a case / the rig.)**

## 2. Collision for an object whose sprite has no tile flags

**Fact (engine):** loose-PNG sprites (`IsoObject.new(square, "media/textures/x.png", name)`) carry no tile properties, so the object does not block. Options:
1. **Invisible `IsoThumpable` with `setBlockAllTheSquare(true)`** (what DeadQuota does, `D.block` in `server/DQ_QuotaServer.lua`). `IsoThumpable.TestCollide` returns true for anything entering the square from another square (`blockAllTheSquare`, independent of `canPassThrough`); `isoPlayer.isNoClip()` bypasses it. Vanilla recipes to copy exactly: `media/lua/server/Camping/camping_tent.lua` (`IsoThumpable.new(getCell(), grid, sprite, false, {})`, `setBlockAllTheSquare(true)`, `grid:AddSpecialObject(t)`, `t:transmitCompleteItemToClients()`) and `Map/MapObjects/MOLampOnPillar.lua` (adds `setCanPassThrough(false)`, `setCanBarricade(false)`). Keep `setIsThumpable(false)` so zombies do not attack it; note the pathfinder (`IsoGridSquare` ~line 3986) treats only *thumpable* block-all objects as path obstacles, so zombies may walk into a non-thumpable blocker.
2. **Flagged runtime sprites** (Niach/zomboid-mcp PR #12 "ZOM-14"): invisible `IsoObject`s whose sprites are registered on both sides under **fixed ids** (`IsoObject.save` stores only the sprite id), with `IsoFlagType.solid` / `solidtrans` / `WallN` / `WallW` set, added with `transmitAddObjectToSquare` (`AddTileObject` -> `RecalcAllWithNeighbours` + `PolygonalMap2.squareChanged`). Movement is client-authoritative. That PR lists live verification as "to do" too.
3. Setting `IsoFlagType.solid` on a loose sprite's `getProperties()` (DeadQuota's first attempt, `shared/DQ_Collision.lua`): no collision was observed in game (the tester may also have been in NoClip, so the cause is unconfirmed). It stays in the mod as a harmless extra.

**Facts to remember**
- The blocker needs `modData` / name to be found again: DeadQuota keys it as `dqBlock=<tag>` and removes it with the prop (`D.unblock`). Do not reuse `dqTag` (container lookup would find the blocker).
- Client side: `IsoObject:getName()` is synced, the loose sprite's name is NOT reliable (`getSprite():getName()` was nil/odd on a remote client). Identify props by object name (`DQ_SiteCore1`, `DQ_Pod`, ...).
- Admin flags that silently break testing: NoClip (no collision), Ghost mode / Invisible (`player:getEmitter():playSound` returns 0). The F10 panel shows them and has "Admin flags OFF".
- Log lines: server `block|<tag> x,y special=<n>`, `block.fail|<tag> <error>`; client `localblock.add|x,y`, `localblock.fail`. `IsoGridSquare.isBlockedTo` is NOT a valid test of a block-all thumpable (it returned false while the blocker existed).
- **Movement is checked on the client** (`IsoGridSquare.testCollideSpecialObjects` -> `specialObjects` of the destination square -> `IsoThumpable.TestCollide`). A blocker created on the server and sent over the network did not stop the player in the DeadQuota test, so `client/DQ_LocalBlock.lua` adds a local-only blocker (never transmitted) next to every solid prop name it sees. **(unverified in game)**

## Checklist when something "does nothing"
1. Item in hand not drawn -> are `primaryAnimMask`/`secondaryAnimMask` on the item and an attachment for `Bip01_Prop1` on the `_Hand` model? Is `StaticModel` the hand model (not the world one)?
2. Walks through a prop -> NoClip/ghost? `block|...` line present? Does the engine report `blockedFromEast=true`? Is the blocker on the same square as the sprite?
3. Prop glow / detection fails on the client -> match by object name, not sprite name.

## Sources
- Steam guide "How to make items visible in hand" (Tchernobill): https://steamcommunity.com/sharedfiles/filedetails/?id=3662153517
- PZwiki `ReplaceInPrimaryHand`: https://pzwiki.net/wiki/ReplaceInPrimaryHand ; `propN`: https://pzwiki.net/wiki/PropN
- gotmayonase/pz-modding-guide, `visual-assets.md` (model script blocks, Attachment Editor, 0.01 FBX scale)
- Niach/zomboid-mcp PR #12 (collision blockers research): https://github.com/Niach/zomboid-mcp/pull/12
- Vanilla: `media/lua/server/Camping/camping_tent.lua`, `Map/MapObjects/MOLampOnPillar.lua`, `BuildingObjects/ISBuildUtil.lua` (`buildUtil.setInfo`)
- Decompiled: `zombie/core/skinnedmodel/ModelManager.addEquippedModelInstance`, `zombie/scripting/objects/Item` (primaryAnimMask), `zombie/iso/objects/IsoThumpable.TestCollide`
- Mods using `ReplaceInPrimaryHand` for held cases: Leans-ProjectZomboid/factions_weapons (`Bag_FlightCase_RHand holdingbagright`), PZ-HorseTeam/HorseMod (saddle), Hydrocraft
