DQ=DQ or {}
local D=DQ
local role=isServer and isServer() and "server" or "client"
local boot=string.format("%.0f",getTimestampMs())
D.session=boot
local seq=0
local failures={}

function D.traceState(s)
    return "cycle="..tostring(s.cycle).." credits="..tostring(s.credits).." score="..tostring(s.quotaProgress).." target="..tostring(s.quotaTarget).." special="..tostring(s.deliveredSpecialCount)
end
local logFile="DeadQuota_"..role.."_"..boot..".log"

local function clean(v)
    local str=string.sub(tostring(v or "-"),1,240)
    local result={}
    for i=1,#str do
        local c=string.sub(str,i,i)
        if c=="|" or c=="\r" or c=="\n" or c=="\t" then c=" " end
        result[i]=c
    end
    return table.concat(result)
end

function D.log(event,detail)
    seq=seq+1
    local time="-"
    if D.now and getGameTime() then time=string.format("%.3f",D.now()) end
    local raw=table.concat({string.format("%.0f",getTimestampMs()),time,role,clean(D.session),tostring(seq),clean(event),clean(detail)},"|")
    D.logBuf=D.logBuf or {}
    D.logBuf[#D.logBuf+1]=string.format("%s %s %s",time,clean(event),clean(detail))
    if #D.logBuf>300 then table.remove(D.logBuf,1) end
    if D.echo then print("[DQ] "..role.." "..raw) end
    local ok=pcall(function()
        local w
        if getModStorage then w=getModStorage():appender(logFile) else w=getFileWriter(logFile,true,true) end
        w:write(raw.."\n")
        w:close()
    end)
    if not ok then print("[DeadQuota] "..raw) end
end

function D.guard(label,fn)
    return function(...)
        local ok,err=pcall(fn,...)
        if not ok then
            local now=getTimestampMs()
            if not failures[label] or now-failures[label]>=10000 then
                failures[label]=now
                D.log("error."..label,err)
                print("[DeadQuota] "..label.." "..tostring(err))
            end
        end
    end
end
D.log("startup","0.5.0-local")
return D
