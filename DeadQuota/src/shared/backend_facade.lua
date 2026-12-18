-- Single entry point to the simulation backend (docs/BRIDGE_CONTRACT.md v1.0).
--   Backend.init(config,state)   Backend.tick(dt,snapshot)   Backend.dispatch(type,payload)
--   Backend.pollCommands()       Backend.query(name,payload)  Backend.getState()   Backend.mode()   Backend.reset()
-- The backend OWNS the State; the adapter hands it over once in init() and reads it back with getState().
-- If PzRust is loaded and ready, every call is proxied to it under pcall. Any Rust error (or a nil/invalid answer where one is
-- required) switches this instance to the pure-Lua sim_core for the rest of the session: the Lua core is rebuilt from the last
-- State that getState() returned (Rust's own copy is gone), the failure is logged as error.backend and the mod keeps running.
DQ=DQ or {}
local D=DQ

-- make(coreModuleName, allowRust): server instance = ("sim_core/core", true), client instance = ("sim_core/client_core", false)
local function make(coreName,allowRust)
    local Core=require(coreName)
    local B={}
    local lua              -- sim_core instance (always present: it is the fallback)
    local rust=false       -- true while PzRust serves the calls
    local cfg,cached       -- config and the last State seen (fallback source)

    local function rustReady()
        return allowRust and PzRust~=nil and type(PzRust.isReady)=="function" and PzRust.isReady()==true
    end

    local function fail(where,err)
        if rust and D.log then D.log("error.backend",where..": "..tostring(err)) end
        if rust then
            rust=false
            lua=Core.new(cfg,cached or {})        -- continue from the last known State
        end
    end

    function B.init(config,state)
        cfg=config cached=state
        lua=Core.new(config,state)
        rust=false
        if rustReady() and type(PzRust.init)=="function" then
            local ok,res=pcall(PzRust.init,config,state)
            if ok and res~=false then rust=true else
                if D.log then D.log("error.backend","init: "..tostring(res)) end
            end
        end
        return true
    end

    function B.reset() lua=nil rust=false cached=nil end
    function B.ready() return lua~=nil end
    function B.mode() return rust and "rust" or "lua" end

    function B.tick(dt,snapshot)
        if rust then
            local ok,err=pcall(PzRust.tick,dt,snapshot)
            if ok then return end
            fail("tick",err)
        end
        return lua:tick(dt,snapshot)
    end

    function B.dispatch(kind,payload)
        if rust then
            local ok,res=pcall(PzRust.dispatch,kind,payload)
            if ok then return res~=false end
            fail("dispatch",res)
        end
        return lua:dispatch(kind,payload)
    end

    function B.pollCommands()
        if rust then
            local ok,res=pcall(PzRust.pollCommands)
            if ok and type(res)=="table" then return res end
            fail("pollCommands",ok and "not a table" or res)
        end
        return lua:pollCommands()
    end

    -- synchronous read-only questions (the full list is in the contract)
    function B.query(name,payload)
        if rust then
            local ok,res=pcall(PzRust.query,name,payload)
            if ok then return res end
            fail("query",res)
        end
        return lua:query(name,payload)
    end

    function B.getState()
        if rust then
            local ok,res=pcall(PzRust.getState)
            if ok and type(res)=="table" then cached=res return res end
            fail("getState",ok and "not a table" or res)
        end
        cached=lua:getState()
        return cached
    end
    return B
end

D.BackendFactory=make
D.Backend=make("sim_core/core",true)
return D.Backend
