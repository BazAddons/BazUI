-- SPDX-License-Identifier: MIT
local host=BazUI
local routes={
    TOGGLECHARACTER0={"character","equipment","CharacterMicroButton"},
    TOGGLECHARACTER2={"character","reputation"},
    TOGGLECHARACTER4={"character","pvp"},
    TOGGLECURRENCY={"character","currency"},
    TOGGLESPELLBOOK={"spellbook",nil,"SpellbookMicroButton"},
    TOGGLEPETBOOK={"spellbook","pet"},
    TOGGLETALENTS={"talents",nil,"TalentMicroButton"},
    TOGGLELEGACYSYSTEM={"legacy",nil,"LegacyMicroButton"},
    TOGGLEPROFESSIONBOOK={"professions",nil,"ProfessionMicroButton"},
    TOGGLEQUESTLOG={"quests",nil,"QuestLogMicroButton"},
    TOGGLECOLLECTIONS={"collections",nil,"CollectionsMicroButton"},
    TOGGLECOLLECTIONSMOUNTJOURNAL={"collections","mounts"},
    TOGGLECOLLECTIONSPETJOURNAL={"collections","pets"},
    TOGGLECOLLECTIONSTOYBOX={"collections","toys"},
    TOGGLECOLLECTIONSWARDROBE={"collections","looks"},
    TOGGLEGUILDTAB={"guild",nil,"GuildMicroButton"},
    TOGGLESOCIAL={"social","friends","SocialsMicroButton"},
    TOGGLEFRIENDSTAB={"social","friends"},
    TOGGLERAIDTAB={"social","raid"},
    TOGGLECHATTAB={"social","channels"},
    TOGGLEGROUPFINDER={"social","finder","LFDMicroButton"},
    TOGGLEWHOTAB={"social","finder",nil,"who"},
}
local function Destination(page,id)
    if id~="pet" then return id end
    for _,line in ipairs(page.lines or {}) do
        if line.bank==Enum.SpellBookSpellBank.Pet then return line.id end
    end
end
local function Navigate(route)
    if InCombatLockdown() or DISALLOW_FRAME_TOGGLING or (Kiosk and Kiosk.IsEnabled()) then return end
    local tab,side,_,finderTab=unpack(route,1,4)
    local window=host.Window
    local visible=window.frame and window.frame:IsShown()
    if visible and window.activeTab==tab then
        local page=window.pages[tab]
        local id=Destination(page,side)
        local same=not id or (page.sideTabIDs and page.selectedSideTab==page.sideTabIDs[id])
        if same and (not finderTab or page.finder.mode==finderTab) then
            window:Hide()
            return
        end
    else
        host:OpenTab(tab)
    end
    local page=window.pages[tab]
    if not page or not side then return end
    local id=Destination(page,side)
    local key=id and page.sideTabIDs and page.sideTabIDs[id]
    if key and window.sideActions[key] and window.sideActions[key]() then
        page:SetSideTabSelected(id)
        if finderTab and page.finder then page.finder:Switch(finderTab) end
    end
end

-- Override physical keys for this session only. Clear the override from
-- the secure state driver when combat starts, before insecure events fire.
local driver=CreateFrame("Frame",nil,UIParent,"SecureHandlerStateTemplate")
local buttons,overlays={},{}
local function Editing()
    return KeybindFrames_InQuickKeybindMode and KeybindFrames_InQuickKeybindMode()
end
local function Keys()
    if not SetOverrideBindingClick or not RegisterStateDriver or InCombatLockdown() then return end
    ClearOverrideBindings(driver)
    if not host:Get("panelKeys") or Editing() then return end
    for action,route in pairs(routes) do
        local keys=(route[1]~="social" or host:SocialAvailable(route[2])) and {GetBindingKey(action)} or {}
        if #keys>0 and (action~="TOGGLEPETBOOK" or (PetHasSpellbook and PetHasSpellbook())) then
            local name="BazUIPanelKey_"..action
            if not buttons[action] then
                local button=CreateFrame("Button",name,UIParent)
                button:RegisterForClicks("LeftButtonUp")
                button:SetScript("OnClick",function() Navigate(route) end)
                buttons[action]=button
            end
            for _,key in ipairs(keys) do
                SetOverrideBindingClick(driver,false,key,name,"LeftButton")
            end
        end
    end
end

-- Leave Blizzard's scripts and mouseover tooltips intact.
-- Child hit areas follow the original buttons if BazBars moves them.
local function Menu()
    local enabled=host:Get("panelMenu") and not InCombatLockdown() and not Editing()
    for _,route in pairs(routes) do
        local parent=route[3] and _G[route[3]]
        if parent then
            local hit=overlays[parent]
            if enabled and not hit then
                hit=CreateFrame("Button",nil,parent)
                hit:SetAllPoints(parent)
                hit:SetMouseMotionEnabled(false)
                hit:RegisterForClicks("LeftButtonUp")
                hit:SetScript("OnClick",function()
                    if parent:IsEnabled() or route[1]=="legacy" then Navigate(route) end
                end)
                overlays[parent]=hit
            end
            if hit then hit:SetShown(enabled) end
        end
    end
end
local refreshing=false
local function Refresh()
    if refreshing or not host:IsReady() then return end
    refreshing=true
    Keys()
    Menu()
    refreshing=false
end
host:OnSettingChanged(function(key)
    if key=="*" or key=="panelKeys" or key=="panelMenu" then Refresh() end
end)
if RegisterStateDriver then
    driver:SetAttribute("_onstate-bazcombat",[[if newstate == "combat" then self:ClearBindings() end]])
    RegisterStateDriver(driver,"bazcombat","[combat] combat; normal")
end
local hooked
for _,event in ipairs({"PLAYER_LOGIN","PLAYER_ENTERING_WORLD","UPDATE_BINDINGS","PLAYER_REGEN_ENABLED",
    "PLAYER_REGEN_DISABLED","UNIT_PET","ADDON_LOADED"}) do driver:RegisterEvent(event) end
driver:SetScript("OnEvent",function(_,event,unit)
    if not hooked and QuickKeybindFrame then
        hooked=true
        QuickKeybindFrame:HookScript("OnShow",Refresh)
        QuickKeybindFrame:HookScript("OnHide",Refresh)
    elseif event=="ADDON_LOADED" and unit~="Blizzard_GroupFinder_VanillaStyle" then return end
    if event=="UNIT_PET" and unit~="player" then return end
    Refresh()
end)
