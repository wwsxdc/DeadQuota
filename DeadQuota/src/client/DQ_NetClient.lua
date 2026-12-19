require "DQ_Utils"
require "DQ_Prof"
require "DQ_World"
local D=DQ
D.client={}
D.handlers={}

function D.request(cmd,a) D.log("request",cmd) sendClientCommand("DeadQuota",cmd,a or {request=true}) end

-- Dedicated servers send untranslated keys. Resolve only our fixed-size keys on the client.
local function localized(msg)
    if not msg then return "" end
    local pos=1
    local result=""
    while pos<=#msg do
        local first=string.find(msg,"UI_DQ_",pos,true)
        if not first or first+15>#msg then return result..string.sub(msg,pos) end
        local key=string.sub(msg,first,first+15)
        result=result..string.sub(msg,pos,first-1)..getText(key)
        pos=first+16
    end
    return result
end

function D.handlers.SyncState(a)
    a.activeMutations=localized(a.activeMutations)
    if a.session and a.session~=D.session then
        D.session=a.session
        local p=getPlayer()
        D.log("connected",p and p:getOnlineID() or "-")
    end
    if not D.client.cycle or D.traceState(a)~=D.traceState(D.client) or a.beacon~=D.client.beacon then D.log("sync",D.traceState(a)) end
    D.client=a
    if D.targets then D.targets(a) end
end

-- Old server-side sound names that now map to scenes (tools/scenes.py); "ignore" has no clip anymore.
local SCENE_OF={DQ_Static="radio_surge",DQ_Ring="shock",DQ_NightSiren="night_start"}
local IGNORE={DQ_Cough=true}
-- The radio-static scene (radio_surge) plays ONCE per phase / event key: never from a per-tick check. It has a 15 s cooldown between any
-- two plays, is skipped while the clip is still playing, and is stopped explicitly when the phase ends (D.radioStop).
D.radio=D.radio or {played={},last=-1e9,run=nil}
function D.radioSurge(key)
    if not getPlayer() or not D.Audio.enabled or not D.scn then return end
    local r=D.radio
    key=key or "any"
    local t=D.sec()
    if r.played[key] then return end
    if t-r.last<15 then print("[DQ_SURGE] radio_surge '"..key.."' skipped: cooldown") return end
    local playing=false
    pcall(function() playing=getPlayer():getEmitter():isPlaying("DQ_RadioSurge") end)
    if playing then print("[DQ_SURGE] radio_surge '"..key.."' skipped: still playing") return end
    r.played[key]=true r.last=t
    r.run=D.scn.play("radio_surge")
    print("[DQ_SURGE] radio_surge '"..key.."' started")
end
function D.radioReset(key) D.radio.played[key]=nil end
function D.radioStop()
    local r=D.radio
    if r.run and D.scn then D.scn.stopRun(r.run) end
    r.run=nil
    pcall(function() getPlayer():getEmitter():stopSoundByName("DQ_RadioSurge") end)
    print("[DQ_SURGE] radio_surge stopped")
end
function D.alertSound(name,key)
    if not getPlayer() or not D.Audio.enabled or IGNORE[name] then return end
    if name=="DQ_Static" then D.radioSurge(key) return end
    if SCENE_OF[name] and D.scn then D.scn.play(SCENE_OF[name]) return end
    getPlayer():playSound(name)
end

function D.handlers.BroadcastAlert(a)
    D.log("alert",a.code or "notice")
    if D.Audio.enabled and a.code then
        if a.code=="shop-ok" or string.sub(a.code,1,10)=="submitted=" then getSoundManager():playUISound("DQ_DropPod")
        elseif a.code=="shop-error" then getSoundManager():playUISound("DQ_SampleSpoiled") end
    end
    D.message=localized(a.text) D.untilTime=D.sec()+7
    if a.code=="siren" and D.scn and D.client.ready and D.Audio.enabled then
        D.scn.play("siren_pulse",{at={x=D.client.x,y=D.client.y,z=D.client.z}})   -- the FOB itself, not the listener
    elseif a.sound then D.alertSound(a.sound,a.code) end
end

function D.handlers.DropPodSpawned(a)

    D.handlers.BroadcastAlert({text="Груз на земле. Подойдите и нажмите ПКМ",code="drop"})
    if D.scn and D.Audio.enabled then D.scn.play("drop_pod",{at={x=a.x,y=a.y,z=a.z or 0}}) end
end

Events.OnServerCommand.Add(D.guard("DQ_NetClient.OnServerCommand",function(module,cmd,a)
    if module=="DeadQuota" and D.handlers[cmd] then D.guard("receive."..cmd,D.handlers[cmd])(a) end
end))

Events.OnDisconnect.Add(function() D.log("disconnect","local") end)

Events.OnPlayerDeath.Add(function() D.log("death","local") end)

Events.OnCreatePlayer.Add(function() D.request("RequestSync") end)

local nextSync=0
Events.OnGameStart.Add(function() nextSync=0 D.request("RequestSync") end)
Events.OnTick.Add(function()
    if isClient() and D.client.ready==nil and getPlayer() and D.sec()>=nextSync then
        nextSync=D.sec()+4
        D.request("RequestSync")
    end
end)

Events.OnPostUIDraw.Add(D.guard("DQ_NetClient.OnPostUIDraw",function()
    local p=getPlayer()
    if not p then return end
    local t=D.sec()
    local function label(y,msg) getTextManager():DrawStringCentre(UIFont.Medium,getCore():getScreenWidth()/2,y,msg,1,0.84,0.45,1) end
    if D.untilTime and t<D.untilTime then label(70,D.message) end
end))
return D
