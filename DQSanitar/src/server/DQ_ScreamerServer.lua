if not isServer() then return end
require "DQ_QuotaServer"
local D=DQ
local active={}
D.screamers=active
local cache={}

function D.refresh()
    cache={}
    D.each(getCell():getZombieList(),function(z)
        if not z:isDead() then
            table.insert(cache,z)
            if D.updateMutation then D.updateMutation(z) end
        end
    end)
end

function D.lure(a,n,exclude)
    local candidates={}
    for _,z in ipairs(cache) do
        if z~=exclude and z:getSquare() and not z:isDead() then
            local r=D.dist(D.pos(z),a)
            if r<=90 then table.insert(candidates,{z=z,r=r}) end
        end
    end
    table.sort(candidates,function(x,y) return x.r<y.r end)
    for j=1,math.min(n,#candidates) do candidates[j].z:pathToLocation(a.x,a.y,a.z) end
end

function D.spawn(a,target,special)
    if getCell():getZombieList():size()>=90 then
        D.lure(target,6)
        D.log("cap","redirect")
        return
    end
    if D.state().surge or not D.free(a) then return end
    local group=addZombiesInOutfit(a.x,a.y,a.z,1,special and "DQ_Screamer" or nil,50)
    if group and group:size()>0 then return group:get(0) end
end

local function remove(id)
    if not active[id] then return end
    local z=active[id].z
    if z:getOnlineID()==id and not z:isDead() then z:setUseless(false) end
    active[id]=nil
    D.log("screamer.remove",id)
    D.send(nil,"ScreamerRemove",{id=id})
end

function D.clearScream() for id in pairs(active) do remove(id) end end

function D.spawnStep(s,h)
    D.refresh()
    if not D.night(h) then D.clearScream() return end
    if s.surge then return end
    if s.jammerActiveTonight then
        if not s.warned then D.log("screamer.blocked","jammer") s.warned=true end
        return
    end
    s.warned=false
    for id,e in pairs(active) do
        local close=false
        D.players(function(p) if D.near(p,D.pos(e.z),95) then close=true end end)
        if not close then remove(id) end
    end
    if (s.nextScream or 0)>D.now() then return end
    local a
    D.players(function(p)
        if a or math.floor(p:getZ())~=0 then return end
        local limit=0
        for _,b in ipairs(s.sites) do
            if not b.burnt and (D.near(p,b,65) or b.heat==3 or (s.phase>=3 and ZombRand(100)<8)) then
                limit=math.max(limit,math.min(2,b.heat))
            end
        end
        local count=0
        for _,e in pairs(active) do if D.near(p,D.pos(e.z),110) then count=count+1 end end
        if count<limit then a=D.pos(p) end
    end)
    if not a then return end
    for j=1,12 do
        local spot=D.point(a,16,29)
        local count=0
        for _,entry in pairs(active) do if D.dist(spot,D.pos(entry.z))<=160 then count=count+1 end end
        if count<2 and D.free(spot) then
            local z=D.spawn(spot,a,true)
            s.nextScream=D.now()+(z and 0.5 or 0.1)
            if z and z:getOnlineID()>=0 then
                local id=z:getOnlineID()
                local gland=z:getInventory():AddItem("DeadQuota.ScreamerGland")
                if not gland then D.log("error.gland",id) end
                active[id]={z=z,state="idle"}
                D.log("screamer.spawn",id.." x="..spot.x.." y="..spot.y)
                z:doZombieSpeed(3)
            end
            return
        end
    end
end

local function step(id,e,t)
    local z=e.z
    if z:isDead() or not z:getSquare() or z:getOnlineID()~=id then remove(id) return end
    local pos=D.pos(z)
    local down=z:isKnockedDown() or z:isOnFloor()
    local prev=e.state
    if e.state=="idle" and not down then
        D.players(function(p)
            if e.state=="idle" and D.near(p,pos,13.999) and z:CanSee(p) then
                z:setUseless(true) e.state="charging" e.untilTime=t+2.5 e.target=D.pos(p)
            end
        end)
    elseif e.state=="charging" then
        if down then z:setUseless(false) e.state="idle"
        elseif t>=e.untilTime then
            z:setUseless(false)
            e.state="scream"
            D.frenzy(pos)
            D.players(function(p)
                if D.near(p,pos,13.999) then D.send(p,"ScreamerShock",{id=id}) end
            end)
            D.state().sound={x=pos.x,y=pos.y,z=pos.z}
            addSound(z,pos.x,pos.y,pos.z,75,100)
            D.lure(e.target,6,z)
            e.untilTime=t+25
        end
    elseif e.state=="scream" then e.state="cooldown"
    elseif e.state=="cooldown" and t>=e.untilTime then e.state="idle" end
    if prev~=e.state then D.log("screamer."..e.state,id) end
    pos.id=id pos.state=e.state
    D.players(function(p) if D.near(p,pos,90) then D.send(p,"ScreamerUpdate",pos) end end)
end

function D.screamStep(s,t)
    if not D.night(D.hour()) then D.clearScream() return end
    for id,e in pairs(active) do step(id,e,t) end
end
D.actions.ScreamerDead=function(p,a)
    local e=active[a.id]
    if e and e.z:isDead() then remove(a.id) end
end

Events.OnZombieDead.Add(D.guard("DQ_ScreamerServer.OnZombieDead",function(z)
    local id=z:getOnlineID()
    if active[id] and active[id].z==z then remove(id) end
end))
