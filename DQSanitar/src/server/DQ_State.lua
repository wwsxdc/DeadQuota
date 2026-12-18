if not isServer() then return end
require "NPCs/DQ_Professions"
local D=DQ

function D.state()
    local s=ModData.getOrCreate("DeadQuota_State")
    if not s.fob then
        s.fob={initialized=false}
        s.cycle=1
        s.credits=0
        s.nightCrates={}
        s.samples={}
        s.radarUpgraded=false
        s.jammerActiveTonight=false
        s.hold=0
        s.serial=0
        s.fails=0 s.phase=1 s.localNight=0 s.values={} s.chilled={}
        s.sites={}
        for i,b in ipairs(D.Config.sites) do s.sites[i]={x=b.x,y=b.y,z=0,burnt=false,heat=1} end
    end
    s.drops=s.drops or {}
    return s
end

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
    D.send(p,"SyncState",a)
end

function D.start(s,c,t)
    s.cycle=c
    s.cycleEndHour=t+72
    s.quotaProgress=0
    s.scaling=true
    s.quotaTarget=D.target(c,getOnlinePlayers():size())
    s.requiredSpecial=D.Config.special[c]
    s.requiredSpecialCount=s.requiredSpecial and 1 or 0
    s.deliveredSpecialCount=0
    s.fails=0 s.localNight=s.inNight and 1 or 0
    for _,b in ipairs(s.sites) do b.heat=math.min(3,c) end
    D.alert("Цикл "..c.." / квота "..s.quotaTarget,nil,nil,"cycle="..c.." target="..s.quotaTarget)
end

function D.met(s)
    return s.quotaProgress>=s.quotaTarget and s.deliveredSpecialCount>=s.requiredSpecialCount
end

function D.close(s,early)
    if s.cleared or not D.met(s) then return end
    if early then
        local bonus=math.floor(D.Config.bases[s.cycle]/5)
        s.credits=s.credits+bonus
        D.alert("Премия за досрочную сдачу +"..bonus)
        D.log("bonus",bonus)
    end
    if s.cycle<3 then D.start(s,s.cycle+1,D.now())
    else s.cleared=true s.fails=0 D.alert("Квоты закрыты. Выжгите оба очага") end
    D.sync()
end

function D.deadline(s,t)
    if not s.finish or s.won or s.failed then return end
    if t>=s.finish then
        s.failed=true s.locked=true s.beacon=false s.surge=false
        if D.clearScream then D.clearScream() end
        D.send(nil,"SterilizationPhase",{phase=5})
        D.log("lost","sterilization")
        D.sync()
        return
    end
    local left=s.finish-t
    local phase=left<=48 and 4 or left<=96 and 3 or left<=168 and 2 or 1
    if s.phase~=phase then
        s.phase=phase D.log("phase",phase)
        D.send(nil,"SterilizationPhase",{phase=phase}) D.sync()
    end
    if t<s.cycleEndHour or s.cleared or s.locked or s.beacon then return end
    if D.met(s) then D.close(s,false) return end
    s.scaling=false s.fails=s.fails+1
    if s.fails>=2 then
        s.locked=true D.alert("Два провала подряд. Терминал заблокирован",nil,nil,"locked")
    else
        s.credits=math.floor(s.credits/2)
        s.cycleEndHour=s.cycleEndHour+24
        s.sirenDue=t+(22-D.hour())%24
        D.alert("Нет отклика. Аварийный маяк в 22:00. Снабжение урезано",nil,nil,"overtime")
    end
    D.sync()
end

local function minute()
    local s=D.state()
    if not s.fob.initialized or s.won or s.failed then return end
    D.deadline(s,D.now())
    if s.failed then return end
    local h=D.hour()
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
    if s.scaling and s.fob.initialized then
        local target=D.target(s.cycle,getOnlinePlayers():size())
        if target>s.quotaTarget then
            s.quotaTarget=target D.log("scale",target) D.sync()
        end
        if s.quotaProgress>0 or D.now()>=s.cycleEndHour-69 then s.scaling=false end
    end
    if not s.fob.initialized then return end
    D.deadline(s,D.now())
    if s.failed then return end
    if D.operation then D.guard("operation",D.operation)(s,t,dt) end
    if D.deliveryStep then D.deliveryStep(s,t) end
    local f=s.fob
    if s.sirenDue and D.now()>=s.sirenDue then
        s.pulses=3 s.sirenDue=nil s.pulseAt=t
    end
    if s.pulses and t>=s.pulseAt then
        D.log("siren",s.pulses)
        addSound(nil,f.x,f.y,f.z,90,100)
        D.alert("Сирена FOB",nil,"DQ_Siren","siren")
        s.pulseAt=t+20
        s.pulses=s.pulses-1
        if s.pulses==0 then s.pulses=nil end
    end
    if D.screamStep then D.guard("scream",D.screamStep)(s,t) end
    if D.adaptTick then D.guard("mutations",D.adaptTick)(s,t) end
    if s.beacon then
        local held=false
        D.players(function(p) if D.near(p,f,10) then held=true end end)
        local before=math.floor(s.hold)
        s.hold=held and s.hold+dt or 0
        if s.hold>=420 then
            s.won=true s.beacon=false s.surge=false
            if D.clearScream then D.clearScream() end
            D.alert("Эвакуация завершена",nil,nil,"won")
        end
        if before~=math.floor(s.hold) then
            if math.floor(s.hold)%30==0 then D.log("hold",math.floor(s.hold)) end
            D.sync()
        end
    end
end

Events.OnServerStarted.Add(function() D.log("server","started") end)
Events.OnSave.Add(D.guard("save",function() D.log("save",D.traceState(D.state())) end))

Events.EveryOneMinute.Add(D.guard("minute",minute))

Events.EveryHours.Add(D.guard("hour",function()
    local s=D.state()
    if s.fob.initialized then
        local a=D.adapt().points or {}
        D.log("hour",D.traceState(s).." players="..getOnlinePlayers():size().." fire="..tostring(a.fire).." gun="..tostring(a.firearm).." car="..tostring(a.vehicle).." blood="..tostring(a.blood).." melee="..tostring(a.melee))
    end
end))

Events.OnTick.Add(D.guard("tick",tick))
return D
