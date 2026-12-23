-- SPDX-License-Identifier: MIT
local window=BazUI.Window
local characterFrames={
    reputation="ReputationFrame",skills="SkillsFrame",statistics="StatisticsFrame",
    pvp="PVPRankFrame",currency="TokenFrame",
}
local function Allowed()
    return not InCombatLockdown() and not DISALLOW_FRAME_TOGGLING and not (Kiosk and Kiosk.IsEnabled())
end
-- Switch modes only after Blizzard has opened the character panel.
local function SelectCharacterMode(p)
    if not CharacterFrame:IsShown() then return end
    local target="PaperDollFrame"
    for id,name in pairs(characterFrames) do
        if p.selectedSideTab and p.selectedSideTab==p.sideTabIDs[id] then target=name; break end
    end
    if CharacterFrame.activeSubframe==target then return end
    for _,tab in ipairs(CharacterFrame.ModeTabs.Tabs) do
        if tab.frameName==target then
            CharacterFrame:OnModeTabClicked(tab)
            return
        end
    end
end
local function Social(p)
    if p.view=="finder" then
        if not LFGVanilla_ShowFrame and GroupFinderVanillaStyle_LoadUI then GroupFinderVanillaStyle_LoadUI() end
        if LFGVanilla_ShowFrame then LFGVanilla_ShowFrame(({list=1,browse=2,who=3})[p.finder.mode]) end
    elseif p.view=="raid" then ToggleRaidFrame()
    elseif p.view=="channels" then ToggleChannelFrame()
    elseif p.view=="ignored" then ToggleIgnorePanel()
    else OpenFriendsFrame(p.view=="quick" and FRIEND_TAB_QUICK_JOIN or FRIEND_TAB_FRIENDS) end
end
-- Let Blizzard populate its protected spell buttons through the native click.
-- Do not change categories from addon Lua after the handoff.
local function BookVisible()
    return PlayerSpellsFrame and PlayerSpellsFrame:IsShown()
        and PlayerSpellsFrame.SpellBookFrame and PlayerSpellsFrame.SpellBookFrame:IsShown()
end
window.originalActions={
    social=Social,
    character=SelectCharacterMode,
    spellbook=function()
        if BookVisible() then window:Hide() end
    end,
    talents=function() PlayerSpellsUtil.ToggleClassTalentOrSpecFrame() end,
    professions=function() ToggleProfessionsBook() end,
    quests=function() ToggleQuestLog() end,
    collections=function(p) SetCollectionsJournalShown(true,p.tab.index) end,
    guild=function(p) p:OpenSeparate() end,
    legacy=function() ToggleLegacySystemUI() end,
    calendar=function() if not CalendarFrame or not CalendarFrame:IsShown() then ToggleCalendar() end end,
    macros=function() ShowMacroFrame() end,
}
function window:DismissOriginalPanels()
    if not Allowed() then return end
    local function Dismiss(frame)
        if frame and frame:IsShown() then HideUIPanel(frame) end
    end
    Dismiss(CharacterFrame)
    if BookVisible() then Dismiss(PlayerSpellsFrame) end
    Dismiss(CommunitiesFrame)
    if GuildFrame and GuildFrame:IsVisible() then Dismiss(GuildFrame) end
end

local nativeButtons={character="CharacterMicroButton",spellbook="SpellbookMicroButton",guild="GuildMicroButton"}
local function Visible(id)
    if id=="character" then return CharacterFrame:IsShown() end
    if id=="spellbook" then return BookVisible() end
    return (CommunitiesFrame and CommunitiesFrame:IsShown()) or (GuildFrame and GuildFrame:IsVisible())
end
local function StyleOriginalButton(b)
    b:RegisterForClicks("LeftButtonUp")
    b:SetAttribute("useOnKeyDown",false)
    local close=window.frame.bazClose
    b:SetSize(close:GetWidth(),close:GetHeight())
    -- Use the copper sheet directly. The character-select atlas names
    -- aren't reliably available in the in-game UI.
    local function Tile(texture,x,y,width)
        -- Trim the eye's extra shadow so its copper rim matches the X.
        x,y=x+4,y+8
        texture:SetAllPoints(b)
        texture:SetTexCoord(x/width,(x+117)/width,y/512,(y+119)/512)
    end
    local copper=8064267
    b:SetNormalTexture(copper)
    b:SetPushedTexture(copper)
    b:SetDisabledTexture(copper)
    Tile(b:GetNormalTexture(),261,131,512)
    Tile(b:GetPushedTexture(),261,261,512)
    Tile(b:GetDisabledTexture(),131,261,512)
    b:SetHighlightTexture(5933889,"ADD")
    Tile(b:GetHighlightTexture(),391,131,1024)
    b:SetScript("OnEnter",function()
        GameTooltip:SetOwner(b,"ANCHOR_LEFT")
        GameTooltip:SetText("Open Default "..BazUI.tabs[window.activeTab].name.." Panel")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
end

function window:BuildOriginalButton()
    local b=CreateFrame("Button",nil,self.frame,"InsecureActionButtonTemplate")
    StyleOriginalButton(b)
    self.original=b
    b:SetPoint("RIGHT",self.frame.bazClose,"LEFT",0,0)
    -- CharacterFrame reads secret health values on show. Its click must start
    -- on a secure button, independent of the movable, unprotected window.
    local secure
    local pending
    local function Prepare(button,mouse)
        pending=nil
        if mouse~="LeftButton" or not Allowed() then return end
        local id=self.activeTab
        if not button:IsVisible() or id=="character" then return end
        if not self.originalActions[id] then return end
        if nativeButtons[id] then
            if KeybindFrames_InQuickKeybindMode and KeybindFrames_InQuickKeybindMode() then return end
            if not Visible(id) then
                local target=_G[nativeButtons[id]]
                if not target or not target:IsEnabled() then
                    BazUI:Print("The original "..BazUI.tabs[id].name.." panel is unavailable.")
                    return
                end
                button:SetAttribute("clickbutton",target)
                button:SetAttribute("type","click")
            end
        end
        pending=id
        self:Hide()
    end
    local function Finish(button)
        local id=pending
        pending=nil
        if InCombatLockdown() then return end
        button:SetAttribute("type",nil)
        button:SetAttribute("clickbutton",nil)
        if not id then return end
        if nativeButtons[id] and not Visible(id) then
            C_Timer.After(0,function()
                if not Visible(id) and not self.frame:IsShown() and self.activeTab==id and Allowed() then
                    self:Open(id)
                    BazUI:Print("The original "..BazUI.tabs[id].name.." panel didn't open.")
                end
            end)
            return
        end
        self.originalActions[id](self.pages[id])
    end
    b:SetScript("PreClick",Prepare)
    b:SetScript("PostClick",Finish)
    local function Sync()
        if InCombatLockdown() then return end
        if self.activeTab~="character" or not self.frame:IsVisible() then
            if secure and secure:IsShown() then secure:Hide() end
            return
        end
        local close=self.frame.bazClose
        local x,y=close:GetCenter()
        if not x then return end
        if not secure then
            secure=CreateFrame("Button",nil,UIParent,"SecureActionButtonTemplate,SecureHandlerStateTemplate")
            self.characterArrow=secure
            StyleOriginalButton(secure)
            secure:EnableMouse(true)
            secure:SetFrameStrata("FULLSCREEN_DIALOG")
            secure:SetAttribute("_onstate-lock",[[if newstate=="locked" then self:Hide() end]])
            RegisterStateDriver(secure,"lock","[combat] locked; free")
            -- Leave the native click entirely to Blizzard. Don't run any
            -- panel cleanup or change action attributes in PreClick.
            secure:SetAttribute("clickbutton",CharacterMicroButton)
            secure:SetScript("OnMouseDown",function()
                if not Allowed() then return end
                local side=self.pages.character.sidebar
                if side then side.Reset() end
            end)
            secure:SetScript("PostClick",function()
                if not Allowed() or self.activeTab~="character" then return end
                if not CharacterFrame:IsShown() then
                    BazUI:Print("The original Character panel didn't open.")
                    return
                end
                self:Hide()
                SelectCharacterMode(self.pages.character)
            end)
        end
        local enabled=Allowed() and not (KeybindFrames_InQuickKeybindMode and KeybindFrames_InQuickKeybindMode())
            and (CharacterFrame:IsShown() or (CharacterMicroButton and CharacterMicroButton:IsEnabled()))
        local action=enabled and not CharacterFrame:IsShown() and "click" or nil
        if secure.action~=action then
            secure.action=action
            secure:SetAttribute("type",action)
        end
        if secure.available~=enabled then
            secure.available=enabled
            secure:SetEnabled(not not enabled)
        end
        x=x-(close:GetWidth()+secure:GetWidth())/2
        local scale=close:GetEffectiveScale()/UIParent:GetEffectiveScale()
        if secure.lastX~=x or secure.lastY~=y or secure.lastScale~=scale then
            secure.lastX,secure.lastY,secure.lastScale=x,y,scale
            secure:SetScale(scale)
            secure:ClearAllPoints()
            secure:SetPoint("CENTER",UIParent,"BOTTOMLEFT",x,y)
        end
        if not secure:IsShown() then secure:Show() end
    end
    self.frame:HookScript("OnUpdate",Sync)
    self.frame:HookScript("OnHide",function()
        if secure and not InCombatLockdown() then secure:Hide() end
    end)
end
