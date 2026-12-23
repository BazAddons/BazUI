-- SPDX-License-Identifier: MIT
local host = BazUI
local modes = {
    {"equipment","Character","INV_Chest_Cloth_17"},
    {"reputation","Reputation","INV_SideTab_Reputation2_c60"},
    {"skills","Skills","Ability_Racial_JackofAllTrades"},
    {"pvp","PvP","INV_SideTab_Honor_"},
    {"currency","Currency","INV_SideTab_Currency_c60"},
    {"statistics","Statistics","INV_SideTab_Stats_c60"},
}

-- Read the client's lists without changing the native Character window's mode.
local sources = {}
local function Header(add, name, collapsed, toggle)
    add({header=true, name=name, collapsed=collapsed, toggle=toggle})
end

function sources.reputation(add)
    for i=1,C_Reputation.GetNumFactions() do
        local f = C_Reputation.GetFactionDataByIndex(i)
        if f and f.isHeader then
            Header(add,f.name,f.isCollapsed,function()
                if f.isCollapsed then C_Reputation.ExpandFactionHeader(i)
                else C_Reputation.CollapseFactionHeader(i) end
            end)
        end
        if f and (not f.isHeader or f.isHeaderWithRep) and f.factionID > 0 then
            local standing = GetText("FACTION_STANDING_LABEL"..f.reaction,UnitSex("player"))
            local points = f.currentStanding - f.currentReactionThreshold
            local span = f.nextReactionThreshold - f.currentReactionThreshold
            local progress = span > 0 and ("%d / %d"):format(points,span) or "Maximum standing"
            add({id=f.factionID,name=f.name,value=standing, fraction=span>0 and points/span or 1,
                progress=progress,reaction=f.reaction,index=i,
                detail=progress.."\n\n"..(f.description or ""),
                action=f.isWatched and "Stop tracking" or "Track reputation",
                run=function()
                    local current = C_Reputation.GetFactionDataByIndex(i)
                    if current and current.factionID == f.factionID then
                        C_Reputation.SetWatchedFactionByIndex(current.isWatched and 0 or i)
                    end
                end})
        end
    end
end

function sources.skills(add)
    for i=1,C_SkillInfo.GetNumSkillLines() do
        local s = C_SkillInfo.GetSkillLineInfo(i)
        if s and s.parentSkillLineID == 0 and (s.isHeader and s.skillID or s.skillLineCategoryID) ~= 7 then
            if s.isHeader then
                Header(add,s.name,s.isCollapsed,function()
                    if s.isCollapsed then C_SkillInfo.ExpandSkillHeader(i)
                    else C_SkillInfo.CollapseSkillHeader(i) end
                end)
            else
                local bonus = s.modifier or 0
                if s.skillID == 95 then bonus = select(2,UnitDefenseSkill("player")) or 0 end
                local rank = s.maxRank > 1 and ("%d / %d"):format(s.rank,s.maxRank) or "Learned"
                local info = bonus ~= 0 and ("Modifier  %+d\nEffective rank  %d\n\n"):format(bonus,s.rank+bonus) or ""
                add({id=s.skillID,name=s.name,value=rank,detail=info..(s.description or ""),
                    fraction=s.maxRank > 1 and s.rank/s.maxRank or nil})
            end
        end
    end
end

function sources.currency(add)
    for i=1,C_CurrencyInfo.GetCurrencyListSize() do
        local c = C_CurrencyInfo.GetCurrencyListInfo(i)
        if c and c.isHeader then
            Header(add,c.name,not c.isHeaderExpanded,function()
                C_CurrencyInfo.ExpandCurrencyList(i,not c.isHeaderExpanded)
            end)
        elseif c then
            local detail = c.description or ""
            if (c.maxQuantity or 0)>0 then detail = detail.."\n\nTotal cap   "..c.maxQuantity end
            if (c.maxWeeklyQuantity or 0)>0 then
                detail = detail..("\n\nThis week   %d / %d"):format(c.quantityEarnedThisWeek or 0,c.maxWeeklyQuantity)
            end
            add({id=c.currencyID,name=c.name,value=tostring(c.quantity),icon=c.iconFileID,detail=detail,
                action=c.discovered and
                    (c.isShowInBackpack and "Remove from backpack" or "Show in backpack"),
                run=function()
                    local current = C_CurrencyInfo.GetCurrencyListInfo(i)
                    if current and current.currencyID == c.currencyID then
                        if not current.isShowInBackpack and BackpackTokenFrame then
                            local limit = BackpackTokenFrame:GetMaxTokensWatched()
                            if BackpackTokenFrame:GetNumWatchedTokens() >= limit then
                                UIErrorsFrame:AddMessage(TOO_MANY_WATCHED_TOKENS:format(limit),1,.15,.15)
                                return
                            end
                        end
                        C_CurrencyInfo.SetCurrencyBackpack(i,not current.isShowInBackpack)
                        if BackpackTokenFrame then BackpackTokenFrame:Update() end
                    end
                end})
        end
    end
end

function sources.pvp(add)
    local faction = 2800 -- Forever PvP rank progression
    local p = C_MajorFactions.GetMajorFactionProgressionInfo(faction)
    if not p then return end
    local rank = p.renownLevel or 0
    local earned, goal = p.renownReputationEarned or 0, p.renownLevelThreshold or 0
    local season = GetCurrentArenaSeason()
    local cap = p.currentWeekProgressiveMaxLevel or 0
    local summary = ("Current rank   %d\nSeason maximum   %d"):format(rank,p.maxLevel)
    if cap>0 then summary = summary.."\nWeekly rank cap   "..cap end
    add({id="season",name=season>0 and ("Season "..season) or "Honor progress",
        value=goal>0 and ("%d / %d"):format(earned,goal) or tostring(earned),
        detail=summary, fraction=goal>0 and earned/goal or nil})
    Header(add,"Honor ranks")
    for i=1,p.maxLevel do
        local key = ("PVP_RANK_%d_%d"):format(Enum.PvPRanks.Rank_1+i-1,UnitFactionGroup("player")=="Alliance" and 1 or 0)
        local title = GetText(key,UnitSex("player")) or ("Rank "..i)
        add({id=i,name=i..".  "..title,value=i==rank and "Current" or i<rank and "Earned" or "Locked",
            detail=function()
                local lines = {}
                local total = C_MajorFactions.GetTotalReputationForRenownLevel(faction,i)
                if total then lines[1] = "Total points   "..total end
                for _,reward in ipairs(C_MajorFactions.GetRenownRewardsForLevel(faction,i) or {}) do
                    if reward.description then lines[#lines+1] = reward.description end
                end
                return table.concat(lines,"\n\n")
            end})
    end
end

local collapsedStats={}
function sources.statistics(add,query)
    local ids = GetStatisticsCategoryList() or {}
    local children, seen = {}, {}
    for _,id in ipairs(ids) do
        local _, parent = GetCategoryInfo(id)
        parent = parent or -1
        children[parent] = children[parent] or {}
        table.insert(children[parent],id)
    end
    local function Visit(id,hidden,parentName)
        if seen[id] then return end
        seen[id] = true
        local name = GetCategoryInfo(id)
        local path=parentName and parentName.." / "..name or name
        if not hidden and children[id] and query=="" then
            Header(add,name,collapsedStats[id],function()
                collapsedStats[id]=not collapsedStats[id]
            end)
            hidden=collapsedStats[id]
        end
        local count = not hidden and GetCategoryNumAchievements(id) or 0
        if count>0 then
            local label=children[id] and "General" or name
            local fullName=children[id] and path.." / General" or path
            add({id=id,name=query=="" and label or fullName,detailName=fullName,value=tostring(count),detail=function()
                local lines = {}
                for i=1,count do
                    local quantity, skip, statID = GetStatistic(id,i)
                    if statID and not skip then
                        local _, label = GetAchievementInfo(statID)
                        lines[#lines+1] = ("|cffffd474%s|r\n%s"):format(label or UNKNOWN,quantity or "—")
                    end
                end
                return #lines>0 and table.concat(lines,"\n\n") or "No statistics recorded."
            end})
        end
        -- Mark hidden descendants visited so the orphan pass cannot re-add them.
        for _,child in ipairs(children[id] or {}) do Visit(child,hidden,path) end
    end
    for _,id in ipairs(children[-1] or {}) do Visit(id) end
    for _,id in ipairs(ids) do Visit(id) end
end

local _, private = ...
local Label, Panel, Scroll = private.Panels.Label, private.Panels.Panel, private.Panels.Scroll

function private.PaintGroupHeader(self,title,toggle,collapsed)
    if title and not self.titleArt then
        self.titleArt=private.CharacterTitle(self,self:GetWidth(),0,0)
    end
    if self.titleArt then
        for _,tex in ipairs(self.titleArt) do tex:SetShown(not not title) end
    end
    -- Both signs share the same optical center inside the right scrollwork.
    if toggle and not self.minus then
        local function Stroke(w,h)
            local tex=self:CreateTexture(nil,"OVERLAY")
            tex:SetColorTexture(1,.82,0,1)
            tex:SetSize(w,h)
            tex:SetPoint("CENTER",self,"RIGHT",-20,1)
            return tex
        end
        self.minus=Stroke(9,1.5)
        self.plusStem=Stroke(1.5,9)
    end
    if self.minus then
        self.minus:SetShown(not not toggle)
        self.plusStem:SetShown(toggle and collapsed or false)
    end
end

local function Row(parent,padding,gutter)
    local row = CreateFrame("Button",nil,parent)
    row:SetSize(parent:GetWidth()-padding-gutter,35)
    row.bg = row:CreateTexture(nil,"BACKGROUND")
    row.bg:SetPoint("TOPLEFT",row,"TOPLEFT",-padding,0)
    row.bg:SetPoint("BOTTOMRIGHT",row,"BOTTOMRIGHT",gutter,0)
    row.icon = row:CreateTexture(nil,"ARTWORK")
    row.icon:SetSize(23,23)
    row.icon:SetPoint("LEFT",6,0)
    row.label = Label(row,"GameFontHighlight","LEFT",10,0,235)
    row.value = Label(row,"GameFontNormal","RIGHT",-9,0,120,"RIGHT")
    function row:Paint(item,selected,index)
        self.item = item
        local title=item.header
        private.PaintGroupHeader(self,title,item.toggle,item.collapsed)
        self.bg:SetShown(not title)
        self.icon:SetShown(item.icon ~= nil)
        if item.icon then self.icon:SetTexture(item.icon) end
        local inset = item.header and 31 or item.icon and 36 or (10+math.min(item.indent or 0,3)*10)
        local y = item.progress and 14 or item.fraction and 7 or 0
        self.label:ClearAllPoints()
        self.label:SetPoint("LEFT",self,"LEFT",inset,y)
        self.label:SetWidth(self:GetWidth()-(item.header and 57 or 132)-inset)
        self.value:ClearAllPoints()
        self.value:SetPoint("RIGHT",self,"RIGHT",-9,y)
        self.label:SetText(item.name)
        self.value:SetText(item.value or "")
        if item.progress then
            if not self.bar then
                self.bar=private.BazSkin.CreateProgressBar(self,self:GetWidth()-14,{height=26,fontFactory=host.Theme.FontString})
                self.bar:SetPoint("BOTTOM",0,3)
            end
            local color=FACTION_BAR_COLORS and FACTION_BAR_COLORS[item.reaction]
            local caption=item.progress
            if caption~="Maximum standing" then
                caption=caption..("   (%d%%)"):format(math.floor(item.fraction*100+.5))
            end
            self.bar:SetProgress(item.fraction,caption,0,color)
        end
        if self.bar then self.bar:SetShown(item.progress~=nil) end
        local thin = not item.progress and item.fraction ~= nil
        if thin then
            if not self.fill then
                self.fill=private.BazSkin.CreateProgressBar(self,self:GetWidth()-14,{thin=true})
                self.fill:SetPoint("BOTTOM",0,3)
            end
            self.fill:SetProgress(item.fraction,nil,0,{r=.36,g=.69,b=.83})
        end
        if self.fill then self.fill:SetShown(thin) end
        if not title then private.Panels.PaintRow(self.bg,index,selected) end
    end
    return row
end

local changes = {
    UPDATE_FACTION={reputation=true,pvp=true},
    SKILL_LINES_CHANGED={skills=true},
    CURRENCY_DISPLAY_UPDATE={currency=true},
    MAJOR_FACTION_RENOWN_LEVEL_CHANGED={pvp=true},
    PLAYER_PVP_RANK_CHANGED={pvp=true},
    ACHIEVEMENT_EARNED={statistics=true},
}

function host.AttachCharacterModes(page)
    local specs,titles = {},{}
    for _,mode in ipairs(modes) do
        local id,title,icon = unpack(mode)
        if id=="pvp" then icon=icon..(UnitFactionGroup("player")=="Horde" and "Horde" or "Alliance").."_c60" end
        specs[#specs+1] = {id=id,title=title,icon="Interface\\Icons\\"..icon}
        titles[id] = title
    end
    local list = private.CharacterPane(page,true)
    list:Hide()
    local detail = Panel(page,page.sidebar)
    -- Align with the equipment slots and reserve a narrow scrollbar gutter.
    local inset,gutter=9,17
    local title = Label(list,"GameFontNormalLarge","TOPLEFT",inset,-17,185)
    local search = private.Panels.Search(list,175,"TOPRIGHT",-11,-15)
    -- Scroll full-width stripes underneath the scrollbar. Only content reserves the gutter.
    local padding=inset-list.leftEdge
    local scroll,rows = Scroll(list,list:GetWidth()-list.leftEdge,62,8,4-gutter)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT",list,"TOPLEFT",list.leftEdge,-list.headerArt:GetHeight()-8)
    scroll:SetPoint("BOTTOMLEFT",list,"BOTTOMLEFT",list.leftEdge,8)
    local empty = Label(list,"GameFontHighlight","CENTER",0,-27,365,"CENTER")
    local heading = Label(detail,"GameFontNormal","TOP",0,-19,208,"CENTER")
    local infoScroll,info = Scroll(detail,200,73,61)
    local body = Label(info,"GameFontHighlight","TOPLEFT",6,0,188)
    body:SetWordWrap(true)
    body:SetSpacing(3)
    local action = private.Panels.Button(detail,nil,196,"BOTTOM",0,17)
    local war=private.Panels.Button(detail,nil,196,"BOTTOM",0,85)
    local inactive=private.Panels.Button(detail,nil,196,"BOTTOM",0,51)
    local active, selected, pool = "equipment",{},{}
    local entries, current = {},nil
    local function Choose(item,reset)
        current = item
        if item then selected[active] = item.id end
        heading:SetText(titles[active])
        local text = ""
        if item then
            local description = type(item.detail)=="function" and item.detail() or item.detail
            text = "|cffffd474"..(item.detailName or item.name).."|r\n\n"..item.value.."\n\n"..(description or "")
        end
        body:SetText(text)
        info:SetHeight(math.max(1,body:GetStringHeight()+10))
        if reset then infoScroll:SetVerticalScroll(0) end
        action:SetShown(not not (item and item.action))
        local rep=active=="reputation" and item and C_Reputation.GetFactionDataByIndex(item.index)
        war:SetShown(not not rep)
        inactive:SetShown(not not rep)
        infoScroll:ClearAllPoints()
        infoScroll:SetPoint("TOPLEFT",13,-73)
        infoScroll:SetPoint("BOTTOMLEFT",13,rep and 124 or 61)
        if rep then
            war:SetText(rep.atWarWith and "End war" or "At war")
            war:SetEnabled(rep.canToggleAtWar and not rep.isHeader or false)
            inactive:SetText(rep.canSetInactive and not C_Reputation.IsFactionActive(item.index) and "Make active" or "Make inactive")
            inactive:SetEnabled(not not rep.canSetInactive)
        end
        if item and item.action then action:SetText(item.action) end
        for i,entry in ipairs(entries) do pool[i]:Paint(entry,entry==item,i) end
    end
    local function Refresh(reset)
        if active=="equipment" then return end
        local query = (search:GetText() or ""):lower()
        local first, match
        entries = {}
        sources[active](function(item)
            if query~="" and (item.header or not item.name:lower():find(query,1,true)) then return end
            entries[#entries+1] = item
            if not item.header then
                first = first or item
                if selected[active]==item.id then match=item end
            end
        end,query)
        local offset=0
        for i=1,#entries do
            if not pool[i] then
                local row = Row(rows,padding,gutter)
                pool[i] = row
                row:SetScript("OnClick",function(self)
                    local item = self.item
                    if item.toggle then item.toggle() Refresh(false)
                    elseif not item.header then Choose(item,true) end
                end)
                row:SetScript("OnEnter",function(self)
                    if self.label:IsTruncated() or self.value:IsTruncated() then
                        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                        GameTooltip:SetText(self.item.name)
                        if self.item.value then GameTooltip:AddLine(self.item.value) end
                        GameTooltip:Show()
                    end
                end)
                row:SetScript("OnLeave",function() GameTooltip:Hide() end)
            end
            local height=entries[i].progress and 54 or (entries[i].fraction or entries[i].header) and 40 or 35
            pool[i]:ClearAllPoints()
            pool[i]:SetPoint("TOPLEFT",rows,"TOPLEFT",padding,-offset)
            pool[i]:SetHeight(height)
            offset=offset+height+2
            pool[i]:Show()
        end
        for i=#entries+1,#pool do pool[i]:Hide() end
        rows:SetHeight(math.max(1,offset))
        if reset then scroll:SetVerticalScroll(0) end
        empty:SetShown(#entries==0)
        empty:SetText(query~="" and "No matches." or "No entries available.")
        Choose(match or first,reset or not match)
    end
    action:SetScript("OnClick",function()
        if current and current.action then current.run() Refresh(false) end
    end)
    local function ChangeFaction(atWar)
        if active~="reputation" or not current then return end
        local i=current.index
        local f=C_Reputation.GetFactionDataByIndex(i)
        if f and f.factionID==current.id then
            if atWar and f.canToggleAtWar and not f.isHeader then
                C_Reputation.ToggleFactionAtWar(i)
            elseif not atWar and f.canSetInactive then
                C_Reputation.SetFactionActive(i,not C_Reputation.IsFactionActive(i))
            end
        end
        Refresh(false)
    end
    war:SetScript("OnClick",function() ChangeFaction(true) end)
    inactive:SetScript("OnClick",function() ChangeFaction(false) end)
    search:HookScript("OnTextChanged",function() Refresh(true) end)
    for event in pairs(changes) do list:RegisterEvent(event) end
    list:SetScript("OnEvent",function(self,event)
        if self:IsVisible() and changes[event][active] then
            self:SetScript("OnUpdate",function(frame)
                frame:SetScript("OnUpdate",nil)
                Refresh(false)
            end)
        end
    end)
    page:SetSideTabs(specs,function(_,id)
        if id==active then return end
        page.sidebar.Reset()
        active="equipment"
        search:ClearFocus()
        search:SetText("")
        active=id
        local equipment = id=="equipment"
        page.gear:SetShown(equipment)
        page.sidebar:SetShown(equipment)
        list:SetShown(not equipment)
        detail:SetShown(not equipment)
        title:SetText(titles[id])
        if equipment then page.stats:UpdateStats() else Refresh(true) end
    end)
    page:SetSideTabSelected(active)
    local portrait = host.Window.sideStrip.buttons[page.sideTabIDs.equipment].pullArt
    page:HookScript("OnShow",function()
        SetPortraitTexture(portrait,"player")
        Refresh(false)
    end)
    page:HookScript("OnHide",function() search:ClearFocus() end)
    page.modes = {list=list,detail=detail,rows=pool,search=search,body=body,action=action,war=war,inactive=inactive}
end
