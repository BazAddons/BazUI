-- SPDX-License-Identifier: MIT
local _,private=...
local host=BazUI
local milestone=25
-- IDs match LegacySystemFrame.Pages. The level milestone is only a guide.
local sections={
    {id="track",title="Reward Track",icon="Interface\\Icons\\INV_Misc_TreasureChest04a",
        art="Legacy-Rewards-Tracker-background",text="Follow your Legacy progress and see the rewards at each milestone."},
    {id="challenges",title="Challenges",icon="Interface\\Icons\\achievement_guildperk_honorablemention",
        art="Legacy-Challenge-BG",text="Browse challenges by category and check which objectives you still need."},
    {id="tree",title="Legacy Tree",icon="Interface\\Icons\\achievement_guildperk_everybodysfriend",
        art="Legacy-Tree-Frame-background",text="Explore the Professions, Adventure and Progression trees and choose where to spend your points."},
}
local function Unlocked()
    local c=Constants and Constants.LegacyConsts
    if not (c and C_MajorFactions) then return false end
    local level=C_MajorFactions.GetCurrentRenownLevel(c.LEGACY_REWARD_TRACK_FACTION_ID)
    return not (issecretvalue and issecretvalue(level)) and level and level>0
end

local function Preview(page)
    local box=CreateFrame("Frame",nil,page)
    box:SetAllPoints(page)
    local shade=box:CreateTexture(nil,"BORDER")
    shade:SetAllPoints(box)
    shade:SetColorTexture(.025,.017,.012,.74)
    local rim=box:CreateTexture(nil,"ARTWORK")
    rim:SetAtlas("common-insideframe")
    rim:SetAllPoints(box)
    local crest=box:CreateTexture(nil,"ARTWORK")
    crest:SetAtlas("Legacy-up-c60")
    crest:SetSize(90,124)
    crest:SetPoint("TOP",0,-68)
    local function Text(font,y,width)
        local t=private.Panels.Label(box,font,"TOP",0,-y,width,"CENTER")
        t:SetWordWrap(true)
        return t
    end
    box.title=Text("GameFontNormalLarge",202,600)
    box.description=Text("GameFontHighlight",239,444)
    box.state=Text("GameFontNormalLarge",344,640)
    box.progress=private.BazSkin.CreateProgressBar(box,440,{fontFactory=host.Theme.FontString})
    box.progress:SetPoint("TOP",0,-380)
    box.hint=Text("GameFontHighlight",432,540)
    function box:Update(section,reason)
        self:Show()
        self.title:SetText(section.title)
        self.description:SetText(section.text)
        local level=UnitLevel("player") or 0
        local showLevel=not reason and level>0 and level<milestone
        self.progress:SetShown(showLevel)
        self.state:SetText(reason and "Legacy unavailable" or "Legacy locked")
        if showLevel then
            local left=milestone-level
            self.progress:SetProgress(level/milestone,("Level %d / %d"):format(level,milestone),0,{r=.91,g=.61,b=.13})
            self.hint:SetText(("%d %s remaining"):format(left,left==1 and "level" or "levels"))
        else
            self.hint:SetText(reason or LEGACY_MICRO_BUTTON_LOCKED_TOOLTIP or "Legacy becomes available when you earn your first Legacy renown level.")
        end
    end
    return box
end

function host.BuildLegacyPage(page)
    private.Panels.Fit(page)
    local backdrop=page:CreateTexture(nil,"BACKGROUND")
    backdrop:SetAllPoints(page)
    backdrop:SetVertexColor(.48,.48,.48)
    page.preview=Preview(page)
    local saved,hooked
    local function Select(idx)
        local section=sections[idx]
        if not section then return end
        page.index=idx
        backdrop:SetAtlas(section.art)
        page:SetSideTabSelected(section.id)
    end
    local function Release()
        if not saved then return end
        local old=saved
        saved=nil
        local f=old.frame
        f:Hide()
        f:ClearAllPoints()
        f:SetParent(old.parent)
        f:SetScale(old.scale)
        f:SetFrameStrata(old.strata)
        f:SetFrameLevel(old.level)
        f:SetToplevel(old.top)
        f:EnableMouse(old.mouse)
        for _,point in ipairs(old.points) do f:SetPoint(unpack(point)) end
        for region,shown in pairs(old.chrome) do region:SetShown(shown) end
        host.Window:SetHeaderLevel(nil)
    end
    local function Attach()
        if not Unlocked() then
            Release()
            page.preview:Update(sections[page.index])
            return
        end
        if saved then return end
        local function Wait(reason) page.preview:Update(sections[page.index],reason) end
        if InCombatLockdown() then return Wait("Legacy will open after combat.") end
        if not LegacySystemFrame and LegacySystemFrame_LoadUI then LegacySystemFrame_LoadUI() end
        local f=LegacySystemFrame
        if not f or not f.Pages or not f.Tabs or f:IsProtected() then
            return Wait("The game could not load the Legacy panel. Try reopening this tab.")
        end
        if f:IsShown() then return Wait("Close the separate Legacy window, then reopen this tab.") end
        if hooked~=f then
            hooked=f
            hooksecurefunc(f,"SelectPage",function(_,idx)
                if saved and saved.frame==f then Select(idx) end
            end)
            f:HookScript("OnHide",function()
                if not saved or saved.frame~=f then return end
                Release()
                if page:IsVisible() then host.Window:Hide() end
            end)
        end
        -- Keep the native owner and its three pages together. Only the
        -- surrounding window and duplicate side controls belong to BazUI.
        saved={frame=f,parent=f:GetParent(),scale=f:GetScale(),strata=f:GetFrameStrata(),
            level=f:GetFrameLevel(),top=f:IsToplevel(),mouse=f:IsMouseEnabled(),points={},chrome={}}
        for i=1,f:GetNumPoints() do saved.points[i]={f:GetPoint(i)} end
        local function Remember(region) saved.chrome[region]=region:IsShown() end
        for _,region in pairs({f.NineSlice,f.Bg,f.TopTileStreaks,f.PortraitContainer,
            f.TitleContainer,f.CloseButton,f.TabIndicators}) do Remember(region) end
        for _,tab in ipairs(f.Tabs) do Remember(tab) end
        page.preview:Hide()
        f:ClearAllPoints()
        f:SetParent(page)
        f:SetFrameStrata(host.Window.frame:GetFrameStrata())
        f:SetFrameLevel(page:GetFrameLevel()+2)
        f:SetToplevel(false)
        f:EnableMouse(false)
        -- Preserve the native 920 x 575 artwork and talent hit regions.
        f:SetScale(math.min(page:GetWidth()/920,page:GetHeight()/575))
        f:SetPoint("CENTER",page,"CENTER")
        f:SelectPage(page.index)
        f:Show()
        if not saved then return end
        for region in pairs(saved.chrome) do region:Hide() end
        host.Window:SetHeaderLevel(6000)
    end
    page:SetSideTabs(sections,function(_,id)
        for idx,section in ipairs(sections) do
            if section.id==id then
                if saved then EventRegistry:TriggerEvent("Legacy.SelectPage",idx)
                else Select(idx); Attach() end
                return true
            end
        end
        return false
    end)
    Select(1)
    page.Refresh=Attach
    page:SetScript("OnShow",Attach)
    page:SetScript("OnHide",Release)
    for _,event in ipairs({"MAJOR_FACTION_RENOWN_LEVEL_CHANGED","PLAYER_LEVEL_UP",
        "PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD"}) do page:RegisterEvent(event) end
    page:SetScript("OnEvent",function()
        C_Timer.After(0,function() if page:IsVisible() then Attach() end end)
    end)
end
