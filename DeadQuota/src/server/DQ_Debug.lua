if not isServer() then return end
require "DQ_QuotaServer"
local D=DQ

-- Developer tools (admin only). Client side: client/DQ_DebugPanel.lua (F10 panel, F9 = spawn all).
-- Commands (module DeadQuota): DebugSpawn{what=all|props|items|screamer}, DebugClear, DebugLog.
local function isAdmin(p)
    local lvl=p.getAccessLevel and p:getAccessLevel() or nil
    return lvl~=nil and lvl~="" and string.lower(lvl)~="none"
end

local SOLID_SPRITE={}
local function prop(a,tag,sprite)
    local q=D.square(a)
    if not q then return end
    local list=q:getObjects()
    for i=0,list:size()-1 do
        if list:get(i):getModData().dqTag==tag then return true end
    end
    local o=IsoObject.new(q,sprite,tag)
    o:getModData().dqTag=tag
    q:AddTileObject(o)
    o:transmitCompleteItemToClients()
    local S=D.Config.sprites
    if sprite~=S.patch and sprite~=S.coreBurned then D.block(q,tag) end
    return true
end

-- first free square at/near a wanted offset, so the props do not overlap
local function spot(p,dx,dy,used)
    local b=D.pos(p)
    for r=0,3 do
        for x=-r,r do for y=-r,r do
            local a={x=b.x+dx+x,y=b.y+dy+y,z=b.z}
            local key=a.x..","..a.y
            if not used[key] and D.free(a) then used[key]=true return a end
        end end
    end
end

local zeds=D.dbgZombies or {}
D.dbgZombies=zeds

local function spawnProps(p,ok,used)
    local S=D.Config.sprites
    local list={
        {3,0,"DQ_DbgTerminal","terminal",true},{0,3,"DQ_DbgPod","pod",false},
        {-3,0,"DQ_DbgRig",S.rig,"prop"},{3,3,"DQ_DbgNight",S.night,"prop"},{-3,3,"DQ_DbgCore",S.core,"prop"},
        {3,-3,"DQ_DbgCoreB",S.coreBurned,"prop"},{0,-3,"DQ_DbgPatch",S.patch,"prop"},
    }
    local names={"terminal","pod","rig","night","core","coreBurned","patch"}
    for i,e in ipairs(list) do
        local a=spot(p,e[1],e[2],used)
        local made
        if a then
            if e[4]=="terminal" then made=D.container(a,e[3],true)
            elseif e[4]=="pod" then made=D.container(a,e[3])
            else made=prop(a,e[3],e[4]) end
        end
        if made then
            table.insert(ok,names[i])
            local q=a and D.square(a)
            if q then D.log("debug","solid "..names[i].."="..tostring(q:isSolid())) end
        else D.log("debug","no-room "..names[i]) end
    end
end

local function giveItems(p,s,ok,used)
    local inv=p:getInventory()
    for _,kind in ipairs({"DeadQuota.BioSample","DeadQuota.BlackBox","DeadQuota.ThermiteRig","DeadQuota.FieldGPS"}) do
        local i=instanceItem and instanceItem(kind) or InventoryItemFactory.CreateItem(kind)
        if i then
            D.give(inv,i)
            if kind=="DeadQuota.BioSample" and s.samples then D.patch{D.P.setk("samples",tostring(i:getID()),D.now()+3)} end
        end
    end
    table.insert(ok,"inventory")
    local g=spot(p,0,-6,used)
    local sq=g and D.square(g)
    if not sq then return end
    for i,kind in ipairs({"DeadQuota.BioSample","DeadQuota.BlackBox"}) do
        local it=instanceItem and instanceItem(kind) or InventoryItemFactory.CreateItem(kind)
        if it then
            local okw=pcall(function()
                sq:AddWorldInventoryItem(it,0.25+0.5*(i-1),0.5,0)
                local w=it:getWorldItem()
                if w and w.transmitCompleteItemToClients then w:transmitCompleteItemToClients() end
            end)
            if okw then table.insert(ok,"ground:"..kind:sub(11)) end
        end
    end
end

local function spawnScreamer(p,ok,used)
    for i=#zeds,1,-1 do
        local z=zeds[i]
        if not z or z:isDead() or not z:getSquare() then table.remove(zeds,i) end
    end
    if #zeds>=3 then table.insert(ok,"screamer:max3") return end
    local z=spot(p,0,7+#zeds*2,used)
    if not z then return end
    local group=addZombiesInOutfit(z.x,z.y,z.z,1,"DQ_Screamer",50)
    if group and group:size()>0 then
        local zed=group:get(0)
        pcall(function() zed:setUseless(true) end)
        table.insert(zeds,zed)
        table.insert(ok,"screamer")
    end
end

function D.actions.DebugLiveScreamer(p,a,s)
    if not isAdmin(p) then return end
    local ok=D.debugScreamer and D.debugScreamer(p)
    D.alert(ok and "DQ debug: live screamer spawned 16-29 tiles away (it charges when you are within 14)" or "DQ debug: no free square for a screamer",p,nil,"debug-live")
end

function D.actions.DebugSpawn(p,a,s)
    if not isAdmin(p) then return D.alert("DeadQuota: debug is admin-only",p,nil,"debug-denied") end
    local what=a.what or "all"
    local ok,used={},{}
    if what=="all" or what=="props" then spawnProps(p,ok,used) end
    if what=="all" or what=="items" then giveItems(p,s,ok,used) end
    if what=="all" or what=="screamer" then spawnScreamer(p,ok,used) end
    D.log("debug",what..": "..table.concat(ok,","))
    D.alert("DQ debug ["..what.."]: "..table.concat(ok,", "),p,nil,"debug-spawn")
end

-- remove debug props near the player, and the passive screamers we spawned
function D.actions.DebugClear(p,a,s)
    if not isAdmin(p) then return end
    local b=D.pos(p) local n=0
    for x=b.x-14,b.x+14 do for y=b.y-14,b.y+14 do
        local q=getCell():getGridSquare(x,y,b.z)
        if q then
            for i=q:getObjects():size()-1,0,-1 do
                local o=q:getObjects():get(i)
                local tag=o:getModData().dqTag or o:getModData().dqBlock
                if tag and string.sub(tag,1,6)=="DQ_Dbg" then
                    pcall(function() q:transmitRemoveItemFromSquare(o) q:RemoveTileObject(o) end)
                    n=n+1
                end
            end
        end
    end end
    local zc=0
    for i=#zeds,1,-1 do
        local z=zeds[i]
        pcall(function() z:removeFromWorld() z:removeFromSquare() end)
        zc=zc+1 table.remove(zeds,i)
    end
    D.log("debug","clear objects="..n.." zombies="..zc)
    D.alert("DQ debug: removed "..n.." objects, "..zc.." zombies",p,nil,"debug-clear")
end

-- last server log lines for the panel
function D.actions.DebugLog(p,a)
    if not isAdmin(p) then return end
    local out={}
    local buf=D.logBuf or {}
    for i=math.max(1,#buf-59),#buf do out[#out+1]=buf[i] end
    D.send(p,"DebugLog",{lines=out})
end

-- DebugDate: jump an existing world to December 12 (the DeadQuota sandbox preset starts in December)
function D.actions.DebugDate(p,a)
    if not isAdmin(p) then return end
    local ok,err=pcall(function() local t=getGameTime() t:setMonth(11) t:setDay(11) end)
    local msg=ok and "date set: December 12 (experimental in MP, check the clock)" or ("date FAILED "..tostring(err))
    D.log("debug",msg)
    D.alert("DQ: "..msg,p,nil,"debug-date")
end

-- test helpers: credits for the terminal shop, and jump the clock close to a night start
function D.actions.DebugCredits(p,a,s)
    if not isAdmin(p) then return end
    D.patch{D.P.add("credits",a.amount or 1000)}
    D.log("debug","credits +"..tostring(a.amount or 1000))
    D.sync()
    D.alert("DQ debug: credits "..s.credits,p,nil,"debug-credits")
end
function D.actions.DebugTime(p,a)
    if not isAdmin(p) then return end
    local ok,err=pcall(function() getGameTime():setTimeOfDay(a.hour or 20.9) end)
    local msg=ok and ("time set to "..tostring(a.hour or 20.9)) or ("time FAILED "..tostring(err))
    D.log("debug",msg)
    D.alert("DQ debug: "..msg,p,nil,"debug-time")
end

-- profiler: DebugProf{on=bool} - toggle the server profiler to match the client button and dump its table to the server log
function D.actions.DebugProf(p,a)
    if not isAdmin(p) then return end
    if a.on and not D.prof.on then D.prof.start()
    elseif not a.on and D.prof.on then D.prof.stop() end
    D.log("prof","--- server ---")
    for _,l in ipairs(D.prof.report()) do D.log("prof",l) end
    D.alert("DQ profiler dump written to the server log (Log: server)",p,nil,"debug-prof")
end
