data={} D.resetBackend() s=D.state()
local orig=getOnlinePlayers
function getOnlinePlayers() return list({b}) end
D.join(b,s)
assert(s.quotaTarget==350)
getOnlinePlayers=orig real=real+1 run("OnTick") assert(s.quotaTarget==490)
local z=obj(b.x,b.y) z.c=container() z.id=22
function z:getSquare() return true end
function z:isKnockedDown() return self.down end
function z:isOnFloor() return false end
function z:CanSee() return true end
function z:getTarget() return b end   -- the zombie has noticed player b
function z:doZombieSpeed(n) self.speed=n end
function z:setUseless(v) self.frozen=v end
hour=23
s.sites[1].x=b.x s.sites[1].y=b.y
function addZombiesInOutfit() return list({z}) end
s.jammerActiveTonight=true D.spawnStep(s,hour) assert(not next(D.screamers))
s.jammerActiveTonight=false D.spawnStep(s,hour)
local e=assert(D.screamers[z.id])
D.screamStep(s,0) assert(e.state=="charging" and z.frozen)
z.down=true D.screamStep(s,2.4) assert(e.state=="idle" and not z.frozen)
z.down=false D.screamStep(s,3) D.screamStep(s,5.4) assert(e.state=="charging")
D.screamStep(s,5.5) assert(e.state=="scream" and D.adapt().frenzy and not z.frozen)
D.screamStep(s,6) assert(e.state=="cooldown")
D.screamStep(s,30.5) assert(e.state=="idle")
D.clearScream()
for i=1,90 do zombies[i]=z end
assert(not D.spawn({x=13,y=13,z=0},s.fob,false))      -- normal cap 90
for i=91,120 do zombies[i]=z end
assert(not D.spawn({x=13,y=13,z=0},s.fob,true))       -- a screamer may go a little over, but not past 120
zombies=list()
