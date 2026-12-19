if isServer() then return end
require "DQ_NetClient"
require "DQ_SoundList"
require "DQ_SceneRunner"
require "DQ_Tune"
require "DQ_World"
require "DQ_Shock"
require "ISUI/ISCollapsableWindow"
require "ISUI/ISScrollingListBox"
require "ISUI/ISButton"
local D=DQ
D.dbg=D.dbg or {}

-- ===== sound helpers (usable from the Lua console too: DQ.dbg.play2d("DQ_FOBSiren")) =====
local function known(name)
    local ok,r=pcall(function() return GameSounds.isKnownSound(name) end)
    if ok then return r end
    return nil
end

function D.dbg.play2d(name)
    -- head sound: the player's own emitter (returns 0 for an invisible character)
    local ok,id=pcall(D.scn.head,name,1)
    local good=ok and id and id~=0
    D.log("snd.play2d",name.." known="..tostring(known(name)).." ok="..tostring(ok).." handle="..tostring(id))
    return good,"head "..name..(good and "" or "  FAILED (known="..tostring(known(name))..") - is the character invisible?")
end

function D.dbg.play3d(name,dist)
    local p=getPlayer()
    local d=p:getForwardDirection()
    local x,y,z=p:getX()+d:getX()*dist,p:getY()+d:getY()*dist,p:getZ()
    local ok,h=pcall(function()
        local em=getWorld():getFreeEmitter(x,y,z)
        D.dbg.emitter=em
        local id=em:playSound(name)
        local m=D.volMult(name)
        if m~=1 and id and id~=0 then em:setVolume(id,m) end
        return id
    end)
    local good=ok and h and h~=0
    D.log("snd.play3d",name.." dist="..dist.." known="..tostring(known(name)).." ok="..tostring(ok).." handle="..tostring(h))
    return good,"3D "..name.." @"..dist..(good and "" or "  FAILED (known="..tostring(known(name))..")")
end

function D.dbg.stopAll()
    pcall(function() D.scn.stop() end)
    pcall(function() getPlayer():getEmitter():stopAll() end)
    pcall(function() if D.dbg.emitter then D.dbg.emitter:stopAll() end end)
    D.log("snd.stop","all")
end

function D.dbg.checkSounds()
    local bad,n={},0
    for _,s in ipairs(D.SoundList) do
        n=n+1
        local k=known(s.name)
        D.log("snd.check",s.name..": known="..tostring(k).." expected_clips="..s.clips)
        if k~=true then bad[#bad+1]=s.name end
    end
    local msg="check: "..n.." sounds, "..#bad.." problem(s)"..(#bad>0 and (": "..table.concat(bad,", ")) or "")
    D.log("snd.check",msg) print("[DQ] "..msg)
    return msg,#bad
end

-- ===== panel =====
local Win=ISCollapsableWindow:derive("DQDebugWin")
local C={ok={r=0.8,g=0.95,b=0.8,a=1},bad={r=1,g=0.4,b=0.35,a=1},dim={r=0.6,g=0.65,b=0.7,a=1}}

function Win:setStatus(text,bad) self.status=text self.statusBad=bad end

function Win:fillLog()
    local list=self.logList
    list:clear()
    local lines=self.mode=="server" and (self.serverLines or {}) or (D.logBuf or {})
    local first=math.max(1,#lines-79)
    for i=first,#lines do
        local text=lines[i]
        local it=list:addItem(text,nil)
        if string.find(string.lower(text),"error",1,true) or string.find(text,"FAILED",1,true) then it.textColor=C.bad end
    end
    pcall(function() list:setYScroll(-list:getScrollHeight()) end)
    self.logCount=#lines
end

function Win:selected()
    local i=self.soundList.selected
    local it=i and self.soundList.items[i]
    return it and it.item
end

function Win:fillLeft()
    local list=self.soundList
    list:clear()
    if self.scenes then
        for _,sc in ipairs(D.Scenes) do list:addItem(sc.title.."  ["..#sc.layers.." layers]",sc) end
    else
        for _,s in ipairs(D.SoundList) do
            local tag=(s.d3 and "3D " or "2D ")..(s.loop and "loop " or "")..(s.clips>1 and ("x"..s.clips.." ") or "")
            local it=list:addItem(s.name.."  ["..tag.."]  "..s.note,s)
            if known(s.name)==false then it.textColor=C.bad end
        end
    end
    list.selected=1
end

function Win:createChildren()
    ISCollapsableWindow.createChildren(self)
    local th=self:titleBarHeight()
    local y0=th+6
    self.dist=12
    local function btn(x,y,w,text,fn)
        local b=ISButton:new(x,y,w,24,text,self,fn)
        b:initialise() b:instantiate()
        self:addChild(b)
        return b
    end
    self.soundList=ISScrollingListBox:new(8,y0+22,330,self.height-y0-100)
    self.soundList:initialise() self.soundList:instantiate()
    self.soundList.itemheight=20 self.soundList.font=UIFont.Small
    self.soundList.drawBorder=true
    self:addChild(self.soundList)
    self.scenes=false
    self:fillLeft()
    local x=348
    local function say(r,m) self:setStatus(m,not r) end
    -- spawn
    btn(x,y0+22,138,"Spawn ALL (F9)",function() D.request("DebugSpawn",{what="all"}) end)
    btn(x+144,y0+22,138,"Props",function() D.request("DebugSpawn",{what="props"}) end)
    btn(x+288,y0+22,138,"Items",function() D.request("DebugSpawn",{what="items"}) end)
    btn(x,y0+50,138,"Screamer (max 3)",function() D.request("DebugSpawn",{what="screamer"}) end)
    btn(x+144,y0+50,138,"Clear spawned",function() D.request("DebugClear",{}) end)
    btn(x+288,y0+50,138,"Check all sounds",function()
        local msg,n=D.dbg.checkSounds() self:setStatus(msg,n>0) self:fillLog()
    end)
    -- sound / scene
    self.listBtn=btn(x,y0+88,138,"List: SOUNDS",function()
        self.scenes=not self.scenes
        self.listBtn:setTitle("List: "..(self.scenes and "SCENES" or "SOUNDS"))
        self:fillLeft()
    end)
    btn(x+144,y0+88,138,"Play 2D (sound)",function()
        local s=self:selected() if s and s.name then say(D.dbg.play2d(s.name)) end
    end)
    btn(x+288,y0+88,138,"Play 3D (sound)",function()
        local s=self:selected() if s and s.name then say(D.dbg.play3d(s.name,self.dist)) end
    end)
    btn(x,y0+116,138,"Play SCENE",function()
        local s=self:selected()
        if s and s.layers then D.scn.play(s.id) self:setStatus("scene "..s.id.." ("..#s.layers.." layers)",false)
        else self:setStatus("switch list to SCENES and select one",true) end
    end)
    btn(x+144,y0+116,138,"Scene @ dist",function()
        local s=self:selected()
        if s and s.layers then D.scn.play(s.id,{dist=self.dist}) self:setStatus("scene "..s.id.." with 3D layers at "..self.dist,false) end
    end)
    btn(x+288,y0+116,138,"STOP all",function() D.scn.stop() D.dbg.stopAll() self:setStatus("stopped",false) end)
    -- distance for 3D test plays
    btn(x,y0+144,64,"-10",function() self.dist=math.max(0,self.dist-10) end)
    btn(x+68,y0+144,64,"-1",function() self.dist=math.max(0,self.dist-1) end)
    btn(x+138,y0+144,64,"+1",function() self.dist=self.dist+1 end)
    btn(x+206,y0+144,64,"+10",function() self.dist=self.dist+10 end)
    self.echoBtn=btn(x+276,y0+144,150,"Console echo: OFF",function()
        D.echo=not D.echo
        self.echoBtn:setTitle("Console echo: "..(D.echo and "ON" or "OFF"))
    end)
    -- tune the selected sound: volume and audible range
    local function tune(key,delta)
        local s=self:selected()
        if not (s and s.name) then self:setStatus("select a sound (List: SOUNDS)",true) return end
        -- volume is edited as a multiplier of the baked (vanilla-matched) level: 1.00 = as shipped
        if key=="vol" then
            local e=D.soundEntry(s.name)
            delta=delta*((e and e.vol and e.vol>0) and e.vol or 1)
        end
        D.tuneSet(s.name,key,D.tuneGet(s.name)[key]+delta)
    end
    btn(x,y0+172,100,"Vol x -0.05",function() tune("vol",-0.05) end)
    btn(x+106,y0+172,100,"Vol x +0.05",function() tune("vol",0.05) end)
    btn(x+212,y0+172,100,"Min -2",function() tune("dmin",-2) end)
    btn(x+318,y0+172,108,"Min +2",function() tune("dmin",2) end)
    btn(x,y0+200,100,"Max -5",function() tune("dmax",-5) end)
    btn(x+106,y0+200,100,"Max +5",function() tune("dmax",5) end)
    btn(x+212,y0+200,100,"Reset sound",function()
        local s=self:selected() if s and s.name then D.tuneReset(s.name) end
    end)
    btn(x+318,y0+200,108,"SAVE tune",function()
        local ok,n=D.tuneSave() self:setStatus(ok and ("saved "..n.." tuned sound(s) -> mod_storage/deadquota/DeadQuota_tune.txt") or "save FAILED",not ok)
    end)
    btn(x,y0+228,150,"Log: client/server",function()
        self.mode=self.mode=="server" and "client" or "server"
        if self.mode=="server" then D.request("DebugLog",{}) end
        self:fillLog()
    end)
    -- world preset / vanilla ambience (birds, music)
    btn(x,y0+256,100,"World ON",function() D.World.enabled=true D.log("world","enabled") self:setStatus("desaturation/overcast ON",false) end)
    btn(x+106,y0+256,100,"World OFF",function() D.World.enabled=false D.log("world","disabled") self:setStatus("desaturation/overcast OFF",false) end)
    btn(x+212,y0+256,100,"Date Dec 12",function() D.request("DebugDate",{}) end)
    btn(x+318,y0+256,108,"Weather info",function()
        local cm=getClimateManager()
        local ok,msg=pcall(function() return string.format("fog=%.2f cloud=%.2f desat=%.2f temp=%.1f season=%s",cm:getFogIntensity(),cm:getCloudIntensity(),cm:getClimateFloat(ClimateManager.FLOAT_DESATURATION):getFinalValue(),cm:getTemperature(),tostring(cm:getSeasonName())) end)
        self:setStatus(ok and msg or ("weather FAILED "..tostring(msg)),not ok)
    end)
    self.muteBtn=btn(x,y0+284,138,"Quiet ambience: OFF",function()
        local c=getCore()
        if D.muted then
            pcall(function() c:setOptionAmbientVolume(D.muted.a) c:setOptionMusicVolume(D.muted.m) end)
            D.muted=nil
        else
            local ok=pcall(function()
                D.muted={a=c:getOptionAmbientVolume(),m=c:getOptionMusicVolume()}
                c:setOptionAmbientVolume(0) c:setOptionMusicVolume(0)
            end)
            if not ok then D.muted=nil end
        end
        D.log("ambience","muted="..tostring(D.muted~=nil))
        self.muteBtn:setTitle("Quiet ambience: "..(D.muted and "ON" or "OFF"))
    end)
    btn(x,y0+340,138,"Shock test",function()
        D.scn.play("shock") self:setStatus("shock: world goes quiet, only ringing",false)
    end)
    btn(x+144,y0+340,138,"Deaf level -",function() D.Shock.soundMul=math.max(0,D.Shock.soundMul-0.05) self:setStatus(string.format("deaf world volume x%.2f",D.Shock.soundMul),false) end)
    btn(x+288,y0+340,138,"Deaf level +",function() D.Shock.soundMul=math.min(1,D.Shock.soundMul+0.05) self:setStatus(string.format("deaf world volume x%.2f",D.Shock.soundMul),false) end)
    self.autoBtn=btn(x+144,y0+312,282,"Game-triggered sounds: "..(D.Audio.enabled and "ON" or "OFF"),function()
        D.Audio.enabled=not D.Audio.enabled
        self.autoBtn:setTitle("Game-triggered sounds: "..(D.Audio.enabled and "ON" or "OFF"))
        D.log("audio","enabled="..tostring(D.Audio.enabled))
    end)
    -- admin flags that silently disable collisions and head sounds: show them, one click switches them all off
    btn(x+288,y0+368,138,"Admin flags OFF",function()
        local p=getPlayer()
        pcall(function() p:setNoClip(false) p:setGhostMode(false) p:setInvisible(false) p:setGodMod(false) end)
        pcall(function() sendPlayerExtraInfo(p) end)
        self:setStatus("noclip / ghost / invisible / god mode switched OFF",false)
    end)
    btn(x,y0+368,138,"Profile ON/OFF",function()
        if D.prof.on then D.prof.stop() self:setStatus("profile stopped",false) else D.prof.start() self:setStatus("profiling (client+server)... play, then dump",false) end
        D.request("DebugProf",{on=D.prof.on})
    end)
    btn(x+144,y0+368,138,"Profile dump",function()
        D.log("prof","--- client ---")
        for _,l in ipairs(D.prof.report()) do D.log("prof",l) end
        D.request("DebugProf",{on=D.prof.on})
        self:setStatus("dumped to the log (client now, server next)",false) self:fillLog()
    end)
    btn(x,y0+312-0,138,"Live screamer",function() D.request("DebugLiveScreamer",{}) end)
    btn(x+144,y0+284,70,"+1000 CR",function() D.request("DebugCredits",{amount=1000}) end)
    btn(x+218,y0+284,46,"POI",function() D.request("DebugPOI",{}) end)
    btn(x+268,y0+284,86,"Reset limits",function() D.request("DebugResetLimits",{}) end)

    btn(x+358,y0+284,68,"20:55",function() D.request("DebugTime",{hour=20.92}) end)
    self.logList=ISScrollingListBox:new(x,y0+452,426,self.height-y0-452-8)
    self.logList:initialise() self.logList:instantiate()
    self.logList.itemheight=17 self.logList.font=UIFont.Small self.logList.drawBorder=true
    self:addChild(self.logList)
    self.mode="client"
    self:fillLog()
end

function Win:prerender()
    ISCollapsableWindow.prerender(self)
    if self.isCollapsed then return end
    local t=D.sec()
    if (self.nextRefresh or 0)<t then
        self.nextRefresh=t+3
        if self.mode=="server" then D.request("DebugLog",{})
        elseif (D.logBuf and #D.logBuf~=self.logCount) then self:fillLog() end
    end
    local th=self:titleBarHeight()
    local y0=th+6
    self:drawText(self.scenes and "Scenes (select, Play SCENE)" or "Sounds (select, then Play)",10,y0+2,0.8,0.85,0.9,1,UIFont.Small)
    do
        local p=getPlayer()
        local f={}
        pcall(function() f={nc=p:isNoClip(),gh=p:isGhostMode(),inv=p:isInvisible(),god=p:isGodMod()} end)
        local bad=f.nc or f.gh or f.inv
        self:drawText(string.format("noclip=%s  ghost=%s  invisible=%s  god=%s%s",tostring(f.nc),tostring(f.gh),tostring(f.inv),tostring(f.god),bad and "   <- no collisions / head sounds" or ""),348,y0+2,bad and 1 or 0.6,bad and 0.55 or 0.8,bad and 0.3 or 0.6,1,UIFont.Small)
    end
    self:drawText("3D test distance: "..self.dist.." tiles",348,y0+398,0.9,0.85,0.5,1,UIFont.Small)
    local sel=self:selected()
    if sel and sel.name then
        local t=D.tuneGet(sel.name)
        local changed=D.tune[sel.name]~=nil
        local e=D.soundEntry(sel.name)
        local mult=(e and e.vol and e.vol>0) and t.vol/e.vol or 1
        self:drawText(string.format("%s: vol x%.2f (baked %.2f)  range %d-%d%s%s",sel.name,mult,e and e.vol or 1,t.dmin,t.dmax,changed and "  (tuned)" or "",(sel.d3 and "  [world sound]" or "  [head sound]").."  vol is live"),348,y0+412,changed and 1 or 0.7,changed and 0.85 or 0.8,0.5,1,UIFont.Small)
    end
    local c=self.statusBad and C.bad or C.ok
    self:drawText(self.status or "F10 panel, F9 spawn all",348,y0+430,c.r,c.g,c.b,1,UIFont.Small)
    self:drawText("Log: "..self.mode.." ("..(self.logCount or 0)..")",348+160,y0+232,0.7,0.75,0.8,1,UIFont.Small)
    local s=self:selected()
    if s and s.name then
        self:drawText(s.name.."  "..(s.d3 and "3D/mono" or "2D/stereo").."  "..s.dur.."s",10,self.height-48,0.8,0.85,0.9,1,UIFont.Small)
        local k=known(s.name)
        self:drawText("known by engine: "..tostring(k),10,self.height-30,k==false and 1 or 0.7,k==false and 0.4 or 0.9,0.5,1,UIFont.Small)
    elseif s and s.when then
        self:drawText(string.sub(s.when,1,60),10,self.height-48,0.8,0.85,0.9,1,UIFont.Small)
        self:drawText(string.sub(s.when,61,125),10,self.height-30,0.8,0.85,0.9,1,UIFont.Small)
    end
end

function Win:close()
    ISCollapsableWindow.close(self)
    D.dbgWin=nil
end

function D.dbg.toggle()
    if D.dbgWin then D.dbgWin:close() return end
    local w=Win:new(60,20,790,720)
    w.title="DeadQuota debug"
    w.resizable=false
    w:initialise() w:instantiate()
    w:addToUIManager()
    D.dbgWin=w
end

function D.handlers.DebugLog(a)
    if D.dbgWin then D.dbgWin.serverLines=a.lines or {} if D.dbgWin.mode=="server" then D.dbgWin:fillLog() end end
end
return D
