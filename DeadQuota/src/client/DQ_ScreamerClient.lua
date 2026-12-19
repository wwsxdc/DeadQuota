require "DQ_NetClient"
require "DQ_World"
local D=DQ
local entries={}
D.signals=entries
local sounds={idle="DQ_ScreamerIdle",charging="DQ_ScreamerCharge",scream="DQ_ScreamerRoar"}

local function clear(e)
    if e.frozen and e.z then e.z:setUseless(false) end
    if e.light then getCell():removeLamppost(e.light) e.light=nil end
    if e.handle and e.emitter then e.emitter:stopSound(e.handle) e.handle=nil end
end

local function remove(id)
    if entries[id] then clear(entries[id]) entries[id]=nil D.log("light.remove",id) end
end

local function reset() for id in pairs(entries) do remove(id) end end
D.handlers.ScreamerRemove=function(a) remove(a.id) end
D.handlers.ScreamerUpdate=function(a)
    if not getPlayer() or getPlayer():isDead() then return end
    local e=entries[a.id] or {}
    entries[a.id]=e
    e.pos=a e.state=a.state e.last=D.sec()
end

Events.OnZombieUpdate.Add(D.guard("DQ_ScreamerClient.OnZombieUpdate",function(z)
    local e=entries[z:getOnlineID()]
    if e then
        e.z=z
    end
end))
local ticks=0

Events.OnTick.Add(D.guard("DQ_ScreamerClient.OnTick",function()
    ticks=ticks+1
    if ticks<12 then return end
    ticks=0
    for id,e in pairs(entries) do
        local z=e.z
        if not z and D.sec()-e.last<=1 then
            -- Wait for the next local zombie update before creating light.
        elseif not z or z:isDead() or not z:getSquare() or z:getOnlineID()~=id or D.sec()-e.last>3 then remove(id)
        else
            local a=D.pos(z)
            if e.light and D.sec()>=e.endFlash then getCell():removeLamppost(e.light) e.light=nil end
            if e.state=="scream" and e.played~=e.state and not e.light then
                e.light=IsoLightSource.new(a.x,a.y,a.z,1,0.64,0.42,6)
                e.endFlash=D.sec()+0.3 getCell():addLamppost(e.light)
            end
            if e.state=="idle" and e.played=="idle" and (e.nextCall or 0)<=D.sec() then
                e.nextCall=D.sec()+ZombRand(7,10) if D.Audio.enabled then e.handle=e.emitter:playSound(sounds.idle) end
            end
            if e.played~=e.state then
                if e.played=="charging" and e.handle then e.emitter:stopSound(e.handle) end
                e.played=e.state e.nextCall=D.sec()+ZombRand(7,10)
                e.emitter=z:getEmitter()
                e.handle=nil
                if sounds[e.state] and D.Audio.enabled then e.handle=e.emitter:playSound(sounds[e.state]) end
                D.log("light."..e.state,id)
            end
        end
    end
end))

Events.OnZombieDead.Add(D.guard("DQ_ScreamerClient.OnZombieDead",function(z)
    local id=z:getOnlineID()
    if entries[id] then remove(id) D.request("ScreamerDead",{id=id}) end
end))

Events.OnDisconnect.Add(reset)
Events.OnGameStart.Add(reset)

Events.OnPlayerDeath.Add(reset)

-- Dim crimson glow on every zombie in the DQ_Screamer outfit (visible at night, reads from behind as well).
local aura={}
local seen=setmetatable({},{__mode="k"})
-- A zombie counts as a screamer when its outfit is DQ_Screamer or it wears ScreamerBack. The outfit may be applied a few
-- updates after spawn, so a negative answer is only final after 60 checks.
Events.OnZombieUpdate.Add(D.guard("DQ_ScreamerClient.aura",function(z)
    local s=seen[z]
    if s==true then
        if not aura[z] then aura[z]={} end
        return
    end
    local id=z:getOnlineID()
    if s and s>=600 and not entries[id] then return end
    local found=false
    pcall(function()
        -- the server tells nearby clients about every screamer (ScreamerUpdate): the reliable signal; outfit / inventory are not
        -- always visible on a remote client of a dedicated server
        if id>=0 and entries[id] then found=true
        elseif z:getOutfitName()=="DQ_Screamer" then found=true
        else found=z:getInventory():containsTypeRecurse("ScreamerBack") end
    end)
    if found then seen[z]=true aura[z]={} D.log("aura.on","zombie "..tostring(z:getOnlineID()))
    else seen[z]=(s or 0)+1 end
end))
local at=0
Events.OnTick.Add(D.guard("DQ_ScreamerClient.auraTick",function()
    at=at+1
    if at<15 then return end
    at=0
    local p=getPlayer()
    for z,a in pairs(aura) do
        if not z:getSquare() or z:isDead() or (p and D.dist(D.pos(p),D.pos(z))>40) then
            if a.light then getCell():removeLamppost(a.light) end
            aura[z]=nil
        else
            local pos=D.pos(z)
            if not a.pos or D.dist(a.pos,pos)>0 then
                if a.light then getCell():removeLamppost(a.light) end
                a.light=IsoLightSource.new(pos.x,pos.y,pos.z,0.75,0.05,0.03,3)
                getCell():addLamppost(a.light)
                a.pos=pos
            end
        end
    end
end))
Events.OnGameStart.Add(function() for z,a in pairs(aura) do if a.light then pcall(function() getCell():removeLamppost(a.light) end) end end aura={} end)
