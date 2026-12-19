require "DQ_Config"
local D=DQ

local SOLID={"terminal","pod","rig","night","core","coreBurned"}
D.solidSprites={}
for _,k in ipairs(SOLID) do D.solidSprites[D.Config.sprites[k]]=true end
function D.harden(o)
    o:setBlockAllTheSquare(true)
    o:setCanPassThrough(false)
    o:setIsThumpable(false)
    o:setIsHoppable(false)
    o:setCanBarricade(false)
    o:setIsDismantable(false)
end
function D.recalc(q)
    q:RecalcProperties()
    q:RecalcAllWithNeighbours(true)
end
function D.newProp(q,sprite,tag)
    local o
    if D.solidSprites[sprite] then
        o=IsoThumpable.new(getCell(),q,sprite,false,nil)
        o:setName(tag)
        D.harden(o)
    else o=IsoObject.new(q,sprite,tag) end
    o:getModData().dqTag=tag
    return o
end
function D.publishProp(q,o)
    if instanceof(o,"IsoThumpable") then q:AddSpecialObject(o) else q:AddTileObject(o) end
    o:transmitCompleteItemToClients()
    D.recalc(q)
end

function D.setupCollision()
    local done={}
    for _,key in ipairs(SOLID) do
        local name=D.Config.sprites[key]
        local ok,err=pcall(function()
            local spr=IsoSpriteManager.instance:getSprite(name)
            local props=spr:getProperties()
            props:set(IsoFlagType.solidtrans)
            props:set("BlocksPlacement","")
            props:CreateKeySet()
        end)
        done[#done+1]=key..(ok and "=ok" or ("=FAIL "..tostring(err)))
    end
    if D.log then D.log("collision",table.concat(done," ")) else print("[DeadQuota] collision "..table.concat(done," ")) end
end

if IsoSpriteManager then D.setupCollision() end
for _,ev in ipairs({"OnLoadedTileDefinitions","OnGameBoot","OnInitWorld","OnGameStart","OnServerStarted"}) do
    if Events[ev] then Events[ev].Add(D.setupCollision) end
end
return D
