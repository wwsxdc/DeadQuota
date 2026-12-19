if not isServer() then return end
require "DQ_OutbreakServer"
local D=DQ

-- World props of the two outbreak sites: biomass core (burned core after the thermite), biomass patches around it
-- (more of them on higher heat) and the thermite rig while it runs. Props only exist on loaded squares, so this is
-- re-checked every minute for sites that have a player within 80 tiles.
local function find(q,tag)
    local list=q:getObjects()
    for i=0,list:size()-1 do
        local o=list:get(i)
        if o:getModData().dqTag==tag then return o end
    end
end

local function put(a,tag,sprite,solid)
    local q=D.square(a)
    if not q then return end
    if find(q,tag) then if solid then D.block(q,tag) end return true end
    local o=IsoObject.new(q,sprite,tag)
    o:getModData().dqTag=tag
    q:AddTileObject(o)
    o:transmitCompleteItemToClients()
    if solid then D.block(q,tag) end
    return true
end

local function remove(a,tag)
    local q=D.square(a)
    if q then D.unblock(q,tag) end
    local o=q and find(q,tag)
    if o then pcall(function() q:transmitRemoveItemFromSquare(o) q:RemoveTileObject(o) end) end
end

local function patchSpot(b,i,n)
    local ang=(i/n)*math.pi*2
    local r=2+(i%2)
    return {x=b.x+math.floor(math.cos(ang)*r+0.5),y=b.y+math.floor(math.sin(ang)*r+0.5),z=0}
end

function D.siteProps(s)
    local S=D.Config.sprites
    for j,b in ipairs(s.sites) do
        local near=false
        D.players(function(p) if D.near(p,b,80) then near=true end end)
        if near then
            local c={x=b.x,y=b.y,z=0}
            local n=({4,8,12})[b.heat or 1] or 4
            if b.burnt then
                remove(c,"DQ_SiteCore"..j)
                put(c,"DQ_SiteBurned"..j,S.coreBurned)
                for i=1,12 do remove(patchSpot(b,i,12),"DQ_SitePatch"..j.."_"..i) end
            else
                put(c,"DQ_SiteCore"..j,S.core,true)
                for i=1,n do put(patchSpot(b,i,n),"DQ_SitePatch"..j.."_"..i,S.patch) end
            end
            local rigAt={x=b.x+1,y=b.y,z=0}
            if s.rig==j then put(rigAt,"DQ_SiteRig"..j,S.rig,true) else remove(rigAt,"DQ_SiteRig"..j) end
        end
    end
end

Events.EveryOneMinute.Add(D.guard("sites",function()
    local s=D.state()
    if s.fob.initialized and s.sites then D.siteProps(s) end
end))
return D
