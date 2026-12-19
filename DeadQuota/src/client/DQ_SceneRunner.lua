if isServer() then return end
require "DQ_NetClient"
require "DQ_Scenes"
require "DQ_Tune"
require "DQ_Shock"
local D=DQ
D.scn=D.scn or {queue={},handles={},movers={}}
local S=D.scn

-- Sound scenes: layered compositions defined in shared/DQ_Scenes.lua (generated from raw_assets/sounds/scenes.py).
function S.find(id)
    for _,sc in ipairs(D.Scenes) do if sc.id==id then return sc end end
end

local function angle(dir,p)
    local f=p:getForwardDirection()
    local a0=math.atan2(f:getY(),f:getX())
    local r=ZombRandFloat and ZombRandFloat(-1,1) or (ZombRand(2001)-1000)/1000
    if dir=="ahead" then return a0+r*0.5
    elseif dir=="behind" then return a0+math.pi+r*0.5
    elseif dir=="side" then return a0+(ZombRand(2)==0 and 1 or -1)*(math.pi/2+r*0.4) end
    return ZombRand(6283)/1000
end

-- Head sound: the player's own emitter, the way vanilla plays sounds from a character. It follows the player by itself.
-- Returns 0 when the character is invisible (admin debug mode): turn invisibility off when testing.
function S.head(name,vol)
    local p=getPlayer()
    if not p then return 0 end
    local em=p:getEmitter()
    local id=em:playSound(name)
    if not id or id==0 then
        -- an invisible / ghost character gets no sound from its own emitter (the intro shield sets exactly that): play from a free
        -- world emitter at the player's position instead; the player stands still while that happens
        local ok,fem=pcall(function() return getWorld():getFreeEmitter(p:getX(),p:getY(),p:getZ()) end)
        if ok and fem then
            id=fem:playSound(name)
            if id and id~=0 then em=fem end
        end
    end
    if not id or id==0 then return 0 end
    local m=(vol or 1)*D.volMult(name)
    if m~=1 then em:setVolume(id,m) end
    S.handles[#S.handles+1]={pl=em,id=id,run=S.cur}
    return id
end

local function fire(layer,run)
    local p=getPlayer()
    if not p then return end
    if layer.m=="shock" then D.shk.start(layer.hold,layer.fade) return end
    if layer.m=="scene" then S.play(layer.id,layer.extra) return end
    if layer.m=="2d" then
        S.cur=run
        local ok,id=pcall(S.head,layer.s,layer.v)
        S.cur=nil
        D.log("scene.layer",run.id.." "..layer.s.." head ok="..tostring(ok and id and id~=0))
        return
    end
    local pos=run.at and {x=run.at.x+0.5,y=run.at.y+0.5,z=run.at.z or 0,dist=0} or (layer.g and run.groups[layer.g])
    if not pos then
        local dist=layer.dmin+(layer.dmax-layer.dmin)*(ZombRand(1001)/1000)
        local a=angle(layer.dir,p)
        pos={x=p:getX()+math.cos(a)*dist,y=p:getY()+math.sin(a)*dist,z=p:getZ(),dist=dist}
        if layer.g then run.groups[layer.g]=pos end
    end
    local ok,h=pcall(function()
        local sx,sy,ex,ey=pos.x,pos.y,pos.x,pos.y
        if layer.path and layer.path>0 then
            -- pass-by: run along a line through the closest point, perpendicular to the line player->point
            local dx,dy=pos.x-p:getX(),pos.y-p:getY()
            local len=math.sqrt(dx*dx+dy*dy)
            if len<0.01 then len=1 end
            local ux,uy=-dy/len,dx/len
            if ZombRand(2)==0 then ux,uy=-ux,-uy end
            sx,sy=pos.x-ux*layer.path,pos.y-uy*layer.path
            ex,ey=pos.x+ux*layer.path,pos.y+uy*layer.path
        end
        local em=getWorld():getFreeEmitter(sx,sy,pos.z)
        local id=em:playSound(layer.s)
        local mult=(layer.v or 1)*D.volMult(layer.s)
        if mult~=1 and id and id~=0 then em:setVolume(id,mult) end
        S.handles[#S.handles+1]={em=em,run=run}
        if layer.path and layer.path>0 and layer.pt and layer.pt>0 then
            S.movers[#S.movers+1]={em=em,sx=sx,sy=sy,ex=ex,ey=ey,z=pos.z,t0=getTimestampMs(),dur=layer.pt*1000}
        end
        return id
    end)
    D.log("scene.layer",run.id.." "..layer.s.." 3d dist="..string.format("%.0f",pos.dist or 0).." ok="..tostring(ok and h and h~=0))
end

-- returns the scene (or nil); extra=table with optional overrides {dist=N} to push 3D layers to a fixed distance
function S.play(id,extra)
    local sc=S.find(id)
    if not sc then D.log("scene.error","unknown "..tostring(id)) return end
    local now=getTimestampMs()
    local run={id=id,groups={},at=extra and extra.at}
    for _,l in ipairs(sc.layers) do
        local layer=l
        if extra and extra.dist and l.m=="3d" then
            layer={}
            for k,v in pairs(l) do layer[k]=v end
            layer.dmin=extra.dist layer.dmax=extra.dist
        end
        local at=now+(layer.d+(layer.j>0 and ZombRand(math.floor(layer.j*1000))/1000 or 0))*1000
        S.queue[#S.queue+1]={at=at,layer=layer,run=run}
    end
    if sc.shock then
        S.queue[#S.queue+1]={at=now+sc.shock.at*1000,layer={m="shock",hold=sc.shock.hold,fade=sc.shock.fade},run=run}
    end
    D.log("scene.play",id)
    return run
end

-- play a scene after `sec` seconds (phantom rush: 25-30 s after the night starts)
function S.after(sec,id,extra)
    S.queue[#S.queue+1]={at=getTimestampMs()+sec*1000,layer={m="scene",id=id,extra=extra},run={id=id,groups={}}}
end

-- stop one running scene (loops such as the heartbeat or the thermite)
function S.stopRun(run)
    if not run then return end
    for i=#S.queue,1,-1 do if S.queue[i].run==run then table.remove(S.queue,i) end end
    for i=#S.handles,1,-1 do
        local h=S.handles[i]
        if h.run==run then
            if h.pl then pcall(function() h.pl:stopSound(h.id) end) end
            if h.em then pcall(function() h.em:stopAll() end) end
            table.remove(S.handles,i)
        end
    end
end

function S.stop()
    S.queue={} S.movers={}
    for _,h in ipairs(S.handles) do
        if h.pl then pcall(function() h.pl:stopSound(h.id) end) end
        if h.ui then pcall(function() getSoundManager():stopUISound(h.ui) end) end
        if h.em then pcall(function() h.em:stopAll() end) end
    end
    S.handles={}
    D.shk.restore()
    D.log("scene.stop","all")
end

Events.OnTick.Add(function()
    if #S.movers>0 then
        local now=getTimestampMs()
        for i=#S.movers,1,-1 do
            local m=S.movers[i]
            local f=(now-m.t0)/m.dur
            if f>=1 then table.remove(S.movers,i)
            else pcall(function() m.em:setPos(m.sx+(m.ex-m.sx)*f,m.sy+(m.ey-m.sy)*f,m.z) end) end
        end
    end
    if #S.queue==0 then return end
    local now=getTimestampMs()
    for i=#S.queue,1,-1 do
        local q=S.queue[i]
        if now>=q.at then
            table.remove(S.queue,i)
            local ok,err=pcall(fire,q.layer,q.run)
            if not ok then D.log("error.scene",tostring(err)) end
        end
    end
end)
return D
