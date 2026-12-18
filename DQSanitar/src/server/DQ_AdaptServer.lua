if not isServer() then return end
require "DQ_ScreamerServer"
local D=DQ
local keys={"melee","fire","firearm","blood"}
local function adapt()
    local a=ModData.getOrCreate("DQ_SanitarAdapt")
    if not a.lv then
        a.lv={vehicle=1,melee=0,fire=0,firearm=0,blood=0}
        a.seed=keys[ZombRand(4)+1] a.lv[a.seed]=1
        a.points={vehicle=0,melee=0,fire=0,firearm=0,blood=0}
        a.scan=D.now()+6
    end
    return a
end
D.adapt=adapt
function D.levels() return adapt().lv end
local function add(k,n)
    local a=adapt()
    a.points[k]=a.points[k]+n*(D.state().phase>=2 and 1.25 or 1)
end
function D.scan(s)
    local a=adapt()
    local changed=false
    for k,v in pairs(a.points) do
        for lv=1,3 do
            if v>=D.Config.limits[k][lv] and lv>a.lv[k] then
                a.lv[k]=lv changed=true
                D.alert("Мутация / "..D.labels[k].." "..lv,nil,"DQ_Static","mutation."..k..lv)
            end
        end
        D.log("scan",k.." score="..v.." lv="..a.lv[k])
    end
    a.scan=D.now()+6
    if changed then D.sync() end
end
function D.weaken()
    local a=adapt() local k=keys[1]
    for _,v in ipairs(keys) do if a.lv[v]>a.lv[k] then k=v end end
    a.lv[k]=math.max(0,a.lv[k]-ZombRand(1,3))
    a.points[k]=D.Config.limits[k][a.lv[k]] or 0
    D.log("weaken",k.." "..a.lv[k])
end
local hits={} local stalls={} local cooldown=0
local function live()
    local s=D.state()
    return s.fob.initialized and not s.failed and not s.won
end
local function gun(p,w)
    return w and instanceof(w,"HandWeapon") and w:isRanged() and w:getSoundRadius()>0 and not p:getInventory():containsTypeRecurse("DeadQuota.Suppressor")
end
local function shot(p)
    local pos=D.pos(p)
    local s=D.state() s.sound=pos
    local r=({80,110,140})[D.levels().firearm]
    if r and D.sec()>=cooldown then
        cooldown=D.sec()+90 addSound(p,pos.x,pos.y,pos.z,r,100) D.lure(pos,10)
        D.send(nil,"BroadcastAlert",{text="Перекличка",sound="DQ_ScreamerRoar",code="echo"})
    end
end
Events.OnPlayerAttackFinished.Add(D.guard("gun",function(p,w)
    if live() and gun(p,w) then shot(p) end
end))
Events.OnWeaponHitCharacter.Add(D.guard("hit",function(p,z,w)
    if live() and instanceof(z,"IsoZombie") and instanceof(p,"IsoPlayer") then
        local loud=gun(p,w)
        if loud then shot(p) end
        hits[z:getOnlineID()]={at=D.sec(),type=loud and "firearm" or (w and not w:isRanged() and "melee" or nil)}
    end
end))
local function mask(p)
    local worn=p:getWornItems()
    for j=0,worn:size()-1 do
        if string.find(string.lower(worn:getItemByIndex(j):getFullType()),"gasmask",1,true) then return true end
    end
end
local contact={}
local function impact(z)
    local id=z:getOnlineID()
    if not z:isKnockedDown() or (contact[id] or 0)>D.sec() then return false end
    local v=z:getNearVehicle()
    if not v or math.abs(v:getCurrentSpeedKmHour())<=15 or not D.near(v,D.pos(z),4) then return false end
    contact[id]=D.sec()+5
    add("vehicle",1)
    local chance=({15,25,35})[D.levels().vehicle]
    if D.role(v:getDriver())=="driver" then chance=chance*0.35 end
    if ZombRand(10000)<chance*100 and v:isEngineRunning() then
        stalls[v]=D.sec()+ZombRand(3,6) v:shutOff() D.log("stall",v:getId())
    end
    return true
end
Events.OnZombieDead.Add(D.guard("kill",function(z)
    if not live() then return end
    local id=z:getOnlineID() local hit=hits[id] hits[id]=nil
    if impact(z) or (contact[id] or 0)>D.sec() then return end
    local attacker=z:getAttackedBy()
    local branch
    if z:isOnFire() then branch="fire"
    elseif hit and hit.at>D.sec()-6 then branch=hit.type
    elseif attacker and instanceof(attacker,"IsoPlayer") then
        local w=attacker:getPrimaryHandItem()
        if gun(attacker,w) then branch="firearm" shot(attacker)
        elseif D.near(attacker,D.pos(z),3) then branch="melee" end
    end
    if branch then add(branch,1) end
    if branch=="melee" and ZombRand(100)<10*D.levels().melee then
        D.players(function(p)
            if D.near(p,D.pos(z),3) and not mask(p) then
                local b=D.pos(p)
                addSound(p,b.x,b.y,b.z,14,100)
                D.send(p,"Exposure",{kind="spores",medic=D.role(p)=="medic"})
            end
        end)
    end
end))
local fast={} local fire={} local lastSpeed=0
function D.frenzy(pos)
    D.state().frenzy={x=pos.x,y=pos.y,z=pos.z,untilTime=D.sec()+18}
    D.send(nil,"Frenzy",pos)
end
function D.updateMutation(z)
    local s=D.state()
    if not s.fob.initialized or s.failed or s.won then return end
    local id=z:getOnlineID()
    if id<0 or z:isDead() or z:isCrawling() or D.screamers[id] then return end
    impact(z)
    local t=D.sec() local a=D.pos(z)
    local fr=s.frenzy and s.frenzy.untilTime>t and D.dist(a,s.frenzy)<=28
    local lv=D.levels().fire
    if lv>0 and z:isOnFire() then
        if not fire[id] then fire[id]=t+({5,8,12})[lv] end
    else fire[id]=nil end
    local run=fr or (fire[id] or 0)>t or D.runner(id,s)
    if run and not fast[id] then
        fast[id]={z=z,speed=z:getSpeedType()} z:doZombieSpeed(1)
    elseif not run and fast[id] then
        if fast[id].z==z then z:doZombieSpeed(fast[id].speed) end
        fast[id]=nil
    end
end
function D.adaptTick(s,t)
    for v,stop in pairs(stalls) do
        if t>=stop then stalls[v]=nil elseif v:isEngineRunning() then v:shutOff() end
    end
    if s.frenzy and t>=s.frenzy.untilTime then s.frenzy=nil end
    if t<lastSpeed then return end
    lastSpeed=t+1
    for id,e in pairs(fast) do
        local z=e.z
        if not z:getSquare() or z:isDead() or z:getOnlineID()~=id then fast[id]=nil fire[id]=nil
        else
            D.updateMutation(z)
            if s.frenzy and D.dist(D.pos(z),s.frenzy)<=28 then
                local o=z:getThumpTarget()
                if o and instanceof(o,"IsoThumpable") then o:setHealth(math.max(1,o:getHealth()-5))
                elseif o and instanceof(o,"IsoDoor") then o:setHealth(math.max(1,o:getHealth()-5))
                elseif o and instanceof(o,"BaseVehicle") then
                    local part=o:getPartById("EngineDoor")
                    if part then part:setCondition(math.max(0,part:getCondition()-4)) o:transmitPartCondition(part) end
                end
            end
        end
    end
end
function D.adaptStep(s,h)
    local a=adapt()
    for id,v in pairs(hits) do if v.at<D.sec()-6 then hits[id]=nil end end
    for id,v in pairs(contact) do if v<D.sec() then contact[id]=nil end end
    D.players(function(p)
        local m=D.roster(p,s)
        if (m.dqClean or 0)<=D.now() and (p:getTotalBlood()>0.05 or p:getBodyDamage():getNumPartsBleeding()>0) then
            if (m.dqBlood or 0)<=D.now() then add("blood",1) m.dqBlood=D.now()+0.25 end
            local r=({10,16,22})[a.lv.blood]
            if r then local b=D.pos(p) addSound(p,b.x,b.y,b.z,r,100) end
        end
    end)
    if D.now()>=a.scan then D.scan(s) end
end
