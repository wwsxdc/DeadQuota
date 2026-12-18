-- Outbreak defence: thermite progress, jam, waves, reward. Pure over the campaign state `s`.
local O={}

-- inp = {dt, near=bool (anyone within 10 of the site), fixing=bool (the repairing player is within 6)}
-- site = s.sites[s.rig] or s.fob
function O.progress(s,inp)
    local cmds={}
    local function push(c) cmds[#cmds+1]=c end
    local dt=inp.dt
    local b=s.sites[s.rig] or s.fob
    if not inp.near then
        if s.fix then s.fix=nil push({cmd="SYNC_STATE",target="all"}) end
        return cmds
    end
    s.wave=(s.wave or 0)-dt
    if s.wave<=0 and not s.surge then
        s.wave=30
        push({cmd="WAVE",x=b.x,y=b.y,z=0,count=5,min=24,max=36,lure=12})
    end
    if not s.rig then return cmds end
    local old=math.ceil(s.work)
    if s.jam then
        if s.fix then
            if inp.fixing then s.fix=s.fix-dt else s.fix=nil end
            if s.fix and s.fix<=0 then s.fix=nil s.jam=false end
            push({cmd="SYNC_STATE",target="all"})
        end
        return cmds
    end
    s.work=s.work-dt
    if s.work<=75 and not s.pro and not s.jammed then
        s.jam=true s.jammed=true
        push({cmd="ALERT",code="jam",target="all"})
    elseif s.work<=0 then
        b.burnt=true
        s.quotaProgress=s.quotaProgress+500 s.credits=s.credits+500
        push({cmd="LOG",event="burn",detail=tostring(s.rig)})
        push({cmd="SEND_CLIENT",target="all",name="OutbreakEvent",payload={id=s.rig,mode="burn"}})
        for _,c in ipairs(s.nightCrates) do
            if c.site==s.rig then c.opened=true push({cmd="REMOVE_NIGHT",id=c.id}) end
        end
        s.rig=nil s.work=nil s.wave=0
        push({cmd="SITE_PROPS"})
        push({cmd="WEAKEN"})
        push({cmd="SYNC_STATE",target="all"})
        return cmds
    end
    if old~=math.ceil(s.work) or s.jam then push({cmd="SYNC_STATE",target="all"}) end
    return cmds
end
return O
