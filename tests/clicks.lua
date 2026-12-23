local private=...
local real,driver=CreateFrame,RegisterStateDriver
local owner=real("Button",nil,UIParent)
owner.actionKey=123
owner.GetFrameStrata=function() return "HIGH" end
local hit,forward
function CreateFrame(...)
    hit=real(...)
    hit.attrs={}
    hit.SetAttribute=function(self,k,v) self.attrs[k]=v end
    return hit
end
function RegisterStateDriver(b,state,condition) assert(b==hit and state=="lock" and condition:find("combat")) end
owner:SetScript("OnClick",function() forward=true end)
private.BindClick(owner,function(b,mouse) if mouse=="LeftButton" then return "spell",b.actionKey end end)
owner.scripts.OnEnter(owner)
hit.scripts.OnEnter(hit)
hit.scripts.PreClick(hit,"LeftButton")
assert(hit.attrs.type=="spell" and hit.attrs.spell==123)
hit.scripts.PreClick(hit,"RightButton")
hit.scripts.PostClick(hit,"RightButton")
assert(not hit.attrs.type and forward)
owner.actionKey=321
hit.scripts.PreClick(hit,"LeftButton")
assert(not hit.attrs.type)
hit.scripts.OnUpdate(hit)
assert(not hit:IsShown())
CreateFrame=real
local w=BazUI.Window
local oldButton,oldToggle=CharacterMicroButton,ToggleCharacter
CharacterMicroButton=real("Button",nil,UIParent)
CharacterMicroButton.IsEnabled=function() return true end
ToggleCharacter=function() error("Character must open through a secure button") end
local modes={equipment="PaperDollFrame",skills="SkillsFrame",reputation="ReputationFrame",
    pvp="PVPRankFrame",statistics="StatisticsFrame",currency="TokenFrame"}
CharacterFrame.ModeTabs={Tabs={}}
for _,name in pairs(modes) do table.insert(CharacterFrame.ModeTabs.Tabs,{frameName=name}) end
function CharacterFrame:OnModeTabClicked(tab)
    assert(self:IsShown())
    self.activeSubframe=tab.frameName
end
local arrow=w.original
local function checkEye(button)
    local close=w.frame.bazClose
    assert(button:GetWidth()==close:GetWidth() and button:GetHeight()==close:GetHeight())
    local function check(texture,file,width,x,y)
        assert(texture:GetTexture()==file)
        local l,r,t,b=texture:GetTexCoord()
        assert(l*width==x+4 and r*width==x+121 and t*512==y+8 and b*512==y+127)
    end
    check(button:GetNormalTexture(),8064267,512,261,131)
    check(button:GetPushedTexture(),8064267,512,261,261)
    check(button:GetDisabledTexture(),8064267,512,131,261)
    check(button:GetHighlightTexture(),5933889,1024,391,131)
end
checkEye(arrow)
local attrs={}
local nativeAttrs={}
local create=CreateFrame
function CreateFrame(...)
    local frame=create(...)
    if frame.template=="SecureActionButtonTemplate,SecureHandlerStateTemplate" then
        function frame:SetAttribute(k,v) nativeAttrs[k]=v end
    end
    return frame
end
RegisterStateDriver=function(b) assert(b==w.characterArrow) end
function arrow:SetAttribute(k,v) attrs[k]=v end
local function handoff(target,frame)
    w.frame.scripts.OnUpdate(w.frame,1/60)
    local button=arrow
    if w.activeTab=="character" then
        button=w.characterArrow
        assert(not arrow:IsShown() and button:IsVisible() and button.template:match("^SecureActionButtonTemplate"))
        assert(button.canClick)
        checkEye(button)
        local _,parent,anchor,x,y=button:GetPoint()
        local close=w.frame.bazClose
        local cx,cy=close:GetCenter()
        assert(parent==UIParent and anchor=="BOTTOMLEFT" and y==cy)
        assert(x+button:GetWidth()/2==cx-close:GetWidth()/2)
        assert(not button.scripts.PreClick)
        button.scripts.OnMouseDown(button,"LeftButton")
        assert(w.frame:IsShown() and nativeAttrs.clickbutton==CharacterMicroButton)
        assert(nativeAttrs.type==(target and "click" or nil))
        if frame then frame:Show() end
        button.scripts.PostClick(button,"LeftButton")
        assert(w.frame:IsShown()==(not CharacterFrame:IsShown()))
        if CharacterFrame:IsShown() then assert(not button:IsShown()) end
        return
    else assert(arrow:IsVisible() and not w.characterArrow:IsShown()) end
    button.scripts.PreClick(button,"LeftButton")
    assert(not w.frame:IsShown())
    if target then
        assert(attrs.type=="click" and attrs.clickbutton==target)
        if frame then frame:Show() end
    else assert(not attrs.type) end
    button.scripts.PostClick(button,"LeftButton")
    assert(not w.characterArrow:IsShown())
    assert(not attrs.type and not attrs.clickbutton)
end
for id,name in pairs(modes) do
    BazUI:OpenTab("character")
    assert(not CharacterFrame:IsShown())
    w.pages.character:SetSideTabSelected(id)
    CharacterFrame.activeSubframe="PaperDollFrame"
    handoff(CharacterMicroButton,CharacterFrame)
    assert(not w.frame:IsShown() and CharacterFrame.activeSubframe==name,id)
end
BazUI:OpenTab("character")
handoff(CharacterMicroButton)
TestAdvance(.05)
assert(w.frame:IsShown() and not CharacterFrame:IsShown())
CharacterFrame:Show()
handoff(nil)
assert(CharacterFrame:IsShown())
BazUI:OpenTab("character")
assert(not CharacterFrame:IsShown())
CharacterMicroButton,ToggleCharacter=oldButton,oldToggle
CreateFrame=create
local oldBook,oldFrame=SpellbookMicroButton,PlayerSpellsFrame
local oldGuild,oldCommunities=GuildMicroButton,CommunitiesFrame
SpellbookMicroButton=real("Button",nil,UIParent)
SpellbookMicroButton.IsEnabled=function() return true end
PlayerSpellsFrame=real("Frame",nil,UIParent)
PlayerSpellsFrame.SpellBookFrame=real("Frame",nil,PlayerSpellsFrame)
PlayerSpellsFrame:Hide()
GuildMicroButton=real("Button",nil,UIParent)
GuildMicroButton.IsEnabled=function() return true end
CommunitiesFrame=real("Frame",nil,UIParent)
CommunitiesFrame:Hide()
for _,case in ipairs({{"spellbook",SpellbookMicroButton,PlayerSpellsFrame},{"guild",GuildMicroButton,CommunitiesFrame}}) do
    local id,target,frame=unpack(case)
    BazUI:OpenTab(id)
    TestCombat=true
    arrow.scripts.PreClick(arrow,"LeftButton")
    arrow.scripts.PostClick(arrow,"LeftButton")
    assert(w.frame:IsShown() and not attrs.type)
    TestCombat=false
    handoff(target)
    TestAdvance(.05)
    assert(w.frame:IsShown() and not frame:IsShown())
    handoff(target,frame)
    assert(frame:IsShown() and not w.frame:IsShown())
    BazUI:OpenTab("character")
    assert(w.frame:IsShown() and not frame:IsShown())
end
w:Hide()
GuildMicroButton,CommunitiesFrame=oldGuild,oldCommunities
SpellbookMicroButton,PlayerSpellsFrame=oldBook,oldFrame
print("Original panel eye passed: button states, six Character modes, Spellbook, Guild, reverse handoff, combat and declined clicks")
RegisterStateDriver=driver
print("Secure click setup, fallback and recycled button checks passed")
