-- The former BazUI database is unrelated to the fresh workspace.
BazUIDB = { legacy = true }
local host = BazUI
local buildCount = 0
host:RegisterTab({id = "extension", name = "Extension", order = 5, build = function(page)
    buildCount = buildCount + 1
    page.example = true
end})
TestFire("ADDON_LOADED", "BazUI")
TestFire("PLAYER_LOGIN")
assert(BazUIDB.legacy and not BazUIWindow)
assert(#host:GetTabs() == 12 and host:GetTabs()[1].id == "extension")
assert(host:OpenTab("extension"))
local window, f = host.Window, BazUIWindow
assert(f:IsShown() and f.bazClose and f.bazIcon and not f.grip and not f.resizable)
assert(not f.dimensions and f:GetWidth() == 1218 and f:GetHeight() == 708)
assert(f.NineSlice.layoutName == "HeldBagLayout" and f.TitleText:GetText() == "Extension")
local background, shadow, divider
for _, texture in ipairs(f.content.textures) do
    if texture.texture == "Interface\\FrameGeneral\\UI-Background-Rock" then background = texture end
    if texture.atlas == "_UI-Frame-TopTileStreaks" then shadow = texture end
end
for _, child in ipairs({f.content:GetChildren()}) do
    if child.textures and child.textures[1].texture == 12345 then divider = child end
end
assert(background and background.horizTile and background.vertTile and shadow and shadow.horizTile)
assert(divider and divider:GetHeight() == 14 and #divider.textures == 3)
local left, right, middle = unpack(divider.textures)
assert(left:GetWidth() == 32 and right:GetWidth() == 32)
assert(left.coords[1] == .1 and right.coords[2] == .9)
assert(left.coords[2] == middle.coords[1] and middle.coords[2] == right.coords[1])
assert(math.abs(left.coords[2] - (.1 + .8 * 32 / 170)) < .000001)
assert(math.abs(left.coords[4] - (.2 + .6 * 14 / 170)) < .000001)
assert(left.coords[3] == .2)
assert(window.activeTab == "extension" and window.pages.extension.example and buildCount == 1)
assert(not window.pages.character and BazUIWindowDB.selectedTab == "extension")
assert(not host:OpenTab("missing"))
local id = window.tabIDs.spellbook
window.strip:GetTab(id).scripts.OnClick(window.strip:GetTab(id), "LeftButton")
assert(window.activeTab == "spellbook" and not window.pages.extension:IsShown())
assert(f.TitleText:GetText() == "Spellbook")
assert(window.pages.spellbook:IsShown())
assert(host:OpenTab("extension") and buildCount == 1 and window.pages.extension:IsShown())
-- Registration can occur after the window has already been built.
host:RegisterTab({id = "new", name = "New tab", order = 1001})
assert(window.tabIDs.new and window.activeTab == "extension")
assert(#window.strip.tabs == 13 and window.strip.selectedTabID == window.tabIDs.extension)
assert(not pcall(host.RegisterTab, host, {id = "new", name = "Duplicate"}))
local initialWidth = window.strip.wrapWidth
host:Set("window", { width = 650, height = 500, x = 0, y = 0 })
window:RestorePosition()
assert(f:GetWidth() == 1218 and f:GetHeight() == 708)
UIParent:SetSize(900, 600)
TestFire("DISPLAY_SIZE_CHANGED")
assert(f:GetScale() < 1 and f:GetWidth() == 1218 and f:GetHeight() == 708)
assert(window.strip.wrapWidth == initialWidth and window.tabArea:GetHeight() > window.strip:GetHeight())
UIParent:SetSize(1920, 1080)
TestFire("UI_SCALE_CHANGED")
assert(f:GetScale() == 1)
assert(left:GetWidth() == 32 and right:GetWidth() == 32)
for index = 1, 20 do
    host:RegisterTab({id = "future" .. index, name = "Future tab " .. index})
end
assert(window.strip:GetHeight() > 30 and #window.strip.tabs == 33)
SlashCmdList.BAZUI("hide")
assert(not f:IsShown())
SlashCmdList.BAZUI("")
assert(f:IsShown() and window.activeTab == "extension")
assert(f.TitleText:GetText() == "Extension")
SlashCmdList.BAZUI("tab character")
assert(window.activeTab == "character" and window.pages.character:IsShown())
assert(f.TitleText:GetText() == "Character")
local sheet = window.pages.character
local xp = sheet.stage.xp
assert(xp.border.chamfer == 2 and xp.border:Draw() == 2 and xp:GetHeight() == 30)
local track = xp:GetWidth() - 4
assert(xp.earned:GetWidth() == track*.3 and xp.rested:GetWidth() == track*.2)
local originalXP, originalCap = UnitXP, UnitXPMax
UnitXP = function() return 490 end
xp:Refresh()
assert(math.abs(xp.earned:GetWidth()+xp.rested:GetWidth()-track) < .001)
UnitXP = function() return 0 end
xp:Refresh()
assert(not xp.earned:IsShown() and xp.rested:IsShown())
UnitXPMax = function() return 0 end
xp:Refresh()
assert(not xp:IsShown())
UnitXP, UnitXPMax = originalXP, originalCap
xp:Refresh()
assert(xp:IsShown())
assert(#sheet.gear.slots == 19 and sheet.stats.updates == 1)
do
    TestCombat=true
    sheet.stats:UpdateStats()
    TestCombat=false
    local old=issecretvalue
    issecretvalue=function(n) return n==18 end
    sheet.stats:UpdateStats()
    issecretvalue=old
    assert(sheet.stats.updates==1)
    local bar={}
    local oldPrint=BazUI.Print
    local output
    BazUI.Print=function(_,text) output=text end
    PlayerFrame_GetHealthBar=function() return bar end
    PlayerFrame_GetManaBar=function() return nil end
    issecurevariable=function(object,key) return not (object==bar and key=="lockShow"),"TestAddon" end
    BazUI:Command("charcheck")
    assert(output=="Health.lockShow (TestAddon)")
    BazUI.Print=oldPrint
    issecurevariable,PlayerFrame_GetHealthBar,PlayerFrame_GetManaBar=nil,nil,nil
end
for i=1,2 do
    local _,parent,_,gap=sheet.stats.ScrollBar:GetPoint(i)
    assert(parent==sheet.stats.ScrollBox and gap==7)
end
assert(sheet.stage:GetWidth() == sheet.stage:GetHeight() and sheet.stage.art.texture:match("MageSanctuary"))
local model = sheet.stage.model
local stage = sheet.stage
local first, second = unpack(stage.mist)
local near, nextNear = unpack(stage.frontMist)
assert(near:GetHeight()==165 and nextNear:GetHeight()==first:GetHeight())
local overlay = near:GetParent()
assert(overlay:GetFrameLevel() > model:GetFrameLevel() and overlay.canClick == false)
assert(overlay:IsShown() and math.abs(near.alpha + nextNear.alpha - .4) < .0001)
assert(select(5,near:GetPoint(1))==78 and select(5,nextNear:GetPoint(1))==78)
local start = stage.frontMist.phase
assert(first.blend == "ADD" and first.coords[3] > .875 and second.coords[1] > .125)
stage.scripts.OnUpdate(stage,11.9)
assert(math.abs(stage.frontMist.phase - (start + 11.9*64/15)%64) < .0001)
assert(math.abs(near.alpha + nextNear.alpha - .4) < .0001)
host:Set("foregroundMist",false)
assert(not overlay:IsShown() and first:IsShown() and stage.scripts.OnUpdate)
local stopped = stage.frontMist.phase
assert(first.coords[1] > .875 and second.coords[3] > .875)
assert(math.abs(first.alpha + second.alpha - .15) < .0001)
stage.scripts.OnUpdate(stage,.11)
assert(stage.frontMist.phase == stopped)
host:Set("foregroundMist",true)
assert(overlay:IsShown())
assert(first.coords[1] < .001 and first.coords[3] > .875)
host:Set("animatedMist",false)
assert(not overlay:IsShown())
assert(not stage.scripts.OnUpdate and not first:IsShown() and not second:IsShown())
for _, name in ipairs({"Warrior","Paladin","Rogue","Priest","Hunter","Shaman","Warlock","Druid","TaurenDruid"}) do
    host:Set("characterScene",name == "TaurenDruid" and "TAUREN_DRUID" or name:upper())
    assert(stage.art.texture:find(name..".tga",1,true) and not stage.scripts.OnUpdate)
end
host:Set("characterScene","auto")
do
    local originalRace,originalFaction=UnitRace,UnitFactionGroup
    local guid=UnitGUID
    UnitGUID=function() return "test-player" end
    local picker
    for _,option in ipairs(host.settingsSpec.entries) do
        if option.key=="characterStandard" then picker=option end
    end
    local left,right=unpack(stage.standards)
    for i,race in ipairs({"Human","Dwarf","NightElf","Gnome","Skyborne","Orc","Scourge","Tauren","Troll","Skyborne"}) do
        UnitRace=function() return race,race end
        UnitFactionGroup=function() return i<=5 and "Alliance" or "Horde" end
        picker.set(nil,"none")
        assert(not left:IsShown() and not right:IsShown())
        picker.set(nil,"auto")
        for _,scene in ipairs({"MAGE","WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","WARLOCK","DRUID","TAUREN_DRUID"}) do
            host:Set("characterScene",scene)
            assert(left:IsShown() and right:IsShown() and left.texture:match(i==1 and "Kingdoms.tga" or "Standards.tga"))
            assert(left.coords[1]==((i-1)*200+.5)/2048 and right.texture:match("Factions.tga"))
            assert(right.coords[1]==(i<=5 and .5 or 256.5)/512)
            assert(right:GetHeight()==left:GetHeight())
            assert(left.vertices[1][2]>0 and left.vertices[3][2]<0)
            assert(right.vertices[1][2]<0 and right.vertices[3][2]>0)
            assert(left.vertices[2][2]<0 and right.vertices[4][2]<0)
            assert(select(4,left:GetPoint())+select(4,right:GetPoint())==stage:GetWidth())
        end
    end
    assert(not picker.values().human and picker.values().orc)
    picker.set(nil,"human")
    assert(picker.get()=="auto")
    picker.set(nil,"windshaper")
    assert(right.coords[1]==256.5/512)
    UnitRace=function() return "Gnome","Gnome" end
    UnitFactionGroup=originalFaction
    assert(picker.get()=="auto" and not picker.values().windshaper)
    for i,key in ipairs({"human","lordaeron","gilneas","kultiras","stromgarde","dalaran","alterac"}) do
        picker.set(nil,key)
        assert(left.texture:match("Kingdoms.tga") and left.coords[1]==((i-1)*200+.5)/2048)
        assert(right.coords[1]==.5/512)
    end
    UnitGUID=function() return "second-player" end
    assert(picker.get()=="auto")
    UnitRace,UnitGUID=originalRace,guid
    host:Set("characterScene","auto")
    local cursor=GetCursorPosition
    local handle=stage.bannerHandles[1]
    host:Command("banners")
    assert(handle:IsShown())
    GetCursorPosition=function() return 100,100 end
    handle.scripts.OnMouseDown(handle,"LeftButton")
    GetCursorPosition=function() return 110,120 end
    handle.scripts.OnMouseUp(handle,"LeftButton")
    assert(BazUIWindowDB.bannerPositions.MageSanctuary[1].x==84)
    assert(select(5,left:GetPoint())==-50 and select(5,right:GetPoint())==-70)
    host:Command("banners next")
    assert(host:Get("characterScene")=="auto")
    assert(stage.bannerScene=="Warrior" and select(4,left:GetPoint())==76)
    host:Command("banners prev")
    assert(select(4,left:GetPoint())==84)
    host:Command("banners reset")
    assert(select(4,left:GetPoint())==74)
    host:Command("banners")
    assert(not handle:IsShown())
    GetCursorPosition=cursor
    host:Set("characterScene","auto")
end
host:Set("animatedMist",true)
assert(stage.art.texture:match("MageSanctuary") and stage.scripts.OnUpdate and first:IsShown())
assert(select(2,sheet:GetPoint(1)) == divider and select(5,sheet:GetPoint(1)) == -4)
assert(select(2,sheet:GetPoint(2)) == f and select(5,sheet:GetPoint(2)) == 4)
for line,pane in pairs({[sheet.leftDivider]=sheet.gear,[sheet.rightDivider]=sheet.sidebar}) do
    assert(select(2,line:GetPoint(1)) == pane and select(2,line:GetPoint(2)) == pane)
    assert(select(5,line:GetPoint(1)) == 0 and select(5,line:GetPoint(2)) == 0)
end
for index, button in ipairs(sheet.gear.slots) do
    assert(button.icon.mask and not button.icon.frame:IsShown() and not button.icon.slot:IsShown())
    assert(not button.qualityBorder:IsShown())
    local bottom = -select(5,button:GetPoint()) + button:GetHeight()
    assert(bottom <= (index <= 16 and 448 or 541))
end
assert(model.distance > 1 and select(5,model:GetPoint(1)) == -58)
assert(select(5,model:GetPoint(2)) == 48)
do
    local original=UnitRace
    UnitRace=function() return "Dwarf","Dwarf" end
    stage:UpdateModel()
    assert(select(4,model:GetPoint(1))==8 and select(5,model:GetPoint(1))==-37)
    assert(select(4,model:GetPoint(2))==-12 and select(5,model:GetPoint(2))==69)
    UnitRace=function() return "Gnome","Gnome" end
    stage:UpdateModel()
    local _,_,_,left,top=model:GetPoint(1)
    local _,_,_,right,bottom=model:GetPoint(2)
    assert(bottom==48 and math.abs(stage:GetHeight()+top-bottom-435*.92)<.001)
    assert(math.abs(stage:GetWidth()+right-left-521*.92)<.001)
    UnitRace=original
    stage:UpdateModel()
    assert(select(5,model:GetPoint(1))==-58 and select(5,model:GetPoint(2))==48)
end
assert(select(3,sheet.stage.nameLabel:GetPoint()) == "BOTTOM")
assert(sheet.stage.identityLabel:GetText():find("Human Mage") and sheet.stage.identityLabel:GetText():find("<Test>"))
assert(select(5,xp:GetPoint()) == -55)
assert(model.unit == "player")
assert(model.light.ambientColor.b > model.light.ambientColor.r and model.desaturation == .15)
model.light = nil
sheet.stage:UpdateModel()
assert(model.facing == math.rad(15))
assert(model.light and model.light.diffuseIntensity == .56)
assert(model.wheel == false and not model.scripts.OnMouseWheel)
local oldCursor, oldButton = GetCursorPosition, IsMouseButtonDown
local cursor = 50
GetCursorPosition = function() return cursor, 0 end
IsMouseButtonDown = function(button) return button == "LeftButton" end
model.scripts.OnMouseDown(model, "LeftButton")
cursor = 100
model.scripts.OnUpdate(model)
model.scripts.OnMouseUp(model, "LeftButton")
GetCursorPosition, IsMouseButtonDown = oldCursor, oldButton
local rotated = model.facing
assert(rotated > math.rad(15) and not model.scripts.OnUpdate)
model.scripts.OnMouseDown(model, "RightButton")
assert(model.zoom == 0 and model.facing == rotated)
TestEquipped.HeadSlot = {texture=222, quality=2, link="|Hitem:123:45|h[Mage Crown]|h"}
TestFire("PLAYER_EQUIPMENT_CHANGED",1)
TestFire("UPDATE_INVENTORY_DURABILITY")
sheet.scripts.OnUpdate()
assert(model.zoom == 0 and model.distance == 1.09 and model.facing == rotated)
assert(sheet.gear.summary:GetText():find("60%%") and sheet.stats.updates == 2)
assert(sheet.gear.summary:GetText():find("22"))
local condition = sheet.gear.slots[1].condition
assert(condition:IsShown() and condition.left == 12 and condition.total == 20)
assert(select(4,condition:GetPoint()) == 0)
TestEquipped.ChestSlot = TestEquipped.HeadSlot
sheet.gear:Refresh()
assert(select(4,condition:GetPoint()) == -20 and select(4,sheet.gear.slots[5].condition:GetPoint()) == 20)
TestEquipped.ChestSlot = nil
sheet.gear:Refresh()
assert(not sheet.gear.slots[5].condition:IsShown() and select(4,condition:GetPoint()) == 0)
local trim = sheet.gear.slots[1].qualityBorder
assert(trim:IsShown() and trim.vertex[2]==1 and trim.vertex[3]==0)
TestEquipped.HeadSlot.quality = 3
sheet.gear:Refresh()
assert(trim:IsShown() and trim.vertex[3]==1)
TestEquipped.HeadSlot.quality = 1
sheet.gear:Refresh()
assert(not trim:IsShown())
assert(not sheet.scripts.OnUpdate)
local switch = sheet.sidebar.buttons
assert(switch[1].checked and switch[3].disabled)
local manager, titles = GetPaperDollSideBarFrame(2),GetPaperDollSideBarFrame(3)
switch[2].scripts.OnClick()
assert(switch[2].checked and not sheet.stats:IsShown() and manager:IsVisible())
assert(manager:GetParent() == sheet.stats:GetParent() and GearManagerPopupFrame:GetParent() == manager:GetParent())
TestTitles = true
TestFire("KNOWN_TITLES_UPDATE")
assert(not switch[3].disabled)
switch[3].scripts.OnClick()
assert(titles:IsVisible() and manager:GetParent() == PaperDollFrame and not manager:IsShown())
assert(GearManagerPopupFrame:GetParent() == PaperDollFrame and select(5,manager:GetPoint()) == -10)
assert(not CharacterFrame.scripts.OnShow and not CharacterFrame.scripts.OnHide)
local observer = sheet.sidebar.observer
assert(observer:GetParent() == CharacterFrame)
CharacterFrame:Show()
observer.scripts.OnShow()
assert(switch[1].checked and sheet.stats:IsShown() and titles:GetParent() == PaperDollFrame)
CharacterFrame:Hide()
observer.scripts.OnHide()
assert(not switch[2].disabled)
switch[2].scripts.OnClick()
host:OpenTab("quests")
assert(manager:GetParent() == PaperDollFrame and not manager:IsShown())
host:OpenTab("character")
assert(sheet.stats:IsVisible() and switch[1].checked)
assert(UISpecialFrames[#UISpecialFrames] == "BazUIWindow")
f.bazClose.scripts.OnClick(f.bazClose)
assert(not f:IsShown())
assert(host:OpenTab("quests") and window.activeTab == "quests")
assert(host:OpenTab("talents"))
assert(window.original:IsVisible() and window.original:GetFrameLevel()==window.frame.bazClose:GetFrameLevel())
assert(window.original:GetWidth()==28 and window.original:GetHeight()==28)
assert(window.original:GetNormalTexture():GetTexture()==8064267)
local native = PlayerSpellsFrame
local sides = window.sideStrip
local primary, secondary = sides.buttons["talents:primary"], sides.buttons["talents:secondary"]
assert(native:GetParent() == window.pages.talents and native:IsShown())
local art = native.TalentsFrame.ClassBackground
do
    local box=native.TalentsFrame.SearchBox
    local point,anchor,corner,x,y=box:GetPoint(1)
    assert(box:GetWidth()==184 and box:GetNumPoints()==1 and window.strip.wrapWidth==initialWidth)
    assert(point=="LEFT" and anchor==native.TalentsFrame.BackgroundBorder and corner=="TOPLEFT" and x==24 and y==-23)
end
local _, anchor, corner, x, y = art:GetPoint(1)
assert(not divider:IsShown() and anchor == divider and corner == "TOPLEFT" and x == 2 and y == -4)
assert(select(4, art:GetPoint(2)) == -2 and select(5, art:GetPoint(3)) == 36)
assert(not native.NineSlice:IsShown() and not native.TalentsFrame.TabSystem:IsShown())
assert(window.strip:GetFrameLevel() > native.TalentsFrame.ButtonsParent:GetFrameLevel())
assert(window.strip:GetTab(window.tabIDs.character):GetFrameLevel() > native.TalentsFrame.ButtonsParent:GetFrameLevel())
assert(window.titleDrag:IsMouseEnabled() and window.titleDrag:GetFrameLevel() > native.TalentsFrame.ButtonsParent:GetFrameLevel())
assert(select(3, native.TalentsFrame.ButtonsParent:GetHitRectInsets()) == 48)
do
    local cursor,scale=GetCursorPosition,f.GetEffectiveScale
    for _,s in ipairs({1,.75}) do
        local x,y=500,300
        function GetCursorPosition() return x,y end
        f.GetEffectiveScale=function() return s end
        local a,b=select(4,f:GetPoint())
        local drag=window.titleDrag.scripts
        drag.OnDragStart()
        drag.OnUpdate()
        assert(not f.moving and select(4,f:GetPoint())==a and select(5,f:GetPoint())==b)
        x,y=x+24*s,y-12*s
        drag.OnDragStop()
        assert(not drag.OnUpdate and select(4,f:GetPoint())==a+24 and select(5,f:GetPoint())==b-12)
        window:RestorePosition()
        assert(select(4,f:GetPoint())==a+24)
    end
    GetCursorPosition,f.GetEffectiveScale=cursor,scale
end
assert(primary:IsShown() and secondary:IsShown() and sides.selected == "talents:primary")
assert(secondary.bazDisabled and not primary.bazDisabled)
secondary.scripts.OnMouseUp(secondary,"LeftButton",true)
assert(native.TalentsFrame:GetTab() == 1)
native.TalentsFrame.secondaryUnlocked = true
native.TalentsFrame:UpdateTabs()
secondary.scripts.OnMouseUp(secondary,"LeftButton",true)
assert(native.TalentsFrame:GetTab() == 2 and sides.selected == "talents:secondary")
assert(host:OpenTab("character"))
assert(native:GetParent() == UIParent and not native:IsShown() and native.NineSlice:IsShown())
assert(native.TalentsFrame.SearchBox:GetWidth()==184)
assert(native.TalentsFrame.SearchBox:GetPoint(1)=="BOTTOMRIGHT" and native.TalentsFrame.SearchBox:GetNumPoints()==1)
assert(window.strip.wrapWidth==initialWidth)
assert(divider:IsShown() and art:GetNumPoints() == 2 and select(2, art:GetPoint(1)) == native.TalentsFrame.Background)
assert(select(5, art:GetPoint(1)) == -70 and select(5, art:GetPoint(2)) == 36)
assert(window.headerLevel == nil and select(3,native.TalentsFrame.ButtonsParent:GetHitRectInsets()) == 0)
assert(not primary:IsShown() and not secondary:IsShown())
assert(host:OpenTab("talents") and native:GetParent() == window.pages.talents)
native:SetTab(3)
assert(native:GetParent() == UIParent and not native:IsShown() and not f:IsShown())
assert(host:OpenTab("quests"))
window:SavePosition()
assert(BazUIWindowDB.window.x and BazUIWindowDB.window.y and not BazUIWindowDB.window.width)
window:ResetPosition()
assert(next(BazUIWindowDB.window) == nil)
print("BazUI shell passed: window, tabs, lazy pages, extension registration, wrapping, persistence and commands")
