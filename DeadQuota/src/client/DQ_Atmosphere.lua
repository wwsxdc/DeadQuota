if isServer() then return end
require "DQ_NetClient"
require "DQ_World"
require "DQ_SceneRunner"
require "pz_adapter/DQ_ClientExecutor"
require "ISUI/ISPanel"
local D=DQ

-- Client-only atmosphere (TZ v3): FOB beacon light, heartbeat / outbreak / thermite loops, ambient sound director,
-- landing intro and the military HUD strip. Nothing here calls addSound(), so real zombies are never attracted.
D.atm=D.atm or {}
local A=D.atm
local function scene(id,extra) if D.Audio.enabled and getPlayer() then return D.scn.play(id,extra) end end

-- ===== FOB beacon: dim flickering amber light so the base reads in the fog =====
local fobLight,fobTick=nil,0
local function dropFob() if fobLight then pcall(function() getCell():removeLamppost(fobLight) end) fobLight=nil end end
local function fobStep()
    local s=D.client
    local p=getPlayer()
    if not p or not s.ready or not s.x or D.dist(D.pos(p),{x=s.x,y=s.y,z=s.z})>90 then dropFob() return end
    dropFob()
    local flick=ZombRand(100)
    local radius=flick<12 and 2 or (flick<55 and 3 or 4)          -- 2 = brief dip
    local r,g,b=0.80,0.34,0.06
    if ZombRand(25)==0 then r,g,b=0.75,0.05,0.04 end              -- rare red pulse
    fobLight=IsoLightSource.new(s.x,s.y,s.z,r,g,b,radius)
    getCell():addLamppost(fobLight)
end

-- ===== loops that follow state =====
local jamPrev,outbreakRun,outbreakOn=false,nil,false
local function loops()
    local s=D.client
    local p=getPlayer()
    if not p or not s.ready or p:isDead() then return end
    -- coop-stress heartbeat: keep a loop alive while the server keeps sending "stress" exposures
    local hb=(D.heartUntil or 0)>D.sec()
    if hb and not A.heartRun then A.heartRun=scene("coop_stress")
    elseif not hb and A.heartRun then D.scn.stopRun(A.heartRun) A.heartRun=nil end
    -- thermite jam / unjam
    local site=s.rig and D.Config.sites[s.rig]
    if site then
        if s.jam and not jamPrev then
            if D.thermiteRun then D.scn.stopRun(D.thermiteRun) D.thermiteRun=nil end
            scene("thermite_jam",{at=site})
        elseif not s.jam and jamPrev and not D.thermiteRun then D.thermiteRun=scene("thermite_run",{at=site}) end
    end
    jamPrev=s.jam and true or false
    -- outbreak pulse while the player is inside the radius of an active site
    local inside=false
    for j,b in ipairs(D.Config.sites) do
        if not s["burn"..j] and D.near(p,b,70) then inside=true end
    end
    if inside and not outbreakOn then outbreakRun=scene("outbreak_enter") outbreakOn=true
    elseif not inside and outbreakOn then D.scn.stopRun(outbreakRun) outbreakRun=nil outbreakOn=false end
end

-- ===== ambient director: one random 3D sound every 2.5-4.5 real minutes, never the same twice =====
local function director()
    local p=getPlayer()
    local s=D.client
    if not p or not s.ready or p:isDead() or not D.Audio.enabled then return end
    local near=false
    for j,b in ipairs(D.Config.sites) do
        if not s["burn"..j] and D.near(p,b,110) then near=true break end
    end
    D.cemit("DirectorPick",{t_s=D.sec(),night=D.night(D.hour()),fog=getClimateManager():getFogIntensity(),
        indoors=not p:isOutside(),moving=p:isPlayerMoving() and true or false,near_site=near})
end

-- ===== landing intro: black screen, static, two typed lines, far Apex =====
local Intro=ISPanel:derive("DQIntro")
local LINES={"СЕКТОР: РОЗВУД // ОКНО СТЕРИЛИЗАЦИИ: 10д 00ч","ОЧАГИ ЗАРАЖЕНИЯ: 2 // СВЯЗЬ ТОЛЬКО ЧЕРЕЗ FOB"}
-- While the intro covers the screen the character is protected: god mode + ghost + invisible, set by the SERVER (multiplayer, command
-- IntroShield, server/DQ_Intro.lua; it also clears zombies near the spawn and releases the flags by itself after 20 s). In single player
-- the flags are set here and the game is paused. The flags are released when the intro ends, is skipped, the character dies or we disconnect.
local shielded=false
local function shield(on)
    local p=getPlayer()
    if on==shielded then return end
    shielded=on
    print("[DQ_INTRO] shield "..(on and "ON" or "OFF").." (client)")
    if isClient() then D.request("IntroShield",{on=on})
    elseif p then
        pcall(function() p:setGodMod(on) p:setGhostMode(on) p:setInvisible(on) end)
        pcall(function() setGameSpeed(on and 0 or 1) end)
    end
end
local function closeIntro(why)
    local w=A.introPanel
    if w then pcall(function() w:removeFromUIManager() end) end
    A.introPanel=nil
    shield(false)
    print("[DQ_INTRO] closed ("..tostring(why)..")")
end
function Intro:render()
    local t=D.sec()-self.t0
    local a=t<8 and 1 or math.max(0,1-(t-8)/2)
    self.backgroundColor.a=a
    self:bringToTop()   -- the vanilla survival guide opens on a new character and would hide us
    local p=getPlayer()
    local y=getCore():getScreenHeight()/2-24
    for i,line in ipairs(LINES) do
        local from=2.8+(i-1)*3.4
        local n=math.floor(math.max(0,(t-from)*22))
        if n>0 then
            self:drawText(string.sub(line,1,n),getCore():getScreenWidth()/2-self:getWidth()/2+60,y+(i-1)*30,0.55,0.95,0.55,a,UIFont.Medium)
        end
    end
    if t<8 then self:drawText("SPACE / ESC / CLICK - SKIP",getCore():getScreenWidth()-230,getCore():getScreenHeight()-34,0.35,0.6,0.35,0.7,UIFont.Small) end
    if t>10.5 then closeIntro("done")
    elseif t>20 or not p or p:isDead() then closeIntro("failsafe") end     -- never stays up (or keeps the shield) longer than 20 s
end
function Intro:onMouseDown() closeIntro("skipped (click)") return true end
function A.intro()
    if A.introPanel then return end
    local w=Intro:new(0,0,getCore():getScreenWidth(),getCore():getScreenHeight())
    w.backgroundColor={r=0,g=0,b=0,a=1} w.borderColor={r=0,g=0,b=0,a=0}
    w.t0=D.sec()
    w:initialise() w:addToUIManager() w:setAlwaysOnTop(true) w:setCapture(false)
    A.introPanel=w
    shield(true)
    scene("intro")
end
Events.OnKeyPressed.Add(function(key)
    if A.introPanel and (key==Keyboard.KEY_SPACE or key==Keyboard.KEY_ESCAPE) then closeIntro("skipped (key)") end
end)
Events.OnPlayerDeath.Add(function() if shielded or A.introPanel then closeIntro("death") end end)
Events.OnDisconnect.Add(function() if shielded or A.introPanel then closeIntro("disconnect") end end)
-- The intro starts when the world is really on screen (first synced tick after joining), not at OnNewGame: in multiplayer the
-- loading screen takes longer than the whole intro, so it used to run behind it. Once per join.
local introPending=true
Events.OnNewGame.Add(D.guard("DQ_Atmosphere.OnNewGame",function() introPending=true end))
Events.OnTick.Add(D.guard("DQ_Atmosphere.introStart",function()
    if not introPending then return end
    local p=getPlayer()
    if p and not p:isDead() and D.client and D.client.ready then
        introPending=false
        A.introPanel=nil
        A.intro()
    end
end))
Events.OnDisconnect.Add(function() introPending=true end)

-- ===== HUD strip: STERILIZATION | QUOTA | OUTBREAKS =====
Events.OnPostUIDraw.Add(D.guard("DQ_Atmosphere.hud",function()
    local s=D.client
    local p=getPlayer()
    if not D.Config.hud.strip then return end
    if not p or not s.ready or p:isDead() or not s.finish then return end
    local left=math.max(0,s.finish-D.now())
    local days=math.floor(left/24) local hours=math.floor(left%24)
    local out=0
    for j=1,#D.Config.sites do if not s["burn"..j] then out=out+1 end end
    -- no "%d" inside the Cyrillic literal: build.py turns such literals into getText keys, and getText on a text containing "%02d"
    -- logs a Translator exception on every call (every frame)
    local msg="СТЕРИЛИЗАЦИЯ: "..string.format("%02d",days).."д "..string.format("%02d",hours).."ч | КВОТА: "..(s.quotaProgress or 0).."/"..(s.quotaTarget or 0).." | ОЧАГИ: "..out
    getTextManager():DrawStringCentre(UIFont.Small,getCore():getScreenWidth()/2,6,msg,0.62,0.9,0.62,0.85)
end))

-- ===== the vanilla Survival Guide opens on every new character and covers the intro: hide it once (key still opens it) =====
local guideTicks=0
local function hideGuide() guideTicks=900 end
Events.OnGameStart.Add(hideGuide)
Events.OnNewGame.Add(hideGuide)
Events.OnCreatePlayer.Add(hideGuide)
Events.OnTick.Add(function()
    if guideTicks<=0 then return end
    guideTicks=guideTicks-1
    pcall(function()
        local g=SurvivalGuide and SurvivalGuide.instance
        if g and g:isVisible() then g:setVisible(false) D.log("guide","hidden") guideTicks=0 end
    end)
end)

-- ===== ticking =====
local slow=0
Events.OnTick.Add(D.guard("DQ_Atmosphere.tick",D.prof.wrap("client.atmosphere",function()
    fobTick=fobTick+1
    if fobTick>=24 then fobTick=0 fobStep() end
    slow=slow+1
    if slow>=30 then slow=0 loops() director() end
end)))

local function reset()
    dropFob()
    if A.heartRun then D.scn.stopRun(A.heartRun) A.heartRun=nil end
    if outbreakRun then D.scn.stopRun(outbreakRun) outbreakRun=nil end
    outbreakOn=false D.heartUntil=nil D.thermiteRun=nil jamPrev=false
end
Events.OnPlayerDeath.Add(reset)
Events.OnDisconnect.Add(reset)
Events.OnGameStart.Add(reset)
if Events.OnMainMenuEnter then Events.OnMainMenuEnter.Add(reset) end
return D
