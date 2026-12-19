if not isServer() then return end
require "DQ_OutbreakServer"
local D=DQ

-- No leftover tap water. After the water shut-off (SandboxVars.WaterShutModifier days) the game still lets a plumbed fixture (sink,
-- bath, toilet) give a "reserve" of about 20 L: IsoObject.getReserveWaterAmount() = modData.waterAmount, else the tile's WaterAmount
-- property. Setting modData.waterAmount to 0 makes hasWater() false for it. Done once per fixture when its square loads (server),
-- then synced to clients with transmitModData(). Rain collectors and barrels are not "waterPiped" and keep their water.
local dried=0
local function waterIsShut()
    local mod=14
    pcall(function() mod=tonumber(SandboxVars.WaterShutModifier) or 14 end)
    return getGameTime():getWorldAgeDaysSinceBegin()>=mod
end

Events.LoadGridsquare.Add(D.guard("DQ_Water",function(sq)
    if not sq or not waterIsShut() then return end
    local objs=sq:getObjects()
    for i=0,objs:size()-1 do
        local o=objs:get(i)
        local md=o:getModData()
        if not md.dqDry and o:getProperties() and o:getProperties():has(IsoFlagType.waterPiped) then
            md.waterAmount=0
            md.waterMaxAmount=0
            md.dqDry=true
            pcall(function() o:transmitModData() end)
            dried=dried+1
            if dried==1 or dried%50==0 then D.log("water.dry",tostring(dried).." fixtures, last "..sq:getX()..","..sq:getY()) end
        end
    end
end))
return D
