if not isServer() then return end
require "DQ_State"
require "pz_adapter/DQ_Executor"
local D=DQ
local nextPulse=0

-- Once per second: end of the surge (campaign state), then one snapshot -> sim_core hazard step -> commands.
D.hazard=D.prof.wrap("hazard.step",function(s,t,dt)
    if s.surge and t>=s.surgeEnd then
        D.patch{D.P.set("surge",false)}
        D.send(nil,"NightSurge",{mode="end"}) D.sync()
    end
    if t<nextPulse then return end
    nextPulse=t+1
    local B=D.backend()
    local players={}
    D.players(function(p)
        local a=D.pos(p)
        local v=p:getVehicle()
        players[#players+1]={pid=p:getOnlineID(),name=p:getUsername(),x=a.x,y=a.y,z=a.z,
            light=p:getTorchStrength()>0 or (v~=nil and v:getHeadlightsOn() and true or false)}
    end)
    B.tick(1,{hazard={players=players,center=D.Config.center,radius=750,night=D.night(D.hour()),surge=s.surge and true or false,
        now_h=D.now(),stress_dist=18}})
    D.flush()
end)
