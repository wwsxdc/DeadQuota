if not isServer() then return end
require "DQ_OutbreakServer"
local D=DQ

local function removeOld(q,active)
    local objects=q:getObjects()
    for j=objects:size()-1,0,-1 do
        local o=objects:get(j)
        if o:getName()=="DQ_Night" and not active[o:getModData().dqNight] then q:transmitRemoveItemFromSquare(o) end
    end
end

function D.removeNight(c)
    local q=D.square(c)
    if q then removeOld(q,{}) end
end
local function materialize(c)
    if c.placed or not D.square(c) then return end
    if (c.retry or 0)>D.now() then return end
    c.retry=D.now()+0.1
    do
        local b={x=c.x,y=c.y,z=0}
        for r=0,12 do
            for x=-r,r do
                for y=-r,r do
                    if math.abs(x)==r or math.abs(y)==r then
                        b.x=c.x+x b.y=c.y+y
                        if D.free(b) then
                            local q=D.square(b)
                            local o=IsoObject.new(q,"carpentry_01_16","DQ_Night")
                            o:getModData().dqNight=c.id
                            q:AddTileObject(o)
                            o:transmitCompleteItemToClients()
                            c.x=b.x c.y=b.y c.placed=true
                            D.sync()
                            return
                        end
                    end
                end
            end
        end
    end
end

function D.nightStep(s,h)
    if s.cool then
        local c=D.container(s.pod,"DQ_Pod")
        if c then D.each(c:getItems(),function(i)
            local id=tostring(i:getID())
            if s.samples[id] and s.samples[id]>D.now() and not s.chilled[id] then
                s.chilled[id]=true s.samples[id]=s.samples[id]+2
                i:getModData().dqExpireHour=s.samples[id]
                D.send(nil,"Chilled",{id=id,expiry=s.samples[id]})
            end
        end) end
    end
    if D.night(h) then
        if not s.inNight then
            s.inNight=true
            s.localNight=s.localNight+1
            s.surgeHour=ZombRand(0,120)/60
            for k,b in ipairs(s.sites) do
                b.heat=math.min(3,s.cycle+s.localNight-1+(s.fails>0 and 1 or 0))
                if not b.burnt then
                    for j=1,2 do
                        local c=D.point(b,6,16)
                        s.serial=s.serial+1
                        c.id="night_"..s.serial c.site=k
                        c.dx=ZombRand(-35,36) c.dy=ZombRand(-35,36)
                        c.lootType=j==1 and "BlackBox" or "BioSample"
                        c.price=b.heat>=2 and 500 or 400
                        c.opened=false
                        table.insert(s.nightCrates,c)
                    end
                end
            end
            D.send(nil,"NightSurge",{mode="night"})
            D.alert("Ночные грузы до 06:00. ПКМ / Навигация",nil,nil,"night")
            D.sync()
        end
        if h<3 and h>=(s.surgeHour or 0) and not s.surgeDone then
            s.surgeDone=true s.surge=true s.surgeEnd=D.sec()+(s.phase>=3 and 165 or 120)
            D.log("surge","start") D.send(nil,"NightSurge",{mode="start"}) D.sync()
        end
        for _,c in ipairs(s.nightCrates) do if not c.opened then materialize(c) end end
    elseif s.inNight then
        for _,c in ipairs(s.nightCrates) do
            local q=D.square(c)
            if q then removeOld(q,{}) end
        end
        D.log("dawn","cleanup")
        s.surge=false s.surgeDone=false s.opening=nil
        s.inNight=false s.nightCrates={} s.jammerActiveTonight=false
        D.sync()
    end
    D.players(function(p)
        for _,c in ipairs(s.nightCrates) do
            if not c.opened and c.placed and D.near(p,c,65) then
                D.send(p,"NightSignal",{id=c.id,x=c.x,y=c.y})
            end
        end
        D.sample(p,function(i,m)
            local expiry=s.samples[tostring(i:getID())]
            if expiry then
                m.dqExpireHour=expiry
                local stage=D.stage(expiry-D.now())
                if stage~=m.dqState then D.log("sample."..stage,i:getID()) end
                m.dqState=stage
                if m.dqState=="critical" then addSound(p,p:getX(),p:getY(),p:getZ(),10,10) end
            end
        end)
    end)
end
local function valid(c,p)
    if c.opened or not c.placed or not D.near(p,c,3) then return false end
    local q=D.square(c)
    if not q then return false end
    local ok=false
    D.each(q:getObjects(),function(o) if o:getModData().dqNight==c.id then ok=true end end)
    return ok
end
function D.actions.OpenNightCrate(p,a,s)
    if not D.night(D.hour()) then return end
    if s.opening then return D.alert("Идёт вскрытие другого контейнера",p) end
    for _,c in ipairs(s.nightCrates) do
        if c.id==a.crateId and valid(c,p) then
            local quiet=D.role(p)=="engineer" or D.take(p,"DeadQuota.SilentCutter")
            if not quiet then
                if not p:getInventory():containsTypeRecurse("Base.Crowbar") then return D.alert("Нужен лом или резак",p) end
                s.sound={x=c.x,y=c.y,z=0}
                addSound(p,c.x,c.y,0,35,100)
            end
            s.opening=c.id s.opener=p:getUsername() s.endOpen=D.sec()+(quiet and 4 or 8)
            D.alert(quiet and "Тихое вскрытие, 4 с" or "Вскрытие ломом, 8 с",p)
            D.sync() return
        end
    end
end
function D.openStep(s,t)
    if not s.opening then return end
    local user
    D.players(function(p) if p:getUsername()==s.opener then user=p end end)
    for _,c in ipairs(s.nightCrates) do
        if c.id==s.opening and user and valid(c,user) and D.night(D.hour()) then
            if t<s.endOpen then return end
            local kind="DeadQuota."..c.lootType
            local i=instanceItem(kind)
            if not i then break end
            local m=i:getModData()
            if c.lootType=="BioSample" then
                m.dqExpireHour=D.now()+(D.role(user)=="medic" and 6 or 4)
                m.dqValue=c.price m.dqState="fresh"
                local id=tostring(i:getID())
                s.samples[id]=m.dqExpireHour s.values[id]=c.price
            end
            if D.give(user:getInventory(),i) then
                c.opened=true
                D.log("open",c.id.." "..kind.." id="..i:getID().." expiry="..tostring(m.dqExpireHour))
                if ZombRand(100)<15 then D.give(user:getInventory(),"Base.WalkieTalkie5") end
                removeOld(D.square(c),{})
            end
            break
        end
    end
    s.opening=nil s.endOpen=nil s.opener=nil D.sync()
end

Events.LoadGridsquare.Add(D.guard("DQ_NightServer.LoadGridsquare",function(q)
    local list=q:getObjects()
    for j=0,list:size()-1 do
        if list:get(j):getName()=="DQ_Night" then
            local active={}
            for _,c in ipairs(D.state().nightCrates) do active[c.id]=not c.opened end
            removeOld(q,active)
            return
        end
    end
end))
