if isServer() then return end
require "DQ_NetClient"
require "DQ_World"
require "ISUI/ISPanel"
local D=DQ

-- Field GPS: a small 90s handheld LCD in the bottom-right corner, shown ONLY while DeadQuota.FieldGPS is held in a hand.
-- Shows rounded coordinates (map units / 100), compass heading and, if one is tracked, the route target. Inside an active
-- outbreak the signal drops for a moment every couple of seconds (ERR / WEAK SIG).
local TYPE="DeadQuota.FieldGPS"
local Panel=ISPanel:derive("DQGPS")
local W,H=236,132
local DIRS={"N","NE","E","SE","S","SW","W","NW"}
local SCREEN_DIRS={"UP","UP-R","RIGHT","DN-R","DOWN","DN-L","LEFT","UP-L"}   -- direction on the screen towards the tracked target

local function held(p)
    for _,i in pairs({p:getPrimaryHandItem(),p:getSecondaryHandItem()}) do
        if i and i:getFullType()==TYPE then return true end
    end
    return false
end

D.gpsHeld=held     -- other UI (route menu) shows bearings and distances only while the GPS is in a hand

local ping=0
Events.OnTick.Add(function()
    local s=D.client
    if not s.bx or not D.Audio.enabled or D.sec()<ping then return end
    ping=D.sec()+0.5
    local p=getPlayer()
    if not p or p:isDead() or not held(p) then return end
    local r=D.dist(D.pos(p),{x=s.bx,y=s.by,z=0})
    if r<=80 then
        ping=D.sec()+0.35+r/28
        getSoundManager():playUISound("DQ_SampleBeep")
    end
end)
local function heading(p)
    local f=p:getForwardDirection()
    local deg=math.deg(math.atan2(f:getX(),-f:getY()))   -- 0 = north (-y), 90 = east (+x)
    deg=(deg+360)%360
    return DIRS[math.floor((deg+22.5)/45)%8+1],math.floor(deg+0.5)
end

local function inOutbreak(p)
    local s=D.client
    for j,b in ipairs(D.Config.sites) do
        if not s["burn"..j] and D.near(p,b,70) then return true end
    end
    return false
end

function Panel:render()
    local p=getPlayer()
    if not p or p:isDead() then return end
    -- case
    self:drawRect(0,0,W,H,1,0.12,0.13,0.09)
    self:drawRectBorder(0,0,W,H,1,0.04,0.045,0.03)
    self:drawRect(5,5,W-10,H-10,1,0.27,0.29,0.20)
    self:drawText("DQ-GPS  FIELD UNIT",12,8,0.14,0.15,0.10,1,UIFont.Small)
    -- lcd
    local x0,y0,w,h=14,28,W-28,78
    self:drawRect(x0-3,y0-3,w+6,h+6,1,0.08,0.09,0.07)
    self:drawRect(x0,y0,w,h,1,0.12,0.22,0.12)
    local g=0.62+0.08*math.sin(D.sec()*3)
    local weak=inOutbreak(p) and (D.sec()%2.6)<0.35
    local font=UIFont.Code
    if weak then
        self:drawText("ERR / WEAK SIG",x0+10,y0+8,0.35,0.7,0.35,0.95,font)
        self:drawText("-- . -  /  -- . -",x0+10,y0+30,0.25,0.5,0.25,0.8,font)
        self:drawText("HDG --",x0+10,y0+52,0.25,0.5,0.25,0.8,font)
    else
        self:drawText(string.format("X %6.1f",p:getX()/100),x0+10,y0+6,0.40,g+0.3,0.40,0.95,font)
        self:drawText(string.format("Y %6.1f",p:getY()/100),x0+10,y0+26,0.40,g+0.3,0.40,0.95,font)
        local dir,deg=heading(p)
        self:drawText(string.format("HDG %-2s %03d",dir,deg),x0+10,y0+48,0.35,g+0.25,0.35,0.9,font)
        local t
        for _,v in ipairs(D.routes or {}) do if v.id==D.track and not (v.poi and D.poiCleared and D.poiCleared[v.id]) then t=v end end
        if t then
            local a={x=p:getX(),y=p:getY()}
            local dx,dy=t.x-a.x,t.y-a.y
            local dist=math.floor(math.sqrt(dx*dx+dy*dy))
            -- isometric screen space: the way to walk as the player SEES it (map north is up-right on screen, not up)
            local sx,sy=dx-dy,(dx+dy)*0.5
            local where="HERE"
            if dist>=3 then
                local ang=(math.deg(math.atan2(sx,-sy))+360)%360          -- 0 = screen up, 90 = screen right
                where=SCREEN_DIRS[math.floor((ang+22.5)/45)%8+1]
            end
            self:drawText(string.format("> %s %dm %s",string.sub(tostring(t.name or t.id),1,8),dist,where),x0+10,y0+64-6,0.30,0.62,0.30,0.95,UIFont.Small)
        end
    end
    -- scanlines
    for yy=y0,y0+h,3 do self:drawRect(x0,yy,w,1,0.10,0,0,0) end
    -- buttons (decoration)
    for i=0,2 do self:drawRect(20+i*28,H-22,20,10,1,0.16,0.17,0.12) end
end

local panel
local function ensure()
    if panel then return end
    local sw,sh=getCore():getScreenWidth(),getCore():getScreenHeight()
    panel=Panel:new(sw-W-18,sh-H-120,W,H)
    panel.backgroundColor={r=0,g=0,b=0,a=0} panel.borderColor={r=0,g=0,b=0,a=0}
    panel:initialise() panel:addToUIManager() panel:setVisible(false)
end

local was=false
local tick=0
Events.OnTick.Add(D.guard("DQ_GPSUI.tick",function()
    tick=tick+1
    if tick<4 then return end
    tick=0
    local p=getPlayer()
    if not p or p:isDead() then if panel then panel:setVisible(false) end was=false return end
    ensure()
    local now=held(p)
    if now~=was then
        was=now
        panel:setVisible(now)
        if D.Audio.enabled then pcall(function() getSoundManager():playUISound("DQ_TerminalClick") end) end   -- short equip / unequip click
        D.log("gps",now and "on" or "off")
    end
end))
local function reset() if panel then panel:setVisible(false) end was=false end
Events.OnPlayerDeath.Add(reset)
Events.OnDisconnect.Add(reset)
if Events.OnMainMenuEnter then Events.OnMainMenuEnter.Add(reset) end
return D
