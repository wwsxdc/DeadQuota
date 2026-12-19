if isServer() then return end
require "DQ_SoundList"
local D=DQ
-- Live sound tuning from the F10 panel. Values are absolute (volume 0..1+, distanceMin/Max in tiles), saved to
-- ~/Zomboid/mod_storage/deadquota/DeadQuota_tune.txt (name|vol|dmin|dmax); raw_assets/sounds/apply_tune.py bakes them into the sound scripts.
D.tune=D.tune or {}
local FILE="DeadQuota_tune.txt"

function D.soundEntry(name)
    for _,s in ipairs(D.SoundList) do if s.name==name then return s end end
end
local function baseName(n) return (string.gsub(n,"_%d+$","")) end

-- current values: tuned if any, else what is baked into the script
function D.tuneGet(name)
    local e=D.soundEntry(name)
    local t=D.tune[name]
    if t then return t end
    if e then return {vol=e.vol or 1,dmin=e.dmin or 0,dmax=e.dmax or 0} end
    return {vol=1,dmin=0,dmax=0}
end

function D.tuneSet(name,key,val)
    local cur=D.tuneGet(name)
    local t={vol=cur.vol,dmin=cur.dmin,dmax=cur.dmax}
    t[key]=val
    if t.vol<0 then t.vol=0 end
    if t.dmin<0 then t.dmin=0 end
    if t.dmax<t.dmin then t.dmax=t.dmin end
    D.tune[name]=t
end

function D.tuneReset(name) D.tune[name]=nil end

-- multiplier relative to the baked script volume (what is applied live to 3D emitters)
function D.volMult(name)
    local t=D.tune[name] or D.tune[baseName(name)]
    local e=D.soundEntry(name) or D.soundEntry(baseName(name))
    local m=1
    if t and e and e.vol and e.vol>0 then m=t.vol/e.vol end
    return m*D.masterVol()
end

-- "DeadQuota volume" slider in the game's Options -> Mods (0..100 %, default 100): scales every DeadQuota sound that goes through a
-- scene/emitter (UI clicks played through the sound manager cannot be scaled, they are quiet anyway)
function D.masterVol()
    local ok,v=pcall(function()
        local o=PZAPI and PZAPI.ModOptions and PZAPI.ModOptions:getOptions("DeadQuota")
        local x=o and o:getOption("volume")
        return x and x:getValue()
    end)
    if ok and type(v)=="number" then return math.max(0,math.min(v,100))/100 end
    return 1
end
if PZAPI and PZAPI.ModOptions and PZAPI.ModOptions.create then
    local opts=PZAPI.ModOptions:create("DeadQuota","DeadQuota")
    opts:addSlider("volume","DeadQuota sound volume",0,100,5,100,"Scales all DeadQuota sounds (scenes, ambience, alarms). 100 = as designed.")
end

function D.tuneSave()
    local ok,err=pcall(function()
        local w=getModStorage():writer(FILE)
        for name,t in pairs(D.tune) do w:write(string.format("%s|%.3f|%d|%d\n",name,t.vol,t.dmin,t.dmax)) end
        w:close()
    end)
    local n=0 for _ in pairs(D.tune) do n=n+1 end
    D.log("tune.save",n.." sounds ok="..tostring(ok)..(ok and "" or (" "..tostring(err))))
    return ok,n
end

local function load()
    local ok=pcall(function()
        local ms=getModStorage()
        if not ms:exists(FILE) then return end
        local r=ms:reader(FILE)
        local l=r:readLine()
        while l do
            local name,v,a,b=string.match(l,"^([^|]+)|([^|]+)|([^|]+)|([^|]+)$")
            if name then D.tune[name]={vol=tonumber(v) or 1,dmin=tonumber(a) or 0,dmax=tonumber(b) or 0} end
            l=r:readLine()
        end
        r:close()
    end)
    D.log("tune.load","ok="..tostring(ok))
end
load()
return D
