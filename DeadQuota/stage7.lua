local old=s.credits
s.credits=1500
p.x=s.fob.x p.y=s.fob.y
local function receive(kind)
    D.actions.BuySupply(p,{itemId=kind},s)
    local c=s.drops[#s.drops]
    assert(c.kind==kind and not c.landed)
    local a={id=c.id}
    p.x=c.x p.y=c.y
    local n=#p.c.items
    D.deliveryStep(s,real+24)
    D.actions.Claim(p,a,s)
    assert(#p.c.items==n and not c.landed)
    real=real+26 D.deliveryStep(s,real)
    assert(c.landed)
    p.x=s.fob.x p.y=s.fob.y
    D.actions.Claim(p,a,s)
    assert(#p.c.items==n)
    p.x=c.x p.y=c.y
    D.actions.Claim(p,a,s) D.actions.Claim(p,a,s)
    assert(#p.c.items==n+#D.Config.Shop[kind].items)
    p.x=s.fob.x p.y=s.fob.y
end
receive(3)
receive(8)
assert(not s.jammerActiveTonight)
D.actions.ActivateJammer(p,{},s)
assert(s.jammerActiveTonight)
s.jammerActiveTonight=false
D.actions.ActivateJammer(p,{},s)
assert(not s.jammerActiveTonight)
D.targets({ready=true,x=2,y=3,nightCrates=1,id1="abc",x1=4,y1=9,loot1="BioSample"})
assert(D.routes[2].approx)
D.handlers.NightSignal({id="abc",x=5,y=6})
assert(not D.routes[2].approx and D.routes[2].x==5)
assert(D.bearing({x=1,y=1},{x=2,y=0})=="вправо  2 кл.")
s.credits=old
D.track="off"
D.targets({ready=true,x=2,y=3})
assert(D.track=="off")
local opts={}
local menu={}
function menu:addOption(n,t,fn,arg)
    opts[n]={fn=fn,arg=arg}
    return opts[n]
end
function menu:addSubMenu() end
ISContextMenu={getNew=function() return menu end}
function p.c:containsTypeRecurse() return false end
D.client={ready=true,x=p.x,y=p.y,z=0,dropCount=1,di1=101,dk1=1,dx1=p.x,dy1=p.y,dt1=0,land1=true}
D.targets(D.client)
assert(D.track==101)
run("OnFillWorldObjectContextMenu",0,menu,{},false)
local grab=assert(opts["Забрать груз / "..D.Config.Shop[1].name])
grab.fn(nil,grab.arg)
assert(sent=="Claim" and args.id==101)
