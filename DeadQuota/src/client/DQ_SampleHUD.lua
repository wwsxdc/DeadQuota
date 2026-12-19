require "DQ_NetClient"
require "DQ_World"
local D=DQ
local expiry
local nextBeep=0

local list={}      -- remaining game hours of every fresh sample, soonest first (shown under the main timer)
local spoiledCount=0
local function update()
    expiry=nil
    list={} spoiledCount=0
    local p=getPlayer()
    if not p or p:isDead() then return end
    D.sample(p,function(i,m)
        if m.dqExpireHour then
            local stage=D.stage(m.dqExpireHour-D.now())
            if stage~=m.dqState then D.log("sample."..stage,i:getID()) end
            m.dqState=stage
            if m.dqState=="spoiled" then spoiledCount=spoiledCount+1 end
            if m.dqState=="spoiled" then if not m.dqNotified then m.dqNotified=true if D.Audio.enabled then p:playSound("DQ_SampleSpoiled") end end i:setName("[ИСПОРЧЕН] Био-образец")
            else
                list[#list+1]=m.dqExpireHour
                if not expiry or expiry>m.dqExpireHour then expiry=m.dqExpireHour end
            end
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
    -- the beeping tells the time without looking at the screen: rare at first, faster and louder as the soonest sample runs out
    -- (3 game hours before spoiling = ~110 s at 15-minute days: every 8 s ... every 3 s at 1 h ... every 0.4 s in the last minutes)
    if h<=3 and h>0 and t>=nextBeep then
        if D.Audio.enabled then
            local vol=1+0.8*(1-math.min(h,1))
            local em=getPlayer():getEmitter()
            local id=em:playSound("DQ_SampleBeep")
            if id and id~=0 then em:setVolume(id,vol*D.volMult("DQ_SampleBeep")) end
        end
        nextBeep=t+math.max(0.35,math.min(8,0.35+3.0*h))
    end
    local a=h<=1 and (0.72+0.28*math.sin(5*t)) or 1
    getTextManager():DrawStringCentre(UIFont.Medium,getCore():getScreenWidth()/2,42,
    "БИО-ОБРАЗЕЦ   "..string.format("%02d:%02d",math.floor(n/60),n%60),h>1 and 0.3 or 1,danger and 0.2 or 1,0.2,a)
    -- one timer per sample (the main one is the soonest to spoil; when it rots the next one takes over)
    if #list>1 or spoiledCount>0 then
        table.sort(list)
        local parts={}
        for k=1,math.min(#list,4) do
            local m=math.max(0,math.ceil((list[k]-D.now())*60))
            parts[#parts+1]=string.format("%02d:%02d",math.floor(m/60),m%60)
        end
        local txt="ВСЕГО "..#list.."   "..table.concat(parts,"  ")
        if spoiledCount>0 then txt=txt.."   ИСПОРЧЕНО "..spoiledCount end
        getTextManager():DrawStringCentre(UIFont.Small,getCore():getScreenWidth()/2,68,txt,0.75,0.95,0.65,0.9)
    end
end))
