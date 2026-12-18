if isServer() then return end
require "DQ_DebugPanel"
local D=DQ

-- F9: spawn everything around the player (server checks admin).  F10: debug panel (sounds, spawns, logs).
Events.OnKeyPressed.Add(function(key)
    if not getPlayer() then return end
    if key==Keyboard.KEY_F9 then D.request("DebugSpawn",{what="all"})
    elseif key==Keyboard.KEY_F10 then D.dbg.toggle() end
end)
