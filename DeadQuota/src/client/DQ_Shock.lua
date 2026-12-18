if isServer() then return end
require "DQ_NetClient"
require "DQ_World"
local D=DQ
D.shk=D.shk or {}
local S=D.shk

local function core() return getCore() end

local function apply(snd,amb,mus)
    pcall(function()
        local c=core()
        c:setOptionSoundVolume(math.floor(snd+0.5))
        c:setOptionAmbientVolume(math.floor(amb+0.5))
        c:setOptionMusicVolume(math.floor(mus+0.5))
    end)
end

-- hold seconds at full deafness, then fade seconds back to the player's own volumes
function S.start(hold,fade)
    local c=core()
    if not S.orig then
        local ok=pcall(function() S.orig={snd=c:getOptionSoundVolume(),amb=c:getOptionAmbientVolume(),mus=c:getOptionMusicVolume()} end)
        if not ok then S.orig=nil return end
    end
    local sh=D.Shock
    S.low={snd=S.orig.snd*sh.soundMul,amb=sh.ambient,mus=sh.music}
    S.t0=getTimestampMs()
    S.hold=(hold or sh.hold)*1000
    S.fade=(fade or sh.fade)*1000
    apply(S.low.snd,S.low.amb,S.low.mus)
    D.log("shock.start","hold="..tostring(S.hold/1000).." orig="..S.orig.snd.."/"..S.orig.amb.."/"..S.orig.mus)
end

function S.restore()
    if S.orig then apply(S.orig.snd,S.orig.amb,S.orig.mus) S.orig=nil D.log("shock.end","restored") end
end

Events.OnTick.Add(function()
    if not S.orig then return end
    local t=getTimestampMs()-S.t0
    if t<S.hold then return end
    local f=(t-S.hold)/S.fade
    if f>=1 then S.restore() return end
    apply(S.low.snd+(S.orig.snd-S.low.snd)*f,S.low.amb+(S.orig.amb-S.low.amb)*f,S.low.mus+(S.orig.mus-S.low.mus)*f)
end)

-- never leave the player's options muted
Events.OnPlayerDeath.Add(S.restore)
Events.OnDisconnect.Add(S.restore)
if Events.OnMainMenuEnter then Events.OnMainMenuEnter.Add(S.restore) end
return D
