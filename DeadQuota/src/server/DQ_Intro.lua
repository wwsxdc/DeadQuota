if not isServer() then return end
require "DQ_OutbreakServer"
local D=DQ

-- Intro shield (client/DQ_Atmosphere.lua). While the intro covers the screen the player cannot see what happens: god mode, ghost mode
-- and invisibility (zombies ignore the character), zombies near the spawn are removed. Released on request, when the player leaves or
-- dies, and ALWAYS after 20 seconds (fail-safe, checked once a second). The flags that were set before (an admin's own) are restored.
local MAX_SECONDS,CLEAR_RADIUS=20,18
local active={}     -- username -> {t0=, prev={god=,ghost=,inv=}}
local lastUse={}    -- username -> time of the last shield (one shield per 90 s: the command cannot be used as a cheat)

local function release(p,why)
    local name=p:getUsername()
    local e=active[name]
    if not e then return end
    active[name]=nil
    pcall(function()
        p:setGodMod(e.prev.god) p:setGhostMode(e.prev.ghost) p:setInvisible(e.prev.inv)
        sendPlayerExtraInfo(p)
    end)
    D.log("intro.shield","off "..name.." "..why)
    print("[DQ_INTRO] "..name.." shield OFF ("..why..")")
end

local function clearZombies(p)
    local px,py=p:getX(),p:getY()
    local list=getCell():getZombieList()
    local n=0
    for i=list:size()-1,0,-1 do
        local z=list:get(i)
        if z and not z:isDead() and math.abs(z:getX()-px)<=CLEAR_RADIUS and math.abs(z:getY()-py)<=CLEAR_RADIUS then
            pcall(function() z:removeFromWorld() z:removeFromSquare() end)
            n=n+1
        end
    end
    return n
end

function D.actions.IntroShield(p,a,s)
    local name=p:getUsername()
    if a.on then
        if active[name] then return end
        if lastUse[name] and D.sec()-lastUse[name]<90 then
            print("[DQ_INTRO] "..name.." shield refused (used "..math.floor(D.sec()-lastUse[name]).." s ago)")
            return
        end
        lastUse[name]=D.sec()
        active[name]={t0=D.sec(),prev={god=p:isGodMod(),ghost=p:isGhostMode(),inv=p:isInvisible()}}
        pcall(function() p:setGodMod(true) p:setGhostMode(true) p:setInvisible(true) sendPlayerExtraInfo(p) end)
        local n=clearZombies(p)
        D.log("intro.shield","on "..name.." cleared="..n)
        print("[DQ_INTRO] "..name.." shield ON, zombies removed within "..CLEAR_RADIUS..": "..n)
    else
        release(p,"requested")
    end
end

local nextCheck=0
Events.OnTick.Add(D.guard("DQ_Intro.failsafe",function()
    local t=D.sec()
    if t<nextCheck then return end
    nextCheck=t+1
    for name,e in pairs(active) do
        local p
        D.players(function(q) if q:getUsername()==name then p=q end end)
        if not p then active[name]=nil
        elseif p:isDead() then release(p,"dead")
        elseif t-e.t0>=MAX_SECONDS then release(p,"failsafe "..MAX_SECONDS.." s") end
    end
end))
Events.OnDisconnect.Add(function() active={} end)
return D
