s.credits=3500
local old=s.credits
cmd(p,"BuyUpgrade",{itemId=18}) cmd(p,"BuyUpgrade",{itemId=18})
assert(s.cool and s.credits==old-300)
local pod=D.findPod(s.pod)
local count=#p.c.items
cmd(p,"BuySupply",{itemId=16})
local rig=pod.items[1]
assert(rig:getFullType()=="DeadQuota.ThermiteRig" and not D.price(rig))
pod:Remove(rig) p.c:AddItem(rig)
p.md={} D.join(p,s) assert(#p.c.items==count+1)
cmd(p,"BuySupply",{itemId=8}) cmd(b,"BuySupply",{itemId=8})
assert(#pod.items==1 and D.field().used["8"]==1)
cmd(p,"BuySupply",{itemId=19}) assert(#pod.items==5)
local f=s.sites[1]
p.x=f.x p.y=f.y
cmd(p,"PlaceThermite",{id=1})
assert(s.work==150)
for j=1,75 do D.operation(s,j,1) end
assert(s.jam)
cmd(p,"FixThermite")
for j=1,5 do D.operation(s,j,1) end
assert(not s.jam)
local value=s.credits
for j=1,75 do D.operation(s,j,1) end
assert(s.credits==value+500 and s.quotaProgress==500 and f.burnt and not s.rig)
cmd(b,"StartExtraction") assert(not s.beacon)
local original=D.role
D.role=function() return "engineer" end
p.c:AddItem("DeadQuota.ThermiteRig")
p.x=s.sites[2].x p.y=s.sites[2].y
cmd(p,"PlaceThermite",{id=2}) assert(s.work==120)
for j=1,120 do D.operation(s,j,1) end
assert(s.sites[2].burnt and not s.jam)
D.role=original
cmd(b,"StartExtraction")
assert(s.beacon)
for j=1,419 do real=real+1 run("OnTick") end
assert(not s.won and s.hold==419)
b.x=7800 real=real+1 run("OnTick") assert(s.hold==0)
b.x=8164
for j=1,420 do real=real+1 run("OnTick") end
assert(s.won)
