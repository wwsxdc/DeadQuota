require "DQ_POI"
data={} world={} D.resetBackend() s=D.state()
age=22.99 hour=5.99 p.x=8164 p.y=11268 p.md={} p.c=container()
D.join(p,s)
local pod=D.findPod(s.pod)
local bandage
for _,i in ipairs(p.c.items) do if i:getFullType()=="Base.Bandage" then bandage=i break end end
p.c:Remove(bandage) pod:AddItem(bandage)
pod:AddItem(instanceItem("DeadQuota.SquadDogtag"))
local before=s.credits
s.surge=true
cmd(p,"SubmitContainer",s.pod) assert(before==s.credits and #pod.items==2)
s.surge=false
cmd(p,"SubmitContainer",s.pod)
assert(s.credits==before+180 and #pod.items==1 and pod.items[1]==bandage)
local m=D.field()
m.used["8"]=1
D.poiStep(s)
local first=m.pois[1]
age=23 hour=6
assert(not D.field().used["8"])
D.poiStep(s) assert(m.pois[1]==first)
age=24 hour=7
D.poiStep(s) assert(m.pois[1]~=first)
for day=1,60 do
    age=24*day
    D.poiStep(s)
    assert(#m.pois>=2 and #m.pois<=3)
    local kinds={}
    for _,v in ipairs(m.pois) do
        assert(not kinds[v.kind] and D.dist(v,s.fob)>=250 and D.dist(v,s.fob)<=600)
        kinds[v.kind]=true
    end
end
local v=m.pois[1]
p.x=v.x p.y=v.y
D.poiStep(s) assert(v.done)
local n=attempts
D.poiStep(s) assert(attempts==n)
local c=container()
local add=c.AddItem
function c:AddItem(i) if #self.items==0 then return add(self,i) end end
assert(not D.stock(c,{instanceItem("Base.Battery"),instanceItem("Base.Battery")}) and #c.items==0)
for k in pairs(D.roles) do
    for _,i in ipairs(D.prepareKit(k)) do assert(not D.price(i)) end
end
assert(D.price(instanceItem("DeadQuota.SquadDogtag"))==180)
local q=D.square(s.fob)
assert(q:getObjects():get(0).setBlockAllTheSquareFlag)
assert(not D.newProp(q,D.Config.sprites.patch,"patch").setBlockAllTheSquareFlag)
