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
function D.roster(p,s)
    s.roster=s.roster or {}
    local key=p:getUsername()
    s.roster[key]=s.roster[key] or {}
    return s.roster[key]
end
Events.OnPlayerDeath.Add(D.guard("resetKit",function(p)
    local s=D.state()
    if s.roster then s.roster[p:getUsername()]=nil end
    if s.crash then s.crash[p:getUsername()]=nil end
end))
function D.join(p,s)
    local m=D.roster(p,s)
    if not m.kit then
        m.kit=true
        D.log("join",p:getOnlineID().." role="..D.role(p))
        for _,n in ipairs({"Base.Crowbar","Base.Torch","Base.Battery","Base.Bandage","Base.GranolaBar"}) do D.give(p:getInventory(),n) end
    end
    if not s.fob.initialized then
        local f=D.Config.base
        if not s.finish then s.finish=D.now()+240-D.hour() end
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
    s.rig=a.id s.pro=D.role(p)=="engineer" s.work=s.pro and 120 or 150
    s.jammed=false s.jam=false s.wave=0
    D.send(nil,"OutbreakEvent",{id=a.id,mode="start"})
    D.log("rig",a.id.." sec="..s.work) D.sync()
end
function A.FixThermite(p,a,s)
    if s.jam and not s.fix and D.near(p,s.sites[s.rig],6) then s.fix=5 s.tech=p:getUsername() D.sync() end
end
function A.Hotwire(p,a,s)
    local v=p:getVehicle()
    if not v or v:getDriver()~=p or v:isHotwired() then return end
    if D.role(p)=="driver" or take(p,"DeadQuota.HotwireKit") then
        v:setHotwired(true) D.alert("Зажигание подключено",p)
    end
end
function A.Patch(p,a,s)
    local v=p:getVehicle()
    if not v or v:getDriver()~=p or s.patch then return end
    local pro=D.role(p)=="driver"
    local part=v:getPartById("Engine")
    if part and part:getCondition()<100 and p:getInventory():containsTypeRecurse("Base.DuctTape") then
        s.patch={by=p:getUsername(),car=v:getId(),left=pro and 5 or 10,amount=pro and 30 or 15}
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
local function wave(b)
    D.lure(b,12)
    for i=1,5 do
        if getCell():getZombieList():size()>=90 then break end
        local spot=D.point(b,24,36)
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
    if not near then if s.fix then s.fix=nil D.sync() end return end
    s.wave=(s.wave or 0)-dt
    if s.wave<=0 and not s.surge then s.wave=30 wave(b) end
    if not s.rig then return end
    local old=math.ceil(s.work)
    if s.jam then
        if s.fix then
            if fixing then s.fix=s.fix-dt else s.fix=nil end
            if s.fix and s.fix<=0 then s.fix=nil s.jam=false end
            D.sync()
        end
        return
    end
    s.work=s.work-dt
    if s.work<=75 and not s.pro and not s.jammed then
        s.jam=true s.jammed=true D.alert("Термит заклинило. ПКМ рядом с установкой")
    elseif s.work<=0 then
        b.burnt=true
        s.quotaProgress=s.quotaProgress+500 s.credits=s.credits+500
        D.log("burn",s.rig)
        D.send(nil,"OutbreakEvent",{id=s.rig,mode="burn"})
        for _,c in ipairs(s.nightCrates) do if c.site==s.rig then c.opened=true D.removeNight(c) end end
        s.rig=nil s.work=nil s.wave=0
        D.weaken() D.sync() return
    end
    if old~=math.ceil(s.work) or s.jam then D.sync() end
end
function D.operation(s,t,dt)
    if s.rig or s.beacon then progress(s,dt) end
    if D.openStep then D.openStep(s,t) end
    if D.hazard then D.hazard(s,t,dt) end
    if s.patch then
        local r=s.patch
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
        if not active then s.patch=nil end
    end
end
return D
