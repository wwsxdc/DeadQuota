if not isServer() then return end
require "DQ_ScreamerServer"
local D=DQ
local keys={"vehicle","fire","firearm","camp"}
local labels={vehicle="Панцирь",fire="Влажный",firearm="Охота",camp="Осада"}
local limits={vehicle=40,fire=50,firearm=60,camp=2}

function D.adapt()
    local a=ModData.getOrCreate("DeadQuota_Adapt")
    if not a.scores then
        a.scores={vehicle=0,fire=0,firearm=0,camp=0}
        a.activeMutations={}
        a.lastBroadcastCycle=0
    end
    return a
end

local function enabled(k) return D.adapt().activeMutations[k] end

function D.scan(s)
    local a=D.adapt()
    local options={}
    local log=""
    for _,k in ipairs(keys) do
        local v=a.scores[k]
        log=log..k.."="..v.." "
        if v>limits[k] or (k=="camp" and v==2) then table.insert(options,k) end
        a.scores[k]=v/2
    end
    table.sort(options,function(x,y)
        local diff=a.scores[x]/limits[x]-a.scores[y]/limits[y]
        if diff==0 then return x<y end
        return diff>0
    end)
    a.activeMutations={}
    local names={}
    for j=1,math.min(2,#options) do
        local k=options[j]
        a.activeMutations[k]=true
        table.insert(names,labels[k])
    end
    s.mutations=#names==0 and "нет" or table.concat(names,", ")
    a.lastBroadcastCycle=s.cycle
    s.scanPending=false
    D.log("scan",log.."active="..table.concat(options,",",1,math.min(2,#options)))
    D.alert("Биоскан / "..s.mutations,nil,nil,"scan")
    D.sync()
end

local function live()
    local s=D.state()
    return s.fob.initialized and not s.won
end

local function loud(p,w)
    if not w or not instanceof(w,"HandWeapon") or not w:isRanged() or w:getSoundRadius()<=0 then return false end
    local m=p:getInventory()
    return not m:containsTypeRecurse("DeadQuota.Suppressor")
end

Events.OnWeaponHitCharacter.Add(D.guard("DQ_AdaptServer.OnWeaponHitCharacter",function(p,z,w)
    if live() and instanceof(z,"IsoZombie") and instanceof(p,"IsoPlayer") then
        z:getModData().dqLastHit=loud(p,w) and "firearm" or nil
    end
end))

local function vehicle(z)
    if not z:isKnockedDown() then return end
    local v=z:getNearVehicle()
    if v and math.abs(v:getCurrentSpeedKmHour())>10 and D.near(v,D.pos(z),4) then return v end
end

local function damage(v,part)
    local p=v:getPartById(part)
    if not p then return end
    p:setCondition(math.max(0,p:getCondition()-ZombRand(15,26)))
    v:transmitPartCondition(p)
end
local tires={"TireFrontLeft","TireFrontRight","TireRearLeft","TireRearRight"}

local function collision(md,v)
    if md.dqArmor and v and not md.dqHit then
        md.dqHit=true
        damage(v,"EngineDoor")
        damage(v,tires[ZombRand(4)+1])
        D.log("armor.hit","vehicle")
    end
end

Events.OnZombieDead.Add(D.guard("DQ_AdaptServer.OnZombieDead",function(z)
    if not live() then return end
    local a=D.adapt().scores
    local md=z:getModData()
    if z:isOnFire() then a.fire=a.fire+1 end
    if md.dqLastHit=="firearm" then a.firearm=a.firearm+1 end
    local v=vehicle(z)
    if v then a.vehicle=a.vehicle+1.5 collision(md,v) end
end))

local function init(z,md,currentCycle)
    if md.dqCycle==currentCycle then return end
    md.dqCycle=currentCycle
    md.dqArmor=enabled("vehicle") and ZombRand(100)<15
    md.dqWet=enabled("fire") and ZombRand(100)<35
    md.dqHit=false
    md.dqBurn=nil
    if md.dqArmor then z:setHealth(3) end
end
local burning={}
local siege={}

local function updateMutation(z)
    local s=D.state()
    if not s.fob.initialized or s.won or s.scanPending then return end
    local md=z:getModData()
    init(z,md,s.cycle)
    if md.dqWet and not md.dqBurn and z:isOnFire() then
        md.dqBurn=true burning[z]=D.sec()+2
    end
    if md.dqArmor and not md.dqHit then collision(md,vehicle(z)) end
end
D.updateMutation=D.guard("DQ_AdaptServer.OnZombieUpdate",updateMutation)
Events.OnZombieUpdate.Add(D.updateMutation)
local lureAfter=0

Events.OnPlayerAttackFinished.Add(D.guard("DQ_AdaptServer.OnPlayerAttackFinished",function(p,w)
    if not live() or not enabled("firearm") or not loud(p,w) then return end
    local a=D.pos(p)
    addSound(p,a.x,a.y,a.z,math.floor(w:getSoundRadius()*1.6),100)
    if D.sec()>=lureAfter then
        lureAfter=D.sec()+180
        D.lure(a,ZombRand(4,7))
        D.log("firearm.lure",p:getOnlineID())
    end
end))

local function attack(s)
    D.refresh()
    local count=0
    for j=1,ZombRand(6,9) do
        if getCell():getZombieList():size()>=90 then D.lure(s.fob,8) break end
        for attempt=1,8 do
            local pos=D.point(s.fob,44,46)
            local z=D.spawn(pos,s.fob,false)
            if z then
                z:pathToLocation(s.fob.x,s.fob.y,0)
                siege[z]=D.sec()
                count=count+1
                break
            end
        end
    end
    D.log("siege",count)
end

function D.adaptTick(s,t)
    if s.camped then
        local any=false
        D.players(function(p)
            any=true
            if not D.near(p,s.fob,40) then s.camped=false end
        end)
        if not any then s.camped=false end
    end
    for z,endTime in pairs(burning) do
        if t>=endTime then
            burning[z]=nil z:getModData().dqBurn=nil
            if z:getSquare() and not z:isDead() and z:isOnFire() and enabled("fire") then z:StopBurning() end
        end
    end
    for z,when in pairs(siege) do
        if z:isDead() or not z:getSquare() or not D.night(D.hour()) then siege[z]=nil
        elseif t>=when then
            siege[z]=t+2
            local o=z:getThumpTarget()
            if o and instanceof(o,"IsoThumpable") and D.near(z,D.pos(o),2) then
                o:setHealth(math.max(1,o:getHealth()-5))
            end
        end
    end
end

function D.adaptStep(s,h)
    if D.night(h) and not s.tracking then
        s.tracking=true s.camped=h>=21 and h<21.05 s.attacked=false
    end
    if h>=23 and not s.attacked and enabled("camp") then s.attacked=true attack(s) end
    if not D.night(h) and s.tracking then
        if s.camped then local a=D.adapt().scores a.camp=a.camp+1 end
        s.camped=false s.tracking=false
    end
    if s.scanPending and h>=6 and h<7 then D.scan(s) end
end

Events.EveryHours.Add(D.guard("DQ_AdaptServer.EveryHours",function()
    if live() and enabled("fire") and ZombRand(100)<8 then
        local cm=getClimateManager()
        if not cm:getWeatherPeriod():isRunning() then
            cm:triggerCustomWeather(0.5,true)
            D.log("weather","wet")
        end
    end
end))
