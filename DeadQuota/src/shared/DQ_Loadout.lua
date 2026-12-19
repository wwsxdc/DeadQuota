require "DQ_Utils"
local D=DQ
local lists={
    common={"DeadQuota.FieldGPS","HandTorch","Battery","Battery","WaterBottleFull","WaterBottleFull","TinnedBeans","CannedCornedBeef","TinOpener","Bandage","Bandage","Pills","Lighter"},
    operative={"Crowbar","Pistol","9mmClip","HolsterSimple"},
    engineer={"Screwdriver","Wrench","PipeWrench","DeadQuota.HotwireKit","EmptyPetrolCan"},
    medic={"FirstAidKit","AlcoholBandage","AlcoholBandage","AlcoholBandage","AlcoholBandage","AlcoholWipes","SutureNeedle","Antibiotics","DeadQuota.Stimulant","HuntingKnife"},
    scout={"BaseballBat","DeadQuota.SilentCutter","WalkieTalkie3","WaterBottleFull","Battery","Battery"}
}
for j=1,15 do table.insert(lists.operative,"Bullets9mm") end
function D.itemType(kind)
    if not string.find(kind,".",1,true) then kind="Base."..kind end
    if kind=="Base.WaterBottleFull" then return "Base.WaterBottle" end
    if kind=="Base.EmptyPetrolCan" then return "Base.PetrolCan" end
    return kind
end
function D.makeItem(kind)
    local full=D.itemType(kind)
    local i=instanceItem(full)
    if not i then D.log("item.missing",kind) return end
    if (full=="Base.WaterBottle" or full=="Base.PetrolCan") and i.getFluidContainerFromSelfOrWorldItem then
        local f=i:getFluidContainerFromSelfOrWorldItem()
        if not f then D.log("item.noFluid",kind) return end
        f:Empty()
        if not string.find(kind,"EmptyPetrolCan",1,true) then
            f:addFluid(full=="Base.WaterBottle" and "Water" or "Petrol",f:getCapacity())
        end
    end
    return i
end
function D.prepareKit(role)
    local wear={"Tshirt_ArmyGreen",ZombRand(2)==0 and "Shirt_CamoGreen" or "Jacket_ArmyCamoGreen","Trousers_CamoGreen","Shoes_ArmyBoots","Belt2","Bag_Satchel"}
    local hat=ZombRand(3)
    if hat<2 then table.insert(wear,hat==0 and "Hat_Beany" or "Hat_Army") end
    local items={}
    for _,list in ipairs({wear,lists.common,lists[role] or lists.operative}) do
        for _,k in ipairs(list) do
            local item=D.makeItem(k)
            if not item then return end
            local md=item:getModData()
            md.DQ_Starter=true
            if list==wear or k=="HolsterSimple" then md.DQ_Wear=true end
            table.insert(items,item)
        end
    end
    return items
end
function D.equipKit(p)
    local inv=p:getInventory()
    D.each(inv:getItems(),function(i)
        if i:getModData().DQ_Wear and i.getBodyLocation then
            local loc=i:getBodyLocation()
            if i:getFullType()=="Base.Bag_Satchel" then p:setClothingItem_Back(i)
            elseif loc then p:setWornItem(loc,i) end
        end
    end)
end
function D.starter(i)
    if i:getModData().DQ_Starter or i:getModData().DQ_Bought then return true end
    return isServer() and ModData.getOrCreate("DeadQuota_StarterIds")[tostring(i:getID())] or false
end
return D
