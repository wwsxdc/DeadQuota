require "DQ_Log"
require "DQ_Config"
local D=DQ

function D.now() return getGameTime():getWorldAgeHours() end

function D.hour() return getGameTime():getTimeOfDay() end

function D.sec() return getTimestampMs()/1000 end

function D.night(h) return h>=21 or h<6 end

function D.pos(o) return {x=math.floor(o:getX()),y=math.floor(o:getY()),z=math.floor(o:getZ())} end

function D.dist(a,b)
    if a.z~=b.z then return 99999 end
    return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2)
end

function D.near(p,b,r) return b and b.x and D.dist(D.pos(p),b)<=r end

function D.square(a) return getCell():getGridSquare(a.x,a.y,a.z) end

function D.each(list,fn)
    for i=list:size()-1,0,-1 do fn(list:get(i)) end
end

function D.target(c,n) return math.floor(D.Config.bases[c]*(100+40*(math.max(1,n)-1))/100) end

function D.stage(t)
    if t<=0 then return "spoiled" elseif t<0.5 then return "critical" elseif t<=1 then return "warning" end
    return "fresh"
end

function D.sample(p,fn)
    local function scan(c)
        D.each(c:getItems(),function(i)
            if i:getFullType()=="DeadQuota.BioSample" then fn(i,i:getModData()) end
        end)
    end
    scan(p:getInventory())
    local b=p:getClothingItem_Back()
    if b and instanceof(b,"InventoryContainer") then scan(b:getInventory()) end
end
D.labels={vehicle="Биомасса",fire="Агония",firearm="Перекличка",melee="Гнойный штамм",blood="Кровавый след"}
function D.runner(id,s)
    if not D.night(D.hour()) then return false end
    local n=s.phase==1 and 10 or 15
    if (s.localNight or 0)>=3 or (s.fails or 0)>0 then n=30 end
    if s.phase==4 then n=n+10 end
    return (id*71+math.floor(D.now()/24)*31)%100<n
end
return D
