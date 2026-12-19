if not isServer() then return end
require "DQ_QuotaServer"
local D=DQ
-- Centres of Nav strips around Rosewood, B42. Keep a margin for FOB placement.
local roads={{7910,10830},{8040,10830},{8100,10950},{8100,10992},{7660,11204},{7790,11204},
    {8460,11204},{8590,11204},{8680,11204},{8050,11578},{7970,11777},{8370,11735},{8210,11777},{8310,11777}}
local loot={{"WaterBottleFull","Battery","Battery","Bullets9mmBox","DeadQuota.SquadDogtag"},
    {"PetrolCan","Wrench","Screwdriver","Bullets9mmBox","DeadQuota.BlackBox"},
    {"Bandage","Bandage","Pills","Antibiotics","DeadQuota.BioSample"}}
local function roll(m,day)
    local kinds={1,2,3}
    local pool={}
    for _,a in ipairs(roads) do table.insert(pool,a) end
    m.preview=nil
    m.pois={}
    for j=1,2+ZombRand(2) do
        local a=table.remove(pool,1+ZombRand(#pool))
        local v={x=a[1],y=a[2],z=0,id="poi"..day.."_"..j,kind=table.remove(kinds,1+ZombRand(#kinds))}
        table.insert(m.pois,v)
        for k=#pool,1,-1 do
            if math.abs(pool[k][1]-v.x)+math.abs(pool[k][2]-v.y)<120 then table.remove(pool,k) end
        end
    end
    m.poiDay=day
    D.sync()
end
local function spawn(v)
    if v.done then return end
    local cell=getCell()
    local n=({3,6,4})[v.kind]+ZombRand(v.kind==2 and 5 or 3)
    if cell:getZombieList():size()+n+(v.kind==1 and 3 or 0)>90 then return end
    local spot
    for radius=0,3 do
        for dx=-radius,radius do
            local a={x=v.x+dx,y=v.y+radius,z=0}
            if D.free(a) then spot=a break end
        end
        if spot then break end
    end
    if not spot then return end
    local items={}
    local sample
    for _,kind in ipairs(loot[v.kind]) do
        local i=D.makeItem(kind)
        if not i then return end
        if kind=="DeadQuota.BioSample" then
            sample=i
            i:getModData().dqExpireHour=D.now()+4
            i:getModData().dqValue=400
        end
        table.insert(items,i)
    end
    local c=D.container(spot,"DQ_POI_"..v.id)
    if not c or not D.stock(c,items) then return end
    v.done=true
    if sample then
        local key=tostring(sample:getID())
        D.patch{D.P.setk("samples",key,sample:getModData().dqExpireHour),D.P.setk("values",key,400)}
    end
    local x,y=spot.x,spot.y
    if v.kind==1 then
        local group=addZombiesInOutfit(x+1,y,0,2+ZombRand(2),"ArmyCamoGreen",0)
        if group then D.each(group,function(z) z:Kill(nil) end) end
    end
    addZombiesInOutfit(x-2,y,0,n,v.kind==2 and "ArmyCamoGreen" or nil,50)
    D.log("poi.spawn",v.id.." kind="..v.kind.." guards="..n.." at="..x..","..y)
    return true
end
function D.poiStep(s)
    local m=D.field()
    local day=math.floor(D.now()/24)
    if m.poiDay~=day then roll(m,day) end
    if s.surge then return end
    for _,v in ipairs(m.pois) do
        if not v.done then D.players(function(p) if D.near(p,v,40) then spawn(v) end end) end
    end
end
function D.actions.DebugPOI(p,a,s)
    if string.lower(p:getAccessLevel() or "")~="admin" or s.surge then return end
    local m=D.field()
    local j=(m.debug or 0)+1
    local v=D.pos(p)
    v.x=v.x+9 v.y=v.y+(j%5)-2 v.kind=(j-1)%3+1 v.id="test"..j
    if spawn(v) then
        m.debug=j
        m.preview=v
        D.sync()
    else D.alert("Нет места или много зомби",p) end
end
return D
