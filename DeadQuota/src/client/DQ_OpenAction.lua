if isServer() then return end
require "DQ_NetClient"
require "TimedActions/ISBaseTimedAction"
local D=DQ

-- Night crate opening as a normal vanilla timed action: the standard progress bar above the character, a bending-down animation, the
-- crowbar / cutter sound, cancelled by walking away. The server checks the tool and the time (server/DQ_NightServer.lua).
DQOpenCrateAction=ISBaseTimedAction:derive("DQOpenCrateAction")

function DQOpenCrateAction:isValid()
    local p=self.character
    return p~=nil and not p:isDead() and D.dist(D.pos(p),self.at)<=4
end
function DQOpenCrateAction:waitToStart()
    self.character:faceLocation(self.at.x,self.at.y)
    return self.character:shouldBeTurning()
end
-- The opening sound is placed so that its END (the final click of the lock) lands on the end of the action:
-- it starts when the remaining time equals the clip length. Remaining time = measured from the action's own progress.
local SOUND_LEN={crate_pry=2.48,crate_cut=2.0}      -- seconds, from assets/sound/manifest.json
function DQOpenCrateAction:update()
    self.character:faceLocation(self.at.x,self.at.y)
    if self.played or not (D.scn and D.Audio.enabled) then return end
    local e=(getTimestampMs()-self.t0)/1000
    local d=0
    pcall(function() d=self.action:getJobDelta() end)
    local remaining=(d>0.03) and (e/d*(1-d)) or (self.seconds-e)
    if remaining<=self.slen+0.03 then
        self.played=true
        self.sound=D.scn.play(self.sid,{at=self.at})
    end
end
function DQOpenCrateAction:start()
    local ok=pcall(function() self:setActionAnim("Loot") end)
    if not ok then pcall(function() self:setActionAnim(CharacterActionAnims.Craft) end) end
    pcall(function() self.character:SetVariable("LootPosition","Low") end)
    D.request("OpenNightCrate",{crateId=self.crateId})
    self.t0=getTimestampMs() self.played=false
    self.sid=self.loud and "crate_pry" or "crate_cut"
    self.slen=SOUND_LEN[self.sid] or 2
end
function DQOpenCrateAction:stop()
    if self.sound and D.scn then D.scn.stopRun(self.sound) end
    D.request("OpenNightCancel",{})
    ISBaseTimedAction.stop(self)
end
function DQOpenCrateAction:perform()
    D.request("OpenNightCrate",{crateId=self.crateId,finish=true})
    ISBaseTimedAction.perform(self)
end
function DQOpenCrateAction:new(character,crateId,at,seconds,loud)
    local o={}
    setmetatable(o,self)
    self.__index=self
    o.character=character
    o.crateId=crateId o.at=at o.loud=loud o.seconds=seconds
    o.stopOnWalk=true o.stopOnRun=true
    o.maxTime=math.floor(seconds*40)   -- timed action ticks; the server accepts the finish after half of the nominal time
    return o
end

-- Thermite restart (5 s): same kind of action; the server counts the 5 s while the technician stays near the rig
DQFixAction=ISBaseTimedAction:derive("DQFixAction")
function DQFixAction:isValid() local p=self.character return p~=nil and not p:isDead() and D.dist(D.pos(p),self.at)<=6 end
function DQFixAction:waitToStart() self.character:faceLocation(self.at.x,self.at.y) return self.character:shouldBeTurning() end
function DQFixAction:update() self.character:faceLocation(self.at.x,self.at.y) end
function DQFixAction:start()
    local ok=pcall(function() self:setActionAnim(CharacterActionAnims.Craft) end)
    if not ok then pcall(function() self:setActionAnim("Loot") end) end
    D.request("FixThermite",{})
end
function DQFixAction:stop() D.request("FixThermiteCancel",{}) ISBaseTimedAction.stop(self) end
function DQFixAction:perform() ISBaseTimedAction.perform(self) end
function DQFixAction:new(character,at)
    local o={}
    setmetatable(o,self) self.__index=self
    o.character=character o.at=at o.stopOnWalk=true o.stopOnRun=true
    o.maxTime=5*40
    return o
end

-- same tool rules as the server (server/DQ_NightServer.lua): returns seconds, loud   (nil = no tool, the server will refuse)
function D.crateMode(p)
    local inv=p:getInventory()
    local crowbar=inv:containsTypeRecurse("Base.Crowbar")
    if D.role(p)=="engineer" and crowbar then return 4,false end
    if inv:containsTypeRecurse("DeadQuota.SilentCutter") then return 4,false end
    if crowbar then return 8,true end
    return nil
end
return D
