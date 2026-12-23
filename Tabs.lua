-- SPDX-License-Identifier: MIT
-- Built-in tabs declare their identity and optional content builder.
local host = BazUI
local tabs = {
    { id = "character", name = "Character", icon = "Interface\\Icons\\INV_Chest_Cloth_17", build = host.BuildCharacterPage },
    { id = "spellbook", name = "Spellbook", icon = "Interface\\Icons\\INV_Misc_Book_09", build = host.BuildSpellbookPage },
    { id = "talents", name = "Talents", icon = "Interface\\Icons\\Ability_Marksmanship", build = host.BuildTalentsPage },
    { id = "professions", name = "Professions", icon = "Interface\\Icons\\INV_SideTab_Professions_c60", build = host.BuildProfessionsPage },
    { id = "quests", name = "Quests", icon = "Interface\\Icons\\INV_Misc_Book_07", build = host.BuildQuestsPage },
    { id = "collections", name = "Collections", icon = "Interface\\Icons\\Ability_Mount_RidingHorse", build = host.BuildCollectionsPage },
    { id = "guild", name = "Guild", icon = "Interface\\Icons\\INV_Misc_TabardPVP_01", build = host.BuildGuildPage },
    { id = "social", name = "Social", icon = "Interface\\Icons\\INV_Misc_GroupLooking", build = host.BuildSocialPage },
    { id = "legacy", name = "Legacy", icon = "Interface\\Icons\\INV_Misc_Book_09", iconAtlas = "Legacy-up-c60", build = host.BuildLegacyPage },
    { id = "calendar", name = "Calendar", icon = 134328, build = host.BuildCalendarPage },
    { id = "macros", name = "Macros", icon = 134939, build = host.BuildMacrosPage },
}
for index, spec in ipairs(tabs) do
    spec.order = index * 10
    host:RegisterTab(spec)
end
