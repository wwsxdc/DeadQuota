require "DQ_Loadout"
local D=DQ
D.roles={medic="Био-медик",engineer="Сапёр",scout="Разведчик",operative="Оперативник"}
function D.role(p)
    if not p or not p.getDescriptor then return "" end
    local prof=p:getDescriptor():getCharacterProfession()
    if prof then
        local name=string.lower(tostring(prof))
        for k in pairs(D.roles) do if string.find(name,"deadquota:dq_"..k,1,true) or string.find(name,"deadquota:"..k,1,true) then return k end end
    end
    return ""
end
function D.price(i)
    if D.starter(i) then return end
    if i:getFullType()=="DeadQuota.BioSample" then
        local m=i:getModData()
        return (m.dqExpireHour or 0)>D.now() and (m.dqValue or 400) or 120
    end
    return D.Config.prices[i:getFullType()]
end
Events.OnGameBoot.Add(function()
    if not ISBarricadeAction then require "TimedActions/ISBarricadeAction" end
    if ISBarricadeAction and not D.fastWall then
        D.fastWall=ISBarricadeAction.getDuration
        function ISBarricadeAction:getDuration()
            local t=D.fastWall(self)
            return D.role(self.character)=="engineer" and math.max(1,math.floor(t*0.6)) or t
        end
    end
end)
return D
