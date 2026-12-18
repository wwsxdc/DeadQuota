-- Virus adaptation (mutations). Pure: state in, state/commands out. State = {lv={..}, points={..}, seed=string, scan=float,
-- cooldown=float (firearm echo), frenzy={x,y,z,untilTime}?}
local A={}
local KEYS={"melee","fire","firearm","blood"}
A.KEYS=KEYS
local LABELS_ORDER={"vehicle","melee","fire","firearm","blood"}

function A.new(rng,now_h)
    local a={lv={vehicle=1,melee=0,fire=0,firearm=0,blood=0},points={vehicle=0,melee=0,fire=0,firearm=0,blood=0},scan=now_h+6,cooldown=0}
    a.seed=KEYS[rng:int(4)+1]
    a.lv[a.seed]=1
    return a
end

-- kill / impact scored; phase>=2 grows everything 25 %
function A.add(a,k,n,phase)
    a.points[k]=a.points[k]+n*(phase>=2 and 1.25 or 1)
end

-- threshold check; returns list {{k=,lv=},...} of new levels
function A.scan(a,limits,now_h)
    local up={}
    for _,k in ipairs(LABELS_ORDER) do
        local v=a.points[k]
        for lv=1,3 do
            if v>=limits[k][lv] and lv>a.lv[k] then a.lv[k]=lv up[#up+1]={k=k,lv=lv} end
        end
    end
    a.scan=now_h+6
    return up
end

-- thermite burn: weaken the strongest branch by 1-2 levels
function A.weaken(a,limits,rng)
    local k=KEYS[1]
    for _,v in ipairs(KEYS) do if a.lv[v]>a.lv[k] then k=v end end
    a.lv[k]=math.max(0,a.lv[k]-rng:range(1,3))
    a.points[k]=limits[k][a.lv[k]] or 0
    return k,a.lv[k]
end

-- firearm echo: returns radius if the shot should call the screamer echo now, else nil. Sets the 90 s cooldown.
function A.echo(a,t_s)
    local r=({80,110,140})[a.lv.firearm]
    if r and t_s>=a.cooldown then a.cooldown=t_s+90 return r end
end

-- vehicle hit on a zombie: chance (percent) that the engine stalls; drivers are 65 % less affected
function A.stall_chance(a,driver_role_is_driver)
    local c=({15,25,35})[a.lv.vehicle] or 0
    if driver_role_is_driver then c=c*0.35 end
    return c
end

-- melee kill spore burst: percent chance
function A.spore_chance(a) return 10*a.lv.melee end

-- seconds a burning zombie keeps sprinting
function A.fire_run_s(a) return ({5,8,12})[a.lv.fire] end

function A.start_frenzy(a,pos,t_s) a.frenzy={x=pos.x,y=pos.y,z=pos.z,untilTime=t_s+18} end

function A.in_frenzy(a,pos,t_s,U)
    local f=a.frenzy
    return f~=nil and f.untilTime>t_s and U.dist(pos,f)<=28
end
return A
