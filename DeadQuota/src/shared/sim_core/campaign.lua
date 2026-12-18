-- Campaign rules: quota cycles, deadlines, sterilization phases, failure protocol, FOB siren, evacuation beacon.
-- Pure. The state table `s` (the same table the adapter persists in ModData) is passed in and mutated; commands come out.
local U=require "sim_core/util"
local C={}

local function target(config,cycle,online) return U.target(config.bases,cycle,online) end

function C.init(s,config)
    s.fob={initialized=false}
    s.cycle=1 s.credits=0 s.nightCrates={} s.samples={}
    s.radarUpgraded=false s.jammerActiveTonight=false
    s.hold=0 s.serial=0 s.fails=0 s.phase=1 s.localNight=0 s.values={} s.chilled={}
    s.sites={}
    for i,b in ipairs(config.sites) do s.sites[i]={x=b.x,y=b.y,z=0,burnt=false,heat=1} end
end

function C.met(s)
    if not s.quotaTarget then return false end          -- no cycle started yet
    return (s.quotaProgress or 0)>=s.quotaTarget and (s.deliveredSpecialCount or 0)>=(s.requiredSpecialCount or 0)
end

-- new cycle c starting at t (world hours)
function C.start(s,c,t,online,config)
    s.cycle=c
    s.cycleEndHour=t+72
    s.quotaProgress=0
    s.scaling=true
    s.quotaTarget=target(config,c,online)
    s.requiredSpecial=config.special[c]
    s.requiredSpecialCount=s.requiredSpecial and 1 or 0
    s.deliveredSpecialCount=0
    s.fails=0 s.localNight=s.inNight and 1 or 0
    for _,b in ipairs(s.sites) do b.heat=math.min(3,c) end
    return {{cmd="ALERT",code="cycle",cycle=c,quota=s.quotaTarget,target="all"}}
end

function C.close(s,early,now,online,config)
    local cmds={}
    if s.cleared or not C.met(s) then return cmds end
    if early then
        local bonus=math.floor(config.bases[s.cycle]/5)
        s.credits=s.credits+bonus
        cmds[#cmds+1]={cmd="ALERT",code="bonus",bonus=bonus,target="all"}
        cmds[#cmds+1]={cmd="LOG",event="bonus",detail=tostring(bonus)}
    end
    if s.cycle<3 then
        for _,c in ipairs(C.start(s,s.cycle+1,now,online,config)) do cmds[#cmds+1]=c end
    else
        s.cleared=true s.fails=0
        cmds[#cmds+1]={cmd="ALERT",code="cleared",target="all"}
    end
    cmds[#cmds+1]={cmd="SYNC_STATE",target="all"}
    return cmds
end

-- t: world hours; hour: time of day; now: world hours for a cycle that may start
function C.deadline(s,t,hour,online,config)
    local cmds={}
    local function push(c) cmds[#cmds+1]=c end
    if not s.finish or s.won or s.failed then return cmds end
    if t>=s.finish then
        s.failed=true s.locked=true s.beacon=false s.surge=false
        push({cmd="CLEAR_SCREAMERS"})
        push({cmd="SEND_CLIENT",target="all",name="SterilizationPhase",payload={phase=5}})
        push({cmd="LOG",event="lost",detail="sterilization"})
        push({cmd="SYNC_STATE",target="all"})
        return cmds
    end
    local left=s.finish-t
    local phase=left<=48 and 4 or left<=96 and 3 or left<=168 and 2 or 1
    if s.phase~=phase then
        s.phase=phase
        push({cmd="LOG",event="phase",detail=tostring(phase)})
        push({cmd="SEND_CLIENT",target="all",name="SterilizationPhase",payload={phase=phase}})
        push({cmd="SYNC_STATE",target="all"})
    end
    if t<s.cycleEndHour or s.cleared or s.locked or s.beacon then return cmds end
    if C.met(s) then
        for _,c in ipairs(C.close(s,false,t,online,config)) do push(c) end
        return cmds
    end
    s.scaling=false s.fails=s.fails+1
    if s.fails>=2 then
        s.locked=true
        push({cmd="ALERT",code="locked",target="all"})
    else
        s.credits=math.floor(s.credits/2)
        s.cycleEndHour=s.cycleEndHour+24
        s.sirenDue=t+(22-hour)%24
        push({cmd="ALERT",code="overtime",target="all"})
    end
    push({cmd="SYNC_STATE",target="all"})
    return cmds
end

-- the quota follows the number of players until the first points are scored
function C.scale(s,now_h,online,config)
    local cmds={}
    if s.scaling and s.fob.initialized then
        local t=target(config,s.cycle,online)
        if t>s.quotaTarget then
            s.quotaTarget=t
            cmds[#cmds+1]={cmd="LOG",event="scale",detail=tostring(t)}
            cmds[#cmds+1]={cmd="SYNC_STATE",target="all"}
        end
        if s.quotaProgress>0 or now_h>=s.cycleEndHour-69 then s.scaling=false end
    end
    return cmds
end

-- failure siren: 3 pulses, 20 s apart, from the FOB
function C.siren(s,now_h,t_s)
    local cmds={}
    if s.sirenDue and now_h>=s.sirenDue then s.pulses=3 s.sirenDue=nil s.pulseAt=t_s end
    if s.pulses and t_s>=s.pulseAt then
        local f=s.fob
        cmds[#cmds+1]={cmd="LOG",event="siren",detail=tostring(s.pulses)}
        cmds[#cmds+1]={cmd="ADD_SOUND",x=f.x,y=f.y,z=f.z,radius=90,volume=100}
        cmds[#cmds+1]={cmd="ALERT",code="siren",target="all",sound="DQ_Siren"}
        s.pulseAt=t_s+20
        s.pulses=s.pulses-1
        if s.pulses==0 then s.pulses=nil end
    end
    return cmds
end

-- evacuation beacon: someone must hold the FOB for 420 s
function C.beacon(s,dt,held)
    local cmds={}
    if not s.beacon then return cmds end
    local before=math.floor(s.hold)
    s.hold=held and s.hold+dt or 0
    if s.hold>=420 then
        s.won=true s.beacon=false s.surge=false
        cmds[#cmds+1]={cmd="CLEAR_SCREAMERS"}
        cmds[#cmds+1]={cmd="ALERT",code="won",target="all"}
    end
    if before~=math.floor(s.hold) then
        if math.floor(s.hold)%30==0 then cmds[#cmds+1]={cmd="LOG",event="hold",detail=tostring(math.floor(s.hold))} end
        cmds[#cmds+1]={cmd="SYNC_STATE",target="all"}
    end
    return cmds
end
return C
