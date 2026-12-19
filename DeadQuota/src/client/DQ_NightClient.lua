require "DQ_NetClient"
require "DQ_World"
require "pz_adapter/DQ_ClientExecutor"
require "NPCs/DQ_Professions"
local D=DQ
local beat=0
local function scene(id,extra) if D.scn and D.Audio.enabled and getPlayer() then return D.scn.play(id,extra) end end
local function alert(msg,snd) D.handlers.BroadcastAlert({text=msg,sound=snd}) end
local function adjust(k,amount,limit)
    local stats=getPlayer():getStats()
    local v=stats:get(k)
    if amount>0 and v>=limit then return end
    stats:set(k,math.max(0,math.min(limit,v+amount)))
end
D.handlers.Exposure=function(a)
    local p=getPlayer()
    if not p or p:isDead() then return end
    if a.kind=="wall" then p:getBodyDamage():ReduceGeneralHealth(1.7)
    elseif a.kind=="crash" then
        adjust(CharacterStat.FATIGUE,0.28,1) adjust(CharacterStat.FOOD_SICKNESS,22,100)
        alert("Действие стимулятора закончилось")
    elseif a.kind=="stress" then
        local scout=D.role(p)=="scout"
        adjust(CharacterStat.PANIC,scout and 2 or 4,scout and 50 or 100)
        D.heartUntil=D.sec()+5   -- DQ_Atmosphere keeps the heartbeat loop running while this is in the future
    elseif a.kind=="spores" then
        adjust(CharacterStat.FOOD_SICKNESS,a.medic and 3 or 14,100)
        adjust(CharacterStat.ENDURANCE,a.medic and -0.035 or -0.16,1)
        alert("Попадание спор")
        if not a.medic then D.cough=D.sec()+5 end
    end
end
-- Panic from a scream lasts ~14 s: the stat decays on its own within moments, so it is held at a fading floor
local panicUntil,PANIC_SECONDS=0,14
Events.OnTick.Add(D.guard("DQ_NightClient.panic",function()
    local t=D.sec()
    if t>=panicUntil then return end
    local p=getPlayer()
    if not p or p:isDead() then panicUntil=0 return end
    local floor=35+65*((panicUntil-t)/PANIC_SECONDS)
    local st=p:getStats()
    if st:get(CharacterStat.PANIC)<floor then st:set(CharacterStat.PANIC,floor) end
end))
D.handlers.ScreamerShock=function()
    adjust(CharacterStat.PANIC,100,100) adjust(CharacterStat.ENDURANCE,-0.27,1)
    panicUntil=D.sec()+PANIC_SECONDS
    scene("shock")
end
D.handlers.Frenzy=function(a) a.untilTime=D.sec()+18 D.frenzy=a end
D.handlers.SterilizationPhase=function(a)
    if a.phase==5 then D.flash=D.sec()+3 scene("sterilization")
    else alert("Фаза "..a.phase) D.radioReset("phase"..a.phase) D.alertSound("DQ_Static","phase"..a.phase) end
end
D.handlers.OutbreakEvent=function(a)
    local site=D.Config.sites[a.id]
    if a.mode=="burn" then
        alert("Очаг "..a.id.." уничтожен. Начислено 500")
        if D.thermiteRun then D.scn.stopRun(D.thermiteRun) D.thermiteRun=nil end
        scene("outbreak_cleared",{at=site})
    else
        alert("Удерживайте очаг "..a.id.." в радиусе 10 клеток")
        D.thermiteRun=scene("thermite_run",{at=site})
    end
end
D.handlers.NightSurge=function(a)
    if a.mode=="night" then
        alert("Ночной режим. Контейнеры до 06:00")
        scene("night_start")
        if getGameTime():getNightsSurvived()<=0 then D.scn.after(ZombRand(25,31),"phantom_rush") end
    elseif a.mode=="start" then D.radioReset("surge") D.alertSound("DQ_Static","surge")      -- sound only, once per surge
    else D.radioStop() D.radioReset("surge") end
end
local sped={}
local burned={}
local throttle={}
Events.OnZombieUpdate.Add(D.guard("runner",D.prof.wrap("client.zombieUpdate",function(z)
    local s=D.client
    if not s.ready or z:isDead() or z:isCrawling() then return end
    local id=z:getOnlineID()
    if id<0 then return end
    local t=D.sec()
    if (throttle[id] or 0)>t then return end
    throttle[id]=t+0.6
    local sig=D.signals and D.signals[id]
    if sig then
        if sig.state=="charging" then z:setUseless(true) sig.frozen=true
        elseif sig.frozen then z:setUseless(false) sig.frozen=false end
        return
    end
    if z:isOnFire() and (s.fire or 0)>0 then
        burned[id]=burned[id] or t+({5,8,12})[s.fire]
    else burned[id]=nil end
    local run=(D.frenzy and D.frenzy.untilTime>t and D.dist(D.pos(z),D.frenzy)<=28) or D.runner(id,s) or (burned[id] or 0)>t
    if run and not s.failed and not s.won then
        if not sped[id] then sped[id]=z:getSpeedType() z:doZombieSpeed(1) end
    elseif sped[id] then z:doZombieSpeed(sped[id]) sped[id]=nil end
end)))
local function climate(index,val)
    local f=getClimateManager():getClimateFloat(index)
    f:setEnableModded(val~=nil)
    if val then f:setModdedValue(val) f:setModdedInterpolate(1) end
end
local function weather(p,s)
    local burn,heat,dists={}, {}, {}
    local here=D.pos(p)
    for j,b in ipairs(D.Config.sites) do
        burn[j]=s["burn"..j] heat[j]=s["heat"..j] dists[j]=D.dist(here,b)
    end
    local v=p:getVehicle()
    local on=D.World.enabled
    local w=D.cb().query("weather",{hour=D.hour(),now_h=D.now(),phase=s.phase or 1,burn=burn,heat=heat,dists=dists,
        lit=p:getTorchStrength()>0 or (v~=nil and v:getHeadlightsOn() and true or false),scout=D.role(p)=="scout",
        desat=on and D.World.desaturation or false,cloud=on and D.World.cloud or false})
    local C=ClimateManager
    climate(C.FLOAT_FOG_INTENSITY,w.fog)
    climate(C.FLOAT_DESATURATION,w.desat or nil)
    climate(C.FLOAT_CLOUD_INTENSITY,w.cloud or nil)
    climate(C.FLOAT_TEMPERATURE,w.temp)
    climate(C.FLOAT_PRECIPITATION_INTENSITY,w.precip or nil)
    climate(C.FLOAT_VIEW_DISTANCE,w.view or nil)
    climate(C.FLOAT_AMBIENT,w.ambient or nil)
end
local lamp,car
local function restore()
    if lamp then lamp:setActivated(true) lamp=nil end
    if car then car:setHeadlightsOn(true) car=nil end
end
local nextEffect=0 local nextWeather=0 local nextRadio=0
Events.OnTick.Add(D.guard("atmosphere",function()
    local t=D.sec()
    if t<nextEffect then return end
    nextEffect=t+0.18
    local p=getPlayer() local s=D.client
    if not p or not s.ready or p:isDead() or s.failed or s.won then restore() return end
    if lamp or car then restore()
    elseif s.surge and ZombRand(4)==0 then
        local i=p:getPrimaryHandItem()
        if not i or i:getLightStrength()<=0 then i=p:getSecondaryHandItem() end
        if i and i:getLightStrength()>0 and i:isActivated() then lamp=i i:setActivated(false) end
        local v=p:getVehicle()
        if v and v:getDriver()==p and v:getHeadlightsOn() then car=v v:setHeadlightsOn(false) end
    end
    if t>=nextWeather then nextWeather=t+1 weather(p,s) end
end))
Events.OnDisconnect.Add(restore)
Events.EveryTenMinutes.Add(function()
    for id,t in pairs(throttle) do if t<D.sec()-30 then throttle[id]=nil sped[id]=nil burned[id]=nil end end
end)
