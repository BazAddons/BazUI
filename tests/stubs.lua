-- SPDX-License-Identifier: MIT
-- WoW widget stubs adapted from the BazBags test suite.
local frames, timers = {}, {}
TestFrames, TestTimers = frames, timers
local now = 0
function GetTime() return now end
function TestAdvance(seconds)
    local step = 1 / 60
    local t = 0
    while t < seconds do
        now = now + step
        t = t + step
        for i = #timers, 1, -1 do
            local timer = timers[i]
            if not timer.canceled and now >= timer.at then
                table.remove(timers, i)
                timer.fn()
            elseif timer.canceled then
                table.remove(timers, i)
            end
        end
        for _, frame in ipairs(frames) do
            local update = frame.scripts.OnUpdate
            if update and frame:IsVisible() then update(frame, step) end
        end
    end
end

local Object = {}
Object.__index = function(self, key)
    local method = rawget(Object, key)
    if method then return method end
    -- Any other widget method (CamelCase): accept and do nothing. Plain
    -- fields stay nil, as on a real frame.
    if type(key) == "string" and key:match("^%u") then return function() end end
end

local function New(kind, parent)
    local obj = setmetatable({ kind = kind, scripts = {}, shown = true, parent = parent, points = {} }, Object)
    return obj
end

function Object:SetScript(name, fn) self.scripts[name] = fn end
function Object:GetScript(name) return self.scripts[name] end
function Object:HookScript(name, fn)
    local old = self.scripts[name]
    self.scripts[name] = function(...) if old then old(...) end fn(...) end
end
function Object:Show() self.shown = true end
function Object:Hide() self.shown = false end
function Object:SetShown(v) self.shown = not not v end
function Object:IsShown() return self.shown end
function Object:IsVisible()
    local f = self
    while f do if not f.shown then return false end f = f.parent end
    return true
end
function Object:SetSize(w, h)
    local resized = self.w ~= w or self.h ~= h
    self.w, self.h = w, h
    if resized and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, h) end
end
function Object:SetWidth(w) assert(type(w) == "number" and w == w, "bad width") self.w = w end
function Object:SetHeight(h) self.h = h end
function Object:GetWidth() return self.w or 300 end
function Object:GetHeight() return self.h or 50 end
function Object:GetCenter() return 200, 400 end
function Object:GetLeft() return 0 end
function Object:SetPoint(...)
    local a = { ... }
    for i = 2, 5 do
        if type(a[i]) == "number" then assert(a[i] == a[i], "NaN point offset") end
    end
    self.points[#self.points + 1] = a
end
function Object:ClearAllPoints() self.points = {} end
function Object:GetPoint(i) local p = self.points[i or 1]; if p then return p[1], p[2], p[3] or p[1], p[4] or 0, p[5] or 0 end end
function Object:GetNumPoints() return #self.points end
function Object:SetAlpha(a) assert(type(a) == "number" and a == a, "bad alpha") self.alpha = a end
function Object:GetAlpha() return self.alpha or 1 end
function Object:SetScale(s) assert(type(s) == "number" and s > 0, "bad scale " .. tostring(s)) self.scale = s end
function Object:GetScale() return self.scale or 1 end
function Object:GetEffectiveScale() return 1 end
function Object:SetFrameLevel(n) self.level = n end
function Object:GetFrameLevel() return self.level or 1 end
function Object:SetClampRectInsets(...) self.clamp = { ... } end
function Object:GetClampRectInsets() return unpack(self.clamp or { 0, 0, 0, 0 }) end
function Object:SetClampedToScreen(on) self.clamped = on end
function Object:GetParent() return self.parent end
function Object:GetName() return self.name end
function Object:GetObjectType() return self.kind end
function Object:SetText(t) self.text = t end
function Object:GetText() return self.text end
function Object:GetStringWidth() return #(self.text or "") * 6 end
function Object:GetStringHeight() return 12 end
function Object:SetFont(file, size, flags)
    assert(type(size) == "number" and size > 0, "bad font size")
    self.font = { file, size, flags }
    return true
end
function Object:GetFont() local f = self.font or { "Fonts\\FRIZQT__.TTF", 12, "" } return f[1], f[2], f[3] end
function Object:GetBackdrop() return nil end
function Object:SetTexture(t)
    if type(t) == "string" and t:find("BazBags\\Skin\\Assets\\Bank", 1, true) and not TestTabFiles then
        return false
    end
    self.texture, self.atlas = t, nil
    return true
end
function Object:SetTexCoord(...) self.coords = { ... } end
function Object:GetTexCoord() return unpack(self.coords or { 0, 0, 0, 1, 1, 0, 1, 1 }) end
function Object:GetNormalTexture() return self.NormalTexture end
function Object:SetHighlightTexture(asset)
    self.highlight = self:CreateTexture(nil, "HIGHLIGHT")
    self.highlight:SetTexture(asset)
end
function Object:GetHighlightTexture() return self.highlight end
function Object:SetPushedTexture(asset)
    self.pushed = self:CreateTexture(nil, "ARTWORK")
    self.pushed:SetTexture(asset)
end
function Object:GetPushedTexture() return self.pushed end
function Object:AddMaskTexture(mask) self.mask = mask end
function Object:SetDesaturated(v) self.desaturated = v end
function Object:SetTextColor(...) self.color = { ... } end
function Object:SetVertexColor(...) self.vertex = { ... } end
function Object:SetBlendMode(v) self.blend = v end
function Object:SetClipsChildren(v) self.clipsChildren = v end
function Object:EnableMouse(v) self.canClick, self.canHover = v, v end
function Object:EnableMouseWheel(v) self.wheel = v end
function Object:SetMouseClickEnabled(v) self.canClick = v end
function Object:SetMouseMotionEnabled(v) self.canHover = v end
function Object:Enable() self.disabled = false end
function Object:Disable() self.disabled = true end
function Object:SetEnabled(v) self.disabled = not v end
function Object:SetPortraitToAsset(asset) self.portraitAsset = asset end
function Object:SetBorder(border) self.border = border end
function GetAppropriateTooltip() return GameTooltip end
function Object:GetTexture() return self.texture end
function Object:IsMouseOver() return false end
function Object:IsPaused() return self.paused end
function Object:IsPlaying() return self.playing end
function Object:Play() self.playing = true; self.paused = false end
function Object:Stop() self.playing = false; self.paused = false end
function Object:Pause() self.paused = true end
function Object:IsOwned(owner) return self.owner == owner end
function Object:SetOwner(owner) self.owner = owner end
function Object:RegisterEvent(event) self.events = self.events or {}; self.events[event] = true end
function Object:UnregisterEvent(event) if self.events then self.events[event] = nil end end
function Object:CreateTexture(_, layer, _, sub)
    local t = New("Texture", self)
    t.layer, t.sub = layer, sub
    self.textures = self.textures or {}
    self.textures[#self.textures + 1] = t
    return t
end
function Object:SetColorTexture(...) self.rgba = { ... } end
function Object:CreateFontString(_, layer, font)
    local t = New("FontString", self)
    t.layer, t.inherit = layer, font
    return t
end
function Object:CreateMaskTexture() return New("MaskTexture", self) end
function Object:CreateAnimationGroup() return New("AnimationGroup", self) end
function Object:CreateAnimation(kind) local a = New(kind or "Animation", self); a.SetScaleFrom = function() end; return a end
function Object:GetRegions() end
function Object:GetChildren() end

function CreateFrame(kind, name, parent)
    local frame = New(kind or "Frame", parent)
    frame.name = name
    if name then _G[name] = frame end
    frames[#frames + 1] = frame
    return frame
end
function CreateFont(name) local f = New("Font"); if name then _G[name] = f end return f end
function TestFire(event, ...)
    for _, frame in ipairs(frames) do
        if frame.events and frame.events[event] and frame.scripts.OnEvent then frame.scripts.OnEvent(frame, event, ...) end
    end
end

UIParent = CreateFrame("Frame", "UIParent")
UIParent.w, UIParent.h = 1920, 1080
Minimap = CreateFrame("Frame", "Minimap")
GameTooltip = CreateFrame("GameTooltip", "GameTooltip")
GameFontNormal, GameFontHighlightSmall = CreateFont("GameFontNormal"), CreateFont("GameFontHighlightSmall")
STANDARD_TEXT_FONT = "Fonts\\FRIZQT__.TTF"

C_Timer = {}
function C_Timer.After(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end
function C_Timer.NewTimer(delay, fn)
    local timer = { at = now + delay, fn = fn }
    function timer:Cancel() self.canceled = true end
    timers[#timers + 1] = timer
    return timer
end
function C_Timer.NewTicker(delay, fn) return C_Timer.NewTimer(delay, fn) end

C_AddOns = { GetAddOnMetadata = function(_, field) return field == "Version" and "001" or nil end, IsAddOnLoaded = function() return false end }
function IsLoggedIn() return true end
function GetLocale() return "enUS" end
function InCombatLockdown() return TestCombat end
function UnitAffectingCombat() return TestCombat end
TestMoney = 100000
function GetMoney() return TestMoney end
function IsModifiedClick() return false end
-- Simulate a post-hook, preserving native arguments and all return values.
TestSecureHooks = {}
function hooksecurefunc(name, callback)
    if type(name) ~= "string" or not _G[name] then return end
    local original = _G[name]
    TestSecureHooks[name] = (TestSecureHooks[name] or 0) + 1
    _G[name] = function(...)
        local args, n = {...}, select("#", ...)
        local function finish(...)
            callback(unpack(args, 1, n))
            return ...
        end
        return finish(original(...))
    end
end
function issecretvalue() return false end
function Ambiguate(name) return (name:gsub("%-.*", "")) end
function GetPlayerInfoByGUID() return "Mage", "MAGE" end
function PlaySound(kit) TestSoundsPlayed = (TestSoundsPlayed or 0) + 1 end
function PlaySoundFile() end
function GetCursorPosition() return 0, 0 end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CopyTable(t) local r = {} for k, v in pairs(t) do r[k] = type(v) == "table" and CopyTable(v) or v end return r end
function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end
math.atan2 = math.atan2 or math.atan
SlashCmdList = {}
UISpecialFrames = {}
SOUNDKIT = { UI_EPICLOOT_TOAST = 1, UI_LEGENDARY_LOOT_TOAST = 2, LOOT_WINDOW_COIN_SOUND = 3, RAID_WARNING = 4, READY_CHECK = 5 }
ITEM_QUALITY_COLORS = {}
for q, c in pairs({ [0] = { .6, .6, .6 }, { 1, 1, 1 }, { .1, 1, 0 }, { 0, .4, .9 }, { .6, .2, .9 }, { 1, .5, 0 } }) do
    ITEM_QUALITY_COLORS[q] = { r = c[1], g = c[2], b = c[3] }
end
RAID_CLASS_COLORS = { MAGE = { r = 0.25, g = 0.78, b = 0.92 } }
C_Texture = { GetAtlasInfo = function(name) return name:find("loottoast") and {} or nil end }
-- Blizzard settings panel, enough for the shared library to register pages.
local function Category(name) return { name = name, GetID = function() return name end, SetName = function() end } end
Settings = {
    RegisterCanvasLayoutCategory = function(_, name) return Category(name) end,
    RegisterCanvasLayoutSubcategory = function(_, _, name) return Category(name) end,
    RegisterVerticalLayoutCategory = function(name) return Category(name) end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function() end,
}

---------------------------------------------------------------------------
-- Bags, for BazBags
---------------------------------------------------------------------------

function Object:Show()
    local was = self.shown
    self.shown = true
    if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Object:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Object:SetParent(parent) self.parent = parent end
function Object:SetID(id) self.id = id end
function Object:GetID() return self.id end
function Object:GetUnboundedStringWidth() return #(self.text or "") * 7 end
function Object:SetAtlas(atlas) self.atlas, self.texture = atlas, nil end
function Object:SetTitle(text) self.title = text end

-- The slot template: records what the game's bag code would draw.
function C_XMLUtilStub() end
C_XMLUtil = { GetTemplateInfo = function(name) return { type = "ItemButton" } end }
local realCreateFrame = CreateFrame
function CreateFrame(kind, name, parent, template)
    local frame = realCreateFrame(kind, name, parent)
    frame.template = template
    if kind == "ItemButton" then
        frame.icon, frame.Mask = New("Texture", frame), New("MaskTexture", frame)
        frame.NormalTexture = New("Texture", frame)
        frame.NormalTexture:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        frame.NormalTexture:SetPoint("CENTER", frame, "CENTER", 0, -1)
        frame.NormalTexture:SetSize(64, 64)
        frame.Count = frame:CreateFontString(nil, "ARTWORK", "NumberFontNormal")
        frame.Count:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -5, 2)
        frame.Background = New("Texture", frame)
        function frame:SetItemButtonTexture(t)
            self.icon:SetShown(t ~= nil or self.emptyBackgroundAtlas ~= nil)
            if t then self.icon:SetTexture(t); self.icon:SetTexCoord(0, 1, 0, 1)
            else self.icon:SetAtlas(self.emptyBackgroundAtlas) end
        end
    end
    if template == "ContainerFrameItemButtonTemplate" then
        function frame:Initialize(container, bag, slot) self.containerFrame, self.bag = container, bag; self:SetID(slot); self:Show() end
        function frame:SetMatchesSearch(m) self.matches = m end
        frame.NewItemTexture = New("Texture", frame)
        frame.BattlepayItemTexture = New("Texture", frame)
        frame.EmptyBagIcon = New("Texture", frame)
        function frame.EmptyBagIcon:SetDesaturation() end
        function frame.EmptyBagIcon:SetVertexColor() end
    elseif template == "LargeSideTabButtonTemplate" then
        -- Include both a compact Mac-sized shell and the larger fixture.
        local width, height = TestTabFiles and 55 or 66, TestTabFiles and 61 or 65
        frame:SetSize(width, height - 5)
        for _, k in ipairs({ "Background", "Mask", "HighlightTexture", "SelectedTexture", "TabGlow", "Icon" }) do
            frame[k] = New("Texture", frame)
            if k ~= "Icon" then frame[k]:SetSize(width, height) end
        end
        frame.HighlightTexture:SetAtlas("common-sidetab-hover")
        frame.SelectedTexture:SetAtlas("common-sidetab-selected")
        frame.TabGlow:SetAtlas("common-sidetab-selected")
        function frame:GetIconAnchorOffsetsForTabArt() return -3, 0 end
        function frame:InitializeIconAnchoring()
            self.Icon:ClearAllPoints()
            self.Icon:SetPoint("CENTER", self:GetIconAnchorOffsetsForTabArt())
        end
        function frame:SetFillToInterior(v)
            if v then self.Icon:SetSize(50, 50); self.Icon:SetTexCoord(.03125, .96875, .03125, .96875) end
        end
        function frame:SetChecked(checked) self.SelectedTexture:SetShown(checked) end
        function frame:SetCustomOnMouseUpHandler(handler) self.customMouseUpHandler = handler end
        frame:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self)
            GameTooltip:SetText(self.tooltipText)
            GameTooltip:Show()
        end)
        frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
        frame:SetScript("OnMouseDown", function(self, button)
            if button == "LeftButton" then
                local x, y = self:GetIconAnchorOffsetsForTabArt()
                self.Icon:SetPoint("CENTER", x + 1, y - 1)
            end
        end)
        frame:SetScript("OnMouseUp", function(self, button, inside)
            self.Icon:SetPoint("CENTER", self:GetIconAnchorOffsetsForTabArt())
            self.customMouseUpHandler(self, button, inside)
        end)
    elseif template == "PanelTopTabButtonTemplate" then
        frame:SetSize(parent.minTabWidth, 32)
        frame.Text = frame:CreateFontString()
        for _, k in ipairs({ "Left", "Middle", "Right", "LeftActive", "MiddleActive", "RightActive" }) do
            frame[k] = New("Texture", frame)
        end
    elseif template == "PagingControlsPrevPageButtonTemplate" or template == "PagingControlsNextPageButtonTemplate" then
        frame:SetSize(32, 32)
    elseif template == "PortraitFrameFlatTemplate" then
        frame.CloseButton = realCreateFrame("Button", nil, frame)
    end
    return frame
end
function PanelTemplates_SelectTab(tab)
    tab:Disable()
    tab.MiddleActive:Show()
    tab.Middle:Hide()
end
function PanelTemplates_DeselectTab(tab)
    tab:Enable()
    tab.MiddleActive:Hide()
    tab.Middle:Show()
end
function ClearItemButtonOverlay() end
function SetItemButtonQuality(b, q) b.quality = q end
function SetItemButtonCount(b, c)
    b.count = c
    if rawget(b, "Count") then
        b.Count:SetText(c)
        b.Count:SetShown(c and c > 1)
    end
end
function SetItemButtonDesaturated() end
function SetItemButtonTexture(b, t) b.icon = t end
function MoneyFrame_SetType() end
function MoneyFrame_UpdateMoney(f) f.updated = (f.updated or 0) + 1 end
function UnitName() return "Baz" end
NUM_TOTAL_EQUIPPED_BAG_SLOTS = 2
SOUNDKIT = { IG_BACKPACK_OPEN = 1, IG_BACKPACK_CLOSE = 2 }
ACCEPT, CANCEL = "Accept", "Cancel"
StaticPopupDialogs = {}
function StaticPopup_Show(which, _, _, data) TestPopup = { which = which, data = data } end

-- TestBags[bag][slot] = item info (C_Container shape); TestItems[itemID] = classID
TestBags = { [0] = {}, [1] = {}, [2] = {} }
TestBagSize = { [0] = 16, [1] = 8, [2] = 4 }
-- Bag 2 is an herb pouch (family 32).
TestFamily = { [2] = 32 }
TestBagNames = { [2] = "Herb Pouch" }
TestItems = {}
C_Container = {
    GetContainerNumSlots = function(bag) return TestBagSize[bag] or 0 end,
    GetContainerNumFreeSlots = function(bag) return 0, TestFamily[bag] or 0 end,
    GetBagName = function(bag) return TestBagNames[bag] end,
    GetContainerItemInfo = function(bag, slot) return TestBags[bag] and TestBags[bag][slot] end,
    GetContainerItemQuestInfo = function(bag, slot)
        local info = TestBags[bag] and TestBags[bag][slot]
        return { isQuestItem = info and info.quest or false }
    end,
}
C_Item = { GetItemInfoInstant = function(id) return id, nil, nil, "", nil, TestItems[id], 0 end }
function TestItem(bag, slot, itemID, classID, fields)
    TestItems[itemID] = classID
    local info = { itemID = itemID, iconFileID = itemID, stackCount = 1, quality = 1, hyperlink = "item:" .. itemID }
    for k, v in pairs(fields or {}) do info[k] = v end
    TestBags[bag][slot] = info
end

-- Context menus: TestMenu holds the last one built.
MenuUtil = { CreateContextMenu = function(owner, generator)
    local menu = { entries = {} }
    local root = {}
    function root:CreateTitle(t) menu.entries[#menu.entries + 1] = { kind = "title", text = t } end
    function root:CreateRadio(t, isSelected, fn) menu.entries[#menu.entries + 1] = { kind = "radio", text = t, selected = isSelected(), fn = fn } end
    function root:CreateButton(t, fn) menu.entries[#menu.entries + 1] = { kind = "button", text = t, fn = fn } end
    function root:CreateDivider() end
    generator(owner, root)
    TestMenu = menu
end }
function TestMenuEntry(text)
    for _, entry in ipairs(TestMenu.entries) do if entry.text == text then return entry end end
end
function IsShiftKeyDown() return TestShift end
NUM_TOTAL_BAG_FRAMES = 5
function CloseBackpack() TestStockBags = nil end
function IsBagOpen() return false end
function CloseBag() end
function OpenBackpack() OpenBag(0) end
function OpenBag() TestStockBags = "opened" end
function ToggleBag() TestStockBags = "toggled" end
function ToggleAllBags() TestStockBags = "toggled" end
function OpenAllBags() TestStockBags = "opened" end
function ToggleBackpack() TestStockBags = "toggled" end
function Object:StartMoving() self.moving = true end
function Object:StopMovingOrSizing() self.moving = nil end

-- Equipped bags: TestEquipped[invSlot] = { texture, link }
NUM_BAG_SLOTS, NUM_REAGENTBAG_SLOTS = 4, 1
Enum = Enum or {}
Enum.BagIndex = { ReagentBag = 5 }
TestEquipped = { [31] = { texture = 133639, link = "item:4500" } }
C_Container.ContainerIDToInventoryID = function(bag) return 30 + bag end
function GetInventoryItemTexture(_, inv) return TestEquipped[inv] and TestEquipped[inv].texture end
function GetInventoryItemLink(_, inv) return TestEquipped[inv] and TestEquipped[inv].link end
C_Item.GetItemQualityByID = function() return 1 end
function CursorHasItem() return TestCursor end
function PutItemInBag(inv) TestPut = inv end
function PickupBagFromSlot(inv) TestPicked = inv end
function Object:GetPortrait() self.portraitTex = self.portraitTex or New("Texture", self); return self.portraitTex end

NineSliceUtil = {}
function NineSliceUtil.ApplyLayoutByName(frame, name)
    frame.layoutName = name
    for _, key in ipairs({ "TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner" }) do
        frame[key] = rawget(frame, key) or frame:CreateTexture(nil, frame.layoutTextureLayer)
    end
    if name == "ButtonFrameTemplateNoPortrait" then
        frame.TopEdge = rawget(frame, "TopEdge") or frame:CreateTexture()
        frame.BottomEdge = rawget(frame, "BottomEdge") or frame:CreateTexture()
        local pieces = {
            { "TopLeftCorner", "UI-Frame-Metal-CornerTopLeft", "TOPLEFT", -8, 16 },
            { "TopRightCorner", "UI-Frame-Metal-CornerTopRight", "TOPRIGHT", 4, 16 },
            { "BottomLeftCorner", "UI-Frame-Metal-CornerBottomLeft", "BOTTOMLEFT", -8, -3 },
            { "BottomRightCorner", "UI-Frame-Metal-CornerBottomRight", "BOTTOMRIGHT", 4, -3 },
            { "TopEdge", "_UI-Frame-Metal-EdgeTop" },
            { "BottomEdge", "_UI-Frame-Metal-EdgeBottom" },
        }
        for _, spec in ipairs(pieces) do
            local texture = frame[spec[1]]
            texture:SetAtlas(spec[2])
            texture:SetTexCoord(0, 0, 0, 1, 1, 0, 1, 1)
            function texture:GetAtlas() return self.atlas end
            if spec[3] then
                texture:ClearAllPoints()
                texture:SetPoint(spec[3], frame, spec[3], spec[4], spec[5])
            end
        end
    end
end
