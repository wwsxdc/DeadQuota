if not isServer() then return end
local D=DQ
function D.field()
    local m=ModData.getOrCreate("DeadQuota_Field")
    local day=math.floor((D.now()+1)/24)
    if m.salesDay~=day then m.salesDay=day m.used={} end
    return m
end
function D.fieldSync(a)
    local m=D.field()
    for id,n in pairs(m.used) do a["used"..id]=n end
    local points={}
    for _,v in ipairs(m.pois or {}) do if not v.cleared then table.insert(points,v) end end
    if m.preview and not m.preview.cleared then table.insert(points,m.preview) end
    for j,v in ipairs(points) do
        a["pk"..j]=v.kind
        a["px"..j]=math.floor(v.x/10)*10+5
        a["py"..j]=math.floor(v.y/10)*10+5
        a["pid"..j]=v.id
        if v.kind==1 then a.bx=v.x a.by=v.y end
        a.poiCount=j
    end
end
function D.findPod(b)
    local q=b and D.square(b)
    if not q then return end
    local list=q:getObjects()
    for j=0,list:size()-1 do
        local o=list:get(j)
        if o:getModData().dqTag=="DQ_Pod" then return o:getContainer() end
    end
end
function D.stock(c,items)
    local weight=0
    for _,i in ipairs(items) do if i.getUnequippedWeight then weight=weight+i:getUnequippedWeight() end end
    if c.getCapacity and c:getContentsWeight()+weight>c:getCapacity() then return false end
    for j,i in ipairs(items) do
        if not c:AddItem(i) then
            for k=1,j-1 do c:Remove(items[k]) end
            return false
        end
    end
    for _,i in ipairs(items) do sendAddItemToContainer(c,i) end
    return true
end
return D
