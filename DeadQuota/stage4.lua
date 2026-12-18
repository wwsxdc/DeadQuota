require "DQ_AdaptServer"
local a=D.adapt()
a.scores.fire=51
D.adaptStep(s,6)
assert(a.activeMutations.fire and a.scores.fire==25.5)
D.start(s,4,age) D.adaptStep(s,6)
assert(not a.activeMutations.fire and a.scores.fire==12.75)
a.scores={camp=2,firearm=120,vehicle=41,fire=50}
D.scan(s)
assert(a.activeMutations.vehicle and a.activeMutations.firearm and not a.activeMutations.fire and not a.activeMutations.camp)
D.adaptStep(s,21) D.adaptTick(s,0)
b.x=100 D.adaptTick(s,1) b.x=10 D.adaptStep(s,6)
assert(a.scores.camp==1)
D.adaptStep(s,21) D.adaptTick(s,2) D.adaptStep(s,6)
assert(a.scores.camp==2)
D.scan(s) assert(a.activeMutations.camp)
