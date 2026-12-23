-- SPDX-License-Identifier: MIT
local _, private = ...
local host = BazUI
local Section, Add, Button = host:NewSettingsSpec()
Section("window", "BazUI window", 1)
Button("window", "open", "Open BazUI", function() host:OpenTab() end)
Button("window", "resetPosition", "Reset window position", function() host.Window:ResetPosition() end)
Section("navigation","Panel shortcuts",2)
Add("navigation","panelKeys","Open BazUI with panel keybinds","toggle",true,
    {desc="Use your current panel keys outside combat. Press the same shortcut again to close BazUI."})
Add("navigation","panelMenu","Open BazUI from the micro menu","toggle",true,
    {desc="Route left clicks on supported menu buttons to BazUI outside combat."})

Section("character","Character",3)
Add("character","characterScene","Character background","select","auto",{
    desc="Automatic matches your class and uses your race or faction for Druids.",
    values={auto="Automatic", MAGE="Mage", WARRIOR="Warrior", PALADIN="Paladin",
        HUNTER="Hunter", ROGUE="Rogue", PRIEST="Priest", SHAMAN="Shaman",
        WARLOCK="Warlock", DRUID="Night Elf Druid", TAUREN_DRUID="Tauren Druid"},
    sorting={"auto","HUNTER","MAGE","DRUID","PALADIN","PRIEST","ROGUE","SHAMAN","TAUREN_DRUID","WARLOCK","WARRIOR"},
})
Add("character","characterStandard","Homeland","select",nil,private.homelandOption)
Add("character","animatedMist","Animate mist","toggle",true,
    {desc="Turn all moving mist on or off."})
Add("character","foregroundMist","Foreground mist","toggle",true,
    {desc="With animated mist on, let mist drift in front of your character's lower legs."})

Section("guild","Guild chat",4)
Add("guild","guildHistoryLimit","Messages kept per character","select","5000",{
    desc="Older messages are discarded when you lower the limit.",
    values={["100"]="100",["500"]="500",["1000"]="1,000",["2500"]="2,500",["5000"]="5,000"},
    sorting={"100","500","1000","2500","5000"},
})

host.launcher = private.BazLauncher:Create({
    name = "BazUI", icon = host.ICON,
    version = function() return host.version end,
    store = function() return BazUIWindowDB end,
    settings = function() host.Window:Toggle() end,
    rightClick = { "open settings", function() host:ShowOptions() end },
    tooltip = function(tooltip)
        tooltip:SetText("BazUI")
        tooltip:AddLine("Left-click to open or close BazUI", .9, .9, .9)
        tooltip:AddLine("Right-click to open settings", .9, .9, .9)
    end,
})
host.launcher:AddToSettings(host.settingsSpec)

function host:ShowOptions()
    self:OpenOptionsPanel(self.name)
end

host:OnInitialize(function()
    host:RegisterOptionsTable(host.name, function()
        return host:BuildOptionsTableFromSpec(host.name, { name = "BazUI", headers = true })
    end)
    host:AddToSettings(host.name, "BazUI")
    host.launcher:Initialize()
end)
