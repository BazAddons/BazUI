-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazHost: the core every addon shares
--
-- Part of BazLib (github.com/BazAddons/BazLib). Edit it there, then run
-- sync.py to copy it into each addon; never edit an addon's copy.
--
-- A private copy per addon, like BazSettings. Saved settings with
-- defaults, change listeners, reset, slash commands and start-up, plus the
-- small helpers several addons need: the settings-spec builders, the font
-- picker, a readable-value check, an after-combat queue and a movable
-- marker, and error reports (from BazShared). Load it after BazSettings,
-- BazShared and BazSkin.
--
--   BazTip = private.BazHost:Create({
--       title = "BazTip",                 -- shown in chat and settings
--       db = "BazTipDB",                  -- the SavedVariables name
--       slash = { "/baztip", "/btip" },   -- first is shown in help
--       keep = { "position" },            -- kept by Reset all (launcher always is)
--       migrate = function(db) end,       -- before defaults are filled in
--       afterInitialize = function() end, -- after every module has started
--   })
---------------------------------------------------------------------------
local addonName, private = ...

local BazHost = {}
private.BazHost = BazHost

local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = Copy(item) end
    return result
end

-- What a reset always keeps: where the launcher lives.
local ALWAYS_KEEP = { "launcherMode", "minimap", "minimapAngle" }

function BazHost:Create(opts)
    local host = {}
    host.name = addonName
    host.title = opts.title or addonName
    host.Copy = Copy

    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or _G.GetAddOnMetadata
    host.version = get and get(addonName, "Version") or "dev"

    local initialized = false
    local loginCallbacks, initializers, listeners = {}, {}, {}
    local function DB() return _G[opts.db] end

    function host:QueueForLogin(callback)
        if initialized then callback() else loginCallbacks[#loginCallbacks + 1] = callback end
    end

    host.fontSettings = {}
    private.BazSettings:Install(host, { addonName = addonName, fontSettings = host.fontSettings })
    host.Theme = host.Skin.Theme

    -----------------------------------------------------------------------
    -- Saved settings
    -----------------------------------------------------------------------

    -- Filled by the addon's settings, beside the control for each one.
    host.defaults = {}

    function host:Get(key)
        local db = DB()
        local value = db and db[key]
        if value == nil then return self.defaults[key] end
        return value
    end

    function host:OnSettingChanged(callback) listeners[#listeners + 1] = callback end

    local function Changed(key, value)
        for _, callback in ipairs(listeners) do callback(key, value) end
    end

    function host:Set(key, value)
        DB()[key] = value
        if key == "fontFace" then self.fontSettings.fontFace = value; self.Theme.RefreshFontObjects() end
        Changed(key, value)
    end

    function host:ResetSettings()
        local db = DB()
        local keep = {}
        for _, list in ipairs({ ALWAYS_KEEP, opts.keep or {} }) do
            for _, key in ipairs(list) do keep[key] = db[key] end
        end
        wipe(db)
        for key, value in pairs(keep) do db[key] = value end
        for key, value in pairs(self.defaults) do
            if keep[key] == nil then db[key] = Copy(value) end
        end
        self.fontSettings.fontFace = db.fontFace
        self.Theme.RefreshFontObjects()
        Changed("*")
    end

    -- What the settings library asks of its host.
    local moduleInfo = { config = { title = host.title } }
    function host:GetModule(name)
        if name == addonName then return moduleInfo end
    end

    function host:Print(message)
        print("|cffffcc66" .. self.title .. "|r: " .. tostring(message))
    end

    -----------------------------------------------------------------------
    -- Slash commands
    -----------------------------------------------------------------------

    local slash = opts.slash or { "/" .. addonName:lower() }
    host.commands = {}
    function host:AddCommand(name, desc, handler)
        self.commands[name] = { desc = desc, handler = handler }
    end

    -- Error reports, shared by every Baz addon (BazShared). The addon's TOC
    -- names BazErrorsDB in its SavedVariables so the reports are kept.
    local shared = private.BazShared
    if shared and shared.Errors then
        shared.Errors:Register(addonName, {
            title = host.title, version = host.version, command = slash[1] .. " errors",
            print = function(text) host:Print(text) end,
        })
        host:AddCommand("errors", "show error reports to copy and send in", function(args)
            shared.Errors:Command(args, addonName)
        end)
    end

    function host:Command(message)
        local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
        command = (command or ""):lower()
        if command == "" or command == "settings" or command == "options" then return self:ShowOptions() end
        local entry = self.commands[command]
        if entry then return entry.handler(rest) end
        self:Print("Commands:")
        local names = {}
        for name in pairs(self.commands) do names[#names + 1] = name end
        table.sort(names)
        print(("  |cffffd100%s|r  open settings"):format(slash[1]))
        for _, name in ipairs(names) do
            print(("  |cffffd100%s %s|r  %s"):format(slash[1], name, self.commands[name].desc))
        end
    end

    -----------------------------------------------------------------------
    -- Start-up
    -----------------------------------------------------------------------

    -- Modules register what they need to do once saved settings exist.
    function host:OnInitialize(callback) initializers[#initializers + 1] = callback end

    function host:Initialize()
        if initialized then return end
        local db = type(DB()) == "table" and DB() or {}
        _G[opts.db] = db
        if opts.migrate then opts.migrate(db) end
        for key, value in pairs(self.defaults) do
            if db[key] == nil or type(db[key]) ~= type(value) then db[key] = Copy(value) end
        end
        self.fontSettings.fontFace = db.fontFace
        self.Theme.RefreshFontObjects()
        initialized = true

        local key = addonName:upper():gsub("%W", "")
        for index, command in ipairs(slash) do _G["SLASH_" .. key .. index] = command end
        SlashCmdList[key] = function(msg) self:Command(msg) end

        for _, callback in ipairs(initializers) do callback() end
        for _, callback in ipairs(loginCallbacks) do callback() end
        loginCallbacks = {}
        if opts.afterInitialize then opts.afterInitialize() end
    end

    function host:IsReady() return initialized end

    local events = CreateFrame("Frame")
    events:RegisterEvent("PLAYER_LOGIN")
    events:RegisterEvent("ADDON_LOADED")
    events:SetScript("OnEvent", function(_, event, name)
        if event == "PLAYER_LOGIN" or (event == "ADDON_LOADED" and name == addonName and IsLoggedIn()) then
            host:Initialize()
        end
    end)

    for name, fn in pairs(BazHost.methods) do host[name] = fn end
    return host
end

---------------------------------------------------------------------------
-- Helpers every host carries
---------------------------------------------------------------------------

BazHost.methods = {}
local M = BazHost.methods

-- The settings spec and its builders. Each entry names its default beside
-- its control, so the two never drift apart. The spec is registered
-- with the settings builder here.
--   local Section, Add, Button = host:NewSettingsSpec()
function M:NewSettingsSpec()
    local host = self
    local spec = { sections = {}, entries = {} }
    host.settingsSpec = spec
    host:RegisterSettingsSpec(host.name, spec)
    local order = 0
    local function Section(key, label, sectionOrder)
        spec.sections[key] = { label = label, order = sectionOrder }
    end
    local function Add(section, key, label, kind, default, extra)
        order = order + 1
        local entry = extra or {}
        entry.key, entry.label, entry.type, entry.section, entry.order = key, label, kind, section, order
        if default ~= nil then
            host.defaults[key] = default
            entry.get = entry.get or function() return host:Get(key) end
            entry.set = entry.set or function(_, value) host:Set(key, value) end
        end
        spec.entries[#spec.entries + 1] = entry
        return entry
    end
    local function Button(section, key, label, func, extra)
        local entry = extra or {}
        entry.func = func
        return Add(section, key, label, "execute", nil, entry)
    end
    return Section, Add, Button
end

-- Fonts: the font picker's choices, order and files come from BazSettings'
-- Theme; opts as described there.
function M:FontChoices(opts) return self.Theme.FontChoices(opts) end
function M:FontOrder(opts) return self.Theme.FontOrder(opts) end
function M:FontPath(key, text, opts) return self.Theme.FontPath(key, text, opts) end

BazHost.OUTLINES = { [""] = "None", OUTLINE = "Outline", THICKOUTLINE = "Thick outline" }
BazHost.OUTLINE_ORDER = { "", "OUTLINE", "THICKOUTLINE" }

-- A value from the game, or nil when it is a secret value addons may not
-- read (or compare) in this situation.
function BazHost.Readable(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

-- Runs fn once combat ends, or now when out of combat. The same fn queued
-- twice runs once.
local afterCombat = {}
local combatFrame
function BazHost.AfterCombat(fn)
    if not InCombatLockdown() then fn(); return end
    if not combatFrame then
        combatFrame = CreateFrame("Frame")
        combatFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
        combatFrame:SetScript("OnEvent", function()
            local queue = afterCombat
            afterCombat = {}
            for _, queued in ipairs(queue) do queued() end
        end)
    end
    for _, queued in ipairs(afterCombat) do if queued == fn then return end end
    afterCombat[#afterCombat + 1] = fn
end

---------------------------------------------------------------------------
-- Movable marker
--
-- A frame the player drags to choose where something appears. While
-- unlocked it shows a BazSkin box saying what it is; right-click locks it.
-- Its spot is saved under opts.positionKey, with a default in
-- host.defaults[opts.positionKey].
--   opts.name        global frame name
--   opts.title       the word on the box
--   opts.positionKey saved spot (default "position")
--   opts.lockedKey   saved lock (default "locked")
--   opts.active      fn: false hides the box even when unlocked
--   opts.fit         size the box to its text
--   opts.strata      frame strata (default "HIGH")
--   opts.onApply     fn(marker, unlocked) after each placement
--   opts.watch       extra setting keys that re-place it
---------------------------------------------------------------------------

function M:CreateMarker(opts)
    local host = self
    local positionKey, lockedKey = opts.positionKey or "position", opts.lockedKey or "locked"
    local marker = CreateFrame("Frame", opts.name, UIParent)
    marker:SetSize(170, 56)
    marker:SetFrameStrata(opts.strata or "HIGH")
    marker:SetMovable(true)
    marker:SetClampedToScreen(true)
    marker:RegisterForDrag("LeftButton")
    marker:SetScript("OnDragStart", function(frame) frame:StartMoving() end)
    marker:SetScript("OnDragStop", function(frame)
        frame:StopMovingOrSizing()
        local point, _, relativePoint, x, y = frame:GetPoint(1)
        host:Set(positionKey, { point = point, relativePoint = relativePoint, x = x, y = y })
    end)
    marker:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then host:Set(lockedKey, true) end
    end)

    local box = CreateFrame("Frame", nil, marker)
    box:SetAllPoints()
    if private.BazSkin then private.BazSkin.CreateBorder(box, { fillAlpha = 0.9 }) end
    box.title = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    box.title:SetPoint("CENTER", 0, 8)
    box.title:SetText(opts.title or host.title)
    box.hint = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    box.hint:SetPoint("TOP", box.title, "BOTTOM", 0, -4)
    box.hint:SetText("Drag to move  ·  Right-click to lock")
    marker.box = box

    -- Wide and tall enough for its text in whatever font it is drawn in.
    function marker:Fit()
        local width = math.max(box.title:GetStringWidth(), box.hint:GetStringWidth())
        local height = box.title:GetStringHeight() + box.hint:GetStringHeight() + 4
        self:SetSize(math.ceil(width) + 40, math.max(56, math.ceil(height) + 28))
    end

    function marker:IsUnlocked()
        return not host:Get(lockedKey) and (not opts.active or opts.active())
    end

    function marker:Apply()
        local pos = host:Get(positionKey) or {}
        self:ClearAllPoints()
        self:SetPoint(pos.point or "CENTER", UIParent, pos.relativePoint or pos.point or "CENTER", pos.x or 0, pos.y or 0)
        local unlocked = self:IsUnlocked()
        self:EnableMouse(unlocked)
        box:SetShown(unlocked)
        if unlocked and opts.fit then self:Fit() end
        if opts.onApply then opts.onApply(self, unlocked) end
    end

    function marker:Reset()
        host:Set(positionKey, Copy(host.defaults[positionKey]))
    end

    local watch = { [positionKey] = true, [lockedKey] = true, ["*"] = true }
    for _, key in ipairs(opts.watch or {}) do watch[key] = true end
    host:OnSettingChanged(function(key) if watch[key] then marker:Apply() end end)
    return marker
end
