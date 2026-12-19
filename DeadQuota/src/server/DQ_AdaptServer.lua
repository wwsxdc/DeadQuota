if not isServer() then return end
require "DQ_ScreamerServer"
local D=DQ
require "pz_adapter/DQ_Executor"
-- Virus adaptation. The scoring, thresholds and decisions live in sim_core (shared/sim_core/adapt.lua); this file only
-- reads the world (kills, hits, vehicles) and applies effects to zombies.
local function adapt() D.backend() return D.Backend.getState().adapt end
D.adapt=adapt
function D.levels() D.backend() return D.Backend.query("levels") end
function D.scan(s) D.emit("AdaptScan",{now_h=D.now(),force=true}) end
function D.weaken() D.emit("Weaken",{}) end
local hits={}
local function live()
    local s=D.state()
    return s.fob.initialized and not s.failed and not s.won
end
local function gun(p,w)
    return w and instanceof(w,"HandWeapon") and w:isRanged() and w:getSoundRadius()>0 and not p:getInventory():containsTypeRecurse("DeadQuota.Suppressor")
end
local function shot(p)
    local pos=D.pos(p)
    D.emit("WeaponShot",{pid=p:getOnlineID(),x=pos.x,y=pos.y,z=pos.z,t_s=D.sec(),loud=true})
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
    D.emit("VehicleImpact",{phase=D.state().phase,driver=D.role(v:getDriver())=="engineer",engine=v:isEngineRunning() and true or false,vid=v:getId(),now_s=D.sec()})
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
    if branch then
        local near
        if branch=="melee" then
            near={}
            D.players(function(p)
                if D.near(p,D.pos(z),3) then
                    local b=D.pos(p)
                    near[#near+1]={pid=p:getOnlineID(),x=b.x,y=b.y,z=b.z,mask=mask(p) and true or false,medic=D.role(p)=="medic"}
                end
            end)
        end
        D.emit("ZombieKill",{branch=branch,phase=D.state().phase,near=near})
    end
end))
local fast={} local fire={} local lastSpeed=0
local function updateMutation(z)
    local s=D.state()
    if not s.fob.initialized or s.failed or s.won then return end
    local id=z:getOnlineID()
    if id<0 or z:isDead() or z:isCrawling() or D.screamers[id] then return end
    impact(z)
    local t=D.sec() local a=D.pos(z)
    local B=D.backend()
    local fr=B.query("frenzy_at",{pos=a,t=t})
    local lv=D.levels().fire
    if lv>0 and z:isOnFire() then
        if not fire[id] then fire[id]=t+D.Backend.query("fire_run_s") end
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
    for v,stop in pairs(D.stalls) do
        if t>=stop then D.stalls[v]=nil elseif v:isEngineRunning() then v:shutOff() end
    end
    if t<lastSpeed then return end
    lastSpeed=t+1
    for id,e in pairs(fast) do
        local z=e.z
        if not z:getSquare() or z:isDead() or z:getOnlineID()~=id then fast[id]=nil fire[id]=nil
        else
            D.updateMutation(z)
            if D.Backend.query("frenzy_at",{pos=D.pos(z),t=t}) then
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
            if (m.dqBlood or 0)<=D.now() then D.emit("ZombieKill",{branch="blood",phase=s.phase}) m.dqBlood=D.now()+0.25 end
            local r=({10,16,22})[a.lv.blood]
            if r then local b=D.pos(p) addSound(p,b.x,b.y,b.z,r,100) end
        end
    end)
    if D.now()>=a.scan then D.emit("AdaptScan",{now_h=D.now()}) end
end

D.updateMutation=D.prof.wrap("adapt.updateMutation",updateMutation)
