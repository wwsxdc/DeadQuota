-- sim_core.core: the server backend in pure Lua (the Rust port replaces this file). Surface, see docs/BRIDGE_CONTRACT.md:
--   core:dispatch(type,payload)  core:tick(dt,snapshot)  core:pollCommands()  core:query(name,payload)  core:getState()
-- The core OWNS the State: {campaign={...}, adapt={...}}. Both tables are handed over once in new(config,state) and are only
-- read back through getState(); the adapter changes them through events (incl. StatePatch). No PZ globals in this file.
local Rng=require "sim_core/rng"
local U=require "sim_core/util"
local Adapt=require "sim_core/adapt"
local Hazard=require "sim_core/hazard"
local Screamer=require "sim_core/screamer"
local Campaign=require "sim_core/campaign"
local Outbreak=require "sim_core/outbreak"
local Patch=require "sim_core/patch"

local C={}
C.__index=C
C.CONTRACT=1

-- config: {seed,limits,center,bases,special,sites}; state: {campaign=table?,adapt=table?} (missing parts are created)
function C.new(config,state)
    local self=setmetatable({config=config,queue={},state=state or {}},C)
    local st=self.state
    st.campaign=st.campaign or {}
    st.adapt=st.adapt or {}
    if not st.campaign.fob then Campaign.init(st.campaign,config) end
    st.campaign.drops=st.campaign.drops or {}
    st.adapt.rng=st.adapt.rng or {s=(config.seed or 1)}      -- the rng state lives inside State.adapt (persisted)
    self.rng=Rng.from(st.adapt.rng)
    self.adapt=st.adapt
    self.campaign=st.campaign
    self.hazard=Hazard.new()
    self.scream={}
    return self
end

local function emit(self,c)
    if c.cmd=="MARK_SOUND" then self.hazard.sound={x=c.x,y=c.y,z=c.z} end   -- the surge lure follows the last loud spot
    self.queue[#self.queue+1]=c
end
local function emitAll(self,list) for _,c in ipairs(list) do emit(self,c) end end

local H={}
-- {now_h}: first start of a world creates the mutation state
function H.AdaptInit(self,p)
    if not self.adapt.lv then
        local fresh=Adapt.new(self.rng,p.now_h)
        for k,v in pairs(fresh) do self.adapt[k]=v end
    end
end

-- ===== adaptation =====
-- {branch="fire"|"firearm"|"melee"|"blood"|nil, phase=int, near={{pid,x,y,z,mask,medic}...}?}
function H.ZombieKill(self,p)
    local a=self.adapt
    if p.branch then Adapt.add(a,p.branch,1,p.phase or 1) end
    if p.branch=="melee" and self.rng:int(100)<Adapt.spore_chance(a) then
        for _,q in ipairs(p.near or {}) do
            if not q.mask then
                emit(self,{cmd="ADD_SOUND",source_pid=q.pid,x=math.floor(q.x),y=math.floor(q.y),z=math.floor(q.z),radius=14,volume=100})
                emit(self,{cmd="SEND_CLIENT",target=q.pid,name="Exposure",payload={kind="spores",medic=q.medic and true or false}})
            end
        end
    end
end

-- vehicle ran into a knocked-down zombie: {phase, driver=bool, engine=bool, vid=int}
function H.VehicleImpact(self,p)
    Adapt.add(self.adapt,"vehicle",1,p.phase or 1)
    local chance=Adapt.stall_chance(self.adapt,p.driver)
    if p.engine and self.rng:int(10000)<chance*100 then
        emit(self,{cmd="VEHICLE_SHUTOFF",vid=p.vid,duration_s=self.rng:range(3,6)})
    end
end

-- {pid,x,y,z,t_s,loud}: firearm shot, maybe a Screamer echo
function H.WeaponShot(self,p)
    local r=Adapt.echo(self.adapt,p.t_s)
    emit(self,{cmd="MARK_SOUND",x=p.x,y=p.y,z=p.z})
    if r then
        emit(self,{cmd="ADD_SOUND",source_pid=p.pid,x=p.x,y=p.y,z=p.z,radius=r,volume=100})
        emit(self,{cmd="LURE",x=p.x,y=p.y,z=p.z,count=10})
        emit(self,{cmd="SEND_CLIENT",target="all",name="BroadcastAlert",payload={text_code="echo",sound="DQ_ScreamerRoar",code="echo"}})
    end
end

-- {now_h, force?}: level ups raise alerts
function H.AdaptScan(self,p)
    local a=self.adapt
    if not p.force and p.now_h<a.scan then return end
    local up=Adapt.scan(a,self.config.limits,p.now_h)
    for _,u in ipairs(up) do
        emit(self,{cmd="ALERT",code="mutation."..u.k..u.lv,target="all",label=u.k,level=u.lv,sound="DQ_Static"})
    end
    for _,k in ipairs({"vehicle","melee","fire","firearm","blood"}) do
        emit(self,{cmd="LOG",event="scan",detail=k.." score="..a.points[k].." lv="..a.lv[k]})
    end
    if #up>0 then emit(self,{cmd="SYNC_STATE",target="all"}) end
end

-- a thermite burn weakens the strongest mutation
function H.Weaken(self)
    local k,lv=Adapt.weaken(self.adapt,self.config.limits,self.rng)
    emit(self,{cmd="LOG",event="weaken",detail=k.." "..lv})
end

-- ===== screamers =====
-- {id, pos, down, dead, near14, near90, t}: one screamer, one step
function H.ScreamerStep(self,p)
    local e=self.scream[p.id]
    if not e then e=Screamer.new() self.scream[p.id]=e end
    local cmds,removed=Screamer.step(e,p.id,p)
    for _,c in ipairs(cmds) do
        if c.cmd=="FRENZY" then
            Adapt.start_frenzy(self.adapt,c,p.t)
            emit(self,{cmd="SEND_CLIENT",target="all",name="Frenzy",payload={x=c.x,y=c.y,z=c.z}})
        else emit(self,c) end
    end
    if removed then self.scream[p.id]=nil emit(self,{cmd="SCREAMER_REMOVED",zid=p.id}) end
end
function H.ScreamerRemove(self,p) self.scream[p.id]=nil end
function H.ScreamersClear(self) self.scream={} end

-- ===== campaign =====
function H.CycleStart(self,p) emitAll(self,Campaign.start(self.campaign,p.c,p.t,p.online,self.config)) end
function H.CycleClose(self,p) emitAll(self,Campaign.close(self.campaign,p.early,p.now,p.online,self.config)) end
function H.Deadline(self,p) emitAll(self,Campaign.deadline(self.campaign,p.t,p.hour,p.online,self.config)) end
function H.QuotaScale(self,p) emitAll(self,Campaign.scale(self.campaign,p.now_h,p.online,self.config)) end
function H.Siren(self,p) emitAll(self,Campaign.siren(self.campaign,p.now_h,p.t_s)) end
function H.Beacon(self,p) emitAll(self,Campaign.beacon(self.campaign,p.dt,p.held)) end

-- ===== outbreak defence =====
function H.OutbreakProgress(self,p)
    for _,c in ipairs(Outbreak.progress(self.campaign,p)) do
        if c.cmd=="WEAKEN" then H.Weaken(self) else emit(self,c) end
    end
end

-- ===== adapter-owned game code writing to State =====
function H.StatePatch(self,p) Patch.apply(self.campaign,p.ops) end   -- paths are relative to State.campaign
function H.MarkSound(self,p) self.hazard.sound={x=p.x,y=p.y,z=p.z} end
function H.SaveRequested(self) emit(self,{cmd="SAVE_STATE",state=self.state}) end

function C:dispatch(kind,payload)
    local h=H[kind]
    if not h then return false,"unknown event "..tostring(kind) end
    h(self,payload or {})
    if kind~="MarkSound" and kind~="SaveRequested" then self.queue[#self.queue+1]={cmd="STATE_DIRTY"} end
    return true
end

-- once per hazard second: {hazard={players,center,radius,night,surge,now_h,stress_dist}}
function C:tick(dt,snap)
    if snap and snap.hazard then
        local h=snap.hazard
        h.crash=self.campaign.crash
        local cmds=Hazard.step(self.hazard,h)
        emitAll(self,cmds)
        if #cmds>0 then self.queue[#self.queue+1]={cmd="STATE_DIRTY"} end
    end
end

function C:pollCommands()
    local q=self.queue
    self.queue={}
    return q
end

-- ===== queries (read-only, synchronous) =====
local Q={}
function Q.levels(self) return self.adapt.lv end
function Q.points(self) return self.adapt.points end
function Q.runner(self,p) return U.runner(p.id,p.night,p.phase,p.localNight,p.fails,p.now_h) end
function Q.frenzy_at(self,p) return Adapt.in_frenzy(self.adapt,p.pos,p.t,U) end
function Q.fire_run_s(self) return Adapt.fire_run_s(self.adapt) end
function Q.hazard_sound(self) return self.hazard.sound end
function Q.scream_state(self,p) local e=self.scream[p.id] return e and e.state end
function Q.met(self) return Campaign.met(self.campaign) end
function C:query(name,payload)
    local q=Q[name]
    if not q then return nil end
    return q(self,payload or {})
end

function C:getState() return self.state end
C.mode="lua"
return C
