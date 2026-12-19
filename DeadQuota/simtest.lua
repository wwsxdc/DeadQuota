-- sim_core tests: pure Lua, NO PZ globals at all (that is the point). Run by test.py in a clean VM.
package.path="src/shared/?.lua"
local Rng=require "sim_core/rng"
local U=require "sim_core/util"
local Adapt=require "sim_core/adapt"
local Hazard=require "sim_core/hazard"
local Screamer=require "sim_core/screamer"
local Core=require "sim_core/core"

-- ---------- rng: deterministic, Park-Miller with seed 1 (the Rust port must match these numbers)
local r=Rng.new(1)
assert(r:next()==48271 and r:next()==182605794 and r:next()==1291394886 and r:next()==1914720637 and r:next()==2078669041)
local a,b=Rng.new(99),Rng.new(99)
for _=1,50 do assert(a:int(100)==b:int(100)) end
for _=1,500 do local v=a:range(3,6) assert(v>=3 and v<=5) end
local saved=Rng.new(7) saved:next() local copy=Rng.from({s=saved.s}) assert(copy:next()==saved:next())

-- ---------- util
assert(U.dist({x=0,y=0,z=0},{x=3,y=4,z=0})==5 and U.dist({x=0,y=0,z=0},{x=3,y=4,z=1})==99999)
assert(U.night(21) and U.night(5.9) and not U.night(6) and not U.night(20.9))
assert(U.target({350,800,1400},2,2)==1120 and U.target({350,800,1400},1,1)==350 and U.target({350,800,1400},1,2)==490)
assert(U.stage(2)=="fresh" and U.stage(1)=="warning" and U.stage(0.4)=="critical" and U.stage(0)=="spoiled")
assert(U.runner(10,false,1,0,0,100)==false)
local n=0 for id=1,1000 do if U.runner(id,true,1,0,0,48) then n=n+1 end end
assert(n>=90 and n<=110)          -- phase 1: 10 %

-- ---------- adapt
local lim={vehicle={0,15,35},melee={25,55,95},fire={15,35,65},firearm={20,45,80},blood={20,45,80}}
local ad=Adapt.new(Rng.new(5),0)
assert(ad.lv.vehicle==1 and ad.scan==6)
local seeds=0 for _,k in ipairs(Adapt.KEYS) do seeds=seeds+ad.lv[k] end assert(seeds==1 and ad.lv[ad.seed]==1)
Adapt.add(ad,"fire",20,1) assert(ad.points.fire==20)
Adapt.add(ad,"fire",20,2) assert(ad.points.fire==45)           -- phase 2: x1.25
local up=Adapt.scan(ad,lim,10) assert(ad.lv.fire==2 and #up>=1 and ad.scan==16)
local k,lv=Adapt.weaken(ad,lim,Rng.new(3)) assert(ad.lv[k]<=2)
local e=Adapt.new(Rng.new(1),0) e.lv.firearm=2
assert(Adapt.echo(e,100)==110 and Adapt.echo(e,150)==nil and Adapt.echo(e,191)==110)   -- 90 s cooldown
e.lv.vehicle=2 assert(Adapt.stall_chance(e,false)==25 and math.abs(Adapt.stall_chance(e,true)-8.75)<1e-9)
e.lv.melee=3 assert(Adapt.spore_chance(e)==30)
e.lv.fire=3 assert(Adapt.fire_run_s(e)==12)
Adapt.start_frenzy(e,{x=5,y=5,z=0},100)
assert(Adapt.in_frenzy(e,{x=10,y=5,z=0},105,U) and not Adapt.in_frenzy(e,{x=40,y=5,z=0},105,U) and not Adapt.in_frenzy(e,{x=10,y=5,z=0},119,U))

-- ---------- hazard
local hz=Hazard.new()
local inp={players={{pid=1,name="a",x=8110,y=11600,z=0,light=false},{pid=2,name="b",x=8110,y=11900,z=0,light=true}},
    center={x=8110,y=11600,z=0},radius=750,night=false,surge=false,now_h=0}
assert(#Hazard.step(hz,inp)==0)
inp.players[2].y=12500 local c=Hazard.step(hz,inp)
assert(c[1].cmd=="ALERT" and c[1].code=="wall_exit" and c[1].target==2 and c[2].cmd=="SEND_CLIENT" and c[2].name=="Exposure")
c=Hazard.step(hz,inp) assert(#c==1 and c[1].cmd=="SEND_CLIENT")        -- alert only on crossing
inp.players[2].y=11900 inp.night=true inp.surge=true
c=Hazard.step(hz,inp)
local has={} for _,x in ipairs(c) do has[x.cmd]=(has[x.cmd] or 0)+1 end
assert(has.MARK_SOUND==1 and has.ADD_SOUND==2 and has.LURE==1 and has.SEND_CLIENT==2)   -- stress x2 (far apart), light noise, surge lure
inp.crash={a=1} inp.now_h=2 c=Hazard.step(hz,inp) assert(inp.crash.a==nil)

-- ---------- screamer state machine
local sm=Screamer.new()
local base={pos={x=100,y=100,z=0},near14={{pid=1,x=105,y=100,z=0,sees=true}},near90={1},t=0,down=false,dead=false}
local cmds=Screamer.step(sm,7,base) assert(sm.state=="charging" and cmds[1].cmd=="ZOMBIE_USELESS" and cmds[1].value==true)
base.down=true base.t=2.4 Screamer.step(sm,7,base) assert(sm.state=="idle")
base.down=false base.t=3 Screamer.step(sm,7,base) assert(sm.state=="charging")
base.t=5.4 Screamer.step(sm,7,base) assert(sm.state=="charging")
base.t=5.5 cmds=Screamer.step(sm,7,base) assert(sm.state=="scream")
local kinds={} for _,x in ipairs(cmds) do kinds[x.cmd]=true end
assert(kinds.FRENZY and kinds.ADD_SOUND and kinds.LURE and kinds.MARK_SOUND and kinds.SEND_CLIENT)
base.t=6 Screamer.step(sm,7,base) assert(sm.state=="cooldown")
base.t=30.4 Screamer.step(sm,7,base) assert(sm.state=="cooldown")
base.t=30.5 Screamer.step(sm,7,base) assert(sm.state=="idle")
local _,gone=Screamer.step(sm,7,{dead=true}) assert(gone)

-- ---------- core: events -> commands
local cfgc={seed=42,limits=lim,center={x=0,y=0,z=0},bases={350,800,1400},special={[2]="BlackBox",[3]="BioSample"},sites={{x=1,y=1},{x=500,y=500}}}
local core=Core.new(cfgc,{adapt={}})
core:dispatch("AdaptInit",{now_h=0})
local st=core:getState().adapt
assert(st.lv and st.rng and st.rng.s~=42)                       -- initialised and the rng state moved
core:dispatch("ZombieKill",{branch="fire",phase=1}) assert(st.points.fire==1)
st.lv.melee=3
local spores=0
for _=1,400 do
    core:dispatch("ZombieKill",{branch="melee",phase=1,near={{pid=3,x=1,y=1,z=0,mask=false,medic=false},{pid=4,x=2,y=1,z=0,mask=true}}})
    for _,x in ipairs(core:pollCommands()) do if x.cmd=="SEND_CLIENT" then assert(x.target==3 and x.payload.kind=="spores") spores=spores+1 end end
end
assert(spores>80 and spores<160)                                -- 30 % of 400 (masked player is never hit)
st.lv.vehicle=3 local stalls=0
for _=1,400 do
    core:dispatch("VehicleImpact",{phase=1,driver=false,engine=true,vid=9})
    for _,x in ipairs(core:pollCommands()) do if x.cmd=="VEHICLE_SHUTOFF" then assert(x.duration_s>=3 and x.duration_s<=5) stalls=stalls+1 end end
end
assert(stalls>100 and stalls<190)                               -- 35 %
st.lv.firearm=1 st.cooldown=0
core:dispatch("WeaponShot",{pid=1,x=5,y=6,z=0,t_s=1000,loud=true})
local seen={} for _,x in ipairs(core:pollCommands()) do seen[x.cmd]=x end
assert(seen.MARK_SOUND and seen.ADD_SOUND.radius==80 and seen.LURE and seen.SEND_CLIENT)
core:dispatch("WeaponShot",{pid=1,x=5,y=6,z=0,t_s=1010,loud=true})
seen={} for _,x in ipairs(core:pollCommands()) do seen[x.cmd]=x end assert(seen.MARK_SOUND and not seen.ADD_SOUND)
st.points.blood=100 core:dispatch("AdaptScan",{now_h=100})
local alerts=0 for _,x in ipairs(core:pollCommands()) do if x.cmd=="ALERT" then alerts=alerts+1 assert(x.code:sub(1,9)=="mutation.") end end
assert(alerts>=1 and st.lv.blood==3)
assert(core:query("levels")==st.lv and core:query("runner",{id=1,night=false})==false)
core:dispatch("ScreamerStep",{id=5,dead=false,down=false,pos={x=0,y=0,z=0},near14={{pid=1,x=1,y=0,z=0,sees=true}},near90={1},t=0})
assert(core:query("scream_state",{id=5})=="charging") core:pollCommands()
core:dispatch("ScreamerStep",{id=5,dead=false,down=false,pos={x=0,y=0,z=0},near14={},near90={},t=3})
assert(core:query("scream_state",{id=5})=="scream" and st.frenzy and core:query("frenzy_at",{pos={x=3,y=0,z=0},t=3})==true)
assert(core.hazard.sound and core.hazard.sound.x==0)            -- the scream marks the loud spot for the surge lure
core:pollCommands() core:dispatch("ScreamerStep",{id=5,dead=true}) assert(core:query("scream_state",{id=5})==nil)
assert(not core:dispatch("Nope",{}))

-- ---------- campaign
local Campaign=require "sim_core/campaign"
local Outbreak=require "sim_core/outbreak"
local Weather=require "sim_core/weather"
local Director=require "sim_core/director"
local cfg={bases={350,800,1400},special={[2]="BlackBox",[3]="BioSample"},sites={{x=10,y=10},{x=500,y=500}},limits=lim}
local cs={} Campaign.init(cs,cfg)
assert(cs.cycle==1 and #cs.sites==2 and cs.sites[1].heat==1 and not cs.fob.initialized)
local cm=Campaign.start(cs,1,0,2,cfg)
assert(cs.quotaTarget==490 and cs.cycleEndHour==72 and cs.requiredSpecialCount==0 and cm[1].code=="cycle" and cm[1].quota==490)
cs.finish=1000 cs.fob={initialized=true,x=1,y=2,z=0} cs.credits=800
local out=Campaign.deadline(cs,50,9,2,cfg)                  -- before the cycle deadline: nothing
assert(#out==0 and cs.phase==1)
local ph={finish=240,phase=1,cycleEndHour=500,locked=false,beacon=false,cleared=false}
out=Campaign.deadline(ph,150,9,2,cfg) assert(ph.phase==3 and out[2].name=="SterilizationPhase" and out[2].payload.phase==3)   -- 90 h left
out=Campaign.deadline(cs,72,9,2,cfg) assert(cs.fails==1 and cs.credits==400 and cs.cycleEndHour==96 and cs.sirenDue==72+13)    -- first fail
assert(out[1].cmd=="ALERT" and out[1].code=="overtime")
out=Campaign.deadline(cs,96,9,2,cfg) assert(cs.locked and out[1].code=="locked")
local lost={finish=100,phase=1}
out=Campaign.deadline(lost,100,9,2,cfg) assert(lost.failed and lost.locked and out[1].cmd=="CLEAR_SCREAMERS" and out[2].payload.phase==5)
cs.locked=false cs.fails=0 cs.quotaProgress=490 cs.cycleEndHour=500
out=Campaign.close(cs,true,10,2,cfg) assert(cs.cycle==2 and cs.credits==400+70 and cs.requiredSpecial=="BlackBox" and out[1].bonus==70)
cs.cycle=3 cs.quotaProgress=1960 cs.deliveredSpecialCount=1 cs.requiredSpecialCount=1 cs.quotaTarget=1960
out=Campaign.close(cs,false,10,2,cfg) assert(cs.cleared and out[1].code=="cleared")
cs.scaling=true cs.quotaProgress=0 cs.quotaTarget=350 cs.cycle=1 cs.cycleEndHour=500
out=Campaign.scale(cs,10,3,cfg) assert(cs.quotaTarget==630 and out[2].cmd=="SYNC_STATE")
cs.sirenDue=5 out=Campaign.siren(cs,6,1000) assert(cs.pulses==2 and cs.pulseAt==1020 and out[2].cmd=="ADD_SOUND" and out[2].radius==90)
Campaign.siren(cs,6,1020) Campaign.siren(cs,6,1040) assert(cs.pulses==nil)
cs.beacon=true cs.hold=0
out=Campaign.beacon(cs,1,true) assert(cs.hold==1)
out=Campaign.beacon(cs,1,false) assert(cs.hold==0)
cs.hold=419.5 out=Campaign.beacon(cs,1,true) assert(cs.won and not cs.beacon and out[1].cmd=="CLEAR_SCREAMERS")

-- ---------- outbreak
local os={sites={{x=10,y=10,z=0,burnt=false}},rig=1,work=120,pro=false,jam=false,nightCrates={{id="n1",site=1,opened=false},{id="n2",site=2,opened=false}},
    quotaProgress=0,credits=0,fob={x=0,y=0}}
out=Outbreak.progress(os,{dt=0.5,near=false,fixing=false}) assert(#out==0 and os.work==120)
out=Outbreak.progress(os,{dt=0.5,near=true,fixing=false}) assert(os.work==119.5 and out[1].cmd=="WAVE" and out[1].count==5 and os.wave==30)
os.work=75.4 out=Outbreak.progress(os,{dt=0.5,near=true,fixing=false}) local jamAlert for _,c in ipairs(out) do if c.cmd=="ALERT" then jamAlert=c end end assert(os.jam and os.jammed and jamAlert.code=="jam")
os.fix=5 Outbreak.progress(os,{dt=1,near=true,fixing=true}) assert(os.fix==4)
Outbreak.progress(os,{dt=1,near=true,fixing=false}) assert(os.fix==nil and os.jam)
os.fix=0.5 Outbreak.progress(os,{dt=1,near=true,fixing=true}) assert(not os.jam)
os.work=0.4 out=Outbreak.progress(os,{dt=0.5,near=true,fixing=false})
local seenb={} for _,c in ipairs(out) do seenb[c.cmd]=c end
assert(os.sites[1].burnt and os.quotaProgress==500 and os.credits==500 and os.rig==nil and seenb.WEAKEN and seenb.SITE_PROPS and seenb.REMOVE_NIGHT.id=="n1" and os.nightCrates[1].opened and not os.nightCrates[2].opened)
local pro={sites={{x=1,y=1,z=0}},rig=1,work=70,pro=true,jam=false,nightCrates={},quotaProgress=0,credits=0,surge=true,wave=5}
Outbreak.progress(pro,{dt=0.5,near=true}) assert(not pro.jam and pro.work==69.5)     -- an engineer never jams; no waves during a surge

-- ---------- weather
local wx=Weather.compute({hour=12,now_h=100,phase=1,dists={},lit=true})
assert(wx.fog==0.30 and wx.temp==13 and wx.precip==false and wx.view==false and wx.desat==false)
wx=Weather.compute({hour=23,now_h=51,phase=2,dists={},lit=false,scout=true,desat=0.5,cloud=0.85})
assert(wx.fog==0.78 and wx.temp==1 and wx.precip==0.18 and wx.view==6 and wx.ambient==0.05 and wx.desat==0.5)
wx=Weather.compute({hour=12,now_h=100,phase=1,dists={50},heat={1},burn={false}}) assert(wx.fog==0.30)          -- 50 > 44
wx=Weather.compute({hour=12,now_h=100,phase=1,dists={40},heat={1},burn={false}}) assert(wx.fog==0.88)
wx=Weather.compute({hour=12,now_h=100,phase=1,dists={40},heat={1},burn={true}}) assert(wx.fog==0.30)            -- burnt sites no longer fog
wx=Weather.compute({hour=7,now_h=100,phase=2,dists={}}) assert(wx.fog==0.46)

-- ---------- director
local dr={} local dg=Rng.new(11)
assert(Director.pick(dr,{t_s=0,night=true,fog=0,indoors=true,moving=false,near_site=false},dg)=="amb_wetbreath")
assert(dr.next>=150 and dr.next<=270)
assert(Director.pick(dr,{t_s=dr.next-1,night=true,fog=0,indoors=true,moving=false},dg)==nil)       -- cooldown
local seenAmb={}
for i=1,60 do
    dr.next=0
    local id=Director.pick(dr,{t_s=1,night=true,fog=0.5,indoors=false,moving=true,near_site=true},dg)
    if id then assert(id~=seenAmb.last) seenAmb[id]=true seenAmb.last=id end
end
assert(seenAmb.amb_apex and seenAmb.amb_tower and seenAmb.amb_deadradio and not seenAmb.amb_wetbreath)

-- ---------- core: State ownership, StatePatch, campaign + outbreak events end to end
local core2=Core.new(cfgc,{adapt={}})
local camp=core2:getState().campaign
assert(camp.cycle==1 and #camp.sites==2 and camp.drops and #camp.drops==0 and not camp.fob.initialized)   -- created by new()
local function patch(ops) core2:dispatch("StatePatch",{ops=ops}) core2:pollCommands() end
patch({{op="set",path="fob",value={x=1,y=2,z=0,initialized=true}},{op="set",path="rig",value=1},{op="set",path="work",value=0.2},
       {op="set",path="pro",value=true},{op="set",path="quotaProgress",value=0},{op="add",path="credits",delta=0}})
core2:dispatch("AdaptInit",{now_h=0}) core2:pollCommands()
core2:dispatch("OutbreakProgress",{dt=0.5,near=true,fixing=false})
local kinds2={} for _,c in ipairs(core2:pollCommands()) do kinds2[c.cmd]=(kinds2[c.cmd] or 0)+1 end
assert(camp.credits==500 and kinds2.SITE_PROPS and kinds2.LOG>=2 and not kinds2.WEAKEN and kinds2.STATE_DIRTY==1)   -- WEAKEN is handled inside the core
assert(core2:query("met")==false)
patch({{op="set",path="quotaProgress",value=5},{op="set",path="quotaTarget",value=5},{op="set",path="deliveredSpecialCount",value=0},{op="set",path="requiredSpecialCount",value=0}})
assert(core2:query("met")==true)
-- StatePatch operations
patch({{op="set",path="a.b.c",value=1},{op="add",path="a.b.c",delta=2},{op="setk",path="samples",key="12.5",value=9},{op="push",path="drops",value={id=1}},
       {op="push",path="drops",value={id=2}},{op="set",path="drops.#2.landed",value=true},{op="del",path="a.b.c"},{op="delk",path="samples",key="nope"}})
assert(camp.a.b.c==nil and camp.samples["12.5"]==9 and #camp.drops==2 and camp.drops[2].landed==true)
patch({{op="remove_at",path="drops",index=1},{op="delk",path="samples",key="12.5"},{op="del",path="nothing.here"}})
assert(#camp.drops==1 and camp.drops[1].id==2 and camp.samples["12.5"]==nil)
assert(core2:query("weather",{hour=12,now_h=1,phase=1,dists={}})==nil)                       -- weather is a client query
core2:dispatch("SaveRequested",{}) local sv=core2:pollCommands() assert(sv[1].cmd=="SAVE_STATE" and sv[1].state==core2:getState() and #sv==1)
core2:dispatch("MarkSound",{x=3,y=4,z=0}) assert(core2:query("hazard_sound").x==3 and #core2:pollCommands()==0)
core2:dispatch("CycleStart",{c=1,t=0,online=2}) core2:pollCommands() assert(camp.quotaTarget==490)
camp.finish=10 core2:dispatch("Deadline",{t=11,hour=9,online=1}) core2:pollCommands() assert(camp.failed)
core2:getState().campaign.crash={a=1}
core2:tick(1,{hazard={players={{pid=1,name="a",x=0,y=0,z=0,light=false}},center={x=0,y=0,z=0},radius=750,night=false,surge=false,now_h=2}})
assert(camp.crash.a==nil and core2:pollCommands()[1].cmd=="SEND_CLIENT")                       -- crash due time comes from State.campaign.crash

-- ---------- client backend (stays Lua): weather + director
local ClientCore=require "sim_core/client_core"
local cc=ClientCore.new({seed=11},{})
assert(cc:query("weather",{hour=12,now_h=100,phase=1,dists={}}).fog==0.30)
cc:dispatch("DirectorPick",{t_s=1,night=true,fog=0,indoors=true,moving=false,near_site=false})
local sc=cc:pollCommands() assert(sc[1].cmd=="SCENE" and sc[1].id=="amb_wetbreath")
assert(not cc:dispatch("ZombieKill",{}))

-- ---------- facade: Lua only, a fake PzRust serving everything, then PzRust failing in every method (fallback restores the last State)
DQ=nil
require "backend_facade"
local B=DQ.Backend
B.init(cfgc,{adapt={}}) assert(B.mode()=="lua")
B.dispatch("AdaptInit",{now_h=0}) assert(B.query("levels").vehicle==1)
local function fakeRust()
    local calls={}
    local rs={campaign={cycle=7,fob={initialized=true},sites={},drops={}},adapt={}}
    PzRust={isReady=function() return true end,init=function(cfg,st) calls[#calls+1]="init" return true end,
        tick=function() calls[#calls+1]="tick" end,dispatch=function(k) calls[#calls+1]=k return true end,
        query=function(n) calls[#calls+1]="q:"..n return 42 end,
        pollCommands=function() return {{cmd="LOG",event="x",detail="y"}} end,getState=function() return rs end}
    return calls,rs
end
local calls,rs=fakeRust()
B.init(cfgc,{adapt={}}) assert(B.mode()=="rust")
B.dispatch("ZombieKill",{}) B.tick(1,{}) assert(B.query("levels")==42 and B.pollCommands()[1].cmd=="LOG" and B.getState()==rs)
assert(table.concat(calls,",")=="init,ZombieKill,tick,q:levels")
for _,method in ipairs({"init","tick","dispatch","query","pollCommands","getState"}) do
    if method~="init" then
        calls,rs=fakeRust()
        B.init(cfgc,{adapt={}}) assert(B.mode()=="rust")
        B.getState()                                                  -- the last State the facade has seen
        PzRust[method]=function() error("boom "..method) end
        if method=="tick" then B.tick(1,{}) elseif method=="dispatch" then B.dispatch("AdaptInit",{now_h=0})
        elseif method=="query" then B.query("levels") elseif method=="pollCommands" then B.pollCommands() else B.getState() end
        assert(B.mode()=="lua",method)
        assert(B.getState().campaign.cycle==7 or method=="getState")                         -- continued from the cached State
    end
end
PzRust={isReady=function() return true end,init=function() error("no") end}                  -- init failure: stay on Lua
B.init(cfgc,{adapt={}}) assert(B.mode()=="lua")
PzRust={isReady=function() return false end} B.init(cfgc,{adapt={}}) assert(B.mode()=="lua")
local client=DQ.BackendFactory("sim_core/client_core",false)
PzRust={isReady=function() return true end,init=function() return true end}
client.init({seed=1},{}) assert(client.mode()=="lua")                                         -- the client backend never uses Rust
PzRust=nil
print("sim_core OK")
