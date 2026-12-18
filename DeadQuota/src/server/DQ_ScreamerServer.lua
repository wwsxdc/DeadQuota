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
    if not D.free(a) then return end
    local group=addZombiesInOutfit(a.x,a.y,a.z,1,special and "DQ_Screamer" or nil,50)
    if group and group:size()>0 then return group:get(0) end
end

local function remove(id)
    if not active[id] then return end
    active[id]=nil
    D.log("screamer.remove",id)
    D.send(nil,"ScreamerRemove",{id=id})
end

function D.clearScream() for id in pairs(active) do remove(id) end end

function D.spawnStep(s,h)
    D.refresh()
    if not D.night(h) then D.clearScream() return end
    if s.jammerActiveTonight then
        if not s.warned then D.log("screamer.blocked","jammer") s.warned=true end
        return
    end
    s.warned=false
    local count=0
    for id,e in pairs(active) do
        local close=false
        D.players(function(p) if D.near(p,D.pos(e.z),80) then close=true end end)
        if close then count=count+1 else remove(id) end
    end
    if count>=2 or (s.nextScream or 0)>D.now() then return end
    local pool={}
    D.players(function(p) if math.floor(p:getZ())==0 then table.insert(pool,p) end end)
    if #pool==0 then return end
    local a=D.pos(pool[ZombRand(#pool)+1])
    for j=1,12 do
        local spot=D.point(a,16,29)
        if D.free(spot) then
            local z=D.spawn(spot,a,true)
            s.nextScream=D.now()+(z and 0.5 or 0.1)
            if z and z:getOnlineID()>=0 then
                local id=z:getOnlineID()
                local gland=z:getInventory():AddItem("DeadQuota.ScreamerGland")
                if not gland then D.log("error.gland",id) end
                active[id]={z=z,state="idle"}
                D.log("screamer.spawn",id.." x="..spot.x.." y="..spot.y)
                if z.pathToLocation then z:pathToLocation(a.x,a.y,0) end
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
                e.state="charging" e.untilTime=t+2.5 e.target=D.pos(p)
            end
        end)
    elseif e.state=="charging" then
        if down then e.state="idle"
        elseif t>=e.untilTime then
            e.state="scream"
            addSound(z,pos.x,pos.y,pos.z,75,100)
            D.lure(e.target,6,z)
            e.untilTime=t+25
        end
    elseif e.state=="scream" then e.state="cooldown"
    elseif e.state=="cooldown" and t>=e.untilTime then e.state="idle" end
    if prev~=e.state then D.log("screamer."..e.state,id) end
    pos.id=id pos.state=e.state
    D.send(nil,"ScreamerUpdate",pos)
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
