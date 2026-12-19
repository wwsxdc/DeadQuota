function isClient() return true end
function isServer() return true end
function getFileWriter(name)
 local f=assert(io.open("feedback/"..name,"a"))
 return f
end
package.path="src/shared/?.lua;src/server/?.lua;src/client/?.lua"
Events=setmetatable({},{__index=function(t,k)
 local e={};e.Add=function(fn) table.insert(e,fn) end;t[k]=e;return e end})
function run(k,...) for _,f in ipairs(Events[k]) do f(...) end end
data={}
ModData={getOrCreate=function(k) data[k]=data[k] or {} return data[k] end}
age=0 hour=9 real=0
function getGameTime() return {getWorldAgeHours=function() return age end,getTimeOfDay=function() return hour end} end
function getTimestampMs() return real*1000 end
function list(t)
 t=t or {}
 function t:size() return #self end
 function t:get(i) return self[i+1] end
 return t
end
function obj(x,y)
 local o={x=x,y=y,z=0,md={},id=1}
 function o:getX() return self.x end
 function o:getY() return self.y end
 function o:getZ() return self.z end
 function o:getModData() return self.md end
 function o:isDead() return self.dead end
 function o:getOnlineID() return self.id end
 function o:getInventory() return self.c end
 function o:getClothingItem_Back() end
 function o:getContainer() return self.c end
 function o:setContainer(c) self.c=c end
 function o:transmitCompleteItemToClients() end
 return o
end
IsoObject={new=function(q,s,n) local o=obj(q.x,q.y) function o:getName() return n end return o end}
IsoThumpable={new=function(cell,q,s)
 local o=obj(q.x,q.y) o.kind="IsoThumpable"
 function o:setName(name) self.name=name end
 function o:getName() return self.name end
 for _,k in ipairs({"setBlockAllTheSquare","setCanPassThrough","setIsThumpable","setIsHoppable","setCanBarricade","setIsDismantable"}) do
  o[k]=function(self,v) self[k.."Flag"]=v end
 end
 return o
end}
uid=0
function instanceItem(k)
 uid=uid+1
 local i=obj(0,0)
 i.id=uid
 function i:getFullType() return k end
 function i:getID() return self.id end
 return i
end
function container()
 local c={items=list()}
 function c:setCapacity() end
 function c:setExplored() end
 function c:getItems() return self.items end
 function c:AddItem(i) if type(i)=="string" then i=instanceItem(i) end table.insert(self.items,i) return i end
 function c:Remove(i) for j,v in ipairs(self.items) do if i==v then table.remove(self.items,j) end end end
 function c:containsTypeRecurse(k) for _,i in ipairs(self.items) do if string.match(i:getFullType(),"[^.]+$")==k then return true end end return false end
 return c
end
ItemContainer={new=container}
world={} zombies=list()
function getCell()
 return {getZombieList=function() return zombies end,getGridSquare=function(_,x,y,z)
 local k=x..":"..y
 if not world[k] then
 local q=obj(x,y)
 q.objects=list() function q:transmitRemoveItemFromSquare(o) self.objects=list() end
 function q:getObjects() return self.objects end
 function q:getFloor() return true end
 function q:isOutside() return true end
 function q:isFree() return #self.objects==0 end
 function q:AddTileObject(o) table.insert(self.objects,o) end
 q.AddSpecialObject=q.AddTileObject
 function q:RecalcProperties() end
 function q:RecalcAllWithNeighbours() end
 world[k]=q
 end
 return world[k]
 end}
end
p=obj(10,10) b=obj(10,11) b.id=2
p.c=container() b.c=container()
function getOnlinePlayers() return list({p,b}) end
function instanceof(o,k) return o.kind==k end
function ZombRand(a,b) if b then return math.random(a,b-1) end return math.random(0,a-1) end
function sendServerCommand(a,k,v,d) if d then k,v=v,d end if k=="SyncState" then sync=v end end
function sendAddItemToContainer() end
function sendRemoveItemFromContainer() end
sounds=0
function addSound() sounds=sounds+1 end
function cmd(user,name,a) real=real+1 run("OnClientCommand","DeadQuota",name,user,a or {}) end
require "DQ_Commands"
D=DQ s=D.state()
 



function addZombiesInOutfit() attempts=(attempts or 0)+1 return list() end
