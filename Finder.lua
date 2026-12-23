-- SPDX-License-Identifier: MIT
-- The finder owns its widgets. Only the game owns the secure listing comment.
local _,private=...
local ui=private.Panels
local art={[2]="dungeons",[114]="raids-warlords",[116]="questing",[118]="battlegrounds",[120]="custom-pve"}
local styles={"Learning","FunRelaxed","FunSerious","Expert"}
local styleNames={"Learning","Relaxed","Serious","Expert"}
local function WhoMenu(p,owner)
    MenuUtil.CreateContextMenu(owner,function(_,root)
        local function Option(menu,kind,id,name)
            local set=p.whoFilters[kind]
            menu:CreateCheckbox(name,function() return set[id]==true end,function()
                set[id]=not set[id] or nil
                local f=p.whoFilters
                local active=next(f.classIDs) or next(f.raceIDs) or next(f.uiMapIDs)
                p.filterButton:SetText(active and "Filters *" or "Filters")
            end)
        end
        local classes=root:CreateButton(CLASS or "Class")
        for _,id in ipairs(C_SpecializationInfo.GetAllClassIDs()) do
            local name=GetClassInfo(id)
            if name then Option(classes,"classIDs",id,name) end
        end
        local races=root:CreateButton(RACE or "Race")
        for _,race in ipairs(C_FriendList.GetWhoRaceFilters()) do Option(races,"raceIDs",race.ID,race.name) end
        local function Zones(menu,parent)
            for _,zone in ipairs(C_Map.GetMapChildrenInfo(parent) or {}) do
                if C_Map.IsMapValidForNavBarDropdown(zone.mapID) then
                    local branch=false
                    for _,child in ipairs(C_Map.GetMapChildrenInfo(zone.mapID) or {}) do
                        if C_Map.IsMapValidForNavBarDropdown(child.mapID) then branch=true; break end
                    end
                    if branch then Zones(menu:CreateButton(zone.name),zone.mapID)
                    else Option(menu,"uiMapIDs",zone.mapID,zone.name) end
                end
            end
        end
        local world=MapUtil.GetMapParentInfo(C_Map.GetBestMapForUnit("player") or C_Map.GetFallbackWorldMapID(),Enum.UIMapType.World,true)
        if world then Zones(root:CreateButton(ZONE or "Zone"),world.mapID) end
        root:CreateDivider()
        root:CreateButton("Clear filters",function()
            for _,set in pairs(p.whoFilters) do wipe(set) end
            p.filterButton:SetText("Filters")
        end)
    end)
end
local function Group() return IsInGroup(LE_PARTY_CATEGORY_HOME) end
local function Leader() return not Group() or UnitIsGroupLeader("player",LE_PARTY_CATEGORY_HOME) end
local function Allowed()
    return C_LFGList and C_LFGList.GetAvailableCategories and C_LFGInfo and
        C_LFGList.GetPremadeGroupFinderStyle()==Enum.PremadeGroupFinderStyle.Vanilla and
        C_LFGInfo.CanPlayerUsePremadeGroup()
end
local function Name(info)
    return info and (info.shortName~="" and info.shortName or info.fullName) or "Activity"
end
local function Layer(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:SetAllPoints(parent)
    f:Hide()
    return f
end
local function Top(parent,text,x,w,click)
    return ui.Button(parent,text,w,"TOPLEFT",x,-15,click)
end
local function Bottom(parent,text,x,w,click)
    return ui.Button(parent,text,w,"BOTTOM",x,18,click)
end
local function Activities(category,all,selected)
    local ids={}
    local level=UnitLevel("player")
    for _,id in ipairs(C_LFGList.GetAvailableActivities(category) or {}) do
        local a=C_LFGList.GetActivityInfoTable(id)
        if a and (all or selected[id] or ((a.minLevelSuggestion or 0)<=level and
            ((a.maxLevelSuggestion or 0)==0 or a.maxLevelSuggestion>=level))) then
            ids[#ids+1]=id
        end
    end
    return ids
end
function private.BuildFinder(page,right,restricted)
    local p=ui.Panel(page,right)
    page.finder=p
    p.mode,p.selected,p.cards,p.roles="list",{},{},{}
    local home,choose,results=Layer(p),Layer(p),Layer(p)
    local notice=ui.Label(p,"GameFontHighlight","CENTER",0,0,500,"CENTER")
    notice:SetWordWrap(true)
    local function Blocked() return InCombatLockdown() or restricted() end
    local function Radio(label,x,mode)
        return Top(p,label,x,166,function() p:Switch(mode) end)
    end
    p.nav={list=Radio("List",34,"list"),browse=Radio("Browse",210,"browse"),who=Radio("Who",386,"who")}
    local rolePanel=Layer(p)
    local backdrop=rolePanel:CreateTexture(nil,"BACKGROUND")
    backdrop:SetAtlas("groupfinder-roles-background")
    backdrop:SetPoint("TOPLEFT",12,-56)
    backdrop:SetPoint("TOPRIGHT",-12,-56)
    backdrop:SetHeight(106)
    local keys={"tank","healer","dps","friendly"}
    local function ToggleRole(b)
        if Blocked() or not Allowed() then return end
        if p.mode=="list" and b.index<4 and Group() then
            UnitSetRole("player",({"TANK","HEALER","DAMAGER"})[b.index])
        else
            p.flags[b.index]=not p.flags[b.index]
        end
        p:Render()
    end
    for i,atlas in ipairs({"Tank","Healer","DPS","Leader"}) do
        local b=CreateFrame("Button",nil,rolePanel)
        p.roles[i]=b
        b.index=i
        b:SetPoint("TOP", (i-2.5)*134,-60)
        b:SetSize(128,96)
        b.icon=b:CreateTexture(nil,"ARTWORK")
        b.icon:SetAtlas("UI-LFG-RoleIcon-"..atlas)
        b.icon:SetSize(68,68)
        b.icon:SetPoint("TOP",0,0)
        b.check=b:CreateTexture(nil,"OVERLAY")
        b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.check:SetSize(27,27)
        b.check:SetPoint("TOP",-25,-41)
        b.label=ui.Label(b,"GameFontNormalSmall","BOTTOM",0,5,126,"CENTER")
        b.label:SetText(({"Tank","Healer","Damage","New player friendly"})[i])
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        b:SetScript("OnClick",ToggleRole)
    end
    local scroll,body=ui.Scroll(home,542,170,60)
    local function Category(b)
        p.category=b.category
        p.selected={}
        if p.mode=="list" and p.active then
            for _,id in ipairs(p.active.activityIDs) do p.selected[id]=true end
        end
        p:Render(true)
    end
    local function Categories()
        local n=0
        for _,id in ipairs(C_LFGList.GetAvailableCategories() or {}) do
            local info=C_LFGList.GetLfgCategoryInfo(id)
            if info and #Activities(id,p.all,p.selected)>0 then
                n=n+1
                local b=p.cards[n]
                if not b then
                    b=CreateFrame("Button",nil,body)
                    p.cards[n]=b
                    b:SetSize(514,74)
                    b:SetPoint("TOPLEFT",14,-(n-1)*80)
                    b.art=b:CreateTexture(nil,"BACKGROUND")
                    b.art:SetPoint("TOPLEFT",7,-10)
                    b.art:SetPoint("BOTTOMRIGHT",-7,7)
                    local cover=b:CreateTexture(nil,"ARTWORK")
                    cover:SetAtlas("groupfinder-button-cover")
                    cover:SetAllPoints(b)
                    b.label=ui.Label(b,"GameFontNormalLarge","LEFT",25,0,457)
                    local glow=b:CreateTexture(nil,"HIGHLIGHT")
                    glow:SetAtlas("groupfinder-button-cover-hover")
                    glow:SetAllPoints(b)
                    b:SetScript("OnClick",Category)
                end
                b.category=id
                b.label:SetText(info.name)
                b.art:SetAtlas("groupfinder-button-"..(art[id] or "questing"))
                b:Show()
            end
        end
        for i=n+1,#p.cards do p.cards[i]:Hide() end
        body:SetHeight(math.max(1,n*80))
        if n==0 then notice:SetText("No activities available for this level."); notice:Show() end
    end
    p.levels=Bottom(home,"",0,202,function() p.all=not p.all; p:Render(true) end)
    local activities=ui.List(choose,542,212,100)
    p.activities=activities
    local categoryTitle=ui.Label(choose,"GameFontNormalLarge","TOP",0,-174,530,"CENTER")
    local status=ui.Label(choose,"GameFontHighlight","BOTTOM",0,65,530,"CENTER")
    local function Pick(row)
        p.selected[row.id]=not p.selected[row.id]
        p:Render()
    end
    local function Selection()
        local ids={}
        for _,id in ipairs(Activities(p.category,p.all,p.selected)) do
            if p.selected[id] then ids[#ids+1]=id end
        end
        return ids
    end
    local function Error(ids)
        if not Leader() then return "Only the group leader can list the party." end
        if #ids==0 then return "Select at least one activity." end
        if #ids>Constants.LFGConstsExposed.GROUP_FINDER_MAX_ACTIVITY_CAPACITY then return "Too many activities selected." end
        if Group() then
            for _,id in ipairs(ids) do
                local max=C_LFGList.GetActivityInfoTable(id).maxNumPlayers or 0
                if max>0 and GetNumGroupMembers(LE_PARTY_CATEGORY_HOME)>=max then return "Your party is full for this activity." end
            end
        elseif not (p.flags[1] or p.flags[2] or p.flags[3]) then return "Select a role above." end
        if not p.style and not p.active then return "Choose a playstyle below." end
    end
    local function Submit()
        if Blocked() or not Allowed() or not p.category then return end
        local api=C_LFGList
        local ids=Selection()
        if p.mode=="browse" then
            if p.pending then return end
            if #ids==0 then ids=Activities(p.category,p.all,p.selected) end
            p.filter,p.choice={},nil
            for _,id in ipairs(ids) do p.filter[id]=true end
            if #ids==0 then return end
            p.pending,p.showResults,p.entries,p.message=GetTime(),true,{},"Searching…"
            api.Search(p.category,0,0,nil,false,nil,ids)
            p:Render(true)
            return
        end
        if p.mode~="list" or api.GetLfgCategoryInfo(p.category).autoChooseActivity or Error(ids) then return end
        if api.HasActiveEntryInfo()~=(p.active~=nil) then p:Switch("list"); return end
        if LFGParentFrame and LFGParentFrame:IsShown() then
            status:SetText("Close the original finder before posting.")
            return
        end
        local args={activityIDs=ids,newPlayerFriendly=p.flags[4],voiceMode=p.voice or Enum.LFGEntryVoiceMode.None}
        if p.active then
            api.CopyActiveEntryInfoToCreationFields()
            api.UpdateListing(args)
        else
            api.ClearCreationTextFields()
            args.generalPlaystyle=Enum.LFGEntryGeneralPlaystyle[styles[p.style]]
            api.CreateListing(args)
        end
        if not Group() then C_LFGListRoles.SetRoles({tank=p.flags[1],healer=p.flags[2],dps=p.flags[3]}) end
    end
    p.back=Bottom(choose,"Back",-204,116,function()
        if p.pending then return end
        p.category=nil
        p:Render(true)
    end)
    p.styleButton=Bottom(choose,"Playstyle",-63,136,function()
        p.style=(p.style or 0)%4+1
        p:Render()
    end)
    p.voiceButton=Bottom(choose,"Voice",76,132,function(b)
        MenuUtil.CreateContextMenu(b,function(_,menu)
            for _,option in ipairs({{"None","No voice"},{"Legacy","In-game"},{"Discord","Discord"},{"Custom","Other voice"}}) do
                local value,label=Enum.LFGEntryVoiceMode[option[1]],option[2]
                if value and (option[1]~="Discord" or C_Discord and C_Discord.IsVoiceEnabled()) then
                    menu:CreateRadio(label,function() return (p.voice or Enum.LFGEntryVoiceMode.None)==value end,
                        function() p.voice=value; b:SetText(label) end)
                end
            end
        end)
    end)
    p.submit=Bottom(choose,"List self",204,116,Submit)
    p.remove=Bottom(choose,"Delist",-204,116,function()
        if not Blocked() and Leader() and p.active and C_LFGList.HasActiveEntryInfo() then C_LFGList.RemoveListing() end
    end)
    local function Options(reset)
        local info=C_LFGList.GetLfgCategoryInfo(p.category)
        local browse=p.mode=="browse"
        local mandatory=not browse and info.autoChooseActivity
        p.back:SetShown(not p.active)
        categoryTitle:SetText(info.name)
        local rows={}
        for _,id in ipairs(Activities(p.category,p.all,p.selected)) do
            local a=C_LFGList.GetActivityInfoTable(id)
            local range=(a.minLevelSuggestion or 0)>0 and ("Level "..a.minLevelSuggestion.." – "..a.maxLevelSuggestion) or ""
            rows[#rows+1]={id=id,title=(p.selected[id] and "|TInterface\\Buttons\\UI-CheckBox-Check:16:16|t " or "")..Name(a),selected=p.selected[id],
                sub=range,click=Pick}
        end
        if mandatory then
            rows={{title="A listing description is required.",sub="Use the arrow beside Close to enter it in the original finder."}}
        end
        activities:Set(rows,reset)
        local ids=Selection()
        local err
        if not browse and not mandatory then err=Error(ids) end
        status:SetText(mandatory and "" or err or (browse and #ids==0 and "Search all activities" or #ids.." selected"))
        p.submit:SetText(browse and "Search" or p.active and "Update" or Group() and "List group" or "List self")
        p.submit:SetEnabled(not mandatory and not err and #rows>0 and not p.pending)
        p.styleButton:SetShown(not browse and not mandatory and not p.active)
        p.voiceButton:SetShown(not browse and not mandatory)
        p.styleButton:SetText(styleNames[p.style] or "Playstyle")
        p.remove:SetShown(not browse and p.active~=nil)
        p.remove:SetEnabled(Leader())
    end
    local resultList=ui.List(results,542,115,100)
    p.resultList=resultList
    local query=ui.Search(results,266,"TOPLEFT",19,-72)
    p.whoFilters={classIDs={},raceIDs={},uiMapIDs={}}
    p.filterButton=ui.Button(results,"Filters",122,"TOPLEFT",295,-72,function(b) WhoMenu(p,b) end)
    p.query=query
    local function WhoOff()
        if p.whoPending then C_FriendList.SetWhoToUi(false); p.whoPending=nil end
    end
    local function SearchWho()
        if Blocked() or p.mode~="who" or p.whoPending then return end
        query:ClearFocus()
        p.whoPending,p.entries,p.message,p.choice=GetTime(),{},"Searching…",nil
        C_FriendList.SetWhoToUi(true)
        local filters={}
        for kind,set in pairs(p.whoFilters) do
            filters[kind]={}
            for id in pairs(set) do table.insert(filters[kind],id) end
        end
        C_FriendList.SendWho(query:GetText() or "",Enum.SocialWhoOrigin.Social,filters)
        p:Render(true)
    end
    query:SetScript("OnEnterPressed",SearchWho)
    p.go=ui.Button(results,"Search",132,"TOPRIGHT",-24,-72,SearchWho)
    p.change=ui.Button(results,"Activities",145,"TOPLEFT",17,-72,function()
        p.showResults=false
        p:Render(true)
    end)
    local summary=ui.Label(results,"GameFontNormal","TOP",0,-76,230,"CENTER")
    p.refresh=ui.Button(results,"Refresh",145,"TOPRIGHT",-17,-72,Submit)
    local extra=ui.Label(results,"GameFontHighlight","BOTTOM",0,63,520,"CENTER")
    local function Select(row)
        p.choice=row
        p:Render()
    end
    local function Current()
        local row=p.choice
        if not row or Blocked() then return end
        if row.id then
            local data=C_LFGList.GetSearchResultInfo(row.id)
            if not data or data.hasSelf or data.isDelisted or data.leaderName~=row.name then return end
            return row.name,data.numMembers==1
        end
        local data=C_FriendList.GetWhoInfo(row.index)
        if data and data.fullName==row.name and data.fullName~=GetUnitName("player") then return row.name,true end
    end
    local function CanInvite(solo)
        return solo and (not IsInGroup() or UnitIsGroupLeader("player") or UnitIsGroupAssistant("player"))
    end
    p.whisper=Bottom(results,"Whisper",-88,156,function()
        local name=Current()
        if name then ChatFrameUtil.SendTell(name) end
    end)
    p.invite=Bottom(results,"Invite",88,156,function()
        local name,solo=Current()
        if name and CanInvite(solo) then C_PartyInfo.InviteUnit(name) end
    end)
    local function ReadResults(who)
        local rows={}
        if who then
            for i=1,C_FriendList.GetNumWhoResults() do
                local v=C_FriendList.GetWhoInfo(i)
                if v and v.fullName then
                    rows[#rows+1]={index=i,name=v.fullName,title=v.fullName.."   •   "..v.level.." "..(v.classStr or ""),
                        sub=(v.area or "").."   "..(v.fullGuildName or ""),detail=v.raceStr,click=Select}
                end
            end
        else
            local _,ids=C_LFGList.GetFilteredSearchResults()
            for _,id in ipairs(ids or {}) do
                local v=C_LFGList.GetSearchResultInfo(id)
                if v and not v.isDelisted and v.leaderName then
                    local names={}
                    for _,aid in ipairs(v.activityIDs or {}) do
                        local a=C_LFGList.GetActivityInfoTable(aid)
                        if a and a.categoryID==p.category and (not next(p.filter) or p.filter[aid]) then
                            names[#names+1]=Name(a)
                        end
                    end
                    local counts=C_LFGList.GetSearchResultMemberCounts(id) or {}
                    local solo=v.numMembers==1 and C_LFGList.GetSearchResultPlayerInfo(id,1)
                    local roles=solo and solo.lfgRoles
                    local roleNames={}
                    local match=not (p.flags[1] or p.flags[2] or p.flags[3])
                    for i,role in ipairs({"TANK","HEALER","DAMAGER"}) do
                        local has=roles and roles[keys[i]]
                        if has then roleNames[#roleNames+1]=({"Tank","Healer","Damage"})[i] end
                        if p.flags[i] and (has or (not solo and (counts[role.."_REMAINING"] or 0)>0)) then match=true end
                    end
                    if #names>0 and match and (not p.flags[4] or v.newPlayerFriendly) then
                        rows[#rows+1]={id=id,name=v.leaderName,title=v.leaderName.."   •   "..table.concat(names,", "),
                            sub=solo and ("Level "..(solo.level or "?").."   "..(solo.classFilename or "").."   "..table.concat(roleNames," / "))
                                or ("%d members   •   %d tank   /   %d heal   /   %d damage"):format(v.numMembers,counts.TANK or 0,counts.HEALER or 0,counts.DAMAGER or 0),
                            detail=v.comment,click=Select}
                    end
                end
            end
        end
        p.entries,p.choice,p.message=rows,nil,#rows==0 and "No matches found." or ""
        p:Render(true)
    end
    local function Results(reset)
        local who=p.mode=="who"
        query:SetShown(who)
        p.filterButton:SetShown(who)
        p.go:SetShown(who)
        p.go:SetEnabled(not p.whoPending)
        p.change:SetShown(not who)
        p.refresh:SetShown(not who)
        p.refresh:SetEnabled(not p.pending)
        p.change:SetEnabled(not p.pending)
        summary:SetShown(not who)
        if not who then summary:SetText(C_LFGList.GetLfgCategoryInfo(p.category).name) end
        for _,r in ipairs(p.entries) do r.selected=r==p.choice end
        resultList:Set(p.entries,reset)
        extra:SetText(p.choice and p.choice.detail or "")
        local name,solo=Current()
        p.whisper:SetEnabled(name~=nil)
        p.invite:SetEnabled(not not CanInvite(solo))
        if #p.entries==0 then notice:SetText(p.message or "Search by player, zone, or level."); notice:Show() end
    end
    function p:Render(reset)
        for mode,b in pairs(self.nav) do b:SetEnabled(mode~=self.mode) end
        home:Hide()
        choose:Hide()
        results:Hide()
        rolePanel:Hide()
        notice:Hide()
        if Blocked() or (self.mode~="who" and not Allowed()) then
            notice:SetText("Group finder is currently unavailable.")
            notice:Show()
            return
        end
        if self.mode=="who" or self.showResults then
            results:Show()
            Results(reset)
            return
        end
        rolePanel:Show()
        for i,b in ipairs(self.roles) do
            local picked=self.flags[i]
            if self.mode=="list" and Group() and i<4 then picked=UnitGroupRolesAssigned("player")==({"TANK","HEALER","DAMAGER"})[i] end
            b.icon:SetDesaturated(not picked)
            b.check:SetShown(not not picked)
            b.label:SetTextColor(picked and 1 or .75,picked and .82 or .7,picked and 0 or .59)
        end
        if self.category then
            choose:Show()
            Options(reset)
        else
            home:Show()
            self.levels:SetText(self.all and "Show my level" or "Show all levels")
            Categories()
            if reset then scroll:SetVerticalScroll(0) end
        end
    end
    function p:Switch(mode)
        WhoOff()
        self.mode,self.category,self.showResults,self.pending=mode,nil,false,nil
        self.entries,self.message,self.choice,self.selected={},nil,nil,{}
        self.active,self.style=nil,nil
        self.voice=nil
        self.voiceButton:SetText("No voice")
        self.flags={}
        if not Blocked() and mode=="list" and Allowed() then
            local api=C_LFGList
            local roles=C_LFGListRoles.GetRoles() or C_LFGListRoles.GetSavedRoles() or {}
            for i,key in ipairs(keys) do self.flags[i]=not not roles[key] end
            if mode=="list" and api.HasActiveEntryInfo() then
                local entry=api.GetActiveEntryInfo()
                local a=entry and api.GetActivityInfoTable(entry.activityIDs[1])
                if a then
                    self.active,self.category,self.flags[4]=entry,a.categoryID,entry.newPlayerFriendly
                    self.voice=entry.voiceMode
                    if self.voice and self.voice~=Enum.LFGEntryVoiceMode.None then self.voiceButton:SetText("Voice settings") end
                    for _,id in ipairs(entry.activityIDs) do self.selected[id]=true end
                end
            end
        end
        self:Render(true)
    end
    function page:Finder(show)
        if not show then
            WhoOff()
            p.pending=nil
            query:ClearFocus()
            p:Hide()
        elseif not p:IsShown() then
            p:Show()
            p:Switch("list")
            if not Blocked() and Allowed() then C_LFGList.RequestAvailableActivities() end
        else
            p:Render()
        end
    end
    for _,event in ipairs({"WHO_LIST_UPDATE","LFG_LIST_AVAILABILITY_UPDATE","LFG_LIST_ACTIVE_ENTRY_UPDATE",
        "LFG_LIST_SEARCH_RESULTS_RECEIVED","LFG_LIST_SEARCH_RESULT_UPDATED","LFG_LIST_SEARCH_FAILED",
        "PLAYER_ROLES_ASSIGNED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","ADDON_RESTRICTION_STATE_CHANGED"}) do
        p:RegisterEvent(event)
    end
    p:SetScript("OnEvent",function(self,event)
        if not self:IsVisible() then return end
        if Blocked() then
            self:Switch(self.mode)
        elseif event=="WHO_LIST_UPDATE" and self.whoPending then
            WhoOff()
            ReadResults(true)
        elseif event=="LFG_LIST_ACTIVE_ENTRY_UPDATE" and self.mode=="list" then self:Switch("list")
        elseif self.pending and event=="LFG_LIST_SEARCH_FAILED" then
            self.pending,self.message=nil,"Search failed. Try again."
            self:Render()
        elseif self.pending and event=="LFG_LIST_SEARCH_RESULTS_RECEIVED" then
            self.pending=nil
            if self.showResults then ReadResults(false) end
        elseif self.showResults and not self.pending and event=="LFG_LIST_SEARCH_RESULT_UPDATED" then ReadResults(false)
        elseif event=="PLAYER_REGEN_ENABLED" or event=="ADDON_RESTRICTION_STATE_CHANGED" then self:Switch(self.mode)
        elseif event=="PLAYER_ROLES_ASSIGNED" or event=="LFG_LIST_AVAILABILITY_UPDATE" then self:Render() end
    end)
    p:SetScript("OnUpdate",function(self)
        local start=self.pending or self.whoPending
        if start and GetTime()-start>12 then
            WhoOff()
            self.pending,self.message=nil,"Search timed out. Try again."
            self:Render()
        end
    end)
end
