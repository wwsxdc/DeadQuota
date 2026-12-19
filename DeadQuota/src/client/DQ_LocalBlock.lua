if isServer() then return end
require "DQ_NetClient"
require "DQ_Collision"
local D=DQ
local seen=setmetatable({},{__mode="k"})
local keys={DQ_Terminal="terminal",DQ_DbgTerminal="terminal",DQ_Pod="pod",DQ_DbgPod="pod",
    DQ_DbgCore="core",DQ_DbgCoreB="coreBurned",DQ_DbgNight="night",DQ_DbgRig="rig",DQ_Drop="night",DQ_Night="night"}
local prefixes={DQ_SiteCore="core",DQ_SiteBurned="coreBurned",DQ_SiteRig="rig",DQ_POI_="pod"}
local function refresh(o)
    if seen[o] then return end
    local name=o:getName()
    if not name or string.sub(name,1,3)~="DQ_" then return end
    local key=keys[name]
    if not key then
        for prefix,k in pairs(prefixes) do if string.sub(name,1,#prefix)==prefix then key=k break end end
    end
    if not key then return end
    -- Loose textures may have different numeric sprite IDs on each peer.
    local expected=D.Config.sprites[key]
    local sprite=o:getSprite()
    if not sprite or sprite:getName()~=expected then o:setSpriteFromName(expected) end
    local q=o:getSquare()
    if not q then return end
    if instanceof(o,"IsoThumpable") then D.harden(o) end
    D.recalc(q)
    seen[o]=true
end
local function loaded(q)
    D.each(q:getObjects(),refresh)
end
if Events.OnObjectAdded then Events.OnObjectAdded.Add(D.guard("prop.add",refresh)) end
if Events.LoadGridsquare then Events.LoadGridsquare.Add(D.guard("prop.load",loaded)) end
-- Receiving a special object in an already loaded chunk can bypass the load event.
local last=0
Events.OnTick.Add(D.guard("prop.near",function()
    local p=getPlayer()
    if not p or D.sec()<last then return end
    last=D.sec()+0.75
    local a=D.pos(p)
    for x=a.x-5,a.x+5 do for y=a.y-5,a.y+5 do
        local q=getCell():getGridSquare(x,y,a.z)
        if q then loaded(q) end
    end end
end))
return D
