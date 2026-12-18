if isServer() then return end
require "DQ_NetClient"
local D=DQ

-- Faint coloured light on the outbreak props (core / burned core / biomass patch). Client-side only, purely visual.
local S=D.Config.sprites
local GLOW={
    [S.core]={0.85,0.07,0.04,5},
    [S.coreBurned]={0.40,0.06,0.0,2},
    [S.patch]={0.45,0.02,0.05,2},
}
-- Squares that carry a solid prop: objects delivered over the network may not refresh the square's collision cache on the
-- client, so recalculate once per square when it is first seen.
local SOLID={[S.terminal]=true,[S.pod]=true,[S.rig]=true,[S.night]=true,[S.core]=true}
local fixed={}
local lights={}    -- key "x,y,z" -> {light=, sprite=}
local ticks=0
local RADIUS=18

local function key(x,y,z) return x..","..y..","..z end

local function drop(k)
    local e=lights[k]
    if e and e.light then pcall(function() getCell():removeLamppost(e.light) end) end
    lights[k]=nil
end

local function scanRaw()
    local p=getPlayer()
    if not p then return end
    local cell=getCell()
    local px,py,pz=math.floor(p:getX()),math.floor(p:getY()),math.floor(p:getZ())
    local seen={}
    for x=px-RADIUS,px+RADIUS do
        for y=py-RADIUS,py+RADIUS do
            local sq=cell:getGridSquare(x,y,pz)
            if sq then
                local objs=sq:getObjects()
                for i=0,objs:size()-1 do
                    local o=objs:get(i)
                    local spr=o:getSprite()
                    local name=spr and spr:getName()
                    if name and SOLID[name] then
                        local fk=key(x,y,pz)
                        if not fixed[fk] then
                            fixed[fk]=true
                            pcall(function() sq:RecalcAllWithNeighbours(true) sq:setCachedIsFree(false) end)
                            D.log("collision.fix",fk.." solid="..tostring(sq:isSolid()))
                        end
                    end
                    local g=name and GLOW[name]
                    if g then
                        local k=key(x,y,pz)
                        seen[k]=true
                        if not lights[k] then
                            local l=IsoLightSource.new(x,y,pz,g[1],g[2],g[3],g[4])
                            cell:addLamppost(l)
                            lights[k]={light=l}
                            D.log("glow.on",k.." "..name)
                        end
                    end
                end
            end
        end
    end
    for k in pairs(lights) do if not seen[k] then drop(k) end end
end

local scan=D.prof.wrap("client.propScan",scanRaw)
Events.OnTick.Add(D.guard("DQ_PropGlow.OnTick",function()
    ticks=ticks+1
    if ticks<180 then return end
    ticks=0
    scan()
end))
local function reset() fixed={} for k in pairs(lights) do drop(k) end end
Events.OnGameStart.Add(reset)
Events.OnPlayerDeath.Add(reset)
Events.OnDisconnect.Add(reset)
return D
