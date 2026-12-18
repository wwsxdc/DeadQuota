-- Sector hazards, once per second: spore wall, stimulant crash, coop stress, light-noise during the night, surge lure.
-- Pure: players come in as plain tables, commands go out as plain tables.
local U=require "sim_core/util"
local H={}

function H.new() return {out={},sound=nil} end

-- inp = {players={{pid,name,x,y,z,light=bool}...}, center={x,y,z}, radius=750, night=bool, surge=bool, now_h=float,
--        crash={[name]=due_h}?, stress_dist=18}
function H.step(st,inp)
    local cmds={}
    local function push(c) cmds[#cmds+1]=c end
    local ps=inp.players
    for _,p in ipairs(ps) do
        local a={x=p.x,y=p.y,z=0}
        local outside=U.dist(a,inp.center)>(inp.radius or 750)
        if outside then
            if not st.out[p.name] then push({cmd="ALERT",code="wall_exit",target=p.pid,sound="DQ_Siren"}) end
            push({cmd="SEND_CLIENT",target=p.pid,name="Exposure",payload={kind="wall"}})
        end
        st.out[p.name]=outside
        if inp.crash and inp.crash[p.name] and inp.crash[p.name]<=inp.now_h then
            inp.crash[p.name]=nil
            push({cmd="SEND_CLIENT",target=p.pid,name="Exposure",payload={kind="crash"}})
        end
        if inp.night then
            local alone=#ps>1
            for _,q in ipairs(ps) do
                if p~=q and U.dist({x=q.x,y=q.y,z=q.z or 0},{x=p.x,y=p.y,z=p.z or 0})<=(inp.stress_dist or 18) then alone=false end
            end
            if alone then push({cmd="SEND_CLIENT",target=p.pid,name="Exposure",payload={kind="stress"}}) end
            if p.light then
                st.sound={x=math.floor(p.x),y=math.floor(p.y),z=0}
                push({cmd="MARK_SOUND",x=st.sound.x,y=st.sound.y,z=0})
                push({cmd="ADD_SOUND",source_pid=p.pid,x=st.sound.x,y=st.sound.y,z=0,radius=inp.surge and 75 or 32,volume=80})
            end
        end
    end
    if inp.surge and st.sound then
        push({cmd="LURE",x=st.sound.x,y=st.sound.y,z=st.sound.z,count=20})
        push({cmd="ADD_SOUND",x=st.sound.x,y=st.sound.y,z=st.sound.z,radius=95,volume=100})
    end
    return cmds
end
return H
