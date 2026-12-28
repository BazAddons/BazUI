local widget = getmetatable(UIParent)
local createFrame=CreateFrame
function CreateFrame(kind,name,parent,template,...)
    local frame=createFrame(kind,name,parent,template,...)
    if template=="UIPanelCloseButtonDefaultAnchors" then frame:SetSize(28,28) end
    return frame
end
function widget:SetNormalTexture(asset)
    self.NormalTexture=self:CreateTexture(nil,"ARTWORK")
    self.NormalTexture:SetTexture(asset)
end
function widget:SetDisabledTexture(asset)
    self.disabledTexture=self:CreateTexture(nil,"ARTWORK")
    self.disabledTexture:SetTexture(asset)
end
function widget:GetDisabledTexture() return self.disabledTexture end
function widget:SetRotation(angle) self.rotation=angle end
function widget:SetGradient(...) self.gradient={...} end
C_TradeSkillUI = {}
C_QuestLog = {GetNumQuestLogEntries=function() return 0 end}
function UnitFactionGroup() return "Alliance" end
function widget:SetScrollChild(child) self.scrollChild=child end
function widget:GetScrollChild() return self.scrollChild end
ScrollUtil = {InitScrollFrameWithScrollBar=function() end}
function widget:SetChecked(value) self.checked = value end
function widget:SetDefaultText(text) self.default=text end
function widget:GenerateMenu() self.generated=true end
function widget:SetupMenu(fn) self.menu=fn end
function SetPortraitTexture(texture,unit) texture.portrait = unit end
CharacterFrame = CreateFrame("Frame",nil,UIParent)
CharacterFrame:Hide()
PaperDollFrame = CreateFrame("Frame",nil,CharacterFrame)
GearManagerPopupFrame = CreateFrame("Frame",nil,PaperDollFrame)
GearManagerPopupFrame:Hide()
local panes = {}
PAPERDOLL_SIDEBARS = {{}}
for i=2,3 do
    panes[i] = CreateFrame("Frame",nil,PaperDollFrame)
    panes[i]:SetPoint("TOPLEFT",PaperDollFrame,"TOPLEFT",5,-10)
    panes[i]:Hide()
    PAPERDOLL_SIDEBARS[i] = {atlas="test",IsActive=function() return i == 2 or TestTitles end}
end
function GetPaperDollSideBarFrame(id) return panes[id] end
function UnitClass() return "Mage","MAGE" end
function UnitRace() return "Human" end
function UnitLevel() return 20 end
function UnitXP() return 150 end
function UnitXPMax() return 500 end
function GetGuildInfo() return "Test" end
function GetXPExhaustion() return 100 end
function widget:SetUnit(unit) self.unit = unit end
function CreateVector3D(x,y,z) return {x=x,y=y,z=z} end
function widget:SetLight(enabled,light) self.light = enabled and light end
function widget:SetDesaturation(value) self.desaturation = value end
function widget:SetPortraitZoom(zoom) self.zoom = zoom end
function widget:SetCamDistanceScale(scale) self.distance = scale end
function widget:SetVertexOffset(index,x,y)
    self.vertices=self.vertices or {}
    self.vertices[index]={x,y}
end
function widget:SetFacing(facing) self.facing = facing end
function GetInventoryItemQuality(_,id) return TestEquipped[id] and TestEquipped[id].quality end
function GetAverageItemLevel() return 25,22 end
ITEM_QUALITY_COLORS = {[1]={r=1,g=1,b=1},[2]={r=0,g=1,b=0},[3]={r=0,g=.44,b=1}}
function GetInventoryItemDurability(id)
    if TestEquipped[id] then return 12,20 end
end
C_PaperDollInfo = { GetInventorySlotInfo = function(name) return name, 123 end }
function C_Item.GetDetailedItemLevelInfo() return 22 end
MAX_SPELL_SCHOOLS=7
function UnitHealthMax() return 100 end
function GetSpellBonusDamage() return 18 end
Enum.Damageclass={Arcane=6,Fire=2,Frost=4,Nature=3,Shadow=5}
function UnitResistance() return 0,0,10,0 end
function PaperDollFrame_FormatBonusValue(text) return text end
function PaperDollFrame_SetResistanceTooltips(row) row.tooltip="Resistance" end
function BreakUpLargeNumbers(n) return tostring(n) end
PAPERDOLL_STATCATEGORIES={
    {unit="player",categoryName="Modifiers",stats={{stat="SPELLPOWER",hideAt=0},{stat="BLOCK",hideAt=0}}},
    {unit="pet",stats={{stat="PET"}}}
}
PAPERDOLL_STATINFO={SPELLPOWER={updateFunc=function(frame)
    assert(frame:GetParent():GetParent().probe==frame and not frame:IsVisible())
    return 18
end},BLOCK={updateFunc=function() return 0 end}}
ScrollBoxConstants={RetainScrollPosition=true}
function CreateDataProvider(rows) return rows end
CharacterStatsPaneScrollBoxMixin = {
    OnLoad = function(self)
        self.updates = 0
        self.ScrollBox = CreateFrame("Frame",nil,self)
        self.ScrollBox.SetDataProvider=function(_,rows)
            assert(#rows==8 and rows[2].name=="SPELLPOWER" and rows[8].tooltip=="Resistance")
            self.updates=self.updates+1
        end
        self.ScrollBar = CreateFrame("Frame",nil,self)
    end,
    UpdateStats = function() error("Native stats pool used") end,
}
function Mixin(target, ...)
    for _, mixin in ipairs({...}) do
        for key, value in pairs(mixin) do target[key] = value end
    end
    return target
end
function widget:SetFrameStrata(value) self.strata = value end
function widget:GetFrameStrata() return self.strata or "MEDIUM" end
function widget:SetToplevel(value) self.toplevel = value end
GameFontHighlight=CreateFont("GameFontHighlight")
function widget:SetFontObject(font) self.fontObject = font end
function widget:SetJustifyH(v) self.justifyH=v end
function widget:SetTextInsets(...) self.insets={...} end
function widget:GetChildren()
    local children = {}
    for _, frame in ipairs(TestFrames) do
        if frame:GetParent() == self then children[#children + 1] = frame end
    end
    return unpack(children)
end
function widget:SetResizeBounds(...) self.resizeBounds = {...} end
function widget:GetResizeBounds() return unpack(self.resizeBounds or {}) end
function widget:SetMovable(value) self.movable = value end
function widget:SetResizable(value) self.resizable = value end
function widget:StartMoving() assert(self.movable); self.moving = true end
function widget:StopMovingOrSizing() self.moving = false end

local function Category(name)
    local category = { name = name, children = {} }
    function category:SetShouldSortAlphabetically() end
    function category:GetSubcategories() return self.children end
    function category:GetName() return self.name end
    function category:GetID() return self.name end
    function category:SetName(value) self.name = value end
    return category
end
function Settings.RegisterCanvasLayoutCategory(_, name) return Category(name) end
function Settings.RegisterCanvasLayoutSubcategory(parent, _, name)
    local category = Category(name)
    parent.children[#parent.children + 1] = category
    return category
end

function widget:SetHorizTile(value) self.horizTile = value end
function widget:SetVertTile(value) self.vertTile = value end
Enum.Profession={Blacksmithing=1,Cooking=2}
local getAtlasInfo = C_Texture.GetAtlasInfo
function C_Texture.GetAtlasInfo(name)
    if name=="QuestItemBorder" then
        return {file=12347,width=102,height=30,leftTexCoord=.2,rightTexCoord=.8,topTexCoord=.3,bottomTexCoord=.5}
    end
    if name == "UI-HUD-ActionBar-IconFrame" then return {} end
    if name == "UI-Character-Info-Title" then
        return {file=12346,leftTexCoord=.1,rightTexCoord=.9,topTexCoord=.2,bottomTexCoord=.8,width=197,height=32}
    end
    if name == "Talents-inner-frame-c60" then
        return { file = 12345, leftTexCoord = .1, rightTexCoord = .9,
            topTexCoord = .2, bottomTexCoord = .8, width = 170, height = 170 }
    end
    return getAtlasInfo(name)
end

function widget:IsToplevel() return self.toplevel or false end
function widget:IsMouseEnabled() return self.canClick or false end
function widget:IsProtected() return false end
local hookGlobal = hooksecurefunc
function hooksecurefunc(object, method, callback)
    if type(object) ~= "table" then return hookGlobal(object, method) end
    local original = object[method]
    object[method] = function(...)
        local args = {...}
        local results = {original(...)}
        callback(unpack(args))
        return unpack(results)
    end
end

PlayerSpellsUtil = { FrameTabs = { ClassTalents = 2 } }
function HideUIPanel(frame) frame:Hide() end
function PlayerSpellsFrame_LoadUI()
    local f = CreateFrame("Frame", "PlayerSpellsFrame", UIParent)
    f:SetSize(1218,708)
    f:SetPoint("CENTER", UIParent, "CENTER")
    f:Hide()
    f.talentTabID = 2
    for _, key in ipairs({"NineSlice","Bg","TopTileStreaks","PortraitContainer","TitleContainer","CloseButton","MaximizeMinimizeButton","TabSystem"}) do
        f[key] = CreateFrame("Frame",nil,f)
    end
    function f:ClearInspectUnit() self.inspecting = false end
    function f:IsInspecting() return self.inspecting end
    function f:SetTab(id) self.tab = id end
    function f:TrySetTab(id) self:SetTab(id); return true end
    local talents = CreateFrame("Frame",nil,f)
    f.TalentsFrame = talents
    talents.SearchBox = CreateFrame("EditBox",nil,talents)
    talents.SearchBox:SetWidth(184)
    talents.Background = talents:CreateTexture()
    talents.ClassBackground = talents:CreateTexture()
    talents.ClassBackground:SetPoint("TOPLEFT", talents.Background, "TOPLEFT", 0, -70)
    talents.ClassBackground:SetPoint("BOTTOMRIGHT", talents.Background, "BOTTOMRIGHT", 0, 36)
    talents.BackgroundBorder = talents:CreateTexture()
    talents.SearchBox:SetPoint("BOTTOMRIGHT",talents.BackgroundBorder,"TOPRIGHT",-32,4)
    talents.ButtonsParent = CreateFrame("Frame",nil,talents)
    talents.ButtonsParent:SetFrameLevel(1000)
    talents.TabSystem = CreateFrame("Frame",nil,talents)
    talents.primarySpecTabID, talents.secondarySpecTabID = 1, 2
    talents.tab = 1
    function talents:GetTab() return self.tab end
    function talents:SetTab(id) self.tab = id end
    function talents:UpdateTabs() end
    function talents.TabSystem:IsTabEnabled(id) return id == 1 or talents.secondaryUnlocked end
    function talents.TabSystem:SetTab(id) talents:SetTab(id) end
    return true
end

function widget:SetHitRectInsets(...) self.hitRectInsets = {...} end
function widget:GetHitRectInsets() return unpack(self.hitRectInsets or {0,0,0,0}) end
