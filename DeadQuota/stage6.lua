local tag
local alert=D.alert
function D.alert(msg,user) tag=msg assert(user==p) end
D.actions.Mark(p,{},s)
assert(tag=="Метка отзыва DQ-1")
D.alert=alert
run("OnDisconnect")
local original=getText
function getText(key) return key=="UI_DQ_0123456789" and "decoded" or "missing" end
D.handlers.BroadcastAlert({text="UI_DQ_01234567891 / UI_DQ_0123456789350"})
assert(D.message=="decoded1 / decoded350")
getText=original
D.log("finish","mock")
