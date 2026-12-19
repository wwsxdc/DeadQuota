data={} D.resetBackend() s=D.state()
D.join(b,s)
s.credits=801 age=72 hour=9
D.deadline(s,age)
assert(s.credits==400 and s.sirenDue==85 and s.cycleEndHour==96)
age=85 local old=sounds
for j=1,3 do real=real+20 run("OnTick") end
assert(sounds-old==3)
age=96 D.deadline(s,age) assert(s.locked and not s.failed)
cmd(b,"BuySupply",{itemId=1}) assert(s.credits==400)
s.sites[1].burnt=true s.sites[2].burnt=true
cmd(b,"StartExtraction") assert(not s.beacon)
age=s.finish-96 D.deadline(s,age) assert(s.phase==3)
age=s.finish-48 D.deadline(s,age) assert(s.phase==4)
age=s.finish D.deadline(s,age) assert(s.failed and not s.won)
data={} D.resetBackend() s=D.state() age=0 D.join(b,s)
hour=21 D.nightStep(s,hour) assert(#s.nightCrates==4)
local c=s.nightCrates[2]
p.x=c.x p.y=c.y
cmd(p,"OpenNightCrate",{crateId=c.id}) assert(s.opening==c.id)
p.x=0 D.openStep(s,real+10) assert(not s.opening and not c.opened)
p.x=c.x
local role=D.role
D.role=function() return "medic" end
cmd(p,"OpenNightCrate",{crateId=c.id}) assert(s.opening==c.id)
local early=real cmd(p,"OpenNightCrate",{crateId=c.id,finish=true}) assert(s.opening==c.id and not c.opened)   -- too early: refused
real=real+9 cmd(p,"OpenNightCrate",{crateId=c.id,finish=true})
assert(c.opened)
local i=p.c:getFirstTypeRecurse("DeadQuota.BioSample")
assert(i and i.md.dqExpireHour==6)
p.c:Remove(i) local pod=D.container(s.pod,"DQ_Pod") pod:AddItem(i)
s.cool=true D.nightStep(s,hour) D.nightStep(s,hour)
assert(s.samples[tostring(i:getID())]==8)
i.md.dqExpireHour=321 age=8
cmd(b,"SubmitContainer",s.pod) assert(s.credits==120)
D.role=role
hour=2 D.nightStep(s,hour) assert(s.surge)
local prev=attempts
D.spawn(D.pos(b),s.fob,false)
assert(prev==attempts)
D.hazard(s,s.surgeEnd+1,1) D.nightStep(s,hour) assert(not s.surge)
hour=6 D.nightStep(s,hour) assert(#s.nightCrates==0)
