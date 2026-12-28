-- SPDX-License-Identifier: MIT
local host = BazUI
local Window = { pages = {} }
host.Window = Window

local PANEL_WIDTH, PANEL_HEIGHT = 1218, 708
local CONTENT_INSET = 24
local TAB_INSET = 4
local TAB_TOP = 4
local HEADER_OVERHANG = 7
local HEADER_TOP = -25
local DIVIDER_HEIGHT = 14
local DIVIDER_RISE = 5
local DIVIDER_OVERHANG = 10
local DIVIDER_END_WIDTH = 32
local TALENTS_BORDER_ATLAS = "Talents-inner-frame-c60"

local function Clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

function Window:SavePosition()
    local f = self.frame
    local point,parent,relative,x,y = f:GetPoint(1)
    if point~="CENTER" or parent~=UIParent or relative~="CENTER" then return end
    local scale = f:GetScale()
    host:Set("window", {
        x = x * scale,
        y = y * scale,
    })
end

function Window:RestorePosition()
    if self.finishDrag then self.finishDrag() end
    local f = self.frame
    local saved = host:Get("window")
    local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
    -- Fit smaller displays with a uniform scale, preserving the panel layout.
    local scale = math.min(1, math.max(1, screenWidth - 32) / PANEL_WIDTH,
        math.max(1, screenHeight - 32) / PANEL_HEIGHT)
    local xLimit = math.max(0, (screenWidth - PANEL_WIDTH * scale) / 2)
    local yLimit = math.max(0, (screenHeight - PANEL_HEIGHT * scale) / 2)
    f:ClearAllPoints()
    f:SetSize(PANEL_WIDTH, PANEL_HEIGHT)
    f:SetScale(scale)
    f:SetPoint("CENTER", UIParent, "CENTER", Clamp(tonumber(saved.x) or 0, -xLimit, xLimit) / scale,
        Clamp(tonumber(saved.y) or 0, -yLimit, yLimit) / scale)
end

function Window:ResetPosition()
    host:Set("window", {})
    if self.frame then self:RestorePosition() end
end

-- Tabs, the close button and the title drag target must layer above any
-- native content docked into the window, whose controls can have fixed
-- frame levels in the thousands.
function Window:SetHeaderLevel(level)
    self.headerLevel = level
    local base = level or self.frame:GetFrameLevel() + 5
    self.tabArea:SetFrameLevel(base)
    self.strip:SetFrameLevel(base + 1)
    for _, tab in ipairs(self.strip.tabs) do tab:SetFrameLevel(base + 2) end
    self.titleDrag:SetFrameLevel(base + 3)
    self.original:SetFrameLevel(base + 4)
    self.frame.bazClose:SetFrameLevel(base + 4)
    if self.frame.bazIcon and self.frame.bazIcon.portraitButton then
        self.frame.bazIcon.portraitButton:SetFrameLevel(base + 4)
    end
    for _, tab in ipairs(self.sideStrip.order) do tab:SetFrameLevel(base + 2) end
end

function Window:LayoutTabs()
    if not self.strip then return end
    local width = math.max(1, self.frame:GetWidth() - CONTENT_INSET - TAB_INSET * 2)
    self.strip:SetWrapWidth(width)
    self.strip:Layout()
    self.tabArea:SetHeight(self.strip:GetHeight() + 2)
    -- Start all page-specific side tabs just below the header ornament.
    local contentTop = 32
    self.sideStrip.topInset = contentTop + TAB_TOP + self.tabArea:GetHeight() - DIVIDER_RISE + DIVIDER_HEIGHT
    self.sideStrip:Layout()
    self:SetHeaderLevel(self.headerLevel)
end

-- The same rocky background and top shadow as Blizzard's portrait panels.
local function CreateHeaderBackground(parent, window, area)
    local background = parent:CreateTexture(nil, "BACKGROUND", nil, -2)
    background:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", "REPEAT", "REPEAT")
    background:SetHorizTile(true)
    background:SetVertTile(true)
    background:SetPoint("TOPLEFT", window, "TOPLEFT", CONTENT_INSET / 2 - HEADER_OVERHANG, HEADER_TOP)
    background:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", HEADER_OVERHANG, 0)

    local shadow = parent:CreateTexture(nil, "BACKGROUND", nil, -1)
    shadow:SetAtlas("_UI-Frame-TopTileStreaks")
    shadow:SetHorizTile(true)
    shadow:SetHeight(43)
    shadow:SetPoint("TOPLEFT", background, "TOPLEFT")
    shadow:SetPoint("TOPRIGHT", background, "TOPRIGHT")
end

local function CreateHeaderDivider(parent, edge)
    local info = C_Texture.GetAtlasInfo(TALENTS_BORDER_ATLAS)
    local source = info and (info.file or info.filename)
    if not source then
        return host:CreateWindowDivider(parent, edge)
    end

    local divider = CreateFrame("Frame", nil, parent)
    divider:SetHeight(DIVIDER_HEIGHT)
    -- Crop the top row from the atlas at its native size. The game stretches
    -- the middle of this nine-sliced frame separately from its corners.
    local left, right = info.leftTexCoord, info.rightTexCoord
    local top = info.topTexCoord
    local bottom = top + (info.bottomTexCoord - top) * DIVIDER_HEIGHT / info.height
    local inset = (right - left) * DIVIDER_END_WIDTH / info.width

    local leftEnd = divider:CreateTexture(nil, "ARTWORK")
    leftEnd:SetTexture(source)
    leftEnd:SetTexCoord(left, left + inset, top, bottom)
    leftEnd:SetWidth(DIVIDER_END_WIDTH)
    leftEnd:SetPoint("TOPLEFT")
    leftEnd:SetPoint("BOTTOMLEFT")

    local rightEnd = divider:CreateTexture(nil, "ARTWORK")
    rightEnd:SetTexture(source)
    rightEnd:SetTexCoord(right - inset, right, top, bottom)
    rightEnd:SetWidth(DIVIDER_END_WIDTH)
    rightEnd:SetPoint("TOPRIGHT")
    rightEnd:SetPoint("BOTTOMRIGHT")

    local middle = divider:CreateTexture(nil, "ARTWORK")
    middle:SetTexture(source)
    middle:SetTexCoord(left + inset, right - inset, top, bottom)
    middle:SetPoint("TOPLEFT", leftEnd, "TOPRIGHT")
    middle:SetPoint("BOTTOMRIGHT", rightEnd, "BOTTOMLEFT")
    return divider
end

function Window:UpdateSideTabs(page)
    self.sideStrip:SetVisible(page.sideTabKeys or {})
    self.sideStrip:SetSelected(page.selectedSideTab)
    self:SetHeaderLevel(self.headerLevel)
end

function Window:CreatePage(spec)
    local page = CreateFrame("Frame", nil, self.pageArea)
    page:SetAllPoints(self.pageArea)
    page:Hide()
    -- Page builders can register a group of BazLib side tabs. Only the
    -- selected main page's group is shown on the shared window.
    function page:SetSideTabs(specs, onSelect)
        self.sideTabKeys = {}
        self.sideTabIDs = {}
        for _, sideSpec in ipairs(specs) do
            local id = sideSpec.id
            local key = spec.id .. ":" .. id
            local buttonSpec = {}
            for name, value in pairs(sideSpec) do buttonSpec[name] = value end
            buttonSpec.id = key
            buttonSpec.fallback = sideSpec.fallback or 134400 -- INV_Misc_QuestionMark
            if buttonSpec.icon == 0 or buttonSpec.icon == "" then buttonSpec.icon = nil end
            -- Skill lines and pet availability can change while the book is open.
            local button = Window.sideStrip.buttons[key]
            if button then
                button.bazTitle, button.tooltipText = sideSpec.title, sideSpec.title
                if not buttonSpec.icon or not button.pullArt:SetTexture(buttonSpec.icon) then
                    button.pullArt:SetTexture(buttonSpec.fallback)
                end
            else
                button = Window.sideStrip:AddTab(buttonSpec)
            end
            -- Crop the baked-in square icon rim and let the tab mask shape the art.
            button:SetFillToInterior(true)
            local inset = sideSpec.iconInset or .1
            button.pullArt:SetTexCoord(inset,1-inset,inset,1-inset)
            self.sideTabKeys[#self.sideTabKeys + 1] = key
            self.sideTabIDs[id] = key
            Window.sideActions[key] = function()
                if onSelect and onSelect(self, id) == false then return false end
                self.selectedSideTab = key
                return true
            end
        end
    end
    function page:SetSideTabSelected(id)
        self.selectedSideTab = self.sideTabIDs[id]
        if Window.activeTab == spec.id then Window.sideStrip:SetSelected(self.selectedSideTab) end
    end
    function page:SetSideTabEnabled(id, enabled, disabledTitle)
        local key = self.sideTabIDs[id]
        if key then Window.sideStrip:SetEnabled(key, enabled, disabledTitle) end
    end
    if spec.build then
        spec.build(page, host)
    else
        local placeholder = host.Theme.FontString(page, "OVERLAY", "GameFontHighlight")
        placeholder:SetPoint("CENTER")
        placeholder:SetTextColor(.62, .58, .5)
        placeholder:SetText(spec.name .. " content coming soon.")
    end
    self.pages[spec.id] = page
    return page
end

function Window:SelectTab(id)
    local spec = host.tabs[id]
    if not spec or not self.tabIDs[id] then return false end
    local page = self.pages[id] or self:CreatePage(spec)
    if self.activeTab and self.activeTab ~= id then self.pages[self.activeTab]:Hide() end
    self.activeTab = id
    self.frame.TitleText:SetText(spec.name)
    self.original:SetShown(id~="character" and self.originalActions[id]~=nil)
    self:UpdateSideTabs(page)
    page:Show()
    if page.Refresh and page:IsVisible() then page:Refresh() end
    self.strip:SetTab(self.tabIDs[id], false)
    self.frame:SetWindowIcon(spec.icon or host.ICON)
    local portrait=self.frame.bazIcon and self.frame.bazIcon.portrait
    if portrait and spec.iconAtlas then
        portrait:SetAtlas(spec.iconAtlas)
    elseif portrait then
        portrait:SetTexCoord(0,1,0,1)
    end
    if host:Get("selectedTab") ~= id then host:Set("selectedTab", id) end
    return true
end

function Window:RebuildTabs(preferredID)
    if not self.strip then return end
    local tabs = host:GetTabs()
    self.strip:ClearTabs()
    self.tabIDs, self.tabKeys = {}, {}
    for _, spec in ipairs(tabs) do
        local index = self.strip:AddTab(spec.name)
        self.tabIDs[spec.id], self.tabKeys[index] = index, spec.id
    end
    self:LayoutTabs()
    local id = preferredID or self.activeTab or host:Get("selectedTab")
    if id=="friends" or id=="groups" then id="social" end
    if id=="achievements" then id="legacy" end
    if id=="utilities" then id="macros" end
    if not self.tabIDs[id] then id = tabs[1] and tabs[1].id end
    if id then self:SelectTab(id) end
end

function Window:Build(initialTab)
    if self.frame then return end
    local f = host:CreateWindow({
        name = "BazUIWindow", title = "BazUI", icon = host.ICON,
        width = PANEL_WIDTH, height = PANEL_HEIGHT, opacity = .96,
        movable = false,
    })
    self.frame = f
    self.sideActions = {}
    self.sideStrip = host:AttachWindowSideTabs(f, {}, function(_, id)
        local action = self.sideActions[id]
        if action then return action() end
    end, { side = "right" })

    -- A dedicated drag surface keeps the title bar usable even when a
    -- docked native child consumes mouse events elsewhere in the window.
    local titleDrag = CreateFrame("Frame", nil, f)
    titleDrag:SetPoint("TOPLEFT", f, "TOPLEFT", 48, 0)
    titleDrag:SetPoint("TOPRIGHT", f, "TOPRIGHT", -55, 0)
    titleDrag:SetHeight(25)
    titleDrag:EnableMouse(true)
    -- Keep the same center anchor throughout. StartMoving can re-anchor a
    -- scaled frame before the pointer moves, especially with docked panes.
    local drag
    local function Move()
        local x,y=GetCursorPosition()
        local dx,dy=(x-drag.x)/drag.scale,(y-drag.y)/drag.scale
        local a=Clamp(drag.a+dx,-drag.maxX,drag.maxX)
        local b=Clamp(drag.b+dy,-drag.maxY,drag.maxY)
        if a==drag.lastA and b==drag.lastB then return end
        f:ClearAllPoints()
        f:SetPoint("CENTER",UIParent,"CENTER",a,b)
        drag.lastA,drag.lastB=a,b
    end
    local function Start()
        if drag then return end
        local _,_,_,a,b=f:GetPoint(1)
        local x,y=GetCursorPosition()
        drag={x=x,y=y,a=a,b=b,lastA=a,lastB=b,scale=f:GetEffectiveScale(),
            maxX=math.max(0,(UIParent:GetWidth()/f:GetScale()-PANEL_WIDTH)/2),
            maxY=math.max(0,(UIParent:GetHeight()/f:GetScale()-PANEL_HEIGHT)/2)}
        titleDrag:SetScript("OnUpdate",Move)
    end
    local function Finish()
        if not drag then return end
        titleDrag:SetScript("OnUpdate",nil)
        local d=drag
        drag=nil
        if d.a~=d.lastA or d.b~=d.lastB then
            self:SavePosition()
        end
    end
    self.finishDrag=Finish
    for _,handle in ipairs({f,titleDrag}) do
        handle:RegisterForDrag("LeftButton")
        handle:SetScript("OnDragStart",Start)
        handle:SetScript("OnDragStop",function() if drag then Move(); Finish() end end)
    end
    f:HookScript("OnHide",Finish)
    self.titleDrag = titleDrag
    self:BuildOriginalButton()

    local area = CreateFrame("Frame", nil, f.content)
    area:SetPoint("TOPLEFT", 0, -TAB_TOP)
    area:SetPoint("TOPRIGHT", 0, -TAB_TOP)
    self.tabArea = area
    local strip = host.CreateTabStrip(nil, area, {
        style = "underline", tabHeight = 30, spacing = 6, textPad = 20,
        minTabWidth = 62, maxTabWidth = 170, rowSpacing = 4,
        tabSelectSound = SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB,
    })
    strip:SetPoint("TOP", area, "TOP", 0, 0)
    strip:SetTabSelectedCallback(function(index, isUserAction)
        if isUserAction then self:SelectTab(self.tabKeys[index]) end
    end)
    self.strip = strip

    CreateHeaderBackground(f.content, f, area)
    local divider = CreateHeaderDivider(f.content, f.NineSlice.TopEdge)
    self.divider = divider
    if divider.SetFrameLevel then divider:SetFrameLevel(f.content:GetFrameLevel()+12) end
    divider:SetPoint("TOPLEFT", area, "BOTTOMLEFT", -DIVIDER_OVERHANG, DIVIDER_RISE)
    divider:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", DIVIDER_OVERHANG, DIVIDER_RISE)
    local content = CreateFrame("Frame", nil, f.content)
    content:SetPoint("TOPLEFT", divider, "BOTTOMLEFT", DIVIDER_OVERHANG, -4)
    content:SetPoint("BOTTOMRIGHT", f.content, "BOTTOMRIGHT", 0, 0)
    self.pageArea = content

    self:RestorePosition()
    self:RebuildTabs(initialTab)
end

function Window:Open(id)
    if id and not host.tabs[id] then return false end
    if not self.frame or not self.frame:IsShown() then self:DismissOriginalPanels() end
    if not self.frame then self:Build(id)
    elseif id then self:SelectTab(id) end
    self.frame:Show()
    return true
end

function Window:Hide()
    if self.frame then self.frame:Hide() end
end

function Window:Toggle()
    if self.frame and self.frame:IsShown() then self:Hide() else self:Open() end
end

local events = CreateFrame("Frame")
events:RegisterEvent("DISPLAY_SIZE_CHANGED")
events:RegisterEvent("UI_SCALE_CHANGED")
events:SetScript("OnEvent", function()
    if Window.frame then Window:RestorePosition() end
end)
