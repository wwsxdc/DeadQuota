require "DQ_Config"
local D=DQ

-- Loose-PNG sprites have no tile properties, so nothing blocks movement. Give the big props the same "solid" flag that
-- crates and furniture get from the tile definitions. Must run on the server (square flags) and on every client
-- (its own copy of the sprite), before objects are created or loaded from the save.
local SOLID={"terminal","pod","rig","night","core"}   -- burned core and the biomass patch stay walkable

function D.setupCollision()
    local done={}
    for _,key in ipairs(SOLID) do
        local name=D.Config.sprites[key]
        local ok,err=pcall(function()
            local spr=IsoSpriteManager.instance:getSprite(name)
            local props=spr:getProperties()
            props:set(IsoFlagType.solid)
            props:CreateKeySet()
        end)
        done[#done+1]=key..(ok and "=ok" or ("=FAIL "..tostring(err)))
    end
    if D.log then D.log("collision",table.concat(done," ")) else print("[DeadQuota] collision "..table.concat(done," ")) end
end

D.setupCollision()
for _,ev in ipairs({"OnGameBoot","OnInitWorld","OnGameStart","OnServerStarted"}) do
    if Events[ev] then Events[ev].Add(D.setupCollision) end
end
return D
