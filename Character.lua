-- SPDX-License-Identifier: MIT
local _, private = ...
local host = BazUI
local GEAR_WIDTH, STAGE_SIZE = 420, 541
local ROW_HEIGHT, ROW_STEP, FIRST_ROW = 46, 50, 48
local WEAPON_HEADER = FIRST_ROW + 8 * ROW_STEP
local FOOTER_CENTER = STAGE_SIZE + 47
local EDGE = 7

local function Text(parent, font, point, x, y, width)
    local label = host.Theme.FontString(parent, "OVERLAY", font)
    label:SetPoint(point, parent, point, x, y)
    if width then
        label:SetWidth(width)
        label:SetWordWrap(false)
        label:SetJustifyH("LEFT")
    end
    return label
end

-- The stock UpdateStats uses CharacterStatsPane.statsFramePool even when
-- called on another pane. Keep all calculation state on our own widgets.
local schools={"Arcane","Fire","Frost","Nature","Shadow"}
host:AddCommand("charcheck","check Character panel taint",function()
    local found={}
    local function Check(label,object,...)
        if not object then return end
        for i=1,select("#",...) do
            local key=select(i,...)
            local clean,owner=issecurevariable(object,key)
            if not clean then
                found[#found+1]=label.."."..key.." ("..(owner or "unknown")..")"
            end
        end
    end
    Check("UI",_G,"CharacterFrame","PaperDollFrame","CharacterStatsPane","ToggleCharacter",
        "UpdateMicroButtons","PlayerFrame_GetHealthBar","PaperDollFrame_SetSpellPower")
    Check("Character",CharacterFrame,"activeSubframe","selectedTab","SidePanes")
    Check("PaperDoll",PaperDollFrame,"currentSideBar")
    Check("Stats",CharacterStatsPane,"statsFramePool")
    Check("Button",CharacterMicroButton,"down")
    local function Bar(label,bar)
        Check(label,bar,"lockShow","showNumeric","TextString","UpdateTextString","UpdateTextStringWithValues")
    end
    Bar("Health",PlayerFrame_GetHealthBar())
    Bar("Power",PlayerFrame_GetManaBar())
    host:Print(("Character check (%s, native %s)"):format(InCombatLockdown() and "combat" or "out of combat",
        CharacterFrame:IsShown() and "open" or "closed"))
    host:Print(#found==0 and "No taint detected on checked fields." or table.concat(found,", "))
end)

local function UpdatePlayerStats(pane)
    if InCombatLockdown() then return end
    if issecretvalue(UnitHealthMax("player")) then return end
    for i=2,MAX_SPELL_SCHOOLS do
        if issecretvalue(GetSpellBonusDamage(i)) then return end
    end
    local rows={}
    for _,category in ipairs(PAPERDOLL_STATCATEGORIES) do
        if category.unit=="player" then
            local index=0
            for _,stat in ipairs(category.stats) do
                if not stat.showFunc or stat.showFunc() then
                    local show=true
                    if stat.hideAt~=nil then
                        local value=PAPERDOLL_STATINFO[stat.stat].updateFunc(pane.probe,"player",stat.id)
                        show=not issecretvalue(value) and value~=stat.hideAt
                    end
                    if show then
                        if index==0 then rows[#rows+1]={isHeader=true,name=category.categoryName} end
                        index=index+1
                        rows[#rows+1]={name=stat.stat,id=stat.id,unit="player",statIndex=index}
                    end
                end
            end
        end
    end
    rows[#rows+1]={isHeader=true,name=STAT_CATEGORY_RESISTANCE}
    for index,school in ipairs(schools) do
        local id=Enum.Damageclass[school]
        local _,_,amount,bonus=UnitResistance("player",id)
        if issecretvalue(amount) or issecretvalue(bonus) then return end
        local row={statIndex=index,atlas="UI-Character-Info-Resistance-"..school,
            labelText=_G["DAMAGE_SCHOOL"..(id+1)],numericValue=amount,
            valueText=PaperDollFrame_FormatBonusValue(BreakUpLargeNumbers(amount),bonus)}
        PaperDollFrame_SetResistanceTooltips(row,row.labelText,amount,"player",id)
        rows[#rows+1]=row
    end
    pane.elementData=rows
    pane.ScrollBox:SetDataProvider(CreateDataProvider(rows),ScrollBoxConstants.RetainScrollPosition)
end

local function Stats(page, class)
    -- Use a fresh instance so scrolling cannot affect CharacterFrame.
    local pane = CreateFrame("Frame", nil, page, "CharacterStatsPaneScrollBoxTemplate")
    pane:SetAllPoints(page)
    local crest = pane:CreateTexture(nil, "BACKGROUND", nil, 1)
    crest:SetAtlas("UI-Character-Info-" .. class .. "-BG", true)
    crest:SetPoint("CENTER")
    Mixin(pane, CharacterStatsPaneScrollBoxMixin)
    pane.UpdateStats=UpdatePlayerStats
    -- Several stat formatters call Show() on their target.
    local holder=CreateFrame("Frame",nil,pane)
    holder:Hide()
    pane.probe=CreateFrame("Frame",nil,holder,"CharacterStatFrameTemplate")
    pane:OnLoad()
    pane.ScrollBar:ClearAllPoints()
    pane.ScrollBar:SetPoint("TOPLEFT", pane.ScrollBox, "TOPRIGHT", 7, -12)
    pane.ScrollBar:SetPoint("BOTTOMLEFT", pane.ScrollBox, "BOTTOMRIGHT", 7, 0)
    return pane
end

-- Borrow only the selected manager. Its buttons and dialogs refer to the
-- original PaperDollFrame fields, so keep those references intact.
local function Dock(frame, parent, popup)
    local points = {}
    for i = 1, frame:GetNumPoints() do points[i] = {frame:GetPoint(i)} end
    local original, level = frame:GetParent(), frame:GetFrameLevel()
    local shown = frame:IsShown()
    frame:Hide()
    frame:ClearAllPoints()
    frame:SetParent(parent)
    frame:SetFrameLevel(parent:GetFrameLevel() + (popup and 30 or 1))
    if popup then
        frame:SetPoint("TOPRIGHT", parent, "TOPLEFT", -6, 0)
    else
        frame:SetAllPoints(parent)
    end
    return function()
        frame:Hide()
        frame:ClearAllPoints()
        frame:SetParent(original)
        frame:SetFrameLevel(level)
        for _, point in ipairs(points) do frame:SetPoint(unpack(point)) end
        frame:SetShown(shown)
    end
end

local function Sidebar(page, stage, class)
    local side = CreateFrame("Frame", nil, page)
    side:SetPoint("TOPLEFT",stage,"TOPRIGHT")
    side:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",EDGE,0)
    local bg = side:CreateTexture(nil,"BACKGROUND")
    bg:SetAtlas("UI-Character-Info-Stat-BG")
    bg:SetAllPoints(side)
    local header = CreateFrame("Frame",nil,side)
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(54)
    local stone = header:CreateTexture(nil,"BACKGROUND")
    stone:SetAtlas("UI-Character-Info-Stat-StoneBG3")
    stone:SetAllPoints(header)
    local body = CreateFrame("Frame",nil,side)
    -- Native inside borders inset one unit on the left and four on the right.
    body:SetPoint("TOPLEFT",header,"BOTTOMLEFT",3,-3)
    body:SetPoint("BOTTOMRIGHT",side,"BOTTOMRIGHT",0,2)
    local stats = Stats(body,class)
    local buttons, selected = {}, 1
    local releasePane, releasePopup
    local function Release()
        if releasePane then releasePane() end
        if releasePopup then releasePopup() end
        releasePane, releasePopup = nil,nil
    end
    local function Available(index)
        return index == 1 or (not CharacterFrame:IsShown() and PAPERDOLL_SIDEBARS[index].IsActive())
    end
    local function Refresh()
        for i, button in ipairs(buttons) do
            local enabled = Available(i)
            button:SetEnabled(enabled)
            button:SetAlpha(enabled and 1 or .5)
            button.icon:SetDesaturation(enabled and 0 or 1)
            button:SetChecked(selected == i)
        end
        SetPortraitTexture(buttons[1].icon,"player")
    end
    local function Select(index)
        if index == selected or not Available(index) then Refresh() return end
        Release()
        selected = index
        stats:SetShown(index == 1)
        if index ~= 1 then
            local pane = GetPaperDollSideBarFrame(index)
            releasePane = Dock(pane,body)
            if index == 2 then releasePopup = Dock(GearManagerPopupFrame,body,true) end
            pane:Show()
        elseif page:IsVisible() then
            stats:UpdateStats()
        end
        Refresh()
    end
    for i = 1,3 do
        local spec = PAPERDOLL_SIDEBARS[i]
        local button = CreateFrame("CheckButton",nil,header)
        buttons[i] = button
        button:SetSize(42,42)
        button:SetPoint("CENTER",header,"CENTER",(i-2)*42,0)
        local icon = button:CreateTexture(nil,"BACKGROUND")
        button.icon = icon
        icon:SetPoint("CENTER")
        if i == 2 then icon:SetSize(42,42) else icon:SetSize(36,33) end
        if i == 1 then
            icon:SetTexCoord(.03125,.96875,.03125,.96875)
        elseif spec.atlas then
            icon:SetAtlas(spec.atlas)
        else
            icon:SetTexture(spec.icon)
            icon:SetTexCoord(unpack(spec.texCoords))
        end
        local rim = button:CreateTexture(nil,"BORDER")
        rim:SetAtlas("UI-Character-Info-StatTab",true)
        rim:SetPoint("CENTER")
        local active = button:CreateTexture(nil,"OVERLAY")
        active:SetAtlas("UI-Character-Info-StatTab-Selected",true)
        active:SetPoint("CENTER")
        button:SetCheckedTexture(active)
        button:SetMotionScriptsWhileDisabled(true)
        button:SetScript("OnClick",function() Select(i) end)
        button:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(spec.name)
            if not Available(i) then
                local reason = CharacterFrame:IsShown() and "Close the Character window first." or spec.disabledTooltip
                if type(reason) == "function" then reason = reason() end
                if reason then GameTooltip:AddLine(reason,1,.4,.3,true) end
            end
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave",function() GameTooltip:Hide() end)
    end
    local function Sync()
        if not Available(selected) then Select(1) else Refresh() end
    end
    side.Reset = function() Select(1) end
    page:HookScript("OnHide",side.Reset)
    -- Observe inherited visibility without hooking the native status bar handlers.
    local observer = CreateFrame("Frame",nil,CharacterFrame)
    observer.ignoreInLayout = true
    local function VisibilityChanged()
        if page:IsVisible() then Sync() end
    end
    observer:SetScript("OnShow",VisibilityChanged)
    observer:SetScript("OnHide",VisibilityChanged)
    side.observer = observer
    side:RegisterEvent("KNOWN_TITLES_UPDATE")
    side:RegisterEvent("EQUIPMENT_SETS_CHANGED")
    side:RegisterEvent("PLAYER_LEVEL_UP")
    side:SetScript("OnEvent",function() if page:IsVisible() then Sync() end end)
    side.buttons, side.Sync = buttons, Sync
    return side, stats
end

local slots = {
    {"Head", "Head"}, {"Neck", "Neck"}, {"Shoulder", "Shoulders"}, {"Back", "Back"},
    {"Chest", "Chest"}, {"Shirt", "Shirt"}, {"Tabard", "Tabard"}, {"Wrist", "Wrists"},
    {"Hands", "Hands"}, {"Waist", "Waist"}, {"Legs", "Legs"}, {"Feet", "Feet"},
    {"Finger0", "Ring 1"}, {"Finger1", "Ring 2"}, {"Trinket0", "Trinket 1"}, {"Trinket1", "Trinket 2"},
    {"MainHand", "Main hand"}, {"SecondaryHand", "Off hand"}, {"Ranged", "Ranged"},
}

-- Quest rewards stretch horizontally. Equipment also needs a taller center,
-- so keep all four corners and the thickness of each edge at native size.
function private.EquipmentInset(button)
    local atlas="QuestItemBorder"
    local tile=C_Texture.GetAtlasInfo(atlas)
    local source=tile and (tile.file or tile.filename)
    local cap=7
    if not source or not tile.leftTexCoord or not tile.width or not tile.height
        or tile.width<=2*cap or tile.height<=2*cap then
        local bg=button:CreateTexture(nil,"BACKGROUND")
        bg:SetAtlas(atlas)
        bg:SetAllPoints(button)
        return {bg}
    end
    local function Cuts(size,original,first,last)
        local cut=(last-first)*cap/original
        return {0,cap,size-cap,size},{first,first+cut,last-cut,last}
    end
    local x,u=Cuts(button:GetWidth(),tile.width,tile.leftTexCoord,tile.rightTexCoord)
    local y,v=Cuts(button:GetHeight(),tile.height,tile.topTexCoord,tile.bottomTexCoord)
    local pieces={}
    for row=1,3 do
        for col=1,3 do
            local bg=button:CreateTexture(nil,"BACKGROUND")
            bg:SetTexture(source)
            bg:SetTexCoord(u[col],u[col+1],v[row],v[row+1])
            bg:SetPoint("TOPLEFT",x[col],-y[row])
            bg:SetSize(x[col+1]-x[col],y[row+1]-y[row])
            pieces[#pieces+1]=bg
        end
    end
    return pieces
end

local function EquippedTooltip(id)
    if GameTooltip_SuppressAutomaticCompareItem then
        GameTooltip_SuppressAutomaticCompareItem(GameTooltip)
    end
    GameTooltip:SetInventoryItem("player",id)
end

local function Slot(parent, index, spec)
    local id, empty = C_PaperDollInfo.GetInventorySlotInfo(spec[1] .. "Slot")
    local button = CreateFrame("Button", nil, parent)
    button.inventoryID = id
    local weapon = index > 16
    local width = weapon and 130 or 196
    button:SetSize(width, ROW_HEIGHT)
    if weapon then
        button:SetPoint("TOPLEFT", 9 + (index - 17) * 136, -WEAPON_HEADER - 40)
    else
        button:SetPoint("TOPLEFT", index <= 8 and 9 or 213, -FIRST_ROW - (index-1)%8 * ROW_STEP)
    end
    button.slotBackground = private.EquipmentInset(button)
    local icon = private.BazShared.ActionIcon(button, 40)
    icon:ClearAllPoints()
    icon:SetPoint("LEFT", 3, 0)
    button.icon = icon
    -- Keep the shared icon mask, with the paper doll's quality trim alone.
    icon.frame:Hide()
    if icon.slot then icon.slot:Hide() end
    local trim = button:CreateTexture(nil, "OVERLAY")
    trim:SetTexture("Interface\\Common\\WhiteIconFrame")
    trim:SetAllPoints(icon)
    button.qualityBorder = trim
    local slot = Text(button, "GameFontNormalSmall", "TOPLEFT", 49, -4, width-52)
    local name = Text(button, "GameFontHighlightSmall", "TOPLEFT", 49, -18, width-52)
    name:SetWordWrap(true)
    name:SetMaxLines(2)
    name:SetHeight(26)
    name:SetJustifyV("TOP")
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if GetInventoryItemLink("player", id) then
            EquippedTooltip(id)
        else
            GameTooltip:SetText(spec[2])
        end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    button:SetScript("OnClick", function(_,mouse)
        local link = GetInventoryItemLink("player", id)
        if link and IsModifiedClick() then HandleModifiedItemClick(link)
        elseif not InCombatLockdown() and mouse=="LeftButton" then
            if CursorHasItem() then EquipCursorItem(id)
            elseif link then PickupInventoryItem(id) end
        end
    end)
    button.actionKey=id
    private.BindClick(button,function(_,mouse)
        if mouse=="RightButton" and not IsModifiedClick() and not CursorHasItem() and GetInventoryItemLink("player",id) then
            return "item",tostring(id)
        end
    end)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnReceiveDrag", function()
        if not InCombatLockdown() and CursorHasItem() then EquipCursorItem(id) end
    end)
    button:SetScript("OnDragStart", function()
        if not InCombatLockdown() and GetInventoryItemLink("player", id) then PickupInventoryItem(id) end
    end)
    function button:Refresh()
        local link = GetInventoryItemLink("player", id)
        local quality = GetInventoryItemQuality("player", id)
        local color = quality and ITEM_QUALITY_COLORS[quality]
        local r,g,b = .54,.48,.39
        if color then r,g,b = color.r,color.g,color.b end
        if link and color and quality >= 2 then
            trim:SetVertexColor(r,g,b)
            trim:Show()
        else
            trim:Hide()
        end
        icon:SetTexture(GetInventoryItemTexture("player", id) or empty)
        icon:SetAlpha(link and 1 or .55)
        local level = link and C_Item.GetDetailedItemLevelInfo(link)
        local enchant = link and tonumber(link:match("item:%d+:(%d+)"))
        slot:SetText(spec[2] .. (level and "  " .. level or "") .. (enchant and enchant > 0 and " |cff66ff99+|r" or ""))
        name:SetText(link and (link:match("%[(.-)%]") or "…") or "Empty")
        name:SetTextColor(r,g,b)
        local current, maximum = GetInventoryItemDurability(id)
        if maximum and maximum > 0 and current then
            return current, maximum
        end
        return 0,0
    end
    return button
end

local function Condition(gear, button)
    local cell = CreateFrame("Frame", nil, gear)
    cell:SetSize(28,28)
    cell:EnableMouse(true)
    local icon = private.BazShared.ActionIcon(cell,28)
    local tint = cell:CreateTexture(nil,"ARTWORK",nil,1)
    tint:SetAllPoints(icon)
    if icon.mask then tint:AddMaskTexture(icon.mask) end
    local label = Text(cell,"GameFontHighlightSmall","TOP",0,-31)
    cell:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        EquippedTooltip(button.inventoryID)
        GameTooltip:AddLine(("Durability    %d / %d%s"):format(self.left,self.total,
            self.left == 0 and "  (Broken)" or ""),1,.82,0)
        GameTooltip:Show()
    end)
    cell:SetScript("OnLeave",function() GameTooltip:Hide() end)
    function cell:Update(left,total)
        self.left,self.total = left,total
        local pct = left == 0 and 0 or math.max(1,math.floor(100*left/total))
        local r,g,b = 1,1,1
        if pct < 25 then r,g,b = 1,.15,.1
        elseif pct < 50 then r,g,b = 1,.45,.08
        elseif pct < 75 then r,g,b = 1,.85,.1
        elseif pct < 100 then r,g,b = .25,1,.35 end
        icon:SetTexture(GetInventoryItemTexture("player",button.inventoryID))
        icon:SetDesaturated(pct < 100)
        tint:SetColorTexture(r,g,b,pct == 0 and .65 or .3)
        tint:SetShown(pct < 100)
        label:SetText(pct .. "%")
        label:SetTextColor(r,g,b)
        self:Show()
    end
    return cell
end

-- Keep the four scrollwork corners at native size as the title grows.
function private.CharacterTitle(parent,width,xOffset,y)
    local pieces={}
    local atlas="UI-Character-Info-Title"
    local tile=C_Texture.GetAtlasInfo(atlas)
    local source=tile and tile.leftTexCoord and (tile.file or tile.filename)
    if not source then
        local tex=parent:CreateTexture(nil,"ARTWORK")
        tex:SetAtlas(atlas)
        tex:SetSize(width,40)
        tex:SetPoint("TOPLEFT",xOffset,y)
        pieces[1]=tex
        function pieces:SetHeight(h) tex:SetHeight(h) end
        return pieces
    end

    -- Slice in the displayed 40-unit design space. The atlas can report a
    -- shorter native height, which would make the two end cuts overlap.
    local cap,edge=22,18
    local u,v=tile.leftTexCoord,tile.topTexCoord
    local du=(tile.rightTexCoord-u)*cap/(tile.width or 197)
    local dv=(tile.bottomTexCoord-v)*edge/40
    local us={u,u+du,tile.rightTexCoord-du,tile.rightTexCoord}
    local vs={v,v+dv,tile.bottomTexCoord-dv,tile.bottomTexCoord}
    local xs={0,cap,width-cap,width}
    for row=1,3 do
        for col=1,3 do
            local tex=parent:CreateTexture(nil,"ARTWORK")
            tex:SetTexture(source)
            tex:SetTexCoord(us[col],us[col+1],vs[row],vs[row+1])
            tex:SetSize(xs[col+1]-xs[col],edge)
            if row==1 then
                tex:SetPoint("TOPLEFT",parent,"TOPLEFT",xOffset+xs[col],y)
            else
                tex:SetPoint("TOPLEFT",pieces[#pieces-2],"BOTTOMLEFT")
            end
            pieces[#pieces+1]=tex
        end
    end
    function pieces:SetHeight(h)
        for i=4,6 do self[i]:SetHeight(math.max(1,h-2*edge)) end
    end
    pieces:SetHeight(40)
    return pieces
end

-- All six left panes share the same outer rail and edge-to-edge leather.
function private.CharacterPane(page,withHeader)
    local pane = CreateFrame("Frame",nil,page)
    pane.leftEdge=-EDGE
    pane:SetWidth(GEAR_WIDTH)
    pane:SetPoint("TOPLEFT")
    pane:SetPoint("BOTTOMLEFT")
    local bg = pane:CreateTexture(nil,"BACKGROUND")
    bg:SetAtlas("UI-Character-Info-Stat-BG")
    bg:SetPoint("TOPLEFT",pane.leftEdge,0)
    bg:SetPoint("BOTTOMRIGHT")
    if withHeader then
        pane.headerArt=private.Panels.Header(pane)
        pane.headerArt:ClearAllPoints()
        pane.headerArt:SetPoint("TOPLEFT",bg,"TOPLEFT")
        pane.headerArt:SetPoint("TOPRIGHT",bg,"TOPRIGHT")
    end
    return pane
end

local function Equipment(page)
    local gear=private.CharacterPane(page)
    for i, title in ipairs({"Equipment", "Weapons"}) do
        local y=i == 1 and -8 or -WEAPON_HEADER
        private.CharacterTitle(gear,GEAR_WIDTH-6,3,y)
        local label = gear:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        label:SetPoint("CENTER",gear,"TOP",0,y-19)
        label:SetText(title)
    end
    local buttons = {}
    for i, spec in ipairs(slots) do buttons[i] = Slot(gear,i,spec) end
    local summary = host.Theme.FontString(gear,"OVERLAY","GameFontNormal")
    local pieces = {}
    function gear:Refresh()
        local current, maximum, count = 0,0,0
        for _,button in ipairs(buttons) do
            local value, cap = button:Refresh()
            current, maximum = current + value, maximum + cap
            if cap > 0 then
                button.condition = button.condition or Condition(self,button)
                button.condition:Update(value,cap)
                count = count + 1
                pieces[count] = button.condition
            elseif button.condition then
                button.condition:Hide()
            end
        end
        summary:ClearAllPoints()
        summary:SetPoint("CENTER",self,"TOP",0,count > 0 and -STAGE_SIZE-21 or -FOOTER_CENTER)
        if count > 0 then
            local step = math.min(40,math.floor((GEAR_WIDTH-20)/count))
            for i = 1,count do
                local cell = pieces[i]
                cell:ClearAllPoints()
                cell:SetPoint("TOP",self,"TOP",(i-(count+1)/2)*step,-STAGE_SIZE-38)
            end
        end
        local percent = maximum > 0 and math.floor(current*100/maximum+.5)
        local _, equipped = GetAverageItemLevel()
        local level = equipped and equipped > 0 and ("Item level   |cffffffff%d|r      •      "):format(equipped+.5) or ""
        summary:SetText(level .. "Durability   |cffffffff" .. (percent and percent .. "%" or "—") .. "|r")
    end
    gear.slots, gear.summary = buttons, summary
    return gear
end

local function ExperienceBar(stage)
    local bar = private.BazSkin.CreateProgressBar(stage,STAGE_SIZE-40,{fontFactory=host.Theme.FontString})
    bar:SetPoint("TOP",stage,"BOTTOM",0,-55)
    function bar:Refresh()
        local now, cap = UnitXP("player"), UnitXPMax("player")
        self:SetShown(cap > 0)
        if cap <= 0 then return end
        local bonus = GetXPExhaustion() or 0
        local suffix = bonus > 0 and ("   •   Rested XP  %d"):format(bonus) or ""
        local caption = ("|cffffd474XP|r   %d / %d   (%d%%)"):format(now,cap,math.floor(now*100/cap+.5))
        self:SetProgress(now/cap,caption..suffix,bonus/cap)
    end
    return bar
end

local scenes = {
    MAGE = {"MageSanctuary", .52,.73,1},
    WARRIOR = {"Warrior", .96,.68,.5},
    PALADIN = {"Paladin", 1,.86,.59},
    HUNTER = {"Hunter", .65,.85,.94},
    ROGUE = {"Rogue", .4,.83,.82},
    PRIEST = {"Priest", .82,.75,1},
    SHAMAN = {"Shaman", .48,.82,1},
    WARLOCK = {"Warlock", .54,.87,.48},
    DRUID = {"Druid", .45,.9,.84},
    TAUREN_DRUID = {"TaurenDruid", 1,.8,.62},
}

-- Each entry is a menu key, label, and 200 x 512 cell on its sheet.
local homelands={
    Alliance={
        {"human","Stormwind",0,"Kingdoms"}, {"lordaeron","Lordaeron",1,"Kingdoms"},
        {"gilneas","Gilneas",2,"Kingdoms"}, {"kultiras","Kul Tiras",3,"Kingdoms"},
        {"stromgarde","Stromgarde",4,"Kingdoms"}, {"dalaran","Dalaran",5,"Kingdoms"},
        {"alterac","Alterac",6,"Kingdoms"}, {"dwarf","Ironforge",1},
        {"gnome","Gnomeregan",3}, {"nightelf","Darnassus",2}, {"highorder","High Order Skyborne",4},
    },
    Horde={
        {"orc","Orgrimmar",5}, {"undead","Undercity",6}, {"tauren","Thunder Bluff",7},
        {"troll","Darkspear Isles",8}, {"windshaper","Windshaper Skyborne",9},
    },
}
local menus={}
for _,faction in ipairs({"Alliance","Horde","Neutral"}) do
    local menu={values={auto="Automatic",none="None"},order={"auto","none"},art={}}
    for _,entry in ipairs(homelands[faction] or {}) do
        local key=entry[1]
        menu.values[key]=entry[2]
        menu.order[#menu.order+1]=key
        menu.art[key]=entry
    end
    menus[faction]=menu
end
local function Menu()
    return menus[UnitFactionGroup("player")] or menus.Neutral
end
local function Homeland()
    local saved=host:Get("homelands")
    local id=UnitGUID and UnitGUID("player")
    local key=id and saved and saved[id]
    if not key and host:Get("characterStandard")=="none" then key="none" end
    return Menu().values[key] and key or "auto"
end
private.homelandOption={
    desc="Automatic uses your race. Choose a homeland for this character's left banner. The right banner follows your faction.",
    values=function() return Menu().values end,
    sorting=function() return Menu().order end,
    get=Homeland,
    set=function(_,key)
        local id=UnitGUID and UnitGUID("player")
        if not id or not Menu().values[key] then return end
        local saved=host:Get("homelands") or {}
        saved[id]=key
        host:Set("homelands",saved)
    end,
}
local function PlayerStandard()
    local name,token = UnitRace("player")
    local race = (token or name or ""):lower():gsub("[^a-z]","")
    if race:find("skyborne",1,true) or (name or ""):lower():find("skyborne",1,true) then
        local faction = UnitFactionGroup("player")
        if faction=="Horde" then return "windshaper" end
        if faction=="Alliance" then return "highorder" end
        return nil
    end
    return race=="scourge" and "undead" or race
end

-- Support center, top, length, and inward slope of the crossbar.
local mounts = {
    MageSanctuary={74,70,193,.15}, Warrior={76,54,201,.17}, Druid={62,54,180,.10},
    Warlock={77,57,188,.18}, Paladin={77,58,178,.23}, Shaman={63,91,184,.20},
    Rogue={49,55,157,.19}, TaurenDruid={31,126,151,.16}, Hunter={72,61,181,.12}, Priest={75,47,205,.16},
}

-- The inner edge recedes toward the arch. Keep the cloth nearly vertical
-- and mirror the perspective without flipping either embroidered crest.
local function CantBanner(banner,side,slope)
    if not banner.SetVertexOffset then return end
    local width=banner:GetWidth()
    local rise=width*slope*side/2
    local inset=width*.045
    banner:SetVertexOffset(1, inset, rise)
    banner:SetVertexOffset(2, inset+side*3, -rise*.45)
    banner:SetVertexOffset(3,-inset,-rise)
    banner:SetVertexOffset(4,-inset+side*3, rise*.45)
end

-- Temporary calibration controls. Only the positions persist across reloads.
local function Pin(banner,stage,x,y)
    banner:ClearAllPoints()
    banner:SetPoint("TOP",stage,"TOPLEFT",x,-y)
end

local function BannerHandle(stage,model,banner,index)
    local handle=CreateFrame("Frame",nil,stage)
    handle:SetFrameLevel(model:GetFrameLevel()+3)
    handle:SetAllPoints(banner)
    handle:EnableMouse(true)
    handle:Hide()
    local startX,startY,x,y,scene
    local function Move()
        local mx,my=GetCursorPosition()
        local scale=stage:GetEffectiveScale()
        local margin=banner:GetWidth()/2
        local px=math.max(margin,math.min(STAGE_SIZE-margin,x+(mx-startX)/scale))
        local py=math.max(8,math.min(STAGE_SIZE-banner:GetHeight()-4,y-(my-startY)/scale))
        Pin(banner,stage,px,py)
        return px,py
    end
    local function Stop()
        handle:SetScript("OnUpdate",nil)
        scene=nil
    end
    handle:SetScript("OnHide",Stop)
    handle:SetScript("OnMouseDown",function(_,button)
        if button~="LeftButton" then return end
        startX,startY=GetCursorPosition()
        x,y=select(4,banner:GetPoint(1))
        y=-y
        scene=stage.bannerScene
        handle:SetScript("OnUpdate",Move)
    end)
    handle:SetScript("OnMouseUp",function(_,button)
        if button~="LeftButton" or not scene then return end
        local px,py=Move()
        local saved=host:Get("bannerPositions") or {}
        saved[scene]=saved[scene] or {}
        saved[scene][index]={x=px,y=py}
        Stop()
        host:Set("bannerPositions",saved)
    end)
    return handle
end

host:AddCommand("banners","toggle banner placement, next, prev or reset",function(arg)
    if not host:OpenTab("character") then return end
    local stage=host.Window.pages.character.stage
    arg=(arg or ""):lower()
    if arg=="reset" then
        local saved=host:Get("bannerPositions") or {}
        if stage.bannerScene then saved[stage.bannerScene]=nil end
        host:Set("bannerPositions",saved)
        return host:Print("Reset this background's banner positions.")
    end
    local cycle=arg=="next" or arg=="prev"
    stage.editBanners=cycle or not stage.editBanners
    if cycle then
        local order={"MAGE","WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","WARLOCK","DRUID","TAUREN_DRUID"}
        for i,key in ipairs(order) do
            if scenes[key][1]==stage.bannerScene then
                stage.previewScene=order[(i-1+(arg=="next" and 1 or -1))%#order+1]
                break
            end
        end
    end
    if not stage.editBanners then stage.previewScene=nil end
    stage:RefreshBanners()
    if stage.editBanners and not stage.bannerHandles[1]:IsShown() then
        stage.editBanners=false
        stage.previewScene=nil
        stage:RefreshBanners()
        return host:Print("Select a Homeland in Character settings to show banners first.")
    end
    host:Print(stage.editBanners and "Drag either banner to place it. Release to save. /bazui banners to finish." or "Banner placement off.")
end)

local function Backdrop(stage, art, class, model)
    local _, race = UnitRace("player")
    if class == "DRUID" and (race == "Tauren" or
        (race ~= "NightElf" and UnitFactionGroup and UnitFactionGroup("player") == "Horde")) then
        class = "TAUREN_DRUID"
    end
    local root = "Interface\\AddOns\\BazUI\\"
    stage.standards={}
    stage.bannerHandles={}
    local function Dress(scene)
        for _,handle in ipairs(stage.bannerHandles) do handle:Hide() end
        stage.bannerScene=scene and scene[1]
        local positions=(host:Get("bannerPositions") or {})[stage.bannerScene]
        local choice=Homeland()
        if choice=="auto" then choice=PlayerStandard() end
        local entry=Menu().art[choice]
        local mount=scene and mounts[scene[1]]
        if not mount or not entry then
            for _,banner in ipairs(stage.standards) do banner:Hide() end
            return
        end
        local edge,top,height,slope=unpack(mount)
        local faction=UnitFactionGroup("player")
        local slot=entry[3]
        for i=1,2 do
            local banner=stage.standards[i]
            if not banner then
                banner=stage:CreateTexture(nil,"BACKGROUND",nil,1)
                stage.standards[i]=banner
                stage.bannerHandles[i]=BannerHandle(stage,model,banner,i)
            end
            local sheet=i==1 and (entry[4] or "Standards") or "Factions"
            banner:SetTexture(root.."CharacterArt\\"..sheet..".tga")
            local pin=positions and positions[i]
            Pin(banner,stage,pin and pin.x or (i==1 and edge or STAGE_SIZE-edge),pin and pin.y or top)
            if i==1 then
                banner:SetSize(height*200/512,height)
                banner:SetTexCoord((slot*200+.5)/2048,(slot*200+199.5)/2048,.5/512,511.5/512)
                banner:Show()
            else
                local x=faction=="Horde" and 256 or 0
                banner:SetSize(height/2,height)
                banner:SetTexCoord((x+.5)/512,(x+255.5)/512,.5/512,511.5/512)
                banner:SetShown(faction=="Alliance" or faction=="Horde")
            end
            CantBanner(banner,i==1 and 1 or -1,slope)
            stage.bannerHandles[i]:SetShown(stage.editBanners==true and banner:IsShown())
        end
    end
    -- A sibling above the 3D viewport keeps the near bank in front of the boots.
    local overlay = CreateFrame("Frame", nil, stage)
    overlay:SetAllPoints(stage)
    overlay:SetFrameLevel(model:GetFrameLevel()+1)
    overlay:EnableMouse(false)
    local frontOpacity = .4
    local frontLoopSeconds = 15
    local mist, front = {phase=0}, {phase=23}
    stage.mist, stage.frontMist = mist, front
    local elapsed, showFront = 0, false
    -- Blender packs the first eight frames along the bottom row.
    local function Tile(texture, index)
        local x, y = (index % 8)/8, (7 - math.floor(index/8))/8
        local dx, dy = .5/2048, .5/1024
        texture:SetTexCoord(x+dx, x+.125-dx, y+dy, y+.125-dy)
    end
    local function Advance(bank, dt, seconds, opacity)
        local phase = (bank.phase + dt * 64/seconds) % 64
        bank.phase = phase
        local frame = math.floor(phase)
        if bank.previous ~= frame then
            Tile(bank[1], frame)
            Tile(bank[2], (frame+1)%64)
            bank.previous = frame
        end
        local mix = phase - frame
        bank[1]:SetAlpha(opacity*(1-mix))
        bank[2]:SetAlpha(opacity*mix)
    end
    local function Animate(_, dt)
        elapsed = elapsed + dt
        if elapsed < 1/30 then return end
        Advance(mist, elapsed, 12, .15)
        if showFront then Advance(front, elapsed, frontLoopSeconds, frontOpacity) end
        elapsed = 0
    end
    local function Prepare(bank, parent, scene, width, height, bottom)
        for i = 1, 2 do
            if not bank[i] then
                local layer = parent:CreateTexture(nil,"BACKGROUND",nil,i+1)
                layer:SetTexture(root.."CharacterArt\\Mist.tga")
                layer:SetBlendMode("ADD")
                layer:SetSize(width,height)
                layer:SetPoint("BOTTOM",stage,"BOTTOM",0,bottom)
                bank[i] = layer
            end
            bank[i]:SetVertexColor(scene[2],scene[3],scene[4])
            bank[i]:Show()
        end
    end
    local function Refresh(key)
        if key=="characterScene" or key=="*" then stage.previewScene=nil end
        if key=="bannerPositions" then Dress(scenes[stage.bannerSceneKey]); return end
        if key ~= "*" and key ~= "characterScene" and key ~= "homelands"
            and key ~= "animatedMist" and key ~= "foregroundMist" and key~="preview" then return end
        local selected=stage.previewScene or host:Get("characterScene")
        stage.bannerSceneKey=scenes[selected] and selected or class
        local scene=scenes[stage.bannerSceneKey]
        Dress(scene)
        if scene then
            local folder = scene == scenes.MAGE and "" or "CharacterArt\\"
            art:SetTexture(root..folder..scene[1]..".tga")
        else
            art:SetAtlas("UI-Character-Info-General-BG")
        end
        local enabled = scene and host:Get("animatedMist")
        showFront = enabled and host:Get("foregroundMist")
        if not showFront then overlay:Hide() end
        if not enabled then
            stage:SetScript("OnUpdate", nil)
            for _, layer in ipairs(mist) do layer:Hide() end
            return
        end
        Prepare(mist, stage, scene, 410,165,120)
        Advance(mist, 0, 12, .15)
        if showFront then
            Prepare(front, overlay, scene, 476,165,78)
            Advance(front, 0, frontLoopSeconds, frontOpacity)
            overlay:Show()
        end
        stage:SetScript("OnUpdate", Animate)
    end
    function stage:RefreshBanners() Refresh("preview") end
    host:OnSettingChanged(Refresh)
    Refresh("*")
end

-- Offsets in stage units, independent of the selected artwork and banners.
-- Scale the viewport about its bottom center to keep the feet near the dais.
local modelProfiles = {
    dwarf = {x=-6, y=21},
    gnome = {scale=.92},
}

local function PlaceModel(stage,model)
    local name,token=UnitRace("player")
    local race=(token or name or ""):lower()
    if stage.modelRace==race then return end
    stage.modelRace=race
    local profile=modelProfiles[race] or {}
    local x,y=profile.x or 0,profile.y or 0
    local shrink=1-(profile.scale or 1)
    local inset=(STAGE_SIZE-14-6)*shrink/2
    local top=(STAGE_SIZE-58-48)*shrink
    model:ClearAllPoints()
    model:SetPoint("TOPLEFT",stage,"TOPLEFT",14+x+inset,-58+y-top)
    model:SetPoint("BOTTOMRIGHT",stage,"BOTTOMRIGHT",-6+x-inset,48+y)
end

local function Stage(page, class)
    local stage = CreateFrame("Frame", nil, page)
    stage:SetSize(STAGE_SIZE, STAGE_SIZE)
    stage:SetPoint("TOPLEFT", GEAR_WIDTH, 0)
    local art = stage:CreateTexture(nil,"BACKGROUND")
    art:SetAllPoints(stage)
    local function FooterLabel(font, offset)
        local label = host.Theme.FontString(stage, "OVERLAY", font)
        label:SetPoint("TOP", stage, "BOTTOM", 0, -offset)
        label:SetWidth(STAGE_SIZE - 40)
        label:SetJustifyH("CENTER")
        label:SetWordWrap(false)
        return label
    end
    stage.nameLabel = FooterLabel("GameFontNormalLarge", 9)
    stage.identityLabel = FooterLabel("GameFontHighlight", 33)
    local model = CreateFrame("PlayerModel", nil, stage)
    Backdrop(stage, art, class, model)
    -- Cool reflected light from the sanctuary with a softer overhead key.
    local sanctuaryLight = class == "MAGE" and {
        omnidirectional = false, point = CreateVector3D(-.8, .28, -.53),
        ambientIntensity = .45, ambientColor = CreateColor(.74, .81, 1),
        diffuseIntensity = .56, diffuseColor = CreateColor(.94, .96, 1),
    }
    PlaceModel(stage,model)
    model:EnableMouse(true)
    model:EnableMouseWheel(false)
    local facing, lastX = math.rad(15), nil
    local function Stop(self)
        self:SetScript("OnUpdate", nil)
    end
    model:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            lastX = GetCursorPosition()
            self:SetScript("OnUpdate", function(m)
                if not IsMouseButtonDown("LeftButton") then Stop(m) return end
                local x = GetCursorPosition()
                facing = facing + (x-lastX) * .012 / m:GetEffectiveScale()
                lastX = x
                m:SetFacing(facing)
            end)
        end
    end)
    model:SetScript("OnMouseUp", Stop)
    model:SetScript("OnHide", Stop)
    stage.xp = ExperienceBar(stage)
    function stage:UpdateIdentity()
        local title = UnitPVPName and UnitPVPName("player") or UnitName("player")
        self.nameLabel:SetText(title)
        local details = ("Level %d  •  %s %s"):format(UnitLevel("player"),UnitRace("player"),UnitClass("player"))
        local group = GetGuildInfo("player")
        self.identityLabel:SetText(details .. (group and "  •  |cffffd474<" .. group .. ">|r" or ""))
        self.xp:Refresh()
    end
    function stage:UpdateModel()
        PlaceModel(self,model)
        model:SetUnit("player")
        model:SetCamDistanceScale(1.09)
        model:SetPortraitZoom(0)
        model:SetFacing(facing)
        if sanctuaryLight then
            model:SetLight(true, sanctuaryLight)
            model:SetDesaturation(.15)
        end
    end
    stage.art, stage.model = art, model
    return stage
end

-- Only Equipment continues the stage rail through the left divider.
-- Parent the fitting to the gear pane so it disappears with that rail.
local function RailFitting(gear,divider)
    local fitting=CreateFrame("Frame",nil,gear)
    fitting:SetSize(12,12)
    -- Align with the bright rails inside the shadowed divider textures.
    fitting:SetPoint("CENTER",divider,"TOP",.5,1.5-STAGE_SIZE)
    fitting:SetFrameLevel(divider:GetFrameLevel()+1)
    local function Diamond(layer,size,y,r,g,b)
        local tex=fitting:CreateTexture(nil,"OVERLAY",nil,layer)
        tex:SetSize(size,size)
        tex:SetPoint("CENTER",0,y)
        tex:SetColorTexture(r,g,b,1)
        local half=size/2
        tex:SetVertexOffset(1,half,0)
        tex:SetVertexOffset(2,0,half)
        tex:SetVertexOffset(3,0,-half)
        tex:SetVertexOffset(4,-half,0)
    end
    Diamond(0,12,0,.055,.028,.012)
    Diamond(1,10,0,.39,.22,.09)
    Diamond(2,9,.5,.83,.60,.30)
    Diamond(3,7,0,.19,.10,.04)
    Diamond(4,5,0,.54,.31,.11)
    Diamond(5,3,.5,.91,.69,.37)
    return fitting
end

function host.BuildCharacterPage(page)
    local _, class = UnitClass("player")
    -- Carry the artwork up under the header ornament and down to the inner rim.
    page:ClearAllPoints()
    page:SetPoint("TOPLEFT",host.Window.divider,"TOPLEFT",10,-4)
    page:SetPoint("BOTTOMRIGHT",host.Window.frame,"BOTTOMRIGHT",-12,4)
    local backing = page:CreateTexture(nil,"BACKGROUND")
    backing:SetColorTexture(.055,.043,.04,1)
    backing:SetPoint("TOPLEFT",-EDGE,0)
    backing:SetPoint("BOTTOMRIGHT",EDGE,0)
    local gear, stage = Equipment(page), Stage(page,class)
    local side, stats = Sidebar(page,stage,class)
    page.sidebar = side
    page.gear, page.stage, page.stats = gear, stage, stats
    for _, pane in ipairs({gear, stage}) do
        local line = host:CreateWindowDivider(pane, host.Window.frame.NineSlice.TopEdge)
        line:SetPoint("LEFT",pane,"TOPLEFT",pane == gear and -EDGE or 0,-STAGE_SIZE)
        line:SetPoint("RIGHT",pane,"TOPRIGHT",0,-STAGE_SIZE)
    end
    -- Both panes share the header and bottom rail anchors through the page.
    page.leftDivider = host:CreateVerticalDivider(page,gear,"RIGHT")
    page.rightDivider = host:CreateVerticalDivider(page,side)
    page.leftDivider:SetFrameLevel(page:GetFrameLevel()+5)
    page.rightDivider:SetFrameLevel(page:GetFrameLevel()+5)
    gear.railFitting=RailFitting(gear,page.leftDivider)
    local gearDirty, modelDirty, statsDirty, identityDirty
    local function Update()
        page:SetScript("OnUpdate",nil)
        if gearDirty then gear:Refresh() end
        if modelDirty then stage:UpdateModel() end
        if identityDirty then stage:UpdateIdentity() end
        if statsDirty and side:IsShown() and stats:IsShown() then stats:UpdateStats() end
        gearDirty, modelDirty, statsDirty, identityDirty = false,false,false,false
    end
    page:SetScript("OnShow", function()
        side.Sync()
        gearDirty, modelDirty, statsDirty, identityDirty = true,true,true,true
        Update()
    end)
    host.AttachCharacterModes(page)
    for _, event in ipairs({"PLAYER_EQUIPMENT_CHANGED","UPDATE_INVENTORY_DURABILITY",
        "PLAYER_LEVEL_UP","PLAYER_XP_UPDATE","UPDATE_EXHAUSTION","PLAYER_GUILD_UPDATE",
        "COMBAT_RATING_UPDATE","PLAYER_DAMAGE_DONE_MODS","PLAYER_ENTERING_WORLD","PLAYER_REGEN_ENABLED"}) do
        page:RegisterEvent(event)
    end
    for _, event in ipairs({"UNIT_STATS","UNIT_DAMAGE","UNIT_RESISTANCES","UNIT_SPELL_HASTE",
        "UNIT_MAXHEALTH","UNIT_MAXPOWER","UNIT_AURA","UNIT_MODEL_CHANGED","UNIT_NAME_UPDATE"}) do
        page:RegisterUnitEvent(event,"player")
    end
    page:SetScript("OnEvent",function(_,event)
        if not page:IsVisible() then return end
        local world = event == "PLAYER_ENTERING_WORLD"
        local equipped = event == "PLAYER_EQUIPMENT_CHANGED"
        gearDirty = gearDirty or equipped or world or event == "UPDATE_INVENTORY_DURABILITY"
        modelDirty = modelDirty or equipped or world or event == "UNIT_MODEL_CHANGED"
        identityDirty = identityDirty or world or event == "PLAYER_LEVEL_UP" or event == "PLAYER_GUILD_UPDATE"
            or event == "PLAYER_XP_UPDATE" or event == "UPDATE_EXHAUSTION" or event == "UNIT_NAME_UPDATE"
        statsDirty = true
        page:SetScript("OnUpdate",Update)
    end)
end
