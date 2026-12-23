local host,w=BazUI,BazUI.Window
local level,renown,loads=20,0,0
local originalLevel=UnitLevel
function UnitLevel() return level end
Constants=Constants or {}
Constants.LegacyConsts={LEGACY_REWARD_TRACK_FACTION_ID=654}
C_MajorFactions={GetCurrentRenownLevel=function(id) assert(id==654); return renown end}
local function update(event)
    TestFire(event)
    TestAdvance(.25)
end
function LegacySystemFrame_LoadUI()
    loads=loads+1
    local f=CreateFrame("Frame",nil,UIParent)
    f:Hide()
    f:SetSize(920,575)
    f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",35,-16)
    f:SetScale(.9)
    f:SetToplevel(true)
    f:EnableMouse(true)
    for _,name in ipairs({"NineSlice","Bg","TopTileStreaks","PortraitContainer","TitleContainer","CloseButton"}) do
        f[name]=CreateFrame("Frame",nil,f)
    end
    f.TabIndicators=CreateFrame("Frame",nil,f)
    f.TabIndicators:Hide()
    f.Pages,f.Tabs={},{}
    for i=1,3 do
        f.Pages[i]=CreateFrame("Frame",nil,f)
        f.Tabs[i]=CreateFrame("Frame",nil,f)
    end
    function f:SelectPage(id)
        self.currentPage=id
        for i,p in ipairs(self.Pages) do p:SetShown(i==id) end
    end
    EventRegistry={TriggerEvent=function(_,event,id)
        assert(event=="Legacy.SelectPage")
        f:SelectPage(id)
    end}
    LegacySystemFrame=f
    return true
end
local function click(id)
    local tab=w.sideStrip.buttons["legacy:"..id]
    tab.scripts.OnMouseUp(tab,"LeftButton",true)
end
local shortcut
function GetBindingKey(action) if action=="TOGGLELEGACYSYSTEM" then return "Y" end end
function SetOverrideBindingClick(_,_,key,name) assert(key=="Y"); shortcut=_G[name] end
LegacyMicroButton=CreateFrame("Button",nil,UIParent)
function LegacyMicroButton:IsEnabled() return false end
host:Set("panelKeys",true)
host:Set("panelMenu",true)
local hit=LegacyMicroButton:GetChildren()
hit.scripts.OnClick()
local p=w.pages.legacy
assert(w.activeTab=="legacy" and p.preview:IsVisible() and loads==0)
assert(p.preview.progress.value:GetText()=="Level 20 / 25")
assert(p.preview.hint:GetText()=="5 levels remaining")
click("challenges")
assert(p.index==2 and p.preview.title:GetText()=="Challenges" and loads==0)
level=25
update("PLAYER_LEVEL_UP")
assert(p.preview:IsVisible() and not p.preview.progress:IsShown() and loads==0)
TestCombat=true
renown=1
update("MAJOR_FACTION_RENOWN_LEVEL_CHANGED")
assert(loads==0 and p.preview:IsVisible())
TestCombat=false
p:SetSize(1208,630)
update("PLAYER_REGEN_ENABLED")
local f=LegacySystemFrame
assert(loads==1 and f:IsVisible() and f:GetParent()==p and not p.preview:IsShown())
assert(f:GetScale()==630/575 and f.currentPage==2 and f.Pages[2]:IsVisible())
assert(not f.Tabs[1]:IsShown() and not f.TitleContainer:IsShown())
click("tree")
assert(f.currentPage==3 and p.index==3 and f.Pages[3]:IsVisible())
f:SelectPage(1)
assert(p.selectedSideTab=="legacy:track")
w:SelectTab("quests")
assert(f:GetParent()==UIParent and not f:IsShown() and f:GetScale()==.9)
assert(f.TitleContainer:IsShown() and f.Tabs[1]:IsShown() and not f.TabIndicators:IsShown())
assert(f:IsMouseEnabled() and f:IsToplevel())
local _,parent,_,x,y=f:GetPoint(1)
assert(parent==UIParent and x==35 and y==-16)
shortcut.scripts.OnClick()
assert(f:IsVisible() and loads==1)
shortcut.scripts.OnClick()
assert(not w.frame:IsShown())
-- Test widgets do not deliver ancestor visibility changes to children.
p.scripts.OnHide(p)
assert(f:GetParent()==UIParent)
UnitLevel=originalLevel
print("Legacy passed: locked preview, renown gate, combat delay, native navigation, shortcuts and restoration")
