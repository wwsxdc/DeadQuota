if isServer() then return end
require "DQ_NetClient"
local D=DQ

-- Collision for DeadQuota props, made on the client itself.
-- Player movement is client-authoritative: the engine asks the destination square's special objects (IsoThumpable.TestCollide,
-- blockAllTheSquare) whether the player may enter. The server also creates invisible blockers (D.block), but a blocker that
-- arrived over the network was not seen to stop the player, so every client adds its own local one next to each solid prop it sees
-- (nothing is transmitted; zombies are server-side and do not care). Identified by the object NAME the server set.
local SOLID={"DQ_Terminal","DQ_Pod","DQ_Night","DQ_Drop","DQ_SiteCore","DQ_SiteRig","DQ_DbgTerminal","DQ_DbgPod","DQ_DbgRig","DQ_DbgNight"}
local EXACT={DQ_DbgCore=true}      -- the burned core (DQ_DbgCoreB / DQ_SiteBurned) and the patches stay walkable
local RADIUS=12

local function solidName(n)
    if not n then return false end
    if EXACT[n] then return true end
    for _,p in ipairs(SOLID) do if string.sub(n,1,#p)==p then return true end end
    return false
end

local function localBlocker(sq)
    local sp=sq:getSpecialObjects()
    for i=0,sp:size()-1 do
        local o=sp:get(i)
        if o:getModData().dqLocalBlock then return o end
    end
end

local function hasSolidProp(sq)
    local objs=sq:getObjects()
    for i=0,objs:size()-1 do
        if solidName(objs:get(i):getName()) then return true end
    end
    return false
end

local added={}
local function scanRaw()
    local p=getPlayer()
    if not p or p:isDead() then return end
    local cell=getCell()
    local px,py,pz=math.floor(p:getX()),math.floor(p:getY()),math.floor(p:getZ())
    for x=px-RADIUS,px+RADIUS do
        for y=py-RADIUS,py+RADIUS do
            local sq=cell:getGridSquare(x,y,pz)
            if sq then
                local solid=hasSolidProp(sq)
                local lb=localBlocker(sq)
                if solid and not lb then
                    local ok,err=pcall(function()
                        local t=IsoThumpable.new(cell,sq,D.Config.sprites.blank,false,{})
                        t:setName("DQ_LocalBlock")
                        t:setCanPassThrough(false) t:setCanBarricade(false)
                        t:setBlockAllTheSquare(true) t:setIsThumpable(false) t:setIsDismantable(false)
                        t:getModData().dqLocalBlock=true
                        sq:AddSpecialObject(t)      -- local only: no transmit
                    end)
                    if ok then
                        local k=x..","..y
                        if not added[k] then added[k]=true D.log("localblock.add",k) end
                    else D.log("localblock.fail",tostring(err)) end
                elseif lb and not solid then
                    pcall(function() sq:RemoveTileObject(lb) end)       -- the prop is gone (claimed crate, morning)
                    D.log("localblock.remove",x..","..y)
                end
            end
        end
    end
end
local scan=D.prof.wrap("client.localBlock",scanRaw)

local ticks=0
Events.OnTick.Add(D.guard("DQ_LocalBlock.OnTick",function()
    ticks=ticks+1
    if ticks<45 then return end      -- about once a second
    ticks=0
    scan()
end))
Events.OnDisconnect.Add(function() added={} end)
return D
