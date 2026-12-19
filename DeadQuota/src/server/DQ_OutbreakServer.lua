if not isServer() then return end
require "DQ_QuotaServer"
local D=DQ
local A=D.actions
local function take(p,kind)
    local i=p:getInventory():getFirstTypeRecurse(kind)
    if not i or not i:getContainer() then return false end
    local c=i:getContainer()
    c:Remove(i) sendRemoveItemFromContainer(c,i)
    return true
end
D.take=take
-- per-player adapter data (kit given, bandage / bleeding timers): adapter-owned ModData, NOT part of the backend State
function D.roster(p,s)
    local all=ModData.getOrCreate("DeadQuota_Roster")
    local key=p:getUsername()
    all[key]=all[key] or {}
    return all[key]
end
Events.OnPlayerDeath.Add(D.guard("resetKit",function(p)
    local s=D.state()
    ModData.getOrCreate("DeadQuota_Roster")[p:getUsername()]=nil
    if s.crash then D.patch{D.P.delk("crash",p:getUsername())} end
end))
function D.join(p,s)
    local m=D.roster(p,s)
    local md=p:getModData()
    if not m.kit and not md.DQ_KitGiven and D.sec()>=(m.retryKit or 0) then
        m.retryKit=D.sec()+5
        local role=D.role(p)
        local inv=p:getInventory()
        local items=D.prepareKit(role)
        if not items then D.log("kit.failed",role) return end
        m.kit=true md.DQ_KitGiven=true
        -- Never clear the belongings of a returning survivor.
        if role~="" and p.clearWornItems and p:getHoursSurvived()<0.25 then
            p:clearWornItems()
            D.each(inv:getItems(),function(i)
                if instanceof(i,"Clothing") or i:getFullType()=="Base.KeyRing" or i:getFullType()=="Base.Belt2" then
                    inv:Remove(i) sendRemoveItemFromContainer(inv,i)
                end
            end)
        end
        local blocked=ModData.getOrCreate("DeadQuota_StarterIds")
        for _,item in ipairs(items) do
            blocked[tostring(item:getID())]=true
            D.give(inv,item)
        end
        D.send(p,"EquipKit",{})
        D.log("join",p:getOnlineID().." role="..role.." kit="..#items)
        D.equipKit(p)
    end
    if not s.fob.initialized then
        local f=D.Config.base
        if not s.finish then D.patch{D.P.set("finish",D.now()+240-D.hour())} end
        if D.near(p,f,12) then
            local a=D.pos(p)
            for x=-2,2 do for y=-2,2 do
                local b={x=a.x+x,y=a.y+y,z=0}
                if D.free(b) and D.free({x=b.x+1,y=b.y,z=0}) then A.PlaceFOB(p,b,s) return end
            end end
        end
    end
end
function A.PlaceThermite(p,a,s)
    local b=s.sites[a.id]
    if not b or b.burnt or s.rig or not D.near(p,b,6) then return end
    if not take(p,"DeadQuota.ThermiteRig") then return D.alert("Нужна термитная установка",p) end
    local pro=D.role(p)=="engineer"
    local work=pro and 120 or 150
    D.patch{D.P.set("rig",a.id),D.P.set("pro",pro),D.P.set("work",work),D.P.set("jammed",false),D.P.set("jam",false),D.P.set("wave",0)}
    D.send(nil,"OutbreakEvent",{id=a.id,mode="start"})
    if D.siteProps then D.siteProps(s) end
    D.log("rig",a.id.." sec="..work) D.sync()
end
function A.FixThermite(p,a,s)
    if s.jam and not s.fix and D.near(p,s.sites[s.rig],6) then D.patch{D.P.set("fix",5),D.P.set("tech",p:getUsername())} D.sync() end
end
function A.FixThermiteCancel(p,a,s)
    if s.fix and s.tech==p:getUsername() then D.patch{D.P.del("fix"),D.P.del("tech")} D.sync() end
end
function A.Hotwire(p,a,s)
    local v=p:getVehicle()
    if not v or v:getDriver()~=p or v:isHotwired() then return end
    if D.role(p)=="engineer" or take(p,"DeadQuota.HotwireKit") then
        v:setHotwired(true) D.alert("Зажигание подключено",p)
    end
end
function A.Patch(p,a,s)
    local v=p:getVehicle()
    if not v or v:getDriver()~=p or D.fieldPatch then return end
    local pro=D.role(p)=="engineer"
    local part=v:getPartById("Engine")
    if part and part:getCondition()<100 and p:getInventory():containsTypeRecurse("Base.DuctTape") then
        D.fieldPatch={by=p:getUsername(),car=v:getId(),left=pro and 5 or 10,amount=pro and 30 or 15}   -- adapter-local runtime, not State
        D.alert("Полевой ремонт. Оставайтесь за рулём",p)
    end
end
function A.Dress(p,a,s)
    if D.role(p)~="medic" then return end
    D.players(function(q)
        if q:getOnlineID()==a.id and D.near(p,D.pos(q),3) and take(p,"Base.Bandage") then
            D.roster(q,s).dqClean=D.now()+3
            D.alert("Стерильная повязка на 3 часа",q)
        end
    end)
end
-- wave executed for the WAVE command: lure, then up to 5 zombies from 24-36 tiles
function D.wave(b,c)
    D.lure(b,c.lure or 12)
    for i=1,c.count or 5 do
        if getCell():getZombieList():size()>=90 then break end
        local spot=D.point(b,c.min or 24,c.max or 36)
        local z=D.spawn(spot,b,false)
        if z then z:pathToLocation(b.x,b.y,0) end
    end
end
local function progress(s,dt)
    local b=s.sites[s.rig] or s.fob
    local near=false local fixing=false
    D.players(function(p)
        if D.near(p,b,10) then near=true end
        if s.fix and s.tech==p:getUsername() and D.near(p,b,6) then fixing=true end
    end)
    D.emit("OutbreakProgress",{dt=dt,near=near,fixing=fixing})
end
function D.operation(s,t,dt)
    if s.rig or s.beacon then progress(s,dt) end
    if D.openStep then D.openStep(s,t) end
    if D.hazard then D.hazard(s,t,dt) end
    if D.fieldPatch then
        local r=D.fieldPatch
        local active=false
        D.players(function(p)
            if r.by~=p:getUsername() then return end
            local v=p:getVehicle()
            if v and v:getId()==r.car and v:getDriver()==p then
                r.left=r.left-dt active=r.left>0
                if not active and take(p,"Base.DuctTape") then
                    local part=v:getPartById("Engine")
                    part:setCondition(math.min(100,part:getCondition()+r.amount))
                    v:transmitPartCondition(part) D.alert("Двигатель отремонтирован",p)
                end
            end
        end)
        if not active then D.fieldPatch=nil end
    end
end
return D
