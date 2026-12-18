require "ISUI/ISToolTipInv"
require "DQ_NetClient"
require "NPCs/DQ_Professions"
local D=DQ
local chilled={}
D.handlers.Chilled=function(a) chilled[a.id]=a.expiry end
local render=ISToolTipInv.render
function ISToolTipInv:render()
    render(self)
    if ISContextMenu.instance and ISContextMenu.instance.visibleCheck then return end
    if not self.item or not self:getIsVisible() or not D.client.ready then return end
    local exp=chilled[tostring(self.item:getID())]
    if exp then self.item:getModData().dqExpireHour=exp end
    local value=D.price(self.item)
    if not value then return end
    local y=self.height
    if self:getY()+y+24>getCore():getScreenHeight() then y=-23 end
    self:drawRect(0,y,math.max(170,self.width),23,0.98,0.025,0.1,0.1)
    self:drawText("Квота   +"..value.." кр.",8,y+2,0.45,0.98,0.79,1,UIFont.Small)
end
