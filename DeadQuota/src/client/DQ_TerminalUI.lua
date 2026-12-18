require "DQ_Navigation"
require "ISUI/ISPanel"
require "ISUI/ISButton"
local D=DQ
local Panel=ISPanel:derive("DQTerminal")

local function send(cmd,a) D.request(cmd,a) end

local function submit()
    local s=D.client
    if s.ready then send("SubmitContainer",{x=s.x+1,y=s.y,z=s.z}) end
end

local details={
    "Канистра бензина","Коробка 9 мм","Бинт, игла, антибиотики и стимулятор",
    "Отвёртка, скотч и ключ","Будильник. Шум при посадке","Фонарь и батарейка",
    "Глушитель","После получения включите на базе","Точные координаты сразу","Снимает заражение"}
local icons={"Crate","Crate","Stimulant","Crate","Crate","Crate","Suppressor","Jammer","BlackBox","Serum"}
function Panel:createChildren()
    ISPanel.createChildren(self)
    local function button(x,y,w,h,title,fn)
        local b=ISButton:new(x,y,w,h,title,self,fn)
        b:initialise()
        b.backgroundColor={r=0.075,g=0.18,b=0.19,a=1}
        b.backgroundColorMouseOver={r=0.10,g=0.36,b=0.34,a=1}
        b.borderColor={r=0.23,g=0.53,b=0.49,a=0.65}
        self:addChild(b)
        return b
    end
    button(724,12,34,28,"X",function() self:removeFromUIManager() D.panel=nil end)
    button(20,257,310,32,"Сдать содержимое ящика",submit)
    self.jam=button(20,343,310,30,"Включить глушилку до рассвета",function() send("ActivateJammer") end)
    self.beacon=button(20,495,310,32,"Включить маяк",function() send("Beacon") end)
    self.shop={}
    for i,v in ipairs(D.Config.Shop) do
        local id=i
        self.shop[i]=button(677,87+(i-1)*44,75,32,tostring(v.price),function() send("BuySupply",{itemId=id}) end)
    end
end

function Panel:render()
    local s=D.client
    if not s.ready then return end
    local function row(x,y,str,c,font)
        local r,g,b=0.85,0.92,0.92
        if c==1 then r,g,b=0.39,0.91,0.78 elseif c==2 then r,g,b=1,0.79,0.38 elseif c==3 then r,g,b=0.62,0.73,0.77 end
        self:drawText(str,x,y,r,g,b,1,font or UIFont.Small)
    end
    self:drawRect(0,0,778,3,1,0.25,0.8,0.67)
    self:drawRect(348,56,1,477,1,0.14,0.29,0.30)
    row(20,13,"DEADQUOTA    /    FOB",1,UIFont.Medium)
    row(245,16,"X "..s.x.."   Y "..s.y,3)
    row(508,13,"Кредиты    "..s.credits,2,UIFont.Medium)
    row(20,58,"ЦИКЛ   "..s.cycle.." / 5",1)
    row(181,58,"Осталось "..math.max(0,math.ceil(s.cycleEndHour-D.now())).." ч",3)
    row(20,86,"Квота    "..s.quotaProgress.." / "..s.quotaTarget,2,UIFont.Medium)
    self:drawRect(20,118,310,7,1,0.14,0.22,0.24)
    self:drawRect(20,118,310*math.min(1,s.quotaProgress/s.quotaTarget),7,1,0.3,0.83,0.68)
    row(20,137,"Спецгруз   "..(D.names[s.requiredSpecial] or "не требуется")..(s.requiredSpecial and "   "..s.deliveredSpecialCount.."/"..s.requiredSpecialCount or ""))
    row(20,164,"Мутации   "..(s.activeMutations~="" and s.activeMutations or "нет"),3)
    row(20,199,"СДАЧА ГРУЗА",1)
    row(20,224,"Ящик рядом с FOB   X "..(s.x+1).."   Y "..s.y)
    row(20,309,s.jammerActiveTonight and "Новые Крикуны заблокированы" or "Крикуны активны с 21:00 до 06:00",2)
    self.jam:setEnable(not s.won and not s.jammerActiveTonight)
    row(20,392,"НОЧНЫЕ ЦЕЛИ    /    "..s.nightCrates,1)
    row(20,416,s.radarUpgraded and "Радар даёт точную позицию" or "Погрешность до 35 клеток по каждой оси",3)
    row(20,437,"ПКМ / Навигация для выбора цели",3)
    row(20,467,s.won and "Эвакуация завершена" or s.beacon and "Удерживайте базу   "..s.remaining.." с" or "Маяк доступен при сдаче квоты цикла 5",2)
    self.beacon:setEnable(s.cycle==5 and not s.beacon and not s.won and s.quotaProgress>=s.quotaTarget)
    row(368,58,"СНАБЖЕНИЕ    /    Сброс за 25 с    /    Радар сразу",1)
    for i,b in ipairs(self.shop) do
        local v=D.Config.Shop[i]
        local y=83+(i-1)*44
        local tex=D.icon(icons[i])
        if tex then self:drawTextureScaled(tex,365,y+3,33,33,1,1,1,1) end
        row(407,y,v.name)
        row(407,y+18,details[i],3)
        b:setEnable(not s.won and s.credits>=v.price and not (i==9 and s.radarUpgraded) and not (i==8 and s.jammerActiveTonight))
    end
end

function D.openTerminal()
    send("RequestSync")
    if D.panel then return end
    local w=Panel:new(math.max(0,(getCore():getScreenWidth()-778)/2),math.max(0,(getCore():getScreenHeight()-550)/2),778,550)
    w.backgroundColor={r=0.03,g=0.07,b=0.07,a=0.97}
    w.moveWithMouse=true
    w:initialise()
    w:addToUIManager()
    D.panel=w
end

Events.OnFillWorldObjectContextMenu.Add(D.guard("DQ_TerminalUI.OnFillWorldObjectContextMenu",function(index,menu,objects,test)
    if test or index~=0 then return end
    local p=getSpecificPlayer(index)
    local s=D.client
    menu:addOption("DeadQuota / Отметить проблему",nil,function()
        D.log("feedback","local")
        send("Mark")
    end)
    if s.ready then
        for _,kind in ipairs({"Serum","Stimulant"}) do
            if p:getInventory():containsTypeRecurse("DeadQuota."..kind) then
                menu:addOption(kind=="Serum" and "Ввести сыворотку" or "Применить стимулятор",nil,function(_,k) send("UseSupply",{kind=k}) end,kind)
            end
        end
    end
    if s.ready==nil then menu:addOption("DeadQuota / Sync",nil,function(_,cmd,a) send(cmd,a) end,"RequestSync") return end
    if not s.ready then
        local q=objects[1] and objects[1]:getSquare()
        if q then menu:addOption("Установить FOB",nil,function(_,cmd,a) send(cmd,a) end,"PlaceFOB",D.pos(q)) end
    elseif D.near(p,s,5) then
        menu:addOption("Терминал FOB",nil,D.openTerminal)
        menu:addOption("Сдать груз",nil,submit)
    end
    if s.ready then
        local opt=menu:addOption("DeadQuota / Навигация",nil,nil)
        local sub=ISContextMenu:getNew(menu)
        menu:addSubMenu(opt,sub)
        for _,v in ipairs(D.routes) do
            sub:addOption(v.name.." / "..D.bearing(D.pos(p),v).." / "..D.status(v),nil,function(_,id) D.track=id end,v.id)
            if D.near(p,v,3) then
                if v.drop and v.landed then
                    menu:addOption("Забрать груз / "..v.name,nil,function(_,id) send("Claim",{id=id}) end,v.id)
                elseif v.night and not v.approx then
                    menu:addOption("Вскрыть / "..v.name,nil,function(_,id) send("OpenNightCrate",{crateId=id}) end,v.id)
                end
            end
        end
        sub:addOption("Скрыть указатель",nil,function() D.track="off" end)
    end
end))
