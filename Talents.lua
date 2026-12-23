-- SPDX-License-Identifier: MIT
local host = BazUI

local function HighestFrameLevel(frame)
    local level = frame:GetFrameLevel()
    for _, child in ipairs({frame:GetChildren()}) do
        level = math.max(level, HighestFrameLevel(child))
    end
    return level
end

-- The native TalentsFrame depends on its PlayerSpellsFrame parent for
-- configuration, inspection, and specialization. Dock the whole owner
-- while this page is visible, then return it to its normal location.
function host.BuildTalentsPage(page)
    local docked, hookedOwner
    local label = host.Theme.FontString(page, "OVERLAY", "GameFontHighlight")
    label:SetPoint("CENTER")
    local tabs = {
        { id = "primary", title = DUAL_SPEC_PRIMARY or "Primary", icon = "Interface\\Icons\\Ability_Marksmanship" },
        { id = "secondary", title = DUAL_SPEC_SECONDARY or "Secondary", icon = "Interface\\Icons\\Ability_DualWield" },
    }

    local function NativeTabID(talents, id)
        return id == "primary" and talents.primarySpecTabID or talents.secondarySpecTabID
    end

    local function RefreshSideTabs()
        if not docked then return end
        local talents = docked.owner.TalentsFrame
        for _, tab in ipairs(tabs) do
            local id = NativeTabID(talents, tab.id)
            local enabled = id and talents.TabSystem:IsTabEnabled(id)
            page:SetSideTabEnabled(tab.id, enabled, TALENT_SPEC_LOCKED or "Secondary specialization locked")
            if id == talents:GetTab() then page:SetSideTabSelected(tab.id) end
        end
    end

    page:SetSideTabs(tabs, function(_, id)
        if not docked then return false end
        local talents = docked.owner.TalentsFrame
        local nativeID = NativeTabID(talents, id)
        if not nativeID or not talents.TabSystem:IsTabEnabled(nativeID) then return false end
        talents.TabSystem:SetTab(nativeID, true)
        RefreshSideTabs()
        return talents:GetTab() == nativeID
    end)
    page:SetSideTabEnabled("primary", false)
    page:SetSideTabEnabled("secondary", false)

    local function Detach(keepVisible)
        local saved = docked
        if not saved then return end
        docked = nil
        local owner = saved.owner
        if not keepVisible then owner:Hide() end
        if saved.searchPoints then
            local search = owner.TalentsFrame.SearchBox
            search:ClearAllPoints()
            for _, point in ipairs(saved.searchPoints) do search:SetPoint(unpack(point)) end
        end
        if saved.artPoints then
            local art = owner.TalentsFrame.ClassBackground
            art:ClearAllPoints()
            for _, point in ipairs(saved.artPoints) do art:SetPoint(unpack(point)) end
        end
        owner:ClearAllPoints()
        owner:SetParent(saved.parent)
        owner:SetScale(saved.scale)
        owner:SetFrameStrata(saved.strata)
        owner:SetFrameLevel(saved.level)
        owner:SetToplevel(saved.toplevel)
        owner:EnableMouse(saved.mouse)
        for _, point in ipairs(saved.points) do owner:SetPoint(unpack(point)) end
        for region, shown in pairs(saved.chrome) do
            if region == owner.TalentsFrame.TabSystem and owner:IsInspecting() then shown = false end
            region:SetShown(shown)
        end
        if saved.panInsets then owner.TalentsFrame.ButtonsParent:SetHitRectInsets(unpack(saved.panInsets)) end
        host.Window:SetHeaderLevel(nil)
        host.Window.divider:Show()
    end

    local function HookOwner(owner)
        if hookedOwner == owner then return end
        hookedOwner = owner
        owner:HookScript("OnHide", function()
            if not docked then return end
            local pageVisible = page:IsVisible()
            Detach()
            if pageVisible then host.Window:Hide() end
        end)
        -- The normal spellbook and inspection shortcuts still use the same
        -- owner. Release it before Blizzard opens a different native tab.
        hooksecurefunc(owner, "SetTab", function(_, id)
            if docked and (id ~= owner.talentTabID or owner:IsInspecting()) then
                -- Inspection has already populated the owner's inspect state.
                -- Leave it visible when returning it to its native position.
                Detach(owner:IsInspecting())
                host.Window:Hide()
            end
        end)
        hooksecurefunc(owner.TalentsFrame, "SetTab", RefreshSideTabs)
        hooksecurefunc(owner.TalentsFrame, "UpdateTabs", RefreshSideTabs)
    end

    local function Attach()
        if docked then return end
        if not PlayerSpellsFrame and PlayerSpellsFrame_LoadUI then PlayerSpellsFrame_LoadUI() end
        local owner = PlayerSpellsFrame
        if not owner or not owner.TalentsFrame then
            label:SetText("Talents are unavailable on this character.")
            label:Show()
            return
        end
        if owner:IsProtected() and InCombatLockdown() then
            label:SetText("Talents will open after combat.")
            label:Show()
            return
        end
        if owner:IsShown() then HideUIPanel(owner) end
        if owner:IsShown() then return end
        owner:ClearInspectUnit()
        if not owner:TrySetTab(PlayerSpellsUtil.FrameTabs.ClassTalents) then
            label:SetText("Talents are unavailable on this character.")
            label:Show()
            return
        end
        local talents = owner.TalentsFrame
        local window = host.Window
        local saved = {
            owner = owner, parent = owner:GetParent(), scale = owner:GetScale(),
            strata = owner:GetFrameStrata(), level = owner:GetFrameLevel(),
            toplevel = owner:IsToplevel(), mouse = owner:IsMouseEnabled(),
            points = {}, chrome = {},
        }
        for i = 1, owner:GetNumPoints() do saved.points[i] = { owner:GetPoint(i) } end
        for _, region in pairs({
            owner.NineSlice, owner.Bg, owner.TopTileStreaks, owner.PortraitContainer,
            owner.TitleContainer, owner.CloseButton,
            owner.TabSystem, talents.TabSystem, talents.Background,
        }) do
            saved.chrome[region] = region:IsShown()
            region:Hide()
        end
        local pan = talents.ButtonsParent
        if pan then
            saved.panInsets = { pan:GetHitRectInsets() }
            -- The native panning area starts above the visible talent tree.
            -- Exclude the common navigation header from its mouse hit area.
            pan:SetHitRectInsets(saved.panInsets[1], saved.panInsets[2],
                math.max(saved.panInsets[3], 48), saved.panInsets[4])
        end
        HookOwner(owner)
        docked = saved
        owner:ClearAllPoints()
        owner:SetParent(page)
        owner:SetScale(1)
        owner:SetFrameStrata(window.frame:GetFrameStrata())
        owner:SetToplevel(false)
        owner:EnableMouse(false)
        owner:SetPoint("TOPLEFT", window.frame, "TOPLEFT")
        owner:Show()
        -- Opposite Unspent Talents. The dropdown and preview follow the box.
        local search = talents.SearchBox
        if search and talents.BackgroundBorder then
            saved.searchPoints = {}
            for i = 1, search:GetNumPoints() do saved.searchPoints[i] = { search:GetPoint(i) } end
            search:ClearAllPoints()
            search:SetPoint("LEFT", talents.BackgroundBorder, "TOPLEFT", 24, -23)
        end
        -- Native OnShow refreshes its own tabs and chrome.
        for region in pairs(saved.chrome) do region:Hide() end
        window:SetHeaderLevel(math.min(9980, math.max(6000, HighestFrameLevel(owner) + 6)))
        local art = talents.ClassBackground
        if art and talents.BackgroundBorder then
            -- The native border extends 2 units sideways and 4 above the art.
            -- Align it to the shared divider while keeping the native bottom.
            saved.artPoints = {}
            for i = 1, art:GetNumPoints() do saved.artPoints[i] = { art:GetPoint(i) } end
            art:ClearAllPoints()
            art:SetPoint("TOPLEFT", window.divider, "TOPLEFT", 2, -4)
            art:SetPoint("TOPRIGHT", window.divider, "TOPRIGHT", -2, -4)
            art:SetPoint("BOTTOM", talents.Background, "BOTTOM", 0, 36)
            window.divider:Hide()
        end
        label:Hide()
        RefreshSideTabs()
    end

    page.Refresh = Attach
    page:HookScript("OnShow", Attach)
    page:HookScript("OnHide", function() Detach() end)
    page:RegisterEvent("PLAYER_REGEN_ENABLED")
    page:SetScript("OnEvent", function() if page:IsVisible() then Attach() end end)
end
