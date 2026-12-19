if isServer() then return end
require "DQ_NetClient"
require "DQ_Navigation"
require "DQ_World"
local D=DQ

-- Flare marker: instead of floating text, every landed supply drop and every exact night container burns like a road flare
-- (flickering red-orange light + hissing loop). Client only, within 48 tiles of the player.
local flares={}   -- route id -> {light=, em=, id=, x=, y=}
local ticks=0

local function stop(k)
    local f=flares[k]
    if not f then return end
    if f.light then pcall(function() getCell():removeLamppost(f.light) end) end
    if f.em then pcall(function() f.em:stopAll() end) end
    flares[k]=nil
end

local function wanted(v)
    return v.drop or (v.night and not v.approx)      -- a drop burns a flare from the moment it is ordered
end

local function step()
    local p=getPlayer()
    if not p or not D.client.ready then for k in pairs(flares) do stop(k) end return end
    local seen={}
    for _,v in ipairs(D.routes or {}) do
        if wanted(v) and D.near(p,v,48) then
            seen[v.id]=true
            local f=flares[v.id]
            local fx,fy=v.x+(v.drop and 2 or 0),v.y+(v.drop and 1 or 0)   -- the flare marks the landing zone from a few tiles away
            if not f then f={x=fx,y=fy} flares[v.id]=f D.log("flare.on",tostring(v.id)) end
            -- flicker: new light each step (radius changes need a new source)
            if f.light then pcall(function() getCell():removeLamppost(f.light) end) end
            local r=ZombRand(100)
            local radius=r<10 and 3 or (r<60 and 4 or 5)
            f.light=IsoLightSource.new(fx,fy,0,1.0,0.22+ZombRand(20)/100,0.08,radius)
            getCell():addLamppost(f.light)
            if D.Audio.enabled and not f.em then
                local ok=pcall(function()
                    f.em=getWorld():getFreeEmitter(fx+0.5,fy+0.5,0)
                    f.id=f.em:playSound("DQ_FlareHiss")
                end)
                if not ok then f.em=nil end
            end
        end
    end
    for k in pairs(flares) do if not seen[k] then stop(k) end end
end

Events.OnTick.Add(D.guard("DQ_Flare.tick",function()
    ticks=ticks+1
    if ticks<9 then return end
    ticks=0
    step()
end))
local function reset() for k in pairs(flares) do stop(k) end end
Events.OnPlayerDeath.Add(reset)
Events.OnDisconnect.Add(reset)
Events.OnGameStart.Add(reset)
if Events.OnMainMenuEnter then Events.OnMainMenuEnter.Add(reset) end
return D
