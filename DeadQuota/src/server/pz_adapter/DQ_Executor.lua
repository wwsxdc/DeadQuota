if not isServer() then return end
require "backend_facade"
local D=DQ
local B=D.Backend

-- PZ adapter, server side: starts the backend, turns backend commands into engine calls (the only place where the
-- backend's plain tables meet PZ objects). Command list: docs/BRIDGE_CONTRACT.md section 5.
D.zref=D.zref or setmetatable({},{__mode="v"})   -- zid -> zombie object for the commands that name one
D.stalls=D.stalls or {}                           -- vehicle -> stop time (engines forced off)

-- The backend owns the State ({campaign=,adapt=}): handed over once here, read back with Backend.getState(). In Lua mode both
-- tables ARE the ModData tables, so persistence is automatic; in Rust mode SAVE_STATE copies the State back into ModData.
function D.backend()
    if not B.ready() then
        local C=D.Config
        B.init({seed=(getTimestampMs()%2147483646)+1,limits=C.limits,center=C.center,bases=C.bases,special=C.special,sites=C.sites},
            {campaign=ModData.getOrCreate("DeadQuota_State"),adapt=ModData.getOrCreate("DQ_SanitarAdapt")})
        B.dispatch("AdaptInit",{now_h=D.now()})
        D.log("backend","mode="..B.mode())
    end
    return B
end
function D.resetBackend() B.reset() D.mirror=nil end

-- read view of the campaign State. Lua mode: the live table. Rust mode: a mirror refreshed after every command flush that
-- contained STATE_DIRTY (in place, so references held by callers stay valid for top-level fields).
function D.state()
    D.backend()
    if B.mode()=="rust" then
        if not D.mirror then D.mirror={} D.mirrorDirty=true end
        if D.mirrorDirty then
            local src=B.getState().campaign
            for k in pairs(D.mirror) do D.mirror[k]=nil end
            for k,v in pairs(src) do D.mirror[k]=v end
            D.mirrorDirty=false
        end
        return D.mirror
    end
    return B.getState().campaign
end

-- StatePatch helpers: the ONLY way adapter code changes State.   D.patch{ P.set("credits",5), P.add("quotaProgress",10) }
local P={}
D.P=P
function P.set(path,value) return {op="set",path=path,value=value} end
function P.add(path,delta) return {op="add",path=path,delta=delta} end
function P.del(path) return {op="del",path=path} end
function P.push(path,value) return {op="push",path=path,value=value} end
function P.removeAt(path,index) return {op="remove_at",path=path,index=index} end
function P.setk(path,key,value) return {op="setk",path=path,key=key,value=value} end
function P.delk(path,key) return {op="delk",path=path,key=key} end
function D.patch(ops) if #ops>0 then D.emit("StatePatch",{ops=ops}) end end

local function player(pid)
    local found
    D.players(function(p) if p:getOnlineID()==pid then found=p end end)
    return found
end

local function target(t) if t=="all" or t==nil then return nil end return player(t) end

-- command codes -> texts (Russian literals are converted to getText keys at build time)
local function alertText(c)
    if c.code=="wall_exit" then return "Выход из сектора. Смертельная концентрация спор" end
    if c.code=="cycle" then return "Цикл "..c.cycle.." / квота "..c.quota end
    if c.code=="bonus" then return "Премия за досрочную сдачу +"..c.bonus end
    if c.code=="cleared" then return "Квоты закрыты. Выжгите оба очага" end
    if c.code=="locked" then return "Два провала подряд. Терминал заблокирован" end
    if c.code=="overtime" then return "Нет отклика. Аварийный маяк в 22:00. Снабжение урезано" end
    if c.code=="siren" then return "Сирена FOB" end
    if c.code=="won" then return "Эвакуация завершена" end
    if c.code=="jam" then return "Термит заклинило. ПКМ рядом с установкой" end
    if string.sub(c.code,1,9)=="mutation." then return "Мутация / "..D.labels[c.label].." "..c.level end
    return c.code
end

local X={}
function X.ALERT(c)
    local p=target(c.target)
    if c.target and c.target~="all" and not p then return end
    local logcode=c.code
    if c.code=="cycle" then logcode="cycle="..c.cycle.." target="..c.quota end
    D.alert(alertText(c),p,c.sound,logcode)
end
function X.SEND_CLIENT(c)
    local p=target(c.target)
    if c.target and c.target~="all" and not p then return end
    local payload=c.payload
    if payload and payload.text_code=="echo" then payload.text="Перекличка" payload.text_code=nil end
    D.send(p,c.name,payload)
end
function X.ADD_SOUND(c)
    local src=c.source_pid and player(c.source_pid) or c.source_zid and D.zref[c.source_zid] or nil
    addSound(src,c.x,c.y,c.z,c.radius,c.volume)
end
function X.LURE(c) D.lure({x=c.x,y=c.y,z=c.z},c.count,c.exclude_zid and D.zref[c.exclude_zid] or nil) end
function X.MARK_SOUND() end   -- the backend remembers the loud spot itself
function X.ZOMBIE_USELESS(c) local z=D.zref[c.zid] if z then z:setUseless(c.value) end end
function X.VEHICLE_SHUTOFF(c)
    local v=getVehicleById(c.vid)
    if v then D.stalls[v]=D.sec()+c.duration_s v:shutOff() D.log("stall",c.vid) end
end
function X.SYNC_STATE() D.sync() end
function X.STATE_DIRTY() D.mirrorDirty=true end
function X.SAVE_STATE(c)
    if B.mode()~="rust" then return end        -- Lua mode: the State tables are the ModData tables already
    for key,src in pairs({DeadQuota_State=c.state.campaign,DQ_SanitarAdapt=c.state.adapt}) do
        local dst=ModData.getOrCreate(key)
        for k in pairs(dst) do dst[k]=nil end
        for k,v in pairs(src) do dst[k]=v end
    end
end
function X.CLEAR_SCREAMERS() if D.clearScream then D.clearScream() end end
function X.WAVE(c) if D.wave then D.wave({x=c.x,y=c.y,z=c.z},c) end end
function X.REMOVE_NIGHT(c)
    for _,n in ipairs(D.state().nightCrates) do if n.id==c.id then D.removeNight(n) end end
end
function X.SITE_PROPS() if D.siteProps then D.siteProps(D.state()) end end
function X.LOG(c) D.log(c.event,c.detail) end
function X.SCREAMER_REMOVED(c) if D.screamerRemoved then D.screamerRemoved(c.zid) end end

-- run every pending backend command
function D.flush()
    for _,c in ipairs(B.pollCommands()) do
        local f=X[c.cmd]
        if f then local ok,err=pcall(f,c) if not ok then D.log("error.cmd."..tostring(c.cmd),err) end
        else D.log("error.cmd","unknown "..tostring(c.cmd)) end
    end
end

-- dispatch + flush helper for the adapters
function D.emit(kind,payload)
    D.backend().dispatch(kind,payload)
    D.flush()
end
function D.markSound(x,y,z) D.emit("MarkSound",{x=x,y=y,z=z}) end
return D
