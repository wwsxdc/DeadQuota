if not isServer() then return end
require "DQ_QuotaServer"
require "pz_adapter/DQ_Executor"
local D=DQ
local active={}
D.screamers=active
local nextScream,warned=0,false      -- adapter-local spawn pacing (not State)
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
    -- a screamer is allowed a little over the normal cap: with 90+ zombies around at night they would never appear (log: cap|redirect)
    if getCell():getZombieList():size()>=(special and 120 or 90) then
        D.lure(target,6)
        D.log("cap","redirect")
        return
    end
    if D.state().surge or not D.free(a) then return end
    local group=addZombiesInOutfit(a.x,a.y,a.z,1,special and "DQ_Screamer" or nil,50)
    if group and group:size()>0 then return group:get(0) end
end

-- test helper: a real, state-machine-driven screamer 16-29 tiles from the player (what spawnStep does near an outbreak at night)
-- any loaded walkable square (indoors and in dense town too), 16-29 tiles away first, then closer
local function walkable(b)
    local q=D.square(b)
    return q and q:getFloor() and q:isFree(false)
end
function D.debugScreamer(p)
    local a=D.pos(p)
    local ranges={{5,8},{8,16},{16,29}}      -- admin test: right next to the player first
    for _,r in ipairs(ranges) do
        for j=1,60 do
            local spot=D.point(a,r[1],r[2])
            if walkable(spot) then
                -- debug: directly, ignoring the zombie cap and the surge pause of D.spawn
                local group=addZombiesInOutfit(spot.x,spot.y,spot.z,1,"DQ_Screamer",50)
                local z=group and group:size()>0 and group:get(0) or nil
                if z and z:getOnlineID()>=0 then
                    local id=z:getOnlineID()
                    z:getInventory():AddItem("DeadQuota.ScreamerGland")
                    active[id]={z=z,state="idle"} D.zref[id]=z
                    z:doZombieSpeed(3)
                    D.log("screamer.debug",id.." range="..r[1].."-"..r[2])
                    print("[DQ_SCREAMER] admin spawn id="..id.." at "..spot.x..","..spot.y.." ("..r[1].."-"..r[2].." tiles from "..a.x..","..a.y..")")
                    return true
                end
            end
        end
    end
    D.log("screamer.debug","no square found")
end

local function remove(id)
    if not active[id] then return end
    local z=active[id].z
    if z:getOnlineID()==id and not z:isDead() then z:setUseless(false) end
    active[id]=nil
    D.zref[id]=nil
    D.Backend.dispatch("ScreamerRemove",{id=id})
    D.log("screamer.remove",id)
    D.send(nil,"ScreamerRemove",{id=id})
end

function D.clearScream() for id in pairs(active) do remove(id) end end
function D.screamerRemoved(id) if active[id] then remove(id) end end

-- Why a screamer was (not) spawned, in console.txt as [DQ_SCREAMER] (one line per change of reason, repeated every 30 s at most).
local lastReason,lastAt="",-1e9
local function skip(reason)
    local t=D.sec()
    if reason~=lastReason or t-lastAt>30 then
        lastReason=reason lastAt=t
        print("[DQ_SCREAMER] skip: "..reason)
        D.log("screamer.skip",reason)
    end
end

function D.spawnStep(s,h)
    D.refresh()
    if not D.night(h) then D.clearScream() return end
    if s.surge then skip("surge is on") return end
    if s.jammerActiveTonight then
        if not warned then D.log("screamer.blocked","jammer") warned=true end
        skip("jammer is active tonight")
        return
    end
    warned=false
    for id,e in pairs(active) do
        local close=false
        D.players(function(p) if D.near(p,D.pos(e.z),95) then close=true end end)
        if not close then remove(id) end
    end
    if nextScream>D.now() then skip("cooldown until "..string.format("%.1f",nextScream).." (now "..string.format("%.1f",D.now())..")") return end
    local a
    local why="no player"
    D.players(function(p)
        if a then return end
        if math.floor(p:getZ())~=0 then why="player is not on the ground floor" return end
        local limit=0
        local nearest=1e9
        for _,b in ipairs(s.sites) do
            nearest=math.min(nearest,D.dist(D.pos(p),b))
            -- only with a player at the outbreak (45 tiles), on a fully heated one, or sometimes in the late phases
            if not b.burnt and (D.near(p,b,45) or b.heat==3 or (s.phase>=3 and ZombRand(100)<8)) then
                limit=math.max(limit,math.min(2,b.heat))
            end
        end
        local count=0
        for _,e in pairs(active) do if D.near(p,D.pos(e.z),110) then count=count+1 end end
        if limit==0 then why="no unburnt outbreak within 45 tiles of "..p:getUsername().." (nearest "..math.floor(nearest)..")"
        elseif count>=limit then why="limit "..limit.." reached ("..count.." screamers near "..p:getUsername()..")"
        else a=D.pos(p) end
    end)
    if not a then skip(why) return end
    for j=1,30 do
        local spot=D.point(a,16,29)
        local count=0
        for _,entry in pairs(active) do if D.dist(spot,D.pos(entry.z))<=160 then count=count+1 end end
        local loaded=getCell():getGridSquare(spot.x,spot.y,0)          -- an unloaded square: wait until the player is closer
        if count<2 and loaded and D.free(spot) then
            local z=D.spawn(spot,a,true)
            print("[DQ_SCREAMER] attempt at "..spot.x..","..spot.y.." near "..a.x..","..a.y.." -> "..(z and "spawned" or "refused (zombie cap 120, surge or square not free)"))
            nextScream=D.now()+(z and 0.5 or 0.1)
            if z and z:getOnlineID()>=0 then
                local id=z:getOnlineID()
                local gland=z:getInventory():AddItem("DeadQuota.ScreamerGland")
                if not gland then D.log("error.gland",id) end
                active[id]={z=z,state="idle"} D.zref[id]=z
                D.log("screamer.spawn",id.." x="..spot.x.." y="..spot.y)
                z:doZombieSpeed(3)
            end
            return
        end
    end
    skip("no loaded free square 16-29 tiles from "..a.x..","..a.y.." after 30 tries")
end

-- one screamer: look at the world, ask sim_core what happens, apply the commands
local function step(id,e,t)
    local z=e.z
    if z:isDead() or not z:getSquare() or z:getOnlineID()~=id then remove(id) return end
    local pos=D.pos(z)
    local down=z:isKnockedDown() or z:isOnFloor()
    local needSight=e.state=="idle" and not down
    local near14,near90={},{}
    D.players(function(p)
        local pp=D.pos(p)
        local d=D.dist(pp,pos)
        -- it notices a player like any zombie does: the zombie's own target (sight / hearing). Within 21 tiles, not "everyone inside 14"
        if d<=20.999 then
            local noticed=false
            if needSight then pcall(function() noticed=(z:getTarget()==p) end) end
            near14[#near14+1]={pid=p:getOnlineID(),x=pp.x,y=pp.y,z=pp.z,sees=noticed}
        end
        if d<=90 then near90[#near90+1]=p:getOnlineID() end
    end)
    D.zref[id]=z
    D.emit("ScreamerStep",{id=id,dead=false,down=down,pos=pos,near14=near14,near90=near90,t=t})
    if active[id] then e.state=D.Backend.query("scream_state",{id=id}) or e.state end
end

local pstep=D.prof.wrap("screamer.step",step)
function D.screamStep(s,t)
    if not D.night(D.hour()) then D.clearScream() return end
    for id,e in pairs(active) do pstep(id,e,t) end
end
D.actions.ScreamerDead=function(p,a)
    local e=active[a.id]
    if e and e.z:isDead() then remove(a.id) end
end

Events.OnZombieDead.Add(D.guard("DQ_ScreamerServer.OnZombieDead",function(z)
    local id=z:getOnlineID()
    if active[id] and active[id].z==z then remove(id) end
end))
