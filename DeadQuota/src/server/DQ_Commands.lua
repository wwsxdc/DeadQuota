if not isServer() then return end
require "DQ_QuotaServer"
require "DQ_Debug"
local D=DQ
local rate={}
local marker=0

function D.actions.Mark(p,a,s)
    marker=marker+1
    local tag="DQ-"..marker
    D.log("feedback",tag.." player="..p:getOnlineID().." "..D.traceState(s))
    D.alert("Метка отзыва "..tag,p,nil,tag)
end

function D.actions.RequestSync(p) D.sync(p) end

Events.OnClientCommand.Add(D.guard("command",function(module,cmd,p,a)
    if a==nil then a={} end
    if module~="DeadQuota" or not p or type(a)~="table" or not D.actions[cmd] then return end
    local key=tostring(p:getOnlineID())..cmd
    local t=D.sec()
    if rate[key] and t-rate[key]<(cmd=="Mark" and 3 or string.sub(cmd,1,5)=="Debug" and 0.6 or 0.35) then return end
    rate[key]=t
    D.log("request",key.." arg="..tostring(a.itemId or a.crateId or a.id or "-"))
    local s=D.state()
    if cmd~="RequestSync" and cmd~="Mark" and cmd~="IntroShield" and string.sub(cmd,1,5)~="Debug" then
        if p:isDead() or s.won or (not s.fob.initialized and cmd~="PlaceFOB") then return end
        if s.fob.initialized then D.deadline(s,D.now()) end
        if s.failed or ((s.locked or s.surge) and (cmd=="BuySupply" or cmd=="BuyUpgrade" or cmd=="StartExtraction" or cmd=="CloseCycleEarly" or cmd=="SubmitContainer" or cmd=="ActivateJammer")) then return end
    end
    D.actions[cmd](p,a,s)
    D.log("result",key.." "..D.traceState(s))
end))
