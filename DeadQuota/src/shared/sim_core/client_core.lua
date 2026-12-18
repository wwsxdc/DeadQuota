-- Client backend (stays Lua forever: friends' clients have no Rust). Same surface as core.lua, other features:
-- weather targets and the ambient sound director. No State beyond the director cooldown.
local Rng=require "sim_core/rng"
local Weather=require "sim_core/weather"
local Director=require "sim_core/director"

local C={}
C.__index=C

function C.new(config,state)
    local self=setmetatable({config=config,queue={},state=state or {}},C)
    self.state.rng=self.state.rng or {s=(config.seed or 1)}
    self.rng=Rng.from(self.state.rng)
    self.director={}
    return self
end

local H={}
-- {t_s,night,fog,indoors,moving,near_site} -> SCENE command or nothing
function H.DirectorPick(self,p)
    local id=Director.pick(self.director,p,self.rng)
    if id then self.queue[#self.queue+1]={cmd="SCENE",target="self",id=id} end
end

function C:dispatch(kind,payload)
    local h=H[kind]
    if not h then return false,"unknown event "..tostring(kind) end
    h(self,payload or {})
    return true
end
function C:tick() end
function C:pollCommands() local q=self.queue self.queue={} return q end
function C:query(name,payload)
    if name=="weather" then return Weather.compute(payload or {}) end
end
function C:getState() return self.state end
C.mode="lua"
return C
