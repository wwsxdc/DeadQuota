require "DQ_NetClient"
local D=DQ
local entries={}
D.signals=entries
local sounds={idle="DQ_ScreamerIdle",charging="DQ_ScreamerCharge",scream="DQ_ScreamerRoar"}

local function clear(e)
    if e.frozen and e.z then e.z:setUseless(false) end
    if e.crest and e.z and e.z:getAttachedItem("Rifle On Back")==e.crest then e.z:setAttachedItem("Rifle On Back",nil) end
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
        if not e.crest and not z:getAttachedItem("Rifle On Back") then
            e.crest=instanceItem("DeadQuota.Crest")
            z:setAttachedItem("Rifle On Back",e.crest)
            z:getHumanVisual():setSkinTextureIndex(0)
            z:resetModelNextFrame()
        end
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
                e.nextCall=D.sec()+ZombRand(7,10) e.handle=e.emitter:playSound(sounds.idle)
            end
            if e.played~=e.state then
                if e.played=="charging" and e.handle then e.emitter:stopSound(e.handle) end
                e.played=e.state e.nextCall=D.sec()+ZombRand(7,10)
                e.emitter=z:getEmitter()
                e.handle=nil
                if sounds[e.state] then e.handle=e.emitter:playSound(sounds[e.state]) end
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
