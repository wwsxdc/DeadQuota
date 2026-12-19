if not isServer() then return end
require "DQ_State"
local D=DQ
D.actions=D.actions or {}
local A=D.actions

function D.free(a)
    local q=D.square(a)
    return q and q:getFloor() and q:isFree(false) and q:isOutside()
end

require "DQ_Collision"
-- Remove invisible blockers from pre-0.5 saves.
function D.unblock(q,key)
    if not q then return end
    local list=q:getObjects()
    for i=list:size()-1,0,-1 do
        local o=list:get(i)
        if o:getModData().dqBlock==key then pcall(function() q:transmitRemoveItemFromSquare(o) q:RemoveTileObject(o) end) end
    end
end

function D.container(a,tag,terminal)
    local q=D.square(a)
    if not q then return end
    local list=q:getObjects()
    for i=0,list:size()-1 do
        local o=list:get(i)
        if o:getModData().dqTag==tag then return o:getContainer() or terminal end
    end
    if not D.free(a) then return end
    local o=D.newProp(q,terminal and D.Config.sprites.terminal or D.Config.sprites.pod,tag)
    o:getModData().dqTag=tag
    local c
    if not terminal then
        if instanceItem then c=ItemContainer.new("crate",q,o) else c=ItemContainer.new("crate",q,o,1,1) end
        c:setCapacity(100)
        c:setExplored(true)
        o:setContainer(c)
    end
    D.publishProp(q,o)
    return c or true
end

function D.give(c,item)
    local i=c:AddItem(item)
    if i and sendAddItemToContainer then sendAddItemToContainer(c,i) end
    return i
end

function D.point(f,min,max)
    local angle=ZombRand(6283)/1000
    local r=ZombRand(min+1,max)
    return {x=f.x+math.floor(r*math.cos(angle)+0.5),y=f.y+math.floor(r*math.sin(angle)+0.5),z=0}
end

function A.PlaceFOB(p,a,s)
    if s.fob.initialized or a.z~=0 or type(a.x)~="number" or type(a.y)~="number" then return end
    if not (D.dist(D.pos(p),a)<=3) or a.x~=math.floor(a.x) or a.y~=math.floor(a.y) then return end
    if D.dist(a,D.Config.base)>18 then return D.alert("База только у северной заправки",p) end
    local pod={x=a.x+1,y=a.y,z=0}
    if not D.free(a) or not D.free(pod) then return D.alert("Нужны две свободные клетки на улице",p,nil,"space") end
    if not D.container(pod,"DQ_Pod") or not D.container(a,"DQ_Terminal",true) then return end
    D.log("place",p:getOnlineID())
    local ops={D.P.set("fob",{x=a.x,y=a.y,z=0,initialized=true}),D.P.set("pod",pod)}
    if not s.finish then ops[#ops+1]=D.P.set("finish",D.now()+240-D.hour()) end
    D.patch(ops)
    D.start(s,1,D.now())
    D.sync()
end

function A.SubmitContainer(p,a,s)
    local b=s.pod
    if not D.near(p,b,5) or b.x~=a.x or b.y~=a.y or b.z~=a.z then return end
    local c=D.container(b,"DQ_Pod")
    if not c then return D.alert("Ящик недоступен",p,nil,"unavailable") end
    local total=0
    local ops={}
    D.each(c:getItems(),function(i)
        local kind=i:getFullType()
        if D.starter(i) then return end
        local v=D.Config.prices[kind]
        local fresh=true
        local key=tostring(i:getID())
        if kind=="DeadQuota.BioSample" then
            local expiry=s.samples[key]
            if not expiry then return end
            fresh=expiry>D.now()
            v=fresh and (s.values[key] or 400) or 120
        end
        if v and not (instanceof(i,"InventoryContainer") and i:getInventory():getItems():size()>0) then
            c:Remove(i)
            sendRemoveItemFromContainer(c,i)
            if kind=="DeadQuota.BioSample" then
                ops[#ops+1]=D.P.delk("samples",key) ops[#ops+1]=D.P.delk("values",key) ops[#ops+1]=D.P.delk("chilled",key)
            end
            D.log("submit",kind.." value="..v.." id="..key)
            total=total+v
            if fresh and kind=="DeadQuota."..(s.requiredSpecial or "") then
                ops[#ops+1]=D.P.add("deliveredSpecialCount",1)
            end
        end
    end)
    ops[#ops+1]=D.P.add("quotaProgress",total) ops[#ops+1]=D.P.add("credits",total)
    D.patch(ops)
    D.alert("Принято на "..total.." очк.",p,nil,"submitted="..total)
    D.sync()
end

function A.BuySupply(p,a,s)
    local id=a.itemId
    local shop=D.Config.Shop[id]
    if not shop or not D.near(p,s.fob,5) then return end
    local function reject(msg) D.alert(msg,p,nil,"shop-error") end
    if s.credits<shop.price then return reject("Недостаточно кредитов") end
    local used=D.field().used
    local key=tostring(id)
    if shop.limit and (used[key] or 0)>=shop.limit then return reject("Лимит до 06:00 исчерпан") end
    if shop.upgrade then
        if s[shop.upgrade] or shop.upgrade=="fast" then return end
        D.patch{D.P.set(shop.upgrade,true)}
    else
        local c=D.findPod(s.pod)
        if not c then return reject("Нет приёмного ящика") end
        local batch={}
        for _,kind in ipairs(shop.items) do
            local i=D.makeItem(kind)
            if not i then return reject("Нет товара") end
            i:getModData().DQ_Bought=true
            if kind=="DeadQuota.Jammer" then i:getModData().dqCharged=true end
            table.insert(batch,i)
        end
        if not D.stock(c,batch) then return reject("Освободите место в ящике") end
        if shop.limit then used[key]=(used[key] or 0)+1 end
    end
    D.alert(shop.upgrade and "Улучшение установлено" or "Заказ в приёмном ящике",p,nil,"shop-ok")
    D.patch{D.P.add("credits",-shop.price)}
    D.log("purchase","item="..id.." cost="..shop.price)
    D.sync()
end

-- a landed supply drop is the black night-crate prop with a blocker; it disappears when the cargo is claimed
local function dropObject(c)
    local q=D.square(c)
    if not q then return end
    local list=q:getObjects()
    for i=0,list:size()-1 do
        if list:get(i):getModData().dqDrop==c.id then return list:get(i),q end
    end
    return nil,q
end
local function placeDrop(c)
    local o,q=dropObject(c)
    if o or not q then return end
    o=D.newProp(q,D.Config.sprites.night,"DQ_Drop")
    o:getModData().dqDrop=c.id
    D.publishProp(q,o)
end
local function removeDrop(c)
    local o,q=dropObject(c)
    if q then D.unblock(q,"drop:"..c.id) end
    if o and q then pcall(function() q:transmitRemoveItemFromSquare(o) q:RemoveTileObject(o) end) end
end

function D.deliveryStep(s,t)
    for j,c in ipairs(s.drops) do
        if c.landed then placeDrop(c) end
        if not c.landed and t>=c.due then
            placeDrop(c)
            D.patch{D.P.set("drops.#"..j..".landed",true)}
            D.log("land",c.id)
            if c.kind==5 then D.markSound(c.x,c.y,0) addSound(nil,c.x,c.y,0,85,100) end
            D.sync()
            D.send(nil,"DropPodSpawned",{x=c.x,y=c.y,id=c.id})
        end
    end
end

function A.Claim(p,a,s)
    for j,c in ipairs(s.drops) do
        if c.id==a.id and c.landed and D.near(p,c,3) then
            local items=D.Config.Shop[c.kind].items
            local cur=c.cursor                       -- local copy: State is only changed through patches
            while cur<=#items do
                local kind=items[cur]
                local i
                if instanceItem then i=instanceItem(kind) else i=InventoryItemFactory.CreateItem(kind) end
                if not i then return end
                if c.kind==8 then i:getModData().dqCharged=true end
                local inv=p:getInventory()
                if not inv:AddItem(i) then return D.alert("Освободите место для груза",p) end
                cur=cur+1
                D.patch{D.P.set("drops.#"..j..".cursor",cur)}
                D.log("claim",c.id.." player="..p:getOnlineID().." "..kind.." id="..i:getID())
                if sendAddItemToContainer then sendAddItemToContainer(inv,i) end
            end
            removeDrop(c)
            D.patch{D.P.removeAt("drops",j)}
            D.sync()
            D.alert(c.kind==8 and "Глушилка получена. Включите её на базе" or "Груз в инвентаре",p,nil,"claimed")
            return
        end
    end
end

function A.ActivateJammer(p,a,s)
    if s.jammerActiveTonight or not D.near(p,s.fob,5) then return end
    local inv=p:getInventory()
    local items=inv:getItems()
    for j=0,items:size()-1 do
        local i=items:get(j)
        if i:getFullType()=="DeadQuota.Jammer" and i:getModData().dqCharged then
            i:getModData().dqCharged=false
            inv:Remove(i)
            D.patch{D.P.set("jammerActiveTonight",true)}
            sendRemoveItemFromContainer(inv,i)
            D.log("jammer",p:getOnlineID())
            D.sync()
            return D.alert("До рассвета новые Крикуны не появятся",nil,nil,"jammer")
        end
    end
    D.alert("Нужна новая глушилка в основном инвентаре",p)
end

function A.CloseCycleEarly(p,a,s)
    if D.near(p,s.fob,5) and not s.beacon then D.close(s,true) end
end
function A.StartExtraction(p,a,s)
    if D.near(p,s.fob,5) and not s.beacon and s.sites[1].burnt and s.sites[2].burnt then
        D.log("beacon",p:getOnlineID()) D.patch{D.P.set("beacon",true)} D.sync()
        D.alert("Удерживайте базу 420 секунд",nil,"DQ_Siren")
    end
end
function A.BuyUpgrade(p,a,s)
    local v=D.Config.Shop[a.itemId]
    if v and v.upgrade then A.BuySupply(p,a,s) end
end

function A.UseSupply(p,a,s)
    if a.kind~="Serum" and a.kind~="Stimulant" then return end
    local item=p:getInventory():getFirstTypeRecurse("DeadQuota."..a.kind)
    if not item then return end
    local c=item:getContainer()
    if not c then return end
    if a.kind=="Serum" then
        local body=p:getBodyDamage()
        body:setInfected(false)
        body:setInfectionTime(-1)
        D.each(body:getBodyParts(),function(part) part:SetInfected(false) end)
    else
        if D.role(p)~="medic" then D.patch{D.P.setk("crash",p:getUsername(),D.now()+0.5)} end
        local stats=p:getStats()
        if CharacterStat then stats:set(CharacterStat.ENDURANCE,1) else stats:setEndurance(1) end
    end
    c:Remove(item)
    sendRemoveItemFromContainer(c,item)
    D.log("use",a.kind)
    D.alert("Применено / "..a.kind,p,nil,"used="..a.kind)
end
return D

