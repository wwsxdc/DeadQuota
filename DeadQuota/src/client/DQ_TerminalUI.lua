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

local green={0.4,0.85,0.45}
local amber={0.85,0.62,0.22}
local red={0.8,0.25,0.25}
local muted={0.46,0.63,0.49}
local tabs={"СВОДКА / КВОТА","СНАБЖЕНИЕ","СДАЧА ГРУЗА","РАЗВЕДКА"}
local cats={"Вода / Еда","Медицина","Оперативное","Инструменты","Оружие"}
local catalog={{},{},{},{},{}}
for id,v in ipairs(D.Config.Shop) do
    if v.upgrade~="fast" then table.insert(catalog[v.category],id) end
end
local function sound(name)
    if D.Audio.enabled then getSoundManager():playUISound(name) end
end
local function pod(s)
    local q=D.square({x=s.x+1,y=s.y,z=s.z})
    if not q then return end
    local objs=q:getObjects()
    for j=0,objs:size()-1 do
        local o=objs:get(j)
        if o:getName()=="DQ_Pod" or o:getModData().dqTag=="DQ_Pod" then return o:getContainer() end
    end
end
function Panel:close()
    self:removeFromUIManager()
    D.panel=nil
end
function Panel:onMouseDown(x,y)
    for _,h in ipairs(self.hits) do
        if x>=h.x and x<h.x+h.w and y>=h.y and y<h.y+h.h then
            if h.disabled or (D.client.surge and h.y>50) then sound("DQ_SampleSpoiled") return true end
            sound("DQ_TerminalClick")
            h.action()
            return true
        end
    end
    return true
end
function Panel:onMouseWheel(delta)
    if self.page==2 or self.page==3 then
        self.offset=math.max(0,math.min(self.maxOffset or 0,self.offset+delta))
    end
    return true
end
function Panel:line(x,y,t,c,font)
    c=c or green
    self:drawText(tostring(t),x,y,c[1],c[2],c[3],1,font or UIFont.Small)
end
function Panel:button(x,y,w,h,t,action,active,disabled,c)
    local mx,my=self:getMouseX(),self:getMouseY()
    local hover=mx>=x and mx<x+w and my>=y and my<y+h
    local col=disabled and muted or c or green
    self:drawRect(x,y,w,h,(active and 0.26 or hover and 0.16 or 0.045),col[1],col[2],col[3])
    self:drawRectBorder(x,y,w,h,(hover or active) and 0.9 or 0.27,col[1],col[2],col[3])
    self:line(x+8,y+math.floor((h-18)/2),t,col)
    table.insert(self.hits,{x=x,y=y,w=w,h=h,action=action,disabled=disabled})
end
local preview={}
local function card(id,v)
    if not preview[id] then
        local info={weight=0}
        for _,k in ipairs(v.items) do
            local item=D.makeItem(k)
            if item then
                info.tex=info.tex or item:getTex()
                info.weight=info.weight+item:getUnequippedWeight()
            end
        end
        info.tex=info.tex or D.icon("FieldGPS")
        preview[id]=info
    end
    return preview[id]
end
function Panel:market(s)
    for i,t in ipairs(cats) do
        local j=i
        self:button(205+110*(i-1),86,108,32,t,function() self.cat=j self.offset=0 self.selected=nil end,self.cat==j)
    end
    local ids=catalog[self.cat]
    self.maxOffset=math.max(0,#ids-9)
    self.selected=self.selected or ids[1]
    for j=1,9 do
        local id=ids[j+self.offset]
        if id then
            local v=D.Config.Shop[id]
            local y=130+33*(j-1)
            local sold=(v.limit and (s["used"..id] or 0)>=v.limit) or (v.upgrade and s[v.upgrade])
            self:button(205,y,284,31,v.name,function() self.selected=id end,self.selected==id,false,sold and red or green)
            self:line(426,y+6,sold and "--" or v.price.." CR",amber)
        end
    end
    self:line(208,437,(self.offset+1).." - "..math.min(#ids,self.offset+9).." / "..#ids.."    [ ".."колесо мыши".." ]",muted)
    local id=self.selected
    local v=D.Config.Shop[id]
    local info=card(id,v)
    self:drawRectBorder(503,130,250,294,0.45,0.4,0.85,0.45)
    if info.tex then self:drawTextureScaled(info.tex,595,145,64,64,1,1,1,1) end
    self:line(520,219,v.name,green,UIFont.Medium)
    self:line(520,251,v.desc,muted)
    self:line(520,277,v.upgrade and "Модуль базы" or string.format("%.2f kg",info.weight))
    local left=v.limit and v.limit-(s["used"..id] or 0)
    self:line(520,302,left and "Лимит  ["..left.."/"..v.limit.."]    06:00" or "Без лимита",left==0 and red or green)
    self:line(520,328,v.price.." CR",amber,UIFont.Medium)
    local installed=v.upgrade and s[v.upgrade]
    local missing=not v.upgrade and not pod(s)
    self:button(519,370,218,38,installed and "УСТАНОВЛЕНО" or left==0 and "НЕТ В НАЛИЧИИ" or "[  ЗАКАЗАТЬ  ]",function()
        send(v.upgrade and "BuyUpgrade" or "BuySupply",{itemId=id})
    end,false,installed or missing or left==0 or s.credits<v.price,amber)
    self:line(504,437,missing and "Ящик не найден" or s.credits<v.price and "Недостаточно кредитов" or "Доставка в ящик FOB",amber)
end
function Panel:cargo(s)
    local c=pod(s)
    self:line(211,95,"СКАНИРОВАНИЕ  //  DROP POD",green,UIFont.Medium)
    if not c then self:line(211,151,"Ящик не найден",amber) return end
    local total,rows=0,{}
    D.each(c:getItems(),function(i)
        local price=D.price(i)
        if price and not (instanceof(i,"InventoryContainer") and i:getInventory():getItems():size()>0) then
            table.insert(rows,{name=i:getDisplayName(),price=price})
            total=total+price
        end
    end)
    self.maxOffset=math.max(0,#rows-9)
    self.offset=math.min(self.offset,self.maxOffset)
    if total==0 then self:line(211,156,"Положите груз для квоты в ящик рядом с FOB",muted) end
    for j=1,9 do
        local row=rows[self.offset+j]
        if row then
            self:line(211,114+j*26,row.name)
            self:line(665,114+j*26,"+"..row.price.." CR",amber)
        end
    end
    self:line(211,371,"ИТОГО   "..#rows.."   /   +"..total.." CR",amber,UIFont.Medium)
    self:button(210,409,314,40,"[  ПОДТВЕРДИТЬ СДАЧУ  ]",submit,false,total==0)
end
function Panel:summary(s)
    self:line(211,90,"ЦИКЛ   "..s.cycle.." / 3      "..math.max(0,math.ceil(s.cycleEndHour-D.now())).." ч до конца цикла",green,UIFont.Medium)
    self:drawRect(211,128,535,7,0.18,0.4,0.85,0.45)
    self:drawRect(211,128,535*math.min(1,s.quotaProgress/math.max(1,s.quotaTarget)),7,0.91,0.4,0.85,0.45)
    self:line(211,154,"Спецгруз   "..(D.names[s.requiredSpecial] or "не требуется").."    "..s.deliveredSpecialCount.."/"..s.requiredSpecialCount,amber)
    self:line(211,182,"До стерилизации   "..math.max(0,math.ceil(s.finish-D.now())).." ч",amber)
    for j,b in ipairs(D.Config.sites) do
        local clear=s["burn"..j]
        self:line(211,198+j*31,"ОЧАГ 0"..j.."       "..b.x.." / "..b.y.."       "..(clear and "Зачищен" or "Угроза "..s["heat"..j].." / 3"),clear and green or red)
    end
    self:line(211,302,s.jammerActiveTonight and "Глушилка включена" or "Крикуны активны с 21:00 до 06:00",muted)
    self:line(211,333,s.won and "Эвакуация завершена" or s.beacon and "Удерживайте базу   "..s.remaining.." с" or "Для эвакуации выжгите оба очага",amber)
    self:button(211,382,174,42,"Закрыть досрочно",function() send("CloseCycleEarly") end,false,s.cleared or s.beacon or s.quotaProgress<s.quotaTarget or s.deliveredSpecialCount<s.requiredSpecialCount)
    self:button(391,382,172,42,"Включить глушилку",function() send("ActivateJammer") end,false,s.jammerActiveTonight)
    self:button(569,382,174,42,"Включить маяк",function() send("StartExtraction") end,false,not s.burn1 or not s.burn2 or s.beacon)
end
function Panel:intel(s)
    self:line(211,89,"ДНЕВНЫЕ ЦЕЛИ   //   07:00",amber,UIFont.Medium)
    self:line(211,128,"Выберите квадрат для GPS. Координаты примерные.",muted)
    local row=0
    for j=1,s.poiCount or 0 do
        local id=s["pid"..j]
        if not D.poiCleared[id] then
            row=row+1
            local t=string.format("%02d    %s    /    %.2f   %.2f",row,D.poiNames[s["pk"..j]],s["px"..j]/100,s["py"..j]/100)
            self:button(211,110+row*55,532,46,t,function() D.track=id end,D.track==id)
        end
    end
    if row==0 then self:line(211,165,"Активных точек нет. Новые появятся в 07:00.",muted) end
    self:line(211,403,"Маяк отряда слышен в радиусе 80 клеток.",green)
    self:line(211,430,"Возьмите GPS в руку. Частые сигналы означают, что вы рядом.",muted)
end
function Panel:render()
    self.hits={}
    local s=D.client
    if not s.ready or not getPlayer() or not D.near(getPlayer(),s,5) then self:close() return end
    self:drawRectBorder(2,2,776,516,0.6,0.36,0.4,0.34)
    self:drawRect(11,11,758,498,0.98,0.03,0.07,0.04)
    self:drawRectBorder(10,10,760,500,0.55,0.3,0.45,0.3)
    self:line(26,22,"FOB-09 // FIELD TERMINAL",green,UIFont.Medium)
    self:line(307,26,s.surge and "SIGNAL LOST" or s.locked and "LOCKED" or "UPLINK: ONLINE",(s.surge or s.locked) and red or green)
    self:line(464,25,s.credits.." CR",amber)
    self:line(572,25,s.quotaProgress.." / "..s.quotaTarget)
    self:button(705,19,49,29,"[ X ]",function() self:close() end)
    self:drawRect(25,63,730,1,0.4,0.4,0.85,0.45)
    if s.surge or s.locked then
        for j=1,55 do self:drawRect(20,70+ZombRand(420),740,1+ZombRand(4),0.14,0.45,0.61,0.47) end
        self:line(304,238,s.surge and "SIGNAL LOST" or "FOB LOCKED",red,UIFont.Large)
        return
    end
    for i,t in ipairs(tabs) do
        local j=i
        self:button(24,86+55*(i-1),166,46,"[0"..i.."] "..t,function() self.page=j self.offset=0 end,self.page==j)
    end
    self:line(30,404,"ROSEWOOD   /   KY",muted)
    self:line(30,432,string.format("%.2f   %.2f",s.x/100,s.y/100),green)
    if self.page==1 then self:summary(s) elseif self.page==2 then self:market(s) elseif self.page==3 then self:cargo(s) else self:intel(s) end
    self:drawRect(25,466,730,1,0.4,0.4,0.85,0.45)
    self:line(29,477,"ESC  /  ".."Выход",muted)
    self:line(205,477,D.untilTime and D.sec()<D.untilTime and D.message or "DQ   //   FIELD LINK   0.5",amber)
    for y=12,507,3 do self:drawRect(12,y,756,1,0.06,0,0,0) end
end
function D.openTerminal()
    send("RequestSync")
    if D.panel then return end
    local w=Panel:new(math.max(0,(getCore():getScreenWidth()-780)/2),math.max(0,(getCore():getScreenHeight()-520)/2),780,520)
    w.backgroundColor={r=0.08,g=0.09,b=0.08,a=0.96}
    w.page=1 w.cat=1 w.offset=0 w.hits={}
    w:initialise()
    w:addToUIManager()
    D.panel=w
end
Events.OnKeyPressed.Add(function(key)
    if D.panel and key==Keyboard.KEY_ESCAPE then D.panel:close() end
end)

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
