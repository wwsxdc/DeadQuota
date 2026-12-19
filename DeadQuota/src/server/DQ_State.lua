if not isServer() then return end
require "NPCs/DQ_Professions"
require "DQ_Prof"
require "DQ_Field"
local D=DQ

-- D.state() (read view of the backend-owned campaign State) lives in pz_adapter/DQ_Executor.lua

function D.players(fn)
    D.each(getOnlinePlayers(),function(p) if not p:isDead() then fn(p) end end)
end

function D.send(p,cmd,data)
    if p then sendServerCommand(p,"DeadQuota",cmd,data)
    else sendServerCommand("DeadQuota",cmd,data) end
end

function D.alert(msg,p,sound,code)
    D.log("alert",code or "notice")
    D.send(p,"BroadcastAlert",{title="DeadQuota",text=msg,sound=sound,code=code})
end

function D.sync(p)
    local s=D.state()
    if not p and #s.nightCrates>0 and not s.radarUpgraded then
        D.players(function(user) D.sync(user) end)
        return
    end
    local scale=p and D.role(p)=="scout" and 12/35 or 1
    local a={session=D.session,ready=s.fob.initialized,cycle=s.cycle,credits=s.credits,nightCrates=#s.nightCrates,
        activeMutations=s.mutations or "",remaining=math.max(0,420-math.floor(s.hold))}
    for _,k in ipairs({"cycleEndHour","quotaTarget","quotaProgress","requiredSpecial","requiredSpecialCount",
        "deliveredSpecialCount","radarUpgraded","jammerActiveTonight","beacon","won"}) do a[k]=s[k] end
    for _,k in ipairs({"finish","phase","locked","failed","fails","fast","cool","cleared","localNight","surge","rig","jam","fix","work","opening","endOpen"}) do a[k]=s[k] end
    for i,b in ipairs(s.sites) do
        a["burn"..i]=b.burnt a["heat"..i]=b.heat
    end
    if D.levels then for k,v in pairs(D.levels()) do a[k]=v end end
    if a.ready then a.x=s.fob.x a.y=s.fob.y a.z=s.fob.z end
    for i,c in ipairs(s.nightCrates) do
        a["id"..i]=c.id
        a["x"..i]=c.x+(s.radarUpgraded and 0 or math.floor(c.dx*scale+0.5))
        a["y"..i]=c.y+(s.radarUpgraded and 0 or math.floor(c.dy*scale+0.5))
        a["open"..i]=c.opened a["site"..i]=c.site
        a["loot"..i]=c.lootType
    end
    for j,c in ipairs(s.nightCrates) do
        if p and c.placed and D.near(p,c,65) then a["x"..j]=c.x a["y"..j]=c.y a["exact"..j]=true end
    end
    a.dropCount=#s.drops
    for i,c in ipairs(s.drops) do
        a["dx"..i]=c.x a["dy"..i]=c.y a["di"..i]=c.id a["dk"..i]=c.kind
        a["dt"..i]=math.max(0,c.due-D.sec()) a["land"..i]=c.landed
    end
    D.fieldSync(a)
    D.send(p,"SyncState",a)
end

-- campaign rules live in sim_core/campaign.lua; these keep the old names for the rest of the adapter
function D.start(s,c,t) D.emit("CycleStart",{c=c,t=t,online=getOnlinePlayers():size()}) end
function D.met(s) return D.Backend.query("met") end
function D.close(s,early) D.emit("CycleClose",{early=early,now=D.now(),online=getOnlinePlayers():size()}) end
function D.deadline(s,t) D.emit("Deadline",{t=t,hour=D.hour(),online=getOnlinePlayers():size()}) end

local function minute()
    local s=D.state()
    if not s.fob.initialized or s.won or s.failed then return end
    D.deadline(s,D.now())
    if s.failed then return end
    local h=D.hour()
    local previous=ModData.getOrCreate("DeadQuota_Field").salesDay
    if D.field().salesDay~=previous then D.sync() end
    if D.poiStep then D.guard("poi",D.poiStep)(s) end
    if D.nightStep then D.guard("night",D.nightStep)(s,h) end
    if D.adaptStep then D.guard("adapt",D.adaptStep)(s,h) end
    if D.spawnStep then D.guard("spawn",D.spawnStep)(s,h) end
end
local last=0

local function tick()
    local t=D.sec()
    if t-last<0.5 then return end
    local dt=math.min(1,t-last)
    last=t
    local s=D.state()
    if s.won or s.failed then return end
    if D.join then D.players(function(p) D.join(p,s) end) end
    if s.scaling and s.fob.initialized then D.emit("QuotaScale",{now_h=D.now(),online=getOnlinePlayers():size()}) end
    if not s.fob.initialized then return end
    D.deadline(s,D.now())
    if s.failed then return end
    if D.operation then D.guard("operation",D.operation)(s,t,dt) end
    if D.deliveryStep then D.deliveryStep(s,t) end
    local f=s.fob
    if s.sirenDue or s.pulses then D.emit("Siren",{now_h=D.now(),t_s=t}) end
    if D.screamStep then D.guard("scream",D.screamStep)(s,t) end
    if D.adaptTick then D.guard("mutations",D.adaptTick)(s,t) end
    if s.beacon then
        local held=false
        D.players(function(p) if D.near(p,f,10) then held=true end end)
        D.emit("Beacon",{dt=dt,held=held})
    end
end

Events.OnServerStarted.Add(function() D.log("server","started") end)
Events.OnSave.Add(D.guard("save",function() D.log("save",D.traceState(D.state())) D.emit("SaveRequested",{}) end))

Events.EveryOneMinute.Add(D.guard("minute",D.prof.wrap("server.minute",minute)))

Events.EveryHours.Add(D.guard("hour",function()
    local s=D.state()
    if s.fob.initialized then
        local a=D.adapt().points or {}
        D.log("hour",D.traceState(s).." players="..getOnlinePlayers():size().." fire="..tostring(a.fire).." gun="..tostring(a.firearm).." car="..tostring(a.vehicle).." blood="..tostring(a.blood).." melee="..tostring(a.melee))
    end
end))

Events.OnTick.Add(D.guard("tick",D.prof.wrap("server.tick",tick)))
require "pz_adapter/DQ_Executor"
return D
