require "DQ_NightServer"
hour=21
D.nightStep(s,hour)
assert(#s.nightCrates>=2)
local c=s.nightCrates[2]
assert(D.dist(s.fob,c)>=150 and D.dist(s.fob,c)<=450)
cmd(p,"OpenNightCrate",{crateId=c.id}) assert(not c.opened)
p.x=c.x p.y=c.y
cmd(p,"OpenNightCrate",{crateId=c.id}) cmd(p,"OpenNightCrate",{crateId=c.id})
assert(#p.c.items==1)
local i=p.c.items[1]
assert(i.md.dqExpireHour==age+4)
p.c:Remove(i) b.c:AddItem(i) age=age+3.75
D.nightStep(s,1)
assert(i.md.dqState=="critical")
b.c:Remove(i) pod:AddItem(i) age=age+0.25
i.md.dqExpireHour=age+77
cmd(b,"SubmitContainer",s.pod)
assert(s.quotaProgress==120 and s.deliveredSpecialCount==0)
local fresh=pod:AddItem("DeadQuota.BioSample") s.samples[tostring(fresh.id)]=age+1
cmd(b,"SubmitContainer",s.pod)
assert(s.quotaProgress==520 and s.deliveredSpecialCount==1)
function p:getName() return "" end
D.nightStep(s,6)
assert(#s.nightCrates==0)
p.x=10 p.y=10
