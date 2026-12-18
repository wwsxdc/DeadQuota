-- Deterministic PRNG for sim_core (Park-Miller / Lehmer, modulus 2^31-1). No bit operations (Lua 5.1 has none) and every
-- intermediate value stays below 2^53, so the Lua and Rust implementations give the same sequence. State = one integer.
local M=2147483647
local R={}
R.__index=R

function R.new(seed)
    local s=math.floor(math.abs(seed or 1))%M
    if s==0 then s=1 end
    return setmetatable({s=s},R)
end

-- restore from a saved State table {s=int}
function R.from(state) return setmetatable(state,R) end

function R:next()
    self.s=(self.s*48271)%M
    return self.s
end

function R:float() return (self:next()-1)/(M-1) end                       -- [0,1)
function R:int(n) return self:next()%n end                               -- 0..n-1  (ZombRand(n))
function R:range(a,b) return a+self:next()%(b-a) end                     -- a..b-1  (ZombRand(a,b))
function R:chance(pct) return self:next()%10000<pct*100 end               -- pct percent, two decimals
return R
