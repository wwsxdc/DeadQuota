require "DQ_ScreamerServer"
local z=obj(11,11) z.c=container()
function z:getSquare() return true end
function z:isKnockedDown() return self.down end
function z:isOnFloor() return false end
function z:CanSee() return true end
function addZombiesInOutfit() return list({z}) end
hour=23 s.jammerActiveTonight=true D.spawnStep(s,hour) assert(not next(D.screamers))
s.jammerActiveTonight=false D.spawnStep(s,hour)
assert(z.c.items[1]:getFullType()=="DeadQuota.ScreamerGland")
local e=D.screamers[1]
D.screamStep(s,0) assert(e.state=="charging")
z.down=true D.screamStep(s,2) assert(e.state=="idle")
z.down=false D.screamStep(s,3) D.screamStep(s,5) assert(e.state=="charging")
local before=sounds
D.screamStep(s,5.5) assert(e.state=="scream" and sounds==before+1)
D.screamStep(s,6) assert(e.state=="cooldown")
cmd(b,"ScreamerDead",{id=1}) assert(D.screamers[1])
z.dead=true run("OnZombieDead",z) assert(not next(D.screamers))
for i=1,90 do zombies[i]=z end
assert(not D.spawn({x=13,y=13,z=0},s.fob,true))
zombies=list()
