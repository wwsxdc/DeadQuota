DQ=DQ or {}
local D=DQ
-- Lightweight profiler for the migration decisions (docs/RUST_MIGRATION_PLAN.md section 6). Off by default: a wrapped function
-- then costs one boolean test. Switch on from the F10 panel ("Profile ON"), play, then "Profile dump" prints the table into the log.
D.prof={on=false,stats={},started=0}

function D.prof.wrap(label,fn)
    return function(...)
        if not D.prof.on then return fn(...) end
        local t=getTimestampMs()
        local r1,r2,r3=fn(...)
        local dt=getTimestampMs()-t
        local s=D.prof.stats[label]
        if not s then s={calls=0,ms=0,max=0} D.prof.stats[label]=s end
        s.calls=s.calls+1 s.ms=s.ms+dt if dt>s.max then s.max=dt end
        return r1,r2,r3
    end
end

function D.prof.start() D.prof.stats={} D.prof.started=getTimestampMs() D.prof.on=true end
function D.prof.stop() D.prof.on=false end

-- lines sorted by total time: "label  calls  total ms  avg ms  max ms  calls/s"
function D.prof.report()
    local secs=math.max(1,(getTimestampMs()-D.prof.started)/1000)
    local rows={}
    for k,s in pairs(D.prof.stats) do rows[#rows+1]={k=k,s=s} end
    table.sort(rows,function(a,b) return a.s.ms>b.s.ms end)
    local out={}
    for _,r in ipairs(rows) do
        local s=r.s
        out[#out+1]=string.format("%-22s n=%d tot=%dms avg=%.2f max=%dms %.1f/s",r.k,s.calls,s.ms,s.ms/math.max(1,s.calls),s.max,s.calls/secs)
    end
    local ok,kb=pcall(collectgarbage,"count")
    if ok and kb then out[#out+1]=string.format("lua heap %.0f KB",kb) end
    return out
end
return D
