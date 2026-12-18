require "DQ_NetClient"
require "ISUI/ISPanel"
local D=DQ
local routes={}
D.routes=routes
D.names={BlackBox="Чёрный ящик",BioSample="Биообразец"}
local exact={}
function D.handlers.NightSignal(a)
    exact[a.id]=a
    for _,v in ipairs(routes) do
        if v.id==a.id then v.x=a.x v.y=a.y v.approx=false end
    end
end

function D.targets(s)
    routes={} D.routes=routes
    if not s.ready then D.track=nil exact={} return end
    local prev=D.latest or 0
    local found=D.track=="off"
    local function add(v)
        table.insert(routes,v)
        if v.id==D.track then found=true end
    end
    add({id="FOB",name="FOB",x=s.x,y=s.y,z=0})
    for j=1,s.dropCount or 0 do
        local id=s["di"..j]
        if id>prev then D.track=id prev=id end
        add({id=id,x=s["dx"..j],y=s["dy"..j],z=0,name=D.Config.Shop[s["dk"..j]].name,
            drop=true,due=D.sec()+s["dt"..j],landed=s["land"..j]})
    end
    D.latest=prev
    local keep={}
    for j=1,s.nightCrates or 0 do
        if not s["open"..j] then
            local id=s["id"..j]
            local hit=exact[id]
            keep[id]=hit
            add({id=id,name=D.names[s["loot"..j]],night=true,x=hit and hit.x or s["x"..j],
                y=hit and hit.y or s["y"..j],z=0,approx=not hit and not s.radarUpgraded})
        end
    end
    exact=keep
    if not found then D.track=(routes[2] or routes[1]).id end
end

function D.bearing(a,b)
    local dx=b.x-a.x local dy=b.y-a.y
    local x=dx-dy local y=(dx+dy)*0.5
    local r=math.ceil(math.sqrt(dx*dx+dy*dy))
    if r==0 then return "на месте" end
    local h=x>0 and "вправо" or "влево"
    local v=y>0 and "вниз" or "вверх"
    local dir
    if math.abs(x)<math.abs(y)*0.414 then dir=v
    elseif math.abs(y)<math.abs(x)*0.414 then dir=h
    else dir=v.."-"..h end
    return dir.."  "..r.." кл."
end

function D.status(b)
    if b.approx then return "район поиска" end
    if b.drop then
        if b.landed then return "на земле" end
        return "сброс через "..math.max(0,math.ceil(b.due-D.sec())).." с"
    end
    return b.night and "точный сигнал" or "база"
end

local HUD=ISPanel:derive("DQNav")
local icons={}
function D.icon(k)
    if not icons[k] then icons[k]=getTexture("media/textures/Item_DQ"..k..".png") end
    return icons[k]
end
HUD.render=D.guard("nav",function(self)
    local p=getPlayer()
    if not p or p:isDead() or D.panel then return end
    local a=D.pos(p)
    local cx=getCore():getScreenWidth()/2
    local function line(y,str,r,g,b)
        local width=getTextManager():MeasureStringX(UIFont.Small,str)+26
        self:drawRect(cx-width/2,y,width,23,0.84,0.025,0.06,0.07)
        self:drawTextCentre(str,cx,y+2,r,g,b,1,UIFont.Small)
    end
    if D.client.ready==false then
        line(95,"ПКМ на улице / Установить FOB     X "..a.x.."   Y "..a.y,0.5,1,0.85)
        return
    end
    local t=D.sec()
    for _,v in ipairs(routes) do
        if v.id==D.track then
            local tip=D.status(v)
            if a.z~=0 then tip="цель на земле"
            elseif D.near(p,v,3) and not v.approx and (not v.drop or v.landed) then
                tip=v.night and "ПКМ / Вскрыть" or v.drop and "ПКМ / Забрать" or "ПКМ / Терминал"
            end
            line(95,v.name.."    /    "..D.bearing(a,v).."    /    "..tip,1,0.83,0.45)
            line(119,"Вы  "..a.x..", "..a.y.."    /    Цель  "..v.x..", "..v.y.."    /    ПКМ  Навигация",0.6,0.95,0.88)
        end
        if (v.drop or v.night) and not v.approx and D.near(p,v,48) then
            local x=isoToScreenX(0,v.x+0.5,v.y+0.5,0)
            local y=isoToScreenY(0,v.x+0.5,v.y+0.5,0)
            local flying=v.drop and not v.landed
            local f=flying and math.min(1,math.max(0,(v.due-t)/D.Config.flight)) or 0
            local size=flying and 88 or 54
            self:drawRect(x-18,y-3,36,6,0.6,0.02,0.02,0.02)
            x=x+f*(100+24*math.sin(14*f))
            y=y-300*f
            local tex=D.icon(flying and "Chute" or "Crate")
            if tex then self:drawTextureScaled(tex,x-size/2,y-size,size,size,1,1,1,1) end
            self:drawTextCentre(v.name,x,y-size-19,1,0.84,0.48,1,UIFont.Small)
        end
    end
    for _,e in pairs(D.signals or {}) do
        if e.pos and e.pos.x and t-e.last<3 and D.near(p,e.pos,55) then
            line(144,(e.state=="charging" and "КРИКУН ГОТОВИТСЯ К КРИКУ" or "КРИКУН").."   /   "..D.bearing(a,e.pos),1,0.37,0.25)
            break
        end
    end
end)
local hud
Events.OnGameStart.Add(function()
    if not HUD.new then return end
    if hud then hud:removeFromUIManager() end
    hud=HUD:new(0,0,1,1)
    hud.background=false
    hud:initialise()
    hud:addToUIManager()
end)
return D
