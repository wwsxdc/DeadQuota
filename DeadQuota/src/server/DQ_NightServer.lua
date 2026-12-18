if not isServer() then return end
require "DQ_QuotaServer"
local D=DQ

local function removeOld(q,active)
    local objects=q:getObjects()
    for j=objects:size()-1,0,-1 do
        local o=objects:get(j)
        if o:getName()=="DQ_Night" and not active[o:getModData().dqNight] then q:transmitRemoveItemFromSquare(o) end
    end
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
                        if D.free(b) and D.dist(b,D.state().fob)>=150 and D.dist(b,D.state().fob)<=450 then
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
    if D.night(h) then
        if not s.inNight then
            s.inNight=true
            for j=1,ZombRand(2,4) do
                local c=D.point(s.fob,150,450)
                s.serial=s.serial+1
                c.id="night_"..s.serial
                c.dx=ZombRand(-35,36) c.dy=ZombRand(-35,36)
                c.lootType=j==1 and "BlackBox" or "BioSample"
                c.opened=false
                table.insert(s.nightCrates,c)
            end
            D.alert("Ночные грузы до 06:00. ПКМ / Навигация",nil,nil,"night")
            D.sync()
        end
        for _,c in ipairs(s.nightCrates) do if not c.opened then materialize(c) end end
    elseif s.inNight then
        for _,c in ipairs(s.nightCrates) do
            local q=D.square(c)
            if q then removeOld(q,{}) end
        end
        D.log("dawn","cleanup")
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
D.actions.OpenNightCrate=function(p,a,s)
    if not D.night(D.hour()) then return end
    for _,c in ipairs(s.nightCrates) do
        if c.id==a.crateId and c.placed and not c.opened and D.near(p,c,3) then
            local q=D.square(c)
            if not q then return end
            local found=false
            D.each(q:getObjects(),function(o) if o:getModData().dqNight==c.id then found=true end end)
            if not found then return end
            local kind="DeadQuota."..c.lootType
            local i
            if instanceItem then i=instanceItem(kind) else i=InventoryItemFactory.CreateItem(kind) end
            if not i then return end
            local m=i:getModData()
            if c.lootType=="BioSample" then
                m.dqExpireHour=D.now()+4
                m.dqState="fresh"
                s.samples[tostring(i:getID())]=m.dqExpireHour
            end
            D.log("open",c.id.." "..kind.." id="..i:getID().." expiry="..tostring(m.dqExpireHour))
            c.opened=true
            if instanceItem then D.give(p:getInventory(),i) else p:sendObjectChange("addItem",{item=i}) end
            D.sync()
            removeOld(q,{})
            return
        end
    end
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
