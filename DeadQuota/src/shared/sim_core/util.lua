-- Pure helpers shared by sim_core (no PZ API). DQ_Utils.lua keeps the old names as thin wrappers over these.
local U={}

function U.dist(a,b)
    if (a.z or 0)~=(b.z or 0) then return 99999 end
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end

function U.near(a,b,r) return b~=nil and b.x~=nil and U.dist(a,b)<=r end

function U.night(h) return h>=21 or h<6 end

function U.target(bases,cycle,players)
    -- integer percent arithmetic: 350*1.4 in floating point is 489.99..., the quota must be exactly 490
    return math.floor(bases[cycle]*(100+40*(math.max(1,players)-1))/100)
end

function U.stage(t)
    if t<=0 then return "spoiled" elseif t<0.5 then return "critical" elseif t<=1 then return "warning" end
    return "fresh"
end

-- does zombie `id` run tonight? (stable hash, same answer for the same id within a game day)
function U.runner(id,night,phase,localNight,fails,now_h)
    if not night then return false end
    local n=phase==1 and 10 or 15
    if (localNight or 0)>=3 or (fails or 0)>0 then n=30 end
    if phase==4 then n=n+10 end
    return (id*71+math.floor(now_h/24)*31)%100<n
end
return U
