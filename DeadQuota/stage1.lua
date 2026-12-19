require "DQ_NightServer"
require "DQ_AdaptServer"
require "DQ_Hazards"
function prep(user,name)
 function user:getUsername() return name end
 function user:getVehicle() end
 function user:getTotalBlood() return 0 end
 function user:getTorchStrength() return 0 end
 function user:getBodyDamage() return {getNumPartsBleeding=function() return 0 end} end
 function user.c:containsTypeRecurse(k) return self:getFirstTypeRecurse(k)~=nil end
 function user.c:getFirstTypeRecurse(k)
  for _,item in ipairs(self.items) do if item:getFullType()==k then item.c=self return item end end
 end
 user.x=8164 user.y=11268
end
prep(p,"p") prep(b,"b")
D.join(p,s) D.join(p,s)
assert(p.md.DQ_KitGiven and #p.c.items>=38 and s.fob.initialized and s.finish==231)
assert(D.target(1,2)==490 and D.target(2,2)==1120 and D.target(3,2)==1960)
assert(D.target(3,1)==1400 and D.target(1,3)==630)
assert(s.quotaTarget==490)
local a=D.adapt()
assert(a.lv.vehicle==1 and a.lv.fire+a.lv.firearm+a.lv.melee+a.lv.blood==1)
a.points.fire=35 D.scan(s) assert(a.lv.fire==2)
D.weaken() assert(a.lv.fire<2)
s.quotaProgress=490
cmd(p,"CloseCycleEarly")
assert(s.cycle==2 and s.credits==70 and s.finish==231)
s.quotaProgress=1120 cmd(p,"CloseCycleEarly") assert(s.cycle==2)
s.deliveredSpecialCount=1 cmd(p,"CloseCycleEarly") assert(s.cycle==3 and s.credits==230)
