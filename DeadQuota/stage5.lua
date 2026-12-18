-- Local client simulation, with separate handlers and a fake light manager.
Events=setmetatable({},{__index=function(t,k)
 local e={};e.Add=function(fn) table.insert(e,fn) end;t[k]=e;return e end})
function getPlayer() return p end
function getSpecificPlayer() return p end
function sendClientCommand(m,c,a) sent=c args=a end
package.loaded["ISUI/ISPanel"]=true
package.loaded["ISUI/ISButton"]=true
ISPanel={derive=function() return {} end}
require "DQ_NetClient"
require "DQ_TerminalUI"
require "DQ_SampleHUD"
require "DQ_ScreamerClient"
run("OnGameStart")
assert(sent=="RequestSync")
run("OnServerCommand","DeadQuota","SyncState",{session="12345",ready=false,cycle=1})
assert(D.session=="12345")
local menu={}
function menu:addOption(n,t,fn,a,b) fn(t,a,b) end
local o=obj(10,11)
function o:getSquare() return self end
run("OnFillWorldObjectContextMenu",0,menu,{o},false)
assert(sent=="PlaceFOB" and args.y==11)
local z=obj(11,10)
function z:getSquare() return true end
function z:getEmitter() return {playSound=function(_,n) playing=n return 1 end,stopSound=function() playing=nil end} end
local cell=getCell()
function getCell() return cell end
function cell:addLamppost(l) light=l end
function cell:removeLamppost(l) light=nil end
IsoLightSource={new=function(x,y,z,r,g,b,radius) return radius end}
run("OnServerCommand","DeadQuota","ScreamerUpdate",{id=1,state="charging"})
run("OnZombieUpdate",z)
for i=1,12 do run("OnTick") end
assert(light==7 and playing=="DQ_ScreamerCharge")
run("OnPlayerDeath",p)
assert(not light and not playing)
local expired=instanceItem("DeadQuota.BioSample")
function expired:setName(n) self.name=n end
expired.md.dqExpireHour=age-1
p.c:AddItem(expired)
run("EveryOneMinute")
assert(expired.name and expired.md.dqState=="spoiled")
D.log("finish","mock")
