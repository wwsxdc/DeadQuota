if isServer() then return end
require "DQ_NetClient"
require "backend_facade"
local D=DQ

-- PZ adapter, client side: its own backend instance (client and server never share one), commands -> engine.
local cb
function D.cb()
    if not cb then
        cb=D.BackendFactory("sim_core/client_core",false)
        cb.init({seed=(getTimestampMs()%2147483646)+1},{adapt={}})
    end
    return cb
end

local X={}
function X.SCENE(c)
    if D.scn and D.Audio.enabled then D.scn.play(c.id,c.extra) D.log("ambient",c.id) end
end
function X.LOG(c) D.log(c.event,c.detail) end

function D.cflush()
    for _,c in ipairs(D.cb().pollCommands()) do
        local f=X[c.cmd]
        if f then local ok,err=pcall(f,c) if not ok then D.log("error.cmd."..tostring(c.cmd),err) end end
    end
end
function D.cemit(kind,payload) D.cb().dispatch(kind,payload) D.cflush() end
return D
