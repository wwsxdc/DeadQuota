require "DQ_NetClient"
require "DQ_Loadout"
local D=DQ
local allow={nightvision=true,smoker=true,highthirst=true,lowthirst=true,lighteater=true,heartyappetite=true,
    fastreader=true,slowreader=true,organized=true,disorganized=true,dextrous=true,clumsy=true,outdoorsman=true}
-- B42 stores definitions in a registry. Filter the creation screen without mutating global registries.
local function bind()
    local ui=CharacterCreationProfession
    if not ui or ui.dqRoles then return end
    ui.dqRoles=true
    local enabled=ui.isTraitEnabled
    function ui:isTraitEnabled(trait)
        local k=string.lower(trait:getType():getName())
        local cost=math.abs(trait:getCost())
        return allow[k] and cost>=2 and cost<=4 and enabled(self,trait) or false
    end
    function ui:populateProfessionList(list)
        list:clear()
        local defs=CharacterProfessionDefinition.getProfessions()
        for _,key in ipairs({"operative","engineer","medic","scout"}) do
            for j=0,defs:size()-1 do
                local def=defs:get(j)
                if string.find(string.lower(tostring(def:getType())),"deadquota:dq_"..key,1,true) then
                    local row=list:addItem(def:getUIName(),def)
                    row.tooltip=def:getDescription()
                end
            end
        end
    end
end
bind()
Events.OnGameBoot.Add(bind)
Events.OnMainMenuEnter.Add(bind)
local untilTime
D.handlers.EquipKit=function() untilTime=D.sec()+4 end
Events.OnTick.Add(D.guard("kit.wear",function()
    if not untilTime or not getPlayer() then return end
    local p=getPlayer()
    if p:getInventory():containsTypeRecurse("DeadQuota.FieldGPS") and p:getInventory():containsTypeRecurse("Base.Bag_Satchel") then
        untilTime=nil
        D.equipKit(p)
        p:getModData().DQ_KitGiven=true
        p:resetModelNextFrame()
        D.log("kit.equipped",p:getOnlineID())
    elseif D.sec()>untilTime then untilTime=nil end
end))
