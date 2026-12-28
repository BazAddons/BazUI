-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazLib shared services
--
-- Part of BazLib (github.com/BazAddons/BazLib). Edit it there, then run
-- sync.py to copy it into each addon; never edit an addon's copy.
--
-- Unlike BazSettings and BazLauncher, which each addon keeps privately,
-- these services are shared: every Baz addon ships this file, and whichever
-- copy is newest runs for all of them. That way two addons asking for the
-- same thing (a mark on the best quest reward, say) get it drawn once.
--
-- Nobody downloads anything for this: it lives in each addon's own folder.
-- An addon on its own simply runs its own copy.
--
-- Rules for changing this file:
--   * Raise VERSION whenever behavior changes.
--   * State lives in tables that a newer copy takes over (lib.state); a
--     newer copy replaces the functions but keeps the state.
--   * Anything hooked once (hooksecurefunc, events) is hooked through a
--     stub that looks the method up on the current lib each time, so a
--     newer copy's method is the one that runs.
---------------------------------------------------------------------------
local addonName, private = ...
local VERSION = 19

local lib = _G.BazLibShared
if lib and (lib.version or 0) >= VERSION then
    if private then private.BazShared = lib end
    return
end
lib = lib or {}
lib.version = VERSION
lib.state = lib.state or {}
_G.BazLibShared = lib
if private then private.BazShared = lib end

local function Readable(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end
lib.Readable = Readable

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

---------------------------------------------------------------------------
-- Quest rewards
--
-- When a quest offers a choice of rewards:
--   worth   - the choice that sells to a vendor for the most gets a gold
--             coin in its top-left corner.
--   upgrade - a choice with a higher item level than what you wear in that
--             slot gets a green arrow in its top-right corner.
-- Each mark shows when any registered addon asks for it. Works when
-- handing in, in the quest log and on the map.
--
--   lib.QuestRewards:Register(addonName, { worth = fn, upgrade = fn })
--     fn() returns whether that addon wants the mark right now (its
--     setting). Call lib.QuestRewards:Refresh() when a setting changes.
---------------------------------------------------------------------------

local Rewards = lib.QuestRewards or {}
lib.QuestRewards = Rewards
lib.state.rewardWants = lib.state.rewardWants or {}

local COIN_ATLAS, COIN_FILE = "coin-gold-20x20", "Interface\\MoneyFrame\\UI-GoldIcon"
local ARROW_ATLAS = "bags-greenarrow"

function Rewards:Register(addonName, wants)
    lib.state.rewardWants[addonName] = wants
    self:Refresh()
end

function Rewards:Wants(mark)
    for _, wants in pairs(lib.state.rewardWants) do
        local fn = wants[mark]
        if fn and fn() then return true end
    end
    return false
end

-- Link, count and whether you can use it, for one choice.
local function ChoiceInfo(button, questLog)
    local id = button:GetID()
    local link, count, usable
    if questLog then
        link = GetQuestLogItemLink and GetQuestLogItemLink("choice", id)
        if GetQuestLogChoiceInfo then
            local _, _, number, _, isUsable = GetQuestLogChoiceInfo(id)
            count, usable = number, isUsable
        end
    else
        link = GetQuestItemLink and GetQuestItemLink("choice", id)
        if GetQuestItemInfo then
            local _, _, number, _, isUsable = GetQuestItemInfo("choice", id)
            count, usable = number, isUsable
        end
    end
    return Readable(link), Readable(count), Readable(usable)
end

-- What one choice sells for: its sell price times how many you get. nil
-- while the game is still loading the item; it then sends
-- GET_ITEM_INFO_RECEIVED and the panel is checked again.
local function Worth(link, count)
    if type(link) ~= "string" then return nil end
    local price = Readable(select(11, C_Item.GetItemInfo(link)))
    if type(price) ~= "number" then return nil end
    return price * math.max(1, tonumber(count) or 1)
end

-- Equipment slots each kind of item goes in.
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_BODY = { 4 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 },
    INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 },
    INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16, 17 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 },
    INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

local function ItemLevel(link)
    if not link then return 0 end
    local level = C_Item.GetDetailedItemLevelInfo and Readable(C_Item.GetDetailedItemLevelInfo(link))
    if type(level) ~= "number" then level = Readable(select(4, C_Item.GetItemInfo(link))) end
    return tonumber(level) or 0
end

-- { level, current } when this item beats what you wear in its slot (the
-- weaker of two, for rings, trinkets and dual-wielded weapons); nil otherwise.
-- false while the item is still loading.
local function Upgrade(link, usable)
    if type(link) ~= "string" or not usable then return nil end
    local equipLoc = Readable(select(9, C_Item.GetItemInfo(link)))
    if equipLoc == nil then return false end
    local slots = SLOTS[equipLoc]
    -- An empty off-hand only counts if the player can put a weapon there.
    if equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONOFFHAND" then
        if not (CanDualWield and Readable(CanDualWield())) then
            if equipLoc == "INVTYPE_WEAPONOFFHAND" then return nil end
            slots = SLOTS.INVTYPE_WEAPONMAINHAND
        end
    end
    if not slots then return nil end
    local level = ItemLevel(link)
    if level <= 0 then return nil end
    local current
    for _, slot in ipairs(slots) do
        local worn = ItemLevel(Readable(GetInventoryItemLink("player", slot)))
        current = current and math.min(current, worn) or worn
    end
    if level > current then return { level = level, current = current } end
    return nil
end

local function Corner(button, key, point, setup)
    local mark = button[key]
    if not mark then
        local icon = button.Icon or button.icon or _G[(button:GetName() or "") .. "IconTexture"]
        mark = button:CreateTexture(nil, "OVERLAY", nil, 7)
        mark:SetSize(16, 16)
        mark:SetPoint(point, icon or button, point, point == "TOPLEFT" and -3 or 3, 3)
        setup(mark)
        button[key] = mark
    end
    return mark
end

local function HookTooltip(button)
    if button.bazRewardTooltip then return end
    button.bazRewardTooltip = true
    button:HookScript("OnEnter", function(self)
        local current = _G.BazLibShared and _G.BazLibShared.QuestRewards
        if current and current.AddTooltip then current:AddTooltip(self) end
    end)
end

function Rewards:AddTooltip(button)
    if not GameTooltip:IsOwned(button) then return end
    local added
    if button.bazWorth then
        GameTooltip:AddLine("|TInterface\\MoneyFrame\\UI-GoldIcon:0|t Worth the most - sells for "
            .. GetMoneyString(button.bazWorth), 1, 0.82, 0)
        added = true
    end
    if button.bazUpgrade then
        GameTooltip:AddLine(("Upgrade: item level %d (you wear %d)"):format(button.bazUpgrade.level, button.bazUpgrade.current), 0.1, 1, 0.1)
        added = true
    end
    if added then GameTooltip:Show() end
end

---------------------------------------------------------------------------
-- Tooltip placement
--
--   lib.TooltipOwner(tip, owner[, beside])   owns the tooltip and puts it above the
--     owner, or below when there is more room there, so it never lands on
--     what you are pointing at. A frame near the top of the screen would
--     otherwise have its tooltip pushed back down over it.
---------------------------------------------------------------------------

function lib.TooltipOwner(tip, owner, beside)
    -- beside (or owner.tooltipBeside): a panel to open the tooltip next to,
    -- on whichever side has more room, level with the owner, so a control
    -- inside a large panel doesn't get its tooltip over the panel.
    beside = beside or owner.tooltipBeside
    if type(beside) == "table" and beside.GetLeft then
        local left, right, top = beside:GetLeft(), beside:GetRight(), beside:GetTop()
        local ownerTop = owner:GetTop()
        if left and right and top and ownerTop then
            local scale = beside:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local roomLeft = left * scale
            local roomRight = UIParent:GetRight() - right * scale
            tip:SetOwner(owner, "ANCHOR_NONE")
            tip:ClearAllPoints()
            if roomRight >= roomLeft then
                tip:SetPoint("TOPLEFT", beside, "TOPRIGHT", 6, ownerTop - top)
            else
                tip:SetPoint("TOPRIGHT", beside, "TOPLEFT", -6, ownerTop - top)
            end
            return
        end
    end
    local top, bottom = owner:GetTop(), owner:GetBottom()
    local screen = UIParent:GetTop()
    local anchor = "ANCHOR_TOP"
    if top and bottom and screen then
        local scale = owner:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local above = screen - top * scale
        local below = bottom * scale
        if above < 150 and below > above then anchor = "ANCHOR_BOTTOM" end
    end
    tip:SetOwner(owner, anchor)
end

---------------------------------------------------------------------------
-- Action button icons
--
--   lib.ActionIcon(parent, size)   an icon framed like an action button,
--     the same art BazBars' buttons wear: the slot behind, the icon clipped
--     to the frame's rounded corners, and the frame over it. Centered on
--     parent; returns the icon texture, with .frame, .slot and .mask on it.
--     Where the client has no action bar art, it falls back to the old
--     quick slot ring.
---------------------------------------------------------------------------

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

function lib.ActionIcon(parent, size)
    local scale = size / 45                  -- the action button is 45 square
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size, size)
    icon:SetPoint("CENTER", parent, "CENTER")
    if HasAtlas("UI-HUD-ActionBar-IconFrame") then
        local slot = parent:CreateTexture(nil, "BACKGROUND")
        slot:SetAtlas("UI-HUD-ActionBar-IconFrame-Background")
        slot:SetAllPoints(icon)
        local mask = parent:CreateMaskTexture()
        mask:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask", false, nil, nil, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        -- The mask art is 64 square with the button's 45 square window in
        -- its middle, so it is drawn larger than the icon, as Blizzard does.
        mask:SetSize(64 * scale, 64 * scale)
        mask:SetPoint("CENTER", icon, "CENTER")
        icon:AddMaskTexture(mask)
        local frame = parent:CreateTexture(nil, "OVERLAY")
        frame:SetAtlas("UI-HUD-ActionBar-IconFrame")
        frame:SetSize(46 * scale, 45 * scale)
        frame:SetPoint("TOPLEFT", icon, "TOPLEFT")
        icon.slot, icon.mask, icon.frame = slot, mask, frame
    else
        icon:SetTexCoord(.08, .92, .08, .92)
        local frame = parent:CreateTexture(nil, "OVERLAY")
        frame:SetTexture("Interface\\Buttons\\UI-Quickslot2")
        frame:SetSize(size * 58 / 34, size * 58 / 34)
        frame:SetPoint("CENTER", icon, "CENTER")
        icon.frame = frame
    end
    return icon
end

---------------------------------------------------------------------------
-- Upgrades
--
-- The same check and green arrow anywhere an item is shown: quest rewards
-- above, and bag slots in BazBags.
--
--   lib.Upgrades.Check(link [, usable])  { level, current }, nil, or false
--     while the item is loading. Without usable, asks the game whether
--     you can use the item at all (armor type, class, level).
--   lib.Upgrades.Mark(button, upgrade)   shows or hides the arrow in the
--     button's top-right corner, with a tooltip line saying why.
---------------------------------------------------------------------------

local Upgrades = lib.Upgrades or {}
lib.Upgrades = Upgrades

function Upgrades.Check(link, usable)
    if type(link) ~= "string" or not (C_Item and C_Item.GetItemInfo) then return nil end
    if usable == nil then
        local id = C_Item.GetItemInfoInstant and Readable(C_Item.GetItemInfoInstant(link))
        if C_PlayerInfo and C_PlayerInfo.CanUseItem and id then
            usable = Readable(C_PlayerInfo.CanUseItem(id))
        else
            usable = true
        end
    end
    return Upgrade(link, usable)
end

local function SetUpgradeMark(button, upgrade)
    if upgrade then
        Corner(button, "bazUpgradeMark", "TOPRIGHT", function(mark)
            if HasAtlas(ARROW_ATLAS) then mark:SetAtlas(ARROW_ATLAS) else mark:SetTexture("Interface\\Buttons\\UI-MicroStream-Green") end
        end):Show()
    elseif button.bazUpgradeMark then
        button.bazUpgradeMark:Hide()
    end
end

function Upgrades.Mark(button, upgrade)
    upgrade = upgrade or nil
    SetUpgradeMark(button, upgrade)
    if upgrade then HookTooltip(button) end
    button.bazUpgrade = upgrade
end

local function SetMarks(button, worth, upgrade)
    if worth then
        Corner(button, "bazWorthMark", "TOPLEFT", function(mark)
            if HasAtlas(COIN_ATLAS) then mark:SetAtlas(COIN_ATLAS) else mark:SetTexture(COIN_FILE) end
        end):Show()
    elseif button.bazWorthMark then
        button.bazWorthMark:Hide()
    end
    SetUpgradeMark(button, upgrade)
    if worth or upgrade then HookTooltip(button) end
    button.bazWorth, button.bazUpgrade = worth, upgrade or nil
end

-- Looks over one rewards panel and marks it. Returns the best worth when
-- the coin is shown. A coin that would not tell you anything - one choice,
-- nothing sells, or every choice sells for the same - is left off.
function Rewards:Scan(frame, questLog)
    if not (frame and frame.RewardButtons) then return end
    local wantWorth, wantUpgrade = self:Wants("worth"), self:Wants("upgrade")
    local choices, best, lowest, loading = {}, 0, math.huge, false
    for _, button in ipairs(frame.RewardButtons) do
        if button:IsShown() and button.type == "choice" and button.objectType == "item" then
            local link, count, usable = ChoiceInfo(button, questLog)
            local worth = Worth(link, count)
            local upgrade = wantUpgrade and Upgrade(link, usable)
            if worth == nil or upgrade == false then loading = true end
            choices[#choices + 1] = { button = button, worth = worth or 0, upgrade = upgrade or nil }
            best = math.max(best, worth or 0)
            lowest = math.min(lowest, worth or 0)
        else
            SetMarks(button, nil, nil)
        end
    end
    local coin = wantWorth and #choices > 1 and best > 0 and best > lowest
    for _, choice in ipairs(choices) do
        SetMarks(choice.button, coin and choice.worth == best and best or nil, choice.upgrade)
    end
    self.waiting = loading and { frame = frame, questLog = questLog } or nil
    return coin and best or nil
end

function Rewards:Refresh()
    local frame = QuestInfoFrame and QuestInfoFrame.rewardsFrame
    if frame then self:Scan(frame, QuestInfoFrame.questLog) end
end

-- Hooked once, by whichever copy loads first; each call goes to the newest.
if not lib.state.rewardHooks then
    lib.state.rewardHooks = true
    local function Current() return _G.BazLibShared.QuestRewards end
    -- Blizzard keeps QuestInfo_ShowRewards in a table, so hooking it by
    -- name would never run; QuestInfo_Display is called by name.
    if type(QuestInfo_Display) == "function" then
        hooksecurefunc("QuestInfo_Display", function() Current():Refresh() end)
    end
    local driver = CreateFrame("Frame")
    driver:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    driver:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    driver:SetScript("OnEvent", function(_, event)
        local rewards = Current()
        if event == "PLAYER_EQUIPMENT_CHANGED" then
            rewards:Refresh()
            return
        end
        local waiting = rewards.waiting
        if waiting and waiting.frame:IsVisible() then rewards:Scan(waiting.frame, waiting.questLog) end
    end)
end

---------------------------------------------------------------------------
-- Error reports
--
-- Catches Lua errors, actions the game blocked and Lua warnings, for every
-- Baz addon, and keeps them across reloads, so a player can copy a report
-- and send it in. Only the newest copy catches, so each error is recorded
-- once however many Baz addons are installed. Nothing is caught until an
-- addon registers.
--
--   lib.Errors:Register(addonName, {
--       title = "BazChat",
--       version = "007",                  -- or a function returning it
--       command = "/bazchat errors",       -- named in the "error caught" note
--       print = function(text) end,        -- how that addon prints to chat
--       legacy = "OldSavedVariable",       -- optional: reports to take over
--       onClear = function() end,          -- optional
--   })
--   lib.Errors:Command(args, addonName)    -- "", "all", a number, "clear", "status"
--   lib.Errors:Capture(message, stack, kind, count)
--
-- Saved in BazErrorsDB, which every registering addon names in its TOC.
-- Each addon's saved copy loads in turn; as each one does, its reports are
-- merged into the one list (matched by id, so nothing is counted twice),
-- and the list is handed back to be saved by all of them.
---------------------------------------------------------------------------

local Errors = lib.Errors or {}
lib.Errors = Errors
local S = lib.state.errors
if not S then
    S = { addons = {}, order = {}, byUID = {}, index = {}, counter = 0,
        session = tostring(time and time() or 0), floodStart = 0, floodCount = 0,
        lastNotice = -60, grabberSeen = setmetatable({}, { __mode = "k" }) }
    S.db = { errors = {}, dropped = 0 }
    lib.state.errors = S
end

local MAX_ERRORS, MAX_MESSAGE, MAX_STACK = 50, 3000, 12000
local TEXT_FIELDS = { "message", "stack", "version", "kind", "source", "client", "build", "interface", "locale", "first", "last" }

local function Text(value, limit)
    if issecretvalue and issecretvalue(value) then return "[protected value]" end
    if type(value) ~= "string" then
        if type(value) == "number" or type(value) == "boolean" then value = tostring(value)
        else value = "[unavailable]" end
    end
    -- Reports are plain text: UI escapes and control characters removed.
    value = value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub("|T.-|t", ""):gsub("|A.-|a", "")
        :gsub("[%z\1-\8\11\12\14-\31]", "?")
    if #value > limit then return value:sub(1, limit) .. "\n[truncated]" end
    return value
end
Errors.Text = Text

local function Stack(level)
    return debugstack and Text(debugstack(level or 3, 40, 10), MAX_STACK) or "Stack unavailable"
end

local function Key(e)
    return e.version .. "\n" .. e.build .. "\n" .. e.kind .. "\n" .. e.message .. "\n" .. e.stack
end

-- The addon a report is about: named in the message, or the first addon in
-- the stack that isn't this file.
local function Source(message, stack)
    local source = message:match("[Aa]dd[Oo]ns[/\\]([^/\\]+)")
    if source then return source end
    for line in stack:gmatch("[^\n]+") do
        if not line:find("BazShared.lua", 1, true) and not line:find("DevErrors.lua", 1, true) then
            source = line:match("[Aa]dd[Oo]ns[/\\]([^/\\]+)")
            if source then return source end
        end
    end
    return "Unknown / game UI"
end

local function VersionOf(name)
    local info = S.addons[name]
    if not info then return "" end
    local v = info.version
    if type(v) == "function" then v = v() end
    return v and tostring(v) or ""
end

local function Forget(entry)
    S.index[Key(entry)] = nil
    if entry.uid then S.byUID[entry.uid] = nil end
end

local function Remember(entry)
    S.index[Key(entry)] = entry
    S.byUID[entry.uid] = entry
end

local function Trim()
    local list = S.db.errors
    while #list > MAX_ERRORS do Forget(table.remove(list, 1)) end
end

-- A fresh report: counted onto the same one if seen before, otherwise
-- added (at most ten new ones in five seconds, so a flood of errors can't
-- push everything else out).
local function Store(entry)
    local list = S.db.errors
    local existing = S.index[Key(entry)]
    if existing then
        existing.count = existing.count + entry.count
        existing.last = entry.last
        existing.lastSession = S.session
        if list[#list] ~= existing then
            for i, item in ipairs(list) do
                if item == existing then table.remove(list, i); break end
            end
            list[#list + 1] = existing
        end
        return existing
    end
    local now = GetTime and GetTime() or 0
    if now - S.floodStart >= 5 then S.floodStart, S.floodCount = now, 0 end
    if S.floodCount >= 10 then S.db.dropped = S.db.dropped + entry.count; return end
    S.floodCount = S.floodCount + 1
    S.counter = S.counter + 1
    entry.uid, entry.lastSession = S.session .. ":" .. S.counter, S.session
    list[#list + 1] = entry
    Remember(entry)
    Trim()
    return entry
end

-- A saved report from another addon's copy, or from before: the same
-- report (by id, else by content) keeps the higher count and later time;
-- it is never counted twice.
local function Absorb(saved)
    if type(saved) ~= "table" or saved == S.db then return end
    S.db.dropped = math.max(S.db.dropped, tonumber(saved.dropped) or 0)
    if type(saved.errors) ~= "table" then return end
    for _, e in ipairs(saved.errors) do
        local valid = type(e) == "table" and type(e.count) == "number" and e.count >= 1 and e.count < math.huge
        if valid then
            for _, field in ipairs(TEXT_FIELDS) do if type(e[field]) ~= "string" then valid = false; break end end
        end
        if valid then
            e.message, e.stack = Text(e.message, MAX_MESSAGE), Text(e.stack, MAX_STACK)
            local same = (e.uid and S.byUID[e.uid]) or S.index[Key(e)]
            if same then
                same.count = math.max(same.count, e.count)
                if e.last > same.last then same.last = e.last end
            else
                if type(e.uid) ~= "string" then S.counter = S.counter + 1; e.uid = "old:" .. S.session .. ":" .. S.counter end
                local list = S.db.errors
                list[#list + 1] = e
                Remember(e)
            end
        end
    end
    table.sort(S.db.errors, function(a, b) return a.last < b.last end)
    Trim()
end
Errors.Absorb = Absorb

-- A viewer: an addon with its own place to show reports (BazDev's Errors
-- tab) can take over Show, the chat notice's command, and hear when the
-- reports change. viewer = { show = fn(selection), changed = fn(), command = "/x errors" }
function Errors:SetViewer(owner, viewer)
    S.viewerOwner, S.viewer = viewer and owner or nil, viewer
end

local function Changed()
    local viewer = S.viewer
    if viewer and viewer.changed then pcall(viewer.changed) end
end

function Errors:List() return S.db.errors end
function Errors:Session() return S.session end
function Errors:Dropped() return S.db.dropped end

function Errors:Notify()
    if not S.loggedIn then return end
    local now = GetTime and GetTime() or 0
    if now - S.lastNotice < 30 then return end
    S.lastNotice = now
    local info = S.addons[S.viewerOwner or S.order[1]] or S.addons[S.order[1]]
    if not info or not info.print then return end
    local command = (S.viewer and S.viewer.command) or info.command or ""
    C_Timer.After(0, function()
        info.print("|cffff7777An error was caught.|r Type |cff00ff00" .. command .. "|r to see it and copy it.")
    end)
end

local function Capture(message, stack, kind, count)
    local client, build, _, interface = GetBuildInfo()
    local now = date("%Y-%m-%d %H:%M:%S")
    message, stack = Text(message, MAX_MESSAGE), Text(stack or "Stack unavailable", MAX_STACK)
    local source = Source(message, stack)
    local entry = Store({ message = message, stack = stack, kind = kind or "Lua error",
        source = source, version = VersionOf(source), count = count or 1,
        first = now, last = now, client = Text(client, 40), build = Text(build, 40),
        interface = Text(interface, 40), locale = GetLocale and GetLocale() or "?" })
    if entry then Errors:Notify() end
    Changed()
    return entry
end

function Errors:Capture(message, stack, kind, count)
    if S.busy then return end
    S.busy = true
    local ok, entry = pcall(Capture, message, stack, kind, count)
    S.busy = false
    if not ok then S.failures = (S.failures or 0) + 1; return end
    return entry
end

function Errors:Clear()
    S.db.errors, S.db.dropped, S.index, S.byUID = {}, 0, {}, {}
    S.floodStart, S.floodCount, S.lastNotice = GetTime and GetTime() or 0, 0, -60
    for _, info in pairs(S.addons) do
        if info.onClear then pcall(info.onClear) end
    end
    Changed()
end

-- Removes one report.
function Errors:Remove(entry)
    local list = S.db.errors
    for i, e in ipairs(list) do
        if e == entry then
            table.remove(list, i)
            if S.index[Key(e)] == e then S.index[Key(e)] = nil end
            if e.uid then S.byUID[e.uid] = nil end
            break
        end
    end
    Changed()
end

function Errors:Format(e)
    local version = e.version ~= "" and (" " .. e.version) or ""
    return table.concat({ "Baz error report",
        "Addon in report: " .. e.source .. version,
        "Client: " .. e.client .. " (build " .. e.build .. ", interface " .. e.interface .. ")",
        "Locale: " .. e.locale, "Type: " .. e.kind,
        "Occurrences: " .. e.count, "First: " .. e.first, "Last: " .. e.last,
        "", "Message:", e.message, "", "Stack:", e.stack }, "\n")
end

-- The report window: the game's own frame, the report in a box you can
-- select from, and buttons to step through reports, copy them all or clear.
local function Window()
    if S.window then return S.window end
    local host = lib.windowHost
    local frame
    if host then
        frame = host:CreateWindow({ name = "BazErrorsFrame", title = "Baz error reports",
            width = 900, height = 540, strata = "DIALOG" })
    else
        -- Keep reporting available even when settings initialization failed.
        frame = CreateFrame("Frame", "BazErrorsFrame", UIParent, "ButtonFrameTemplate")
        if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(frame) end
        frame:SetSize(900, 540)
        frame:SetPoint("CENTER")
        frame:SetFrameStrata("DIALOG")
        frame:SetToplevel(true)
        frame:EnableMouse(true)
        frame:SetMovable(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", frame.StartMoving)
        frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
        if frame.SetTitle then frame:SetTitle("Baz error reports") end
        table.insert(UISpecialFrames, "BazErrorsFrame")
    end

    frame.hint = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.hint:SetPoint("TOPLEFT", 16, -32)
    frame.hint:SetText("Click in the box, Ctrl+A to select it all, then Ctrl+C to copy.")

    local scroll = CreateFrame("ScrollFrame", nil, frame, "ScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 16, -54)
    scroll:SetPoint("BOTTOMRIGHT", -32, 60)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject(GameFontHighlightSmall)
    box:SetWidth(840)
    box:SetScript("OnEscapePressed", function() frame:Hide() end)
    -- Read-only: typing puts the report back as it was.
    box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(frame.reportText or "") end end)
    scroll:SetScrollChild(box)
    frame.scroll, frame.box = scroll, box

    frame.stats = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    frame.stats:SetPoint("BOTTOMLEFT", 16, 38)

    frame.buttons = {}
    local x = -8
    for i, text in ipairs({ "Clear", "Copy all", "Next", "Previous" }) do
        local button = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
        button:SetSize(100, 22)
        button:SetText(text)
        button:SetPoint("BOTTOMRIGHT", x, 8)
        x = x - 104
        frame.buttons[text] = button
        frame.buttons[i] = button
    end
    S.window = frame
    return frame
end

function Errors:Show(selection)
    local viewer = S.viewer
    if viewer and viewer.show and pcall(viewer.show, selection) then return end
    local list = S.db.errors
    local total = #list
    local all = selection == "all"
    local position = all and total or math.max(1, math.min(total, tonumber(selection) or total))
    local content
    if total == 0 then content = "No error reports."
    elseif all then
        local reports = {}
        for _, e in ipairs(list) do reports[#reports + 1] = self:Format(e) end
        content = table.concat(reports, "\n\n------------------------------\n\n")
    else content = self:Format(list[position]) end
    local frame = Window()
    frame.reportText = content
    -- A viewer already open during a shared library upgrade reads content.
    if not frame.bazClose then frame.content = content end
    frame.position = position
    frame.box:SetText(content)
    frame.box:SetCursorPosition(0)
    frame.stats:SetText((all and (total .. " reports") or (total > 0 and ("Report " .. position .. " of " .. total) or "No reports"))
        .. "  |  " .. S.db.dropped .. " left out by flood protection  |  Kept across reloads")
    local b = frame.buttons
    b.Previous:SetEnabled(total > 0 and not all and position > 1)
    b.Next:SetEnabled(total > 0 and not all and position < total)
    b["Copy all"]:SetEnabled(total > 0)
    b.Clear:SetEnabled(total > 0)
    b.Previous:SetScript("OnClick", function() lib.Errors:Show(position - 1) end)
    b.Next:SetScript("OnClick", function() lib.Errors:Show(position + 1) end)
    b["Copy all"]:SetScript("OnClick", function() lib.Errors:Show("all") end)
    b.Clear:SetScript("OnClick", function() lib.Errors:Clear(); lib.Errors:Show() end)
    frame:Show()
    if all then frame.box:SetFocus(); frame.box:HighlightText() end
    return frame
end

function Errors:Command(args, addonName)
    local info = S.addons[addonName] or {}
    local say = info.print or print
    args = (args or ""):match("^%s*(.-)%s*$"):lower()
    if args == "clear" then self:Clear(); say("Error reports cleared.")
    elseif args == "status" then
        say(("Error reports: %d kept; %d left out; caught by %s."):format(#S.db.errors,
            S.db.dropped, S.grabber and "BugGrabber" or "the error handler"))
    elseif args == "" or args == "all" or tonumber(args) then self:Show(args == "" and nil or args)
    else say((info.command or "errors") .. " [all | number | clear | status]") end
end

-- BugGrabber, when it's installed, already catches errors; reports come
-- from it instead of a second handler.
function Errors:FromGrabber(grabber, payload)
    local entry = payload
    if type(payload) ~= "table" and grabber.GetErrorByID then entry = grabber:GetErrorByID(payload) end
    if type(entry) ~= "table" or not entry.message then return end
    local previous = S.grabberSeen[entry] or 0
    local current = tonumber(entry.counter) or 1
    if current <= previous then return end
    S.grabberSeen[entry] = current
    self:Capture(entry.message, entry.stack, "Lua error", current - previous)
end

function Errors:ConnectBugGrabber()
    local grabber = _G.BugGrabber
    if not grabber or S.grabber == grabber then return end
    if grabber.setupCallbacks then pcall(grabber.setupCallbacks) end
    local connected = false
    if EventRegistry and grabber.GetErrorByID then
        EventRegistry:RegisterCallback("BugGrabber.BugGrabbed", function(_, payload) lib.Errors:FromGrabber(grabber, payload) end, S)
        connected = true
    end
    if grabber.RegisterCallback then
        grabber.RegisterCallback(S, "BugGrabber_BugGrabbed", function(_, payload) lib.Errors:FromGrabber(grabber, payload) end)
        connected = true
    end
    if not connected then return end
    S.grabber = grabber
    if grabber.GetDB and grabber.GetSessionId then
        local session = grabber:GetSessionId()
        for _, entry in pairs(grabber:GetDB()) do
            if entry.session == session then self:FromGrabber(grabber, entry) end
        end
    end
end

-- Quiet: an addon can ask that caught errors stop at the catcher, so the
-- game's own error window stays shut (a chat line still says one was
-- caught). Any addon asking is enough. With BugGrabber installed, errors
-- still go to it, since it does the catching then.
function Errors:SetQuiet(owner, quiet)
    S.quiet = S.quiet or {}
    S.quiet[owner] = quiet and true or nil
    self:ApplyQuiet()
end

function Errors:IsQuiet()
    return S.quiet ~= nil and next(S.quiet) ~= nil
end

-- The game's error window shows Lua warnings from its own event; quiet
-- turns that off too.
function Errors:ApplyQuiet()
    local frame = _G.ScriptErrorsFrame
    if not (frame and frame.RegisterEvent) then return end
    if self:IsQuiet() then pcall(frame.UnregisterEvent, frame, "LUA_WARNING")
    else pcall(frame.RegisterEvent, frame, "LUA_WARNING") end
end

function Errors:HandleError(message)
    -- Another reporter may call this while passing an error on: never
    -- recurse, and pass the error on to whoever caught it before, unless
    -- quiet asks that it stop here.
    if S.busy then return end
    if not S.grabber then self:Capture(message, Stack(3), "Lua error") end
    if self:IsQuiet() and not S.grabber then return end
    local previous = S.previous
    if previous and previous ~= S.handler then
        S.busy = true
        pcall(previous, message)
        S.busy = false
    end
end

function Errors:OnEvent(event, arg1, arg2)
    if event == "ADDON_LOADED" then
        local info = S.addons[arg1]
        if info then
            -- This addon's saved reports have just loaded: merge them in and
            -- hand back the one list for every addon to save.
            if _G.BazErrorsDB ~= S.db then Absorb(_G.BazErrorsDB) end
            _G.BazErrorsDB = S.db
            if info.legacy and type(_G[info.legacy]) == "table" then
                Absorb(_G[info.legacy])
                _G[info.legacy] = nil
            end
        end
        self:ConnectBugGrabber()
        if arg1 == "Blizzard_ScriptErrorsFrame" then self:ApplyQuiet() end
    elseif event == "PLAYER_LOGIN" then
        S.loggedIn = true
        self:ConnectBugGrabber()
        self:ApplyQuiet()
        for _, e in ipairs(S.db.errors) do
            if e.lastSession == S.session then self:Notify(); break end
        end
    elseif event == "LUA_WARNING" then
        self:Capture(Text(arg1, 100) .. ": " .. Text(arg2, MAX_MESSAGE), Stack(3), "Lua warning")
    else
        self:Capture(event .. ": " .. Text(arg1, 200) .. " -> " .. Text(arg2, 500), Stack(3), "Blocked action")
    end
end

-- Catching starts with the first addon that registers, and is set up once:
-- the handler and events look up the newest copy's methods each time.
local function Start()
    if S.started then return end
    S.started = true
    if geterrorhandler and seterrorhandler then
        S.previous = geterrorhandler()
        S.handler = function(message) return lib.Errors:HandleError(message) end
        seterrorhandler(S.handler)
    end
    local events = CreateFrame("Frame")
    for _, event in ipairs({ "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "LUA_WARNING", "ADDON_LOADED", "PLAYER_LOGIN" }) do
        pcall(events.RegisterEvent, events, event)
    end
    events:SetScript("OnEvent", function(_, event, ...) lib.Errors:OnEvent(event, ...) end)
    S.events = events
    if IsLoggedIn and IsLoggedIn() then S.loggedIn = true end
end

function Errors:Register(addonName, info)
    if not S.addons[addonName] then S.order[#S.order + 1] = addonName end
    S.addons[addonName] = info or {}
    Start()
end

---------------------------------------------------------------------------
-- Native panels. Only the empty middle of a title bar accepts drags.
-- Leave Blizzard in charge of opening, closing and laying out its panels.
---------------------------------------------------------------------------
do
    local names = {
        "SettingsPanel", "CharacterFrame", "ProfessionsBookFrame", "ProfessionsFrame",
        "PlayerSpellsFrame", "SpellBookFrame", "PlayerTalentFrame",
        "WorldMapFrame", "CommunitiesFrame", "LFGParentFrame", "PVEFrame",
        "CollectionsJournal",
        "FriendsFrame", "InspectFrame", "MerchantFrame", "MailFrame",
        "BankFrame", "AuctionHouseFrame", "TradeFrame", "QuestFrame", "GossipFrame",
    }
    local panels = lib.state.panels or { handles = {} }
    lib.state.panels = panels

    local function available(f)
        if type(f) ~= "table" or not f.GetParent or (f.IsForbidden and f:IsForbidden())
            or (InCombatLockdown and InCombatLockdown()) then return false end
        local parent = f:GetParent()
        -- SettingsPanel is a top-level XML frame with no explicit parent.
        return parent == UIParent or (f == SettingsPanel and parent == nil)
    end

    local function movable(f)
        return available(f) and not (f == WorldMapFrame and f.IsMaximized and f:IsMaximized())
    end

    function lib:StopPanelDrag()
        local f = panels.moving
        if not f or not available(f) then return end
        panels.moving = nil
        f:StopMovingOrSizing()
        f:SetUserPlaced(panels.wasPlaced)
        local point, relative, anchor, x, y = f:GetPoint()
        if point and (not relative or relative == UIParent) then
            panels.handles[f].position = { point, UIParent, anchor, x, y }
        end
    end

    function lib:StartPanelDrag(f)
        if panels.moving or not movable(f) then return end
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        panels.wasPlaced = not not f:IsUserPlaced()
        f:Raise()
        f:StartMoving()
        panels.moving = f
    end

    local function stack(f)
        local strata = f:GetFrameStrata()
        if strata == "MEDIUM" or strata == "HIGH" or strata == "LOW" then
            f:SetFrameStrata("DIALOG")
        elseif strata ~= "DIALOG" then
            return false
        end
        -- The stock map explicitly sets these two children to HIGH.
        if f == WorldMapFrame then
            local function align(child)
                if type(child) == "table" and not child:IsForbidden() and child:GetParent() == f
                    and child:GetFrameStrata() == "HIGH" then
                    child:SetFrameStrata("DIALOG")
                end
            end
            align(f.BorderFrame)
            align(QuestMapFrame)
        end
        f:SetToplevel(true)
        return true
    end

    function lib:PanelShown(f)
        if not available(f) then return end
        -- WorldMapMixin can reset the layer each time the map opens.
        if f == WorldMapFrame and not stack(f) then return end
        f:Raise()
        local handle = panels.handles[f]
        if handle.position then
            -- The panel manager places the window after OnShow.
            C_Timer.After(0, function()
                if movable(f) and f:IsShown() and panels.moving ~= f then
                    f:ClearAllPoints()
                    f:SetPoint(unpack(handle.position))
                end
            end)
        end
    end

    local function attach(f)
        if not available(f) or panels.handles[f] then return end
        -- Naowh builds its replacement one stratum above the native panel.
        -- Promoting the native frame puts that replacement above its DIALOG
        -- enchant picker. Leave layering and dragging to Naowh in this case.
        if f == ProfessionsFrame then
            local professions = _G.NaowhForever and _G.NaowhForever.Professions
            if professions and professions.Window then return end
        end
        if not stack(f) then return end
        local handle = CreateFrame("Frame", nil, f)
        panels.handles[f] = handle
        handle.ignoreInLayout = true
        handle:SetPoint("TOPLEFT", f, "TOPLEFT", 62, -2)
        handle:SetPoint("TOPRIGHT", f, "TOPRIGHT", -62, -2)
        handle:SetHeight(20)
        handle:SetFrameLevel(f:GetFrameLevel() + 10)
        handle:EnableMouse(true)
        handle:RegisterForDrag("LeftButton")
        handle:SetScript("OnDragStart", function() lib:StartPanelDrag(f) end)
        local function finish()
            if panels.moving == f then lib:StopPanelDrag() end
        end
        handle:SetScript("OnDragStop", finish)
        handle:SetScript("OnHide", finish)
        local function shown() lib:PanelShown(f) end
        if f == CharacterFrame then
            -- Keep the native health and power text handlers untouched.
            handle:SetScript("OnShow", shown)
        else
            f:HookScript("OnShow", shown)
        end
    end

    local function skinMenu()
        local menu, host = GameMenuFrame, lib.windowHost
        if panels.skin or not host or not available(menu)
            or type(menu.Border) ~= "table" or type(menu.Header) ~= "table" then return end
        -- A non-interactive backdrop for the existing vertical button layout.
        local skin = host:CreateWindow({ parent = menu, title = MAINMENU_BUTTON or "Game Menu",
            titleBar = true, close = false, movable = false, escape = false })
        skin.ignoreInLayout = true
        skin:EnableMouse(false)
        skin:SetClampedToScreen(false)
        skin:ClearAllPoints()
        skin:SetAllPoints(menu)
        skin:SetFrameLevel(menu:GetFrameLevel())
        skin:Show()
        menu.Header:Hide()
        menu.Border:Hide()
        panels.skin = skin
    end

    -- Blizzard reuses one item picker and resets its strata to HIGH on every
    -- open. Follow our raised Professions panel only while it owns the picker.
    function lib:AlignProfessionPicker(owner, behavior)
        local frame = ProfessionsFrame
        if not frame or not panels.handles[frame] or not available(frame)
            or frame:GetFrameStrata() ~= "DIALOG" or type(behavior) ~= "table" then return end
        local picker = behavior.flyout
        if type(picker) ~= "table" or not picker.GetParent or not owner
            or (picker.IsForbidden and picker:IsForbidden()) or picker:GetParent() ~= owner
            or picker:GetFrameStrata() ~= "HIGH" then return end
        local parent = owner
        while parent and parent ~= frame do
            if not parent.GetParent or (parent.IsForbidden and parent:IsForbidden()) then return end
            parent = parent:GetParent()
        end
        if parent ~= frame then return end
        picker:SetFrameStrata("DIALOG")
        local level = math.max(frame:GetFrameLevel(), owner:GetFrameLevel()) + 20
        if picker:GetFrameLevel() < level then picker:SetFrameLevel(level) end
    end

    function lib:RefreshPanels()
        if InCombatLockdown and InCombatLockdown() then return end
        if not panels.pickerHook and type(OpenProfessionsItemFlyout) == "function" then
            hooksecurefunc("OpenProfessionsItemFlyout", function(_, owner, behavior)
                lib:AlignProfessionPicker(owner, behavior)
            end)
            panels.pickerHook = true
        end
        for _, name in ipairs(names) do
            if name ~= "ProfessionsFrame" or panels.pickerHook then attach(_G[name]) end
        end
        skinMenu()
    end

    if not panels.events then
        local events = CreateFrame("Frame")
        panels.events = events
        events:RegisterEvent("PLAYER_LOGIN")
        events:RegisterEvent("ADDON_LOADED")
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:SetScript("OnEvent", function(_, event)
            if event == "PLAYER_REGEN_ENABLED" then lib:StopPanelDrag() end
            if event ~= "ADDON_LOADED" or (IsLoggedIn and IsLoggedIn()) then
                lib:RefreshPanels()
            end
        end)
    end
    if IsLoggedIn and IsLoggedIn() then lib:RefreshPanels() end
end
