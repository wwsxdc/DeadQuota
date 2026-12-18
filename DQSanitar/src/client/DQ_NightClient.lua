require "DQ_NetClient"
require "NPCs/DQ_Professions"
local D=DQ
local beat=0
local function sound(n) if getPlayer() then getPlayer():playSound("DQ_"..n) end end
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
        if beat<D.sec() then beat=D.sec()+4 sound("Heart") end
    elseif a.kind=="spores" then
        adjust(CharacterStat.FOOD_SICKNESS,a.medic and 3 or 14,100)
        adjust(CharacterStat.ENDURANCE,a.medic and -0.035 or -0.16,1)
        alert("Попадание спор","DQ_Cough")
        if not a.medic then D.cough=D.sec()+5 end
    end
end
D.handlers.ScreamerShock=function()
    adjust(CharacterStat.PANIC,100,100) adjust(CharacterStat.ENDURANCE,-0.27,1)
    alert("Акустический шок","DQ_Ring")
end
D.handlers.Frenzy=function(a) a.untilTime=D.sec()+18 D.frenzy=a end
D.handlers.SterilizationPhase=function(a)
    if a.phase==5 then D.flash=D.sec()+3 sound("Jet")
    else alert("Фаза "..a.phase,"DQ_Static") end
end
D.handlers.OutbreakEvent=function(a)
    if a.mode=="burn" then alert("Очаг "..a.id.." уничтожен. Начислено 500","DQ_DropPod")
    else alert("Удерживайте очаг "..a.id.." в радиусе 10 клеток","DQ_Siren") end
end
D.handlers.NightSurge=function(a)
    if a.mode=="night" then alert("Ночной режим. Контейнеры до 06:00","DQ_NightSiren")
    elseif a.mode=="start" then alert("Выброс. Выключите свет","DQ_Static")
    else alert("Выброс завершён") end
end
local sped={}
local burned={}
local throttle={}
Events.OnZombieUpdate.Add(D.guard("runner",function(z)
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
end))
local function climate(index,val)
    local f=getClimateManager():getClimateFloat(index)
    f:setEnableModded(val~=nil)
    if val then f:setModdedValue(val) f:setModdedInterpolate(1) end
end
local function weather(p,s)
    local h=D.hour() local n=D.night(h) local phase=s.phase or 1
    local fog=({0,0.12,0.48,0.76})[phase]
    if n then fog=math.max(fog,0.64)
    elseif phase==2 and (h<8 or h>=18) then fog=0.46 end
    for j,b in ipairs(D.Config.sites) do
        if not s["burn"..j] and D.near(p,b,({44,66,430})[s["heat"..j] or 1]) then fog=math.max(fog,0.88) end
    end
    local C=ClimateManager
    climate(C.FLOAT_FOG_INTENSITY,fog)
    climate(C.FLOAT_TEMPERATURE,({13,6,1,-4})[phase]-(n and 5 or 0))
    climate(C.FLOAT_PRECIPITATION_INTENSITY,phase>=2 and math.floor(D.now())%5==1 and 0.18 or nil)
    local dark=n and p:getTorchStrength()<=0 and not (p:getVehicle() and p:getVehicle():getHeadlightsOn())
    climate(C.FLOAT_VIEW_DISTANCE,dark and (D.role(p)=="scout" and 6 or 3) or nil)
    climate(C.FLOAT_AMBIENT,dark and 0.05 or nil)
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
    if D.cough and D.cough>t and ZombRand(12)==0 then sound("Cough") end
    if (s.surge or s.phase==4) and t>=nextRadio then nextRadio=t+(s.surge and 8 or 45) sound("Static") end
    if t>=nextWeather then nextWeather=t+1 weather(p,s) end
end))
Events.OnDisconnect.Add(restore)
Events.EveryTenMinutes.Add(function()
    for id,t in pairs(throttle) do if t<D.sec()-30 then throttle[id]=nil sped[id]=nil burned[id]=nil end end
end)
