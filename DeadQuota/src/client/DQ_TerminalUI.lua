require "DQ_Navigation"
require "DQ_OpenAction"
require "ISUI/ISPanel"
require "ISUI/ISButton"
local D=DQ
local Panel=ISPanel:derive("DQTerminal")

local function send(cmd,a) D.request(cmd,a) end

local function submit()
    local s=D.client
    if s.ready then send("SubmitContainer",{x=s.x+1,y=s.y,z=s.z}) end
end

local pages={{11,12,13,14,1,15,4,5,6},{2,3,7,8,10,16,17,18,9}}
local icons={[3]="Stimulant",[7]="Suppressor",[8]="Jammer",[9]="BlackBox",[10]="Serum",[12]="SilentCutter",[13]="HotwireKit",[16]="ThermiteRig",[17]="Chute",[18]="BioSample"}
local details={"Три полные канистры","Коробка 9 мм","Бинт, игла, антибиотики и 3 стимулятора","Аккумулятор, ключ, отвёртка и 2 скотча","Будильник шумит при приземлении","Фонарь и батарейка","Гасит эффект переклички","После получения включите на базе","Координаты без погрешности","Снимает заражение","Батончик, шоколад, вода","Тихое вскрытие за 4 секунды","Одно применение за рулём","Лом и бита","Маска и два фильтра","20 кг / установите в центре очага","Постоянно / все следующие заказы","Разово +2 ч каждому свежему образцу"}
local phases={"Чистое окно","Смена фронта","Кризис сектора","Стерилизация"}
function Panel:createChildren()
    ISPanel.createChildren(self)
    local function button(x,y,w,h,title,fn)
        local b=ISButton:new(x,y,w,h,title,self,fn)
        b:initialise()
        b:setSound("activate","DQ_TerminalClick")   -- replaces the vanilla UIActivateButton click
        b.backgroundColor={r=0.075,g=0.18,b=0.19,a=1}
        b.backgroundColorMouseOver={r=0.10,g=0.36,b=0.34,a=1}
        b.borderColor={r=0.23,g=0.53,b=0.49,a=0.65}
        self:addChild(b)
        return b
    end
    self.page=1
    button(822,13,32,28,"X",function() self:removeFromUIManager() D.panel=nil end)
    self.submit=button(20,196,160,32,"Сдать груз",submit)
    self.early=button(188,196,204,32,"Закрыть досрочно",function() send("CloseCycleEarly") end)
    self.jam=button(20,490,372,31,"Включить глушилку до рассвета",function() send("ActivateJammer") end)
    self.beacon=button(20,529,372,31,"Включить маяк",function() send("StartExtraction") end)
    self.tabs={}
    for j,title in ipairs({"Снаряжение","Бой и улучшения"}) do
        local k=j
        self.tabs[k]=button(432+(k-1)*214,64,207,31,title,function() self.page=k end)
    end
    self.shop={}
    for i=1,9 do
        local ix=i
        self.shop[i]=button(777,111+(i-1)*48,72,33,"",function()
            local id=pages[self.page][ix]
            send(D.Config.Shop[id].upgrade and "BuyUpgrade" or "BuySupply",{itemId=id})
        end)
    end
end
function Panel:render()
    local s=D.client
    if not s.ready then return end
    local function row(x,y,str,c,font)
        local r,g,b=0.87,0.93,0.95
        if c==1 then r,g,b=0.39,0.91,0.78 elseif c==2 then r,g,b=1,0.79,0.38 elseif c==3 then r,g,b=0.64,0.75,0.78 elseif c==4 then r,g,b=1,0.4,0.24 end
        self:drawText(str,x,y,r,g,b,1,font or UIFont.Small)
    end
    self:drawRect(0,0,872,3,1,0.25,0.8,0.67)
    self:drawRect(413,58,1,506,1,0.14,0.29,0.30)
    row(20,16,"САНИТАР    /    FOB",1,UIFont.Medium)
    local left=math.max(0,math.ceil(s.finish-D.now()))
    row(256,16,"До стерилизации   "..math.floor(left/24).." д  "..(left%24).." ч",s.phase>=3 and 4 or 2,UIFont.Medium)
    row(634,16,"Кредиты   "..s.credits,1,UIFont.Medium)
    row(20,65,"ЦИКЛ    "..s.cycle.." / 3     "..phases[s.phase],1)
    row(297,65,s.cleared and "Закрыт" or math.max(0,math.ceil(s.cycleEndHour-D.now())).." ч",2)
    row(20,89,"Квота    "..s.quotaProgress.." / "..s.quotaTarget,2,UIFont.Medium)
    self:drawRect(20,119,372,6,1,0.14,0.22,0.24)
    self:drawRect(20,119,372*math.min(1,s.quotaProgress/s.quotaTarget),6,1,0.3,0.83,0.68)
    row(20,137,"Спецгруз   "..(D.names[s.requiredSpecial] or "не требуется")..(s.requiredSpecial and "   "..s.deliveredSpecialCount.."/"..s.requiredSpecialCount or ""))
    row(20,162,"Ящик   "..(s.x+1)..", "..s.y.."    /    Премия  +"..(D.Config.bases[s.cycle]/5),3)
    local active=not s.locked and not s.won
    self.submit:setEnable(active)
    self.early:setEnable(active and not s.cleared and not s.beacon and s.quotaProgress>=s.quotaTarget and s.deliveredSpecialCount>=s.requiredSpecialCount)
    row(20,245,"ОЧАГИ    /    Ночей с начала цикла  "..s.localNight.."    /    ПКМ",1)
    for j,b in ipairs(D.Config.sites) do
        row(20,248+j*23,j.."    "..b.x..", "..b.y.."     /     "..(s["burn"..j] and "Зачищен" or "Угроза "..s["heat"..j].." из 3"),s["burn"..j] and 1 or 2)
    end
    row(20,332,"МУТАЦИИ    /    Сканирование каждые 6 ч",1)
    for j,key in ipairs({"vehicle","melee","fire","firearm","blood"}) do
        row(20+((j-1)%2)*196,358+math.floor((j-1)/2)*23,D.labels[key].."   "..(s[key] or 0),(s[key] or 0)>0 and 2 or 3)
    end
    row(20,438,s.locked and "НЕТ ОТКЛИКА. Терминал заблокирован" or s.fails>0 and "Аварийный маяк. Снабжение урезано" or s.jammerActiveTonight and "Глушилка включена" or "Крикуны активны с 21:00 до 06:00",s.fails>0 and 4 or 3)
    row(20,462,s.won and "Эвакуация завершена" or s.beacon and "Удерживайте базу   "..s.remaining.." с" or "Для эвакуации выжгите оба очага",2)
    self.jam:setEnable(active and not s.jammerActiveTonight)
    self.beacon:setEnable(active and s.burn1 and s.burn2 and not s.beacon)
    for j,b in ipairs(self.tabs) do b.backgroundColor.g=self.page==j and 0.39 or 0.16 end
    for j,b in ipairs(self.shop) do
        local id=pages[self.page][j]
        local v=D.Config.Shop[id]
        local y=106+(j-1)*48
        local tex=D.icon(icons[id] or "Crate")
        if tex then self:drawTextureScaled(tex,433,y+3,36,36,1,1,1,1) end
        row(480,y,v.name,v.upgrade and 1 or 0)
        row(480,y+19,details[id],3)
        local installed=v.upgrade and s[v.upgrade]
        b:setTitle(installed and "OK" or tostring(v.price))
        b:setEnable(active and s.credits>=v.price and not installed and not (id==8 and s.jammerActiveTonight))
    end
    row(434,547,"Сброс за "..(s.fast and 8 or 25).." с    /    Улучшения действуют сразу",1)
end

function D.openTerminal()
    send("RequestSync")
    if D.panel then return end
    local w=Panel:new(math.max(0,(getCore():getScreenWidth()-872)/2),math.max(0,(getCore():getScreenHeight()-580)/2),872,580)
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
        local v=p:getVehicle()
        if v and v:getDriver()==p then
            menu:addOption("Подключить зажигание",nil,function() send("Hotwire") end)
            menu:addOption("Ремонт двигателя / скотч",nil,function() send("Patch") end)
        end
        if D.role(p)=="medic" then
            D.each(getOnlinePlayers(),function(other)
                if D.near(p,D.pos(other),3) then
                    menu:addOption("Стерильная повязка / "..other:getUsername(),nil,function(_,id) send("Dress",{id=id}) end,other:getOnlineID())
                end
            end)
        end
        for j,b in ipairs(D.Config.sites) do
            if D.near(p,b,6) and not s["burn"..j] then
                if s.rig==j and s.jam then menu:addOption("Перезапустить термит / 5 с",nil,function() ISTimedActionQueue.add(DQFixAction:new(p,{x=b.x,y=b.y,z=0})) end)
                elseif not s.rig then menu:addOption("Установить термит",nil,function(_,id) send("PlaceThermite",{id=id}) end,j) end
            end
        end
        local opt=menu:addOption("DeadQuota / Навигация",nil,nil)
        local sub=ISContextMenu:getNew(menu)
        menu:addSubMenu(opt,sub)
        for _,v in ipairs(D.routes) do
            -- direction and distance only with the Field GPS in a hand; without it the menu lists the targets and their state
            local where=(D.gpsHeld and D.gpsHeld(p)) and (" / "..D.bearing(D.pos(p),v)) or ""
            sub:addOption(v.name..where.." / "..D.status(v),nil,function(_,id) D.track=id end,v.id)
            if D.near(p,v,3) then
                if v.drop and v.landed then
                    menu:addOption("Забрать груз / "..v.name,nil,function(_,id) send("Claim",{id=id}) end,v.id)
                elseif v.night and not v.approx then
                    menu:addOption("Вскрыть / "..v.name,nil,function(_,id)
                        local dur,loud=D.crateMode(p)
                        if dur then
                            ISTimedActionQueue.add(DQOpenCrateAction:new(p,id,{x=v.x,y=v.y,z=v.z or 0},dur,loud))
                        else
                            send("OpenNightCrate",{crateId=id})   -- no tool: the server answers "need a crowbar or a cutter"
                        end
                    end,v.id)
                end
            end
        end
        sub:addOption("Скрыть указатель",nil,function() D.track="off" end)
    end
end))
