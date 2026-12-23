-- SPDX-License-Identifier: MIT
local _,private=...
-- One secure hit target for the hovered control. Independent coordinates keep
-- protection off BazUI's movable window and its recycled rows.
local hit
local function Forward(b,event,...)
    local owner=b.owner
    local fn=owner and owner:GetScript(event)
    if fn then fn(owner,...) end
end
local function Valid(b)
    local owner=b.owner
    if not owner or not owner:IsVisible() then return false end
    local x,y=owner:GetCenter()
    return x==b.x and y==b.y and owner:GetEffectiveScale()==b.scale and owner.actionKey==b.key
end
local function Create()
    local b=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
    b:Hide()
    b:RegisterForClicks("LeftButtonUp","RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetAttribute("useOnKeyDown",false)
    b:SetAttribute("_onstate-lock",[[if newstate=="locked" then self:Hide() end]])
    RegisterStateDriver(b,"lock","[combat] locked; free")
    b:SetScript("OnEnter",function(self) Forward(self,"OnEnter") end)
    b:SetScript("OnLeave",function(self)
        Forward(self,"OnLeave")
        if not InCombatLockdown() then self:Hide() end
    end)
    b:SetScript("OnUpdate",function(self)
        if not InCombatLockdown() and not Valid(self) then self:Hide() end
    end)
    b:SetScript("OnDragStart",function(self)
        if not InCombatLockdown() and Valid(self) then Forward(self,"OnDragStart") end
    end)
    b:SetScript("OnReceiveDrag",function(self)
        if not InCombatLockdown() and Valid(self) then Forward(self,"OnReceiveDrag") end
    end)
    b:SetScript("PreClick",function(self,button)
        if InCombatLockdown() then return end
        self:SetAttribute("type",nil)
        self.forward,self.afterClick=false,nil
        if not Valid(self) then return end
        local kind,value,afterClick=self.owner:ResolveClick(button)
        if kind and value then
            self.afterClick=afterClick
            self:SetAttribute(kind=="click" and "clickbutton" or kind,value)
            self:SetAttribute("type",kind)
        else
            self.forward=true
        end
    end)
    b:SetScript("PostClick",function(self,button)
        if not InCombatLockdown() then self:SetAttribute("type",nil) end
        local afterClick=self.afterClick
        self.afterClick=nil
        if InCombatLockdown() or not Valid(self) then return end
        if afterClick then afterClick()
        elseif self.forward then
            if self.owner.bazClickFallback then self.owner:bazClickFallback(button)
            else Forward(self,"OnClick",button) end
        end
    end)
    return b
end
function private.BindClick(owner,resolve,fallback)
    owner.bazClickFallback=fallback
    owner.ResolveClick=resolve
    owner:HookScript("OnEnter",function(self)
        if InCombatLockdown() or not self.actionKey or not RegisterStateDriver then return end
        if not hit then hit=Create() end
        if hit:IsShown() and hit.owner==self then return end
        local x,y=self:GetCenter()
        if not x then return end
        hit.owner,hit.key,hit.x,hit.y,hit.scale=self,self.actionKey,x,y,self:GetEffectiveScale()
        hit:SetScale(hit.scale/UIParent:GetEffectiveScale())
        hit:SetFrameStrata(self:GetFrameStrata())
        hit:SetFrameLevel(self:GetFrameLevel()+2)
        hit:SetSize(self:GetWidth(),self:GetHeight())
        hit:ClearAllPoints()
        hit:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x,y)
        hit:Show()
    end)
    owner:HookScript("OnHide",function(self)
        if hit and hit.owner==self and not InCombatLockdown() then hit:Hide() end
    end)
end
