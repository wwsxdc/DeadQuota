-- Screamer state machine: idle -> charging (2.5 s) -> scream -> cooldown (25 s) -> idle.
-- Pure: the adapter reports what it sees, this returns what has to happen.
local U=require "sim_core/util"
local S={}

-- e = {state="idle"|"charging"|"scream"|"cooldown", untilTime=float, target={x,y,z}}
function S.new() return {state="idle"} end

-- inp = {dead=bool, down=bool, pos={x,y,z}, near14={{pid,x,y,z,sees=bool}...}, near90={pid...}, t=float(real seconds)}
-- returns commands, removed(bool)
function S.step(e,id,inp)
    local cmds={}
    local function push(c) cmds[#cmds+1]=c end
    if inp.dead then return cmds,true end
    local pos=inp.pos local t=inp.t
    local prev=e.state
    if e.state=="idle" and not inp.down then
        for _,p in ipairs(inp.near14) do
            if p.sees then
                e.state="charging" e.untilTime=t+2.5 e.target={x=p.x,y=p.y,z=p.z}
                push({cmd="ZOMBIE_USELESS",zid=id,value=true})
                break
            end
        end
    elseif e.state=="charging" then
        if inp.down then
            push({cmd="ZOMBIE_USELESS",zid=id,value=false}) e.state="idle"
        elseif t>=e.untilTime then
            push({cmd="ZOMBIE_USELESS",zid=id,value=false})
            e.state="scream"
            push({cmd="FRENZY",x=pos.x,y=pos.y,z=pos.z})
            for _,p in ipairs(inp.near14) do push({cmd="SEND_CLIENT",target=p.pid,name="ScreamerShock",payload={id=id}}) end
            push({cmd="MARK_SOUND",x=pos.x,y=pos.y,z=pos.z})
            push({cmd="ADD_SOUND",source_zid=id,x=pos.x,y=pos.y,z=pos.z,radius=75,volume=100})
            push({cmd="LURE",x=e.target.x,y=e.target.y,z=e.target.z,count=6,exclude_zid=id})
            e.untilTime=t+25
        end
    elseif e.state=="scream" then e.state="cooldown"
    elseif e.state=="cooldown" and t>=e.untilTime then e.state="idle" end
    if prev~=e.state then push({cmd="LOG",event="screamer."..e.state,detail=tostring(id)}) end
    for _,pid in ipairs(inp.near90) do
        push({cmd="SEND_CLIENT",target=pid,name="ScreamerUpdate",payload={x=pos.x,y=pos.y,z=pos.z,id=id,state=e.state}})
    end
    return cmds,false
end
return S
