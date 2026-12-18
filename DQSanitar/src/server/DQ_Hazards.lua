if not isServer() then return end
require "DQ_State"
local D=DQ
local nextPulse=0
function D.hazard(s,t,dt)
    if s.surge and t>=s.surgeEnd then
        s.surge=false
        D.send(nil,"NightSurge",{mode="end"}) D.sync()
    end
    if t<nextPulse then return end
    nextPulse=t+1
    local players={}
    D.players(function(p) table.insert(players,p) end)
    for _,p in ipairs(players) do
        local a=D.pos(p) a.z=0
        local m=D.roster(p,s)
        local outside=D.dist(a,D.Config.center)>750
        if outside then
            if not m.dqOut then D.alert("Выход из сектора. Смертельная концентрация спор",p,"DQ_Siren") end
            D.send(p,"Exposure",{kind="wall"})
        end
        m.dqOut=outside
        local name=p:getUsername()
        if s.crash and s.crash[name] and s.crash[name]<=D.now() then
            s.crash[name]=nil D.send(p,"Exposure",{kind="crash"})
        end
        if D.night(D.hour()) then
            local alone=#players>1
            for _,q in ipairs(players) do if p~=q and D.near(q,D.pos(p),18) then alone=false end end
            if alone then D.send(p,"Exposure",{kind="stress"}) end
            local v=p:getVehicle()
            if p:getTorchStrength()>0 or (v and v:getHeadlightsOn()) then
                s.sound=a addSound(p,a.x,a.y,a.z,s.surge and 75 or 32,80)
            end
        end
    end
    if s.surge and s.sound then
        D.lure(s.sound,20)
        addSound(nil,s.sound.x,s.sound.y,s.sound.z,95,100)
    end
end
