require "DQ_NetClient"
require "DQ_World"
local D=DQ
local expiry
local nextBeep=0

local function update()
    expiry=nil
    local p=getPlayer()
    if not p or p:isDead() then return end
    D.sample(p,function(i,m)
        if m.dqExpireHour then
            local stage=D.stage(m.dqExpireHour-D.now())
            if stage~=m.dqState then D.log("sample."..stage,i:getID()) end
            m.dqState=stage
            if m.dqState=="spoiled" then if not m.dqNotified then m.dqNotified=true if D.Audio.enabled then p:playSound("DQ_SampleSpoiled") end end i:setName("[ИСПОРЧЕН] Био-образец")
            elseif not expiry or expiry>m.dqExpireHour then expiry=m.dqExpireHour end
        end
    end)
end

Events.EveryOneMinute.Add(D.guard("sampleHUD",update))

Events.OnCreatePlayer.Add(D.guard("sampleHUD",update))

Events.OnPostUIDraw.Add(D.guard("DQ_SampleHUD.OnPostUIDraw",function()
    if not expiry or not getPlayer() or getPlayer():isDead() then return end
    local t=D.sec()
    local h=expiry-D.now()
    local n=math.max(0,math.ceil(h*60))
    local danger=h<0.5
    if h<=1 and h>0 and t>=nextBeep then
        if D.Audio.enabled then getPlayer():playSound("DQ_SampleBeep") end
        nextBeep=t+(danger and 1 or 5)
    end
    local a=h<=1 and (0.72+0.28*math.sin(5*t)) or 1
    getTextManager():DrawStringCentre(UIFont.Medium,getCore():getScreenWidth()/2,42,
    "БИО-ОБРАЗЕЦ   "..string.format("%02d:%02d",math.floor(n/60),n%60),h>1 and 0.3 or 1,danger and 0.2 or 1,0.2,a)
end))
