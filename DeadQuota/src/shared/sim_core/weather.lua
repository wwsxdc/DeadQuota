-- Sector weather targets. Pure: situation in, climate values out (false = release the override).
local U=require "sim_core/util"
local W={}

-- inp = {hour, now_h, phase, burn={[j]=bool}, heat={[j]=int}, dists={[j]=distance to site j or nil}, lit=bool (torch/headlights),
--        scout=bool, desat=float|false, cloud=float|false}
function W.compute(inp)
    local h=inp.hour local n=U.night(h) local phase=inp.phase or 1
    local fog=({0.30,0.38,0.52,0.76})[phase]      -- always some haze, thicker as sterilization nears
    if n then fog=math.max(fog,0.78)
    elseif phase==2 and (h<8 or h>=18) then fog=0.46 end
    for j,d in pairs(inp.dists or {}) do
        if not (inp.burn and inp.burn[j]) and d<=({44,66,430})[(inp.heat and inp.heat[j]) or 1] then fog=math.max(fog,0.88) end
    end
    local dark=n and not inp.lit
    return {
        fog=fog,
        temp=({13,6,1,-4})[phase]-(n and 5 or 0),
        precip=(phase>=2 and math.floor(inp.now_h)%5==1) and 0.18 or false,
        view=dark and (inp.scout and 6 or 3) or false,
        ambient=dark and 0.05 or false,
        desat=inp.desat or false,
        cloud=inp.cloud or false,
    }
end
return W
