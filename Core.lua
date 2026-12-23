-- SPDX-License-Identifier: MIT
local _, private = ...
local host = private.BazHost:Create({
    title = "BazUI",
    db = "BazUIWindowDB",
    slash = { "/bazui", "/bui" },
    keep = { "window", "selectedTab" },
})
BazUI = host
host.ICON = "Interface\\Icons\\INV_Misc_Book_09"
host.defaults.window = {}
host.defaults.selectedTab = "character"
host.tabs = {}

-- An addon that depends on BazUI can register its own page during load or
-- later in the session. The builder receives a page frame on first selection.
function host:RegisterTab(spec)
    assert(type(spec) == "table" and type(spec.id) == "string" and spec.id ~= "", "A tab needs an ID")
    assert(type(spec.name) == "string" and spec.name ~= "", "A tab needs a name")
    assert(not self.tabs[spec.id], "BazUI tab already registered: " .. spec.id)
    assert(spec.build == nil or type(spec.build) == "function", "A tab builder must be a function")
    self.tabs[spec.id] = spec
    if self.Window then self.Window:RebuildTabs() end
end

function host:GetTabs()
    local tabs = {}
    for _, spec in pairs(self.tabs) do tabs[#tabs + 1] = spec end
    table.sort(tabs, function(a, b)
        local aOrder, bOrder = tonumber(a.order) or 1000, tonumber(b.order) or 1000
        if aOrder ~= bOrder then return aOrder < bOrder end
        return a.id < b.id
    end)
    return tabs
end

function host:OpenTab(id)
    if id=="utilities" then id="macros" end
    local socialView=({friends="friends",groups="finder",raid="raid",channels="channels",quick="quick"})[id]
    if id and not socialView and not self.tabs[id] then return false end
    if not self:IsReady() then
        self:QueueForLogin(function() self:OpenTab(id) end)
        return true
    end
    if socialView then
        if not self:SocialAvailable(socialView) then return false end
        self.Window:Open("social")
        self.Window.pages.social:Switch(socialView)
        return true
    end
    return self.Window:Open(id)
end

local Command = host.Command
function host:Command(message)
    if (message or ""):match("^%s*$") then return self.Window:Toggle() end
    return Command(self, message)
end

host:AddCommand("show", "open BazUI", function() host:OpenTab() end)
host:AddCommand("hide", "close BazUI", function() host.Window:Hide() end)
host:AddCommand("tab", "open a named tab", function(id)
    id = id:lower()
    if not host:OpenTab(id) then
        local names = {}
        for _, tab in ipairs(host:GetTabs()) do names[#names + 1] = tab.id end
        host:Print("Available tabs: " .. table.concat(names, ", "))
    end
end)
host:AddCommand("reset", "reset the window position", function() host.Window:ResetPosition() end)
