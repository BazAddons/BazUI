-- SPDX-License-Identifier: MIT
local _, private = ...
local host, journal = BazUI, private.BazJournal
local Label, Panel, Scroll = private.Panels.Label, private.Panels.Panel, private.Panels.Scroll
local Attunements={}
local views = {
    {id="active",title="Active",icon="Interface\\Icons\\INV_Scroll_03"},
    {id="all",title="All Quests",icon="Interface\\Icons\\INV_Misc_Book_07"},
    {id="remaining",title="Uncompleted",icon="Interface\\Icons\\INV_Misc_QuestionMark"},
    {id="done",title="Completed",icon="Interface\\Icons\\INV_Letter_17"},
    {id="daily",title="Repeatable",icon="Interface\\Icons\\INV_Misc_PocketWatch_01"},
    {id="attunements",title="Attunements",icon="Interface\\Icons\\INV_Misc_Key_01"},
}
local titles = {}
for _,view in ipairs(views) do titles[view.id]=view.title end
local statuses = {
    done={"worldquest-tracker-checkmark","|cff89ed79Completed|r"},
    log={"questlog-questtypeicon-quest","In your quest log"},
    open={"questnormal","Not completed"},
    repeatable={"questlog-questtypeicon-daily","Repeatable"},
    skipped={"questlog-questtypeicon-lock","No longer available"},
    other={"questlog-questtypeicon-lock","For another race, class or profession"},
}
-- Use the quest's own tag. A zone can contain both outdoor and dungeon quests.
local function QuestTitle(q,size)
    local info=C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(q.id)
    local dungeon=Enum.QuestTag and Enum.QuestTag.Dungeon or 81
    if not info or info.tagID~=dungeon then return q.name end
    local atlas=QuestUtils_GetQuestTagAtlas and QuestUtils_GetQuestTagAtlas(dungeon)
        or (QUEST_TAG_ATLAS and QUEST_TAG_ATLAS[dungeon]) or "questlog-questtypeicon-dungeon"
    if not C_Texture.GetAtlasInfo(atlas) then atlas=atlas:lower().."-c60" end
    if C_Texture.GetAtlasInfo(atlas) then
        if not size then return q.name,atlas end
        return ("|A:%s:%d:%d|a %s"):format(atlas,size,size,q.name)
    end
    return "["..(info.tagName or DUNGEON or "Dungeon").."] "..q.name
end

local function Progress(done,total)
    if total==0 then return "—" end
    return ("%d/%d  (%d%%)"):format(done,total,math.floor(100*done/total))
end

local function Matches(q,view,active)
    if view=="active" then return active[q.id] end
    if view=="daily" then return q.repeatable end
    if view=="remaining" then return not q.repeatable and (q.status=="open" or active[q.id]) end
    if view=="done" then return q.status=="done" end
    return true
end

-- Keep live quests even when a new quest isn't in the installed database yet.
local function Groups(page,query)
    local active,missing,zones = {},{},{}
    local header="Other"
    for i=1,C_QuestLog.GetNumQuestLogEntries() do
        local info=C_QuestLog.GetInfo(i)
        if info and info.isHeader then header=info.title or "Other"
        elseif info and info.questID and info.questID>0 and not info.isHidden then
            local id=info.questID
            active[id]=i
            if not (journal.byID and journal.byID[id]) then
                local key="log:"..header
                local zone=missing[key] or {id=key,name=header,quests={},done=0,total=0}
                missing[key]=zone
                table.insert(zone.quests,{id=id,name=info.title or ("Quest "..id),level=info.level or 0,zone=key,status="log"})
            end
        end
    end
    page.active=active
    local function Collect(zone)
        local zoneMatch=query=="" or zone.name:lower():find(query,1,true)
        local list={}
        for _,q in ipairs(zone.quests) do
            if Matches(q,page.view,active) and (zoneMatch or q.name:lower():find(query,1,true) or tostring(q.id)==query) then
                list[#list+1]=q
            end
        end
        if #list>0 then zones[#zones+1]={zone=zone,quests=list} end
    end
    for _,zone in pairs(journal.zones) do Collect(zone) end
    for _,zone in pairs(missing) do Collect(zone) end
    table.sort(zones,function(a,b)
        if a.zone.name==b.zone.name then return tostring(a.zone.id)<tostring(b.zone.id) end
        return a.zone.name<b.zone.name
    end)
    return zones
end

local function Column(page,previous,width,inner)
    local pane=Panel(page,nil,true)
    pane:SetPoint("TOPLEFT",previous or page,previous and "TOPRIGHT" or "TOPLEFT")
    if width then
        pane:SetPoint("BOTTOMLEFT",previous or page,previous and "BOTTOMRIGHT" or "BOTTOMLEFT")
        pane:SetWidth(width)
        local divider=private.Panels.Divider(page,pane,"RIGHT")
        pane.divider=divider
        divider:SetFrameLevel(page:GetFrameLevel()+6)
    else pane:SetPoint("BOTTOMRIGHT",page) end
    pane:Show()
    pane.inner=inner
    pane.rows={}
    if width then
        -- Keep the scrollbar above the full-width row backgrounds.
        pane.scroll,pane.body=Scroll(pane,width,62,57,-20)
        pane.scroll:ClearAllPoints()
        pane.scroll:SetPoint("TOPLEFT",0,-62)
        pane.scroll:SetPoint("BOTTOMLEFT",0,57)
    else
        -- Leave a dark gutter between the torn paper edge and the track.
        pane.scroll,pane.body=Scroll(pane,inner,60,57,11)
    end
    pane.footer=Label(pane,"GameFontHighlightSmall","BOTTOM",0,22,inner,"CENTER")
    return pane
end

local function Row(pane,i,zone)
    if pane.rows[i] then return pane.rows[i] end
    local row=CreateFrame("Button",nil,pane.body)
    pane.rows[i]=row
    row:SetSize(pane.inner,39)
    row:SetPoint("TOPLEFT",13,-(i-1)*41)
    row.bg=row:CreateTexture(nil,"BACKGROUND")
    row.bg:SetPoint("LEFT",row,"LEFT",-13,0)
    row.bg:SetSize(pane:GetWidth(),row:GetHeight())
    if zone then
        row.name=Label(row,"GameFontHighlight","TOPLEFT",9,-4,pane.inner-108)
        row.count=Label(row,"GameFontHighlightSmall","TOPRIGHT",-9,-5,84,"RIGHT")
        row.track=private.BazSkin.CreateProgressBar(row,pane.inner-18,{thin=true})
        row.track:SetPoint("BOTTOMLEFT",9,5)
    else
        row.icon=row:CreateTexture(nil,"ARTWORK")
        row.icon:SetPoint("LEFT",7,0)
        row.icon:SetSize(19,19)
        row.name=Label(row,"GameFontHighlight","LEFT",33,0,pane.inner-75)
        row.name:SetWordWrap(true)
        row.name:SetMaxLines(2)
        row.count=Label(row,"GameFontNormalSmall","RIGHT",-6,0,31,"RIGHT")
    end
    return row
end

local function Paint(row,i,selected)
    row:Show()
    private.Panels.PaintRow(row.bg,i,selected)
end

local function Finish(pane,count,reset)
    for i=count+1,#pane.rows do pane.rows[i]:Hide() end
    pane.body:SetHeight(math.max(1,count*41))
    if reset then pane.scroll:SetVerticalScroll(0) end
end

-- Reuse wrapped text blocks and clickable links, even for very long chains.
local function BuildPaper(pane)
    local paper=pane:CreateTexture(nil,"BORDER")
    paper:SetAtlas("QuestDetailsBackgrounds")
    paper:SetPoint("TOPLEFT",pane.headerArt,"BOTTOMLEFT")
    paper:SetPoint("BOTTOMRIGHT",pane.scroll,"BOTTOMRIGHT",6,-11)
    pane.paper=paper
    local dock=CreateFrame("Frame",nil,pane)
    pane.rewards=dock
    dock:SetPoint("BOTTOMLEFT",0,47)
    dock:SetPoint("BOTTOMRIGHT",0,47)
    local bg=dock:CreateTexture(nil,"BACKGROUND")
    bg:SetAtlas("questlog-reward-tile-vertical")
    bg:SetAllPoints()
    local header=dock:CreateTexture(nil,"BORDER")
    header:SetAtlas("questlog-reward-header-top")
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(42)
    local trim=dock:CreateTexture(nil,"BORDER")
    trim:SetAtlas("questlog-reward-bottom")
    trim:SetPoint("BOTTOMLEFT")
    trim:SetPoint("BOTTOMRIGHT")
    trim:SetHeight(10)
    Label(dock,"GameFontNormalLarge","TOP",0,-12,270,"CENTER"):SetText(REWARDS or "Rewards")
    dock.scroll,dock.body=Scroll(dock,pane.inner-12,43,10)
    dock.rows={}
    dock.receive=Label(dock.body,"GameFontHighlightSmall","TOPLEFT",3,0,420)
    dock.choose=Label(dock.body,"GameFontHighlightSmall","TOPLEFT",3,0,420)
end

local function RewardInset(cell)
    local atlas="QuestItemBorder"
    local tile=C_Texture.GetAtlasInfo(atlas)
    local source=tile and tile.leftTexCoord and (tile.file or tile.filename)
    local gap,cap=2,7
    local width=cell:GetWidth()-1-cell.icon:GetWidth()-gap
    local function Slice(x,w,u,v)
        local bg=cell:CreateTexture(nil,"BACKGROUND")
        bg:SetPoint("LEFT",cell.icon,"RIGHT",gap+x,0)
        bg:SetSize(w,cell.icon:GetHeight())
        if source then
            local left=tile.leftTexCoord
            local span=tile.rightTexCoord-left
            bg:SetTexture(source)
            bg:SetTexCoord(left+span*u,left+span*v,tile.topTexCoord,tile.bottomTexCoord)
        else
            bg:SetAtlas(atlas)
        end
        return bg
    end
    if source and tile.width and tile.width>2*cap then
        local cut=cap/tile.width
        return {Slice(0,cap,0,cut),Slice(cap,width-2*cap,cut,1-cut),Slice(width-cap,cap,1-cut,1)}
    end
    return {Slice(0,width,0,1)}
end

local function RewardCell(dock,i)
    if dock.rows[i] then return dock.rows[i] end
    local cell=CreateFrame("Button",nil,dock.body)
    cell:SetSize(214,34)
    cell.icon=private.BazShared.ActionIcon(cell,32)
    cell.icon:ClearAllPoints()
    cell.icon:SetPoint("LEFT",1,0)
    cell.inset=RewardInset(cell)
    cell.text=Label(cell,"GameFontHighlight","LEFT",42,0,165)
    cell.text:SetWordWrap(true)
    cell.text:SetHeight(32)
    cell:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetQuestLogItem(self.kind,self.slot,self.quest)
        GameTooltip:Show()
    end)
    cell:SetScript("OnLeave",function() GameTooltip:Hide() end)
    dock.rows[i]=cell
    return cell
end

local function Rewards(pane,id)
    local dock=pane.rewards
    local y,n,col=0,0,0
    local function Add(text,icon,kind,slot)
        n=n+1
        local cell=RewardCell(dock,n)
        cell.kind,cell.slot,cell.quest=kind,slot,id
        cell:EnableMouse(kind~=nil)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT",col*221,-y)
        cell.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        cell.text:SetText(text)
        cell:Show()
        col=1-col
        if col==0 then y=y+38 end
    end
    local function Section(label,text)
        if col==1 then y=y+38; col=0 end
        label:ClearAllPoints()
        label:SetPoint("TOPLEFT",3,-y)
        label:SetText(text)
        label:Show()
        y=y+18
    end
    local function Items(count,get,kind)
        for i=1,count do
            local name,icon,amount=get(i,id)
            Add((name or "Loading item…")..(amount and amount>1 and " × "..amount or ""),icon,kind,i)
        end
    end
    dock.receive:Hide()
    dock.choose:Hide()
    if id then
        local xp,money=GetQuestLogRewardXP(id) or 0,GetQuestLogRewardMoney(id) or 0
        local rewards,choices=GetNumQuestLogRewards(id) or 0,GetNumQuestLogChoices(id) or 0
        if xp+money+rewards>0 then
            Section(dock.receive,"You will receive:")
            if xp>0 then Add((BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp).." XP","Interface\\Icons\\XP_Icon") end
            if money>0 then Add(GetMoneyString(money),"Interface\\Icons\\inv_misc_coin_01") end
            Items(rewards,GetQuestLogRewardInfo,"reward")
        end
        if choices>0 then
            Section(dock.choose,"Choose one:")
            Items(choices,GetQuestLogChoiceInfo,"choice")
        end
    end
    if col==1 then y=y+38 end
    for i=n+1,#dock.rows do dock.rows[i]:Hide() end
    local h=n>0 and math.min(212,y+53) or 0
    dock:SetHeight(math.max(1,h))
    dock.body:SetHeight(math.max(1,y))
    dock:SetShown(n>0)
    if dock.quest~=id then dock.scroll:SetVerticalScroll(0) end
    dock.quest=id
    pane.scroll:SetPoint("BOTTOMLEFT",13,id and 58+h or 19)
end

local function Details(page,q)
    local pane=page.detail
    local y,n=3,0
    local function Line(text,heading,click,marker,aside,selected,location)
        if not text or text=="" then return end
        n=n+1
        local b=pane.rows[n]
        if not b then
            b=CreateFrame("Button",nil,pane.body)
            b:SetWidth(pane.inner)
            b.normal=Label(b,"GameFontHighlight","TOPLEFT",12,-3,pane.inner-24)
            b.heading=Label(b,"GameFontNormalLarge","TOPLEFT",12,-3,pane.inner-24)
            b.rule=b:CreateTexture(nil,"ARTWORK")
            b.rule:SetColorTexture(.33,.15,.035,.52)
            b.rule:SetHeight(1)
            b.rule:SetPoint("BOTTOMLEFT",12,2)
            b.rule:SetPoint("BOTTOMRIGHT",-12,2)
            b.band=b:CreateTexture(nil,"BACKGROUND")
            b.band:SetColorTexture(.36,.16,.025,.14)
            b.band:SetPoint("TOPLEFT",7,0)
            b.band:SetPoint("BOTTOMRIGHT",-7,0)
            b.icon=b:CreateTexture(nil,"ARTWORK")
            b.icon:SetSize(18,18)
            -- Center the marker on the first line even when the NPC name wraps.
            b.icon:SetPoint("LEFT",b,"TOPLEFT",12,-9)
            b.step=Label(b,"GameFontNormal","TOPLEFT",10,-4,20,"CENTER")
            b.aside=Label(b,"GameFontHighlightSmall","TOPRIGHT",-13,-5,94,"RIGHT")
            for _,label in ipairs({b.step,b.aside}) do
                label:SetShadowOffset(0,0)
                label:SetTextColor(.32,.15,.044)
            end
            b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
            pane.rows[n]=b
        end
        if heading and n>1 then y=y+10 end
        b:SetPoint("TOPLEFT",0,-y)
        b.normal:SetShown(not heading)
        b.heading:SetShown(heading==true)
        local isTitle=heading=="title"
        if isTitle and not b.title then
            b.titleBar=private.CharacterTitle(b,pane.inner,0,0)
            b.title=Label(b,"GameFontNormalLarge","CENTER",0,1,pane.inner-48,"CENTER")
            b.dungeon=b:CreateTexture(nil,"OVERLAY")
            b.dungeon:SetSize(20,20)
            b.title:SetWordWrap(true)
            b.title:SetSpacing(2)
            b.title:SetTextColor(1,.95,.82)
            b.title:SetShadowOffset(1,-1)
        end
        if b.title then
            b.title:SetShown(isTitle)
            b.dungeon:SetShown(isTitle and marker~=nil)
            for _,piece in ipairs(b.titleBar) do piece:SetShown(isTitle) end
        end
        b.rule:SetShown(heading==true)
        b.band:SetShown(selected==true)
        b.icon:SetShown(not isTitle and type(marker)=="string")
        b.step:SetShown(type(marker)=="number")
        b.aside:SetShown(aside~=nil)
        if isTitle and marker then b.dungeon:SetAtlas(marker)
        elseif type(marker)=="string" then b.icon:SetAtlas(marker)
        elseif marker then b.step:SetText(tostring(marker)) end
        if aside then b.aside:SetText(aside) end
        b:SetScript("OnClick",click)
        b:EnableMouse(click~=nil)
        if isTitle then
            b.text=b.title
            local reserve=marker and 26 or 0
            b.title:ClearAllPoints()
            b.title:SetPoint("CENTER",b,"CENTER",reserve/2,1)
            b.title:SetWidth(0)
            b.title:SetText(text)
            local width=math.min(pane.inner-48-reserve,math.ceil(b.title:GetStringWidth())+1)
            b.title:SetWidth(width)
            if marker then
                b.dungeon:ClearAllPoints()
                b.dungeon:SetPoint("LEFT",b,"CENTER",-(width+reserve)/2,2)
            end
            local height=math.max(40,math.ceil(b.title:GetStringHeight())+18)
            b.titleBar:SetHeight(height)
            b:SetHeight(height)
            y=y+height+8
            b:Show()
            return
        end
        b.text=heading and b.heading or b.normal
        local x=marker and 35 or 12
        if location then
            if not b.location then
                b.location=Label(b,"GameFontHighlight","TOPLEFT",x,-3,54)
                b.location:SetShadowOffset(0,0)
            end
            b.location:SetText(location)
            if click then b.location:SetTextColor(.055,.21,.33)
            else b.location:SetTextColor(.19,.105,.047) end
            x=x+62
        end
        if b.location then b.location:SetShown(location~=nil) end
        b.text:ClearAllPoints()
        b.text:SetPoint("TOPLEFT",x,-3)
        b.text:SetWidth(pane.inner-x-(aside and 114 or 12))
        b.text:SetWordWrap(true)
        b.text:SetSpacing(3)
        b.text:SetShadowOffset(0,0)
        b.text:SetText(text)
        if heading then b.text:SetTextColor(.15,.065,.018)
        elseif click then b.text:SetTextColor(.055,.21,.33)
        else b.text:SetTextColor(.19,.105,.047) end
        b:SetHeight(math.max(marker and 23 or 0,b.text:GetStringHeight()+(heading and 12 or 7)))
        y=y+b:GetHeight()+3
        b:Show()
    end
    local hasLocation=false
    local function Location(label,turnIn)
        local spot=journal:Starter(q,turnIn)
        if not spot then return end
        if not hasLocation then
            Line("Location",true)
            hasLocation=true
        end
        local text=spot.name or q.name
        local icon=turnIn and "QuestTurnin" or "QuestNormal"
        if C_Texture and C_Texture.GetAtlasInfo and not C_Texture.GetAtlasInfo(icon) then
            icon=icon:lower().."-c60"
        end
        if spot.uiMap then
            Line(text,false,function()
                if journal:Navigate(q,spot) then host:Print("Waypoint set for "..q.name..".")
                else host:Print("No waypoint is available for this location.") end
            end,icon,("%.1f, %.1f"):format(spot.x*100,spot.y*100),nil,label)
        else Line(text,false,nil,icon,nil,nil,label) end
    end
    local function Link(other,step)
        local current=other.id==q.id
        local status=({done="Completed",log="In log",open="Not completed",repeatable="Repeatable",
            skipped="Unavailable",other="Restricted"})[other.status]
        local click
        if not current then click=function() page:FocusQuest(other.id) end end
        Line(other.name,false,click,step,current and "Selected" or status,current)
    end
    local index=q and page.active[q.id]
    Rewards(pane,index and q.id)
    pane.title:SetText("Quest details")
    for _,b in ipairs(page.actions) do b:SetShown(index~=nil) end
    if not q then
        Line(journal.building and "Loading the quest journal…" or "No quests match this view.")
    else
        local id=q.id
        local state=statuses[q.status][2]
        if index then
            local watched=C_QuestLog.GetQuestWatchType(id)~=nil
            page.track:SetText(watched and "Untrack" or "Track")
            page.share:SetEnabled(IsInGroup() and C_QuestLog.IsPushableQuest(id))
            page.abandon:SetEnabled(C_QuestLog.CanAbandonQuest(id))
            if C_QuestLog.IsComplete(id) then state="|cff89ed79Ready for turn-in|r" end
            if watched then state=state.."  •  Tracked" end
        end
        pane.title:SetText(state..(q.requiredLevel and q.requiredLevel>0 and "  •  Requires level "..q.requiredLevel or ""))
        local title,dungeonAtlas=QuestTitle(q)
        Line(title,"title",nil,dungeonAtlas)
        if index then
            local description,goal=GetQuestLogQuestText(index)
            Line(goal)
            for _,obj in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
                if obj.text then Line(obj.finished and "|cff22521b"..obj.text.."|r" or obj.text) end
            end
            if description and description~="" then Line("Description",true); Line(description) end
        else
            local lib=journal.QuestieDB()
            local ok,goals=pcall(lib.Quest.objectivesText,id)
            if ok and type(goals)=="table" then
                for _,goal in ipairs(goals) do if type(goal)=="string" then Line(goal) end end
            end
        end
        if journal.byID and journal.byID[id] then
            Location("Start",false)
            Location("Turn in",true)
            local chain,before,after=journal:Chain(q)
            if before then Line("Earlier quests",true); for _,other in ipairs(before) do Link(other) end end
            if #chain>1 then
                Line("Quest chain",true)
                for step,other in ipairs(chain) do Link(other,step) end
            end
            if after then Line("Follow-up quests",true); for _,other in ipairs(after) do Link(other) end end
        end
    end
    for i=n+1,#pane.rows do pane.rows[i]:Hide() end
    pane.body:SetHeight(y+10)
    if page.selected~=(q and q.id) then pane.scroll:SetVerticalScroll(0) end
    page.selected=q and q.id
end

-- Use the same native marker as BazQuest, leaving clicks to the journal row.
local function QuestMarker(row,id,active,superTracked,atlas)
    if active then
        local complete=C_QuestLog.IsComplete(id)
        local styles=POIButtonUtil and POIButtonUtil.Style
        if styles then
            if not row.poi then
                row.poi=CreateFrame("Button",nil,row,"POIButtonTemplate")
                row.poi:SetPoint("CENTER",row.icon)
                row.poi:SetSize(24,24)
                row.poi:EnableMouse(false)
            end
            row.poi:SetQuestID(id)
            row.poi:SetStyle(complete and styles.QuestComplete or styles.QuestInProgress)
            row.poi:SetSelected(id==superTracked)
            row.poi:UpdateButtonStyle()
            row.poi:Show()
            row.icon:Hide()
            return
        end
        atlas=complete and "QuestTurnin" or "Quest-In-Progress-Icon-yellow"
    end
    if row.poi then row.poi:Hide() end
    if C_Texture and C_Texture.GetAtlasInfo and not C_Texture.GetAtlasInfo(atlas) then
        atlas=atlas:lower().."-c60"
    end
    row.icon:SetAtlas(atlas)
    row.icon:Show()
end

local function Render(page,reset,reveal)
    if page.view=="attunements" then return end
    local query=(page.search:GetText() or ""):lower():match("^%s*(.-)%s*$")
    local groups=Groups(page,query)
    local left,mid=page.zones,page.list
    local current,selected=groups[1],nil
    local zi,qi=1,1
    for i,g in ipairs(groups) do
        if g.zone.id==page.zone then current,zi=g,i end
        if reveal then
            for _,q in ipairs(g.quests) do if q.id==reveal then current,zi=g,i; page.zone=g.zone.id end end
        end
    end
    local previous=page.zone
    page.zone=current and current.zone.id
    left.title:SetText(titles[page.view])
    -- Reclaim the scrollbar gutter when the filtered zones fit in the pane.
    local zoneWidth=left:GetWidth()-26
    if #groups*41>left.scroll:GetHeight()+1 then zoneWidth=zoneWidth-20 end
    left.inner=zoneWidth
    left.footer:SetText(journal.ready and "World  •  "..Progress(journal.done,journal.total) or "Loading QuestieDB…")
    for i,g in ipairs(groups) do
        local zone=g.zone
        local row=Row(left,i,true)
        row:SetWidth(zoneWidth)
        row.name:SetWidth(zoneWidth-108)
        row.track:SetWidth(zoneWidth-18)
        Paint(row,i,current==g)
        row.name:SetText(zone.name)
        row.count:SetText(Progress(zone.done,zone.total))
        row.track:SetShown(zone.total>0)
        row.track:SetProgress(zone.done/math.max(1,zone.total),nil,0,{r=.44,g=.72,b=.28})
        row:SetScript("OnClick",function()
            page.zone=zone.id
            mid.scroll:SetVerticalScroll(0)
            Render(page,false)
        end)
    end
    Finish(left,#groups,reset)
    local quests=current and current.quests or {}
    selected=quests[1]
    for i,q in ipairs(quests) do
        if q.id==(reveal or page.selected) then selected,qi=q,i end
    end
    local superTracked=C_SuperTrack and C_SuperTrack.GetSuperTrackedQuestID()
    for i,q in ipairs(quests) do
        local row=Row(mid,i,false)
        Paint(row,i,selected==q)
        QuestMarker(row,q.id,page.active[q.id],superTracked,statuses[q.status][1])
        row.name:SetText(QuestTitle(q,16))
        row.count:SetText(q.level>0 and q.level or "")
        row:SetScript("OnClick",function()
            page.detail.scroll:SetVerticalScroll(0)
            page.selected=q.id
            Render(page,false)
        end)
    end
    Finish(mid,#quests,reset or previous~=page.zone)
    mid.footer:SetText(current and current.zone.name.."  •  "..#quests.." quests" or "No matching quests")
    if reveal then
        left.scroll:SetVerticalScroll(math.max(0,math.min((zi-1)*41,left.body:GetHeight()-left.scroll:GetHeight())))
        mid.scroll:SetVerticalScroll(math.max(0,math.min((qi-1)*41,mid.body:GetHeight()-mid.scroll:GetHeight())))
    end
    page:SetSideTabSelected(page.view)
    Details(page,selected)
end

local function Action(page,label,x,run)
    local b=private.Panels.Button(page.detail,label,119,"BOTTOM",x,17)
    b:SetScript("OnClick",function()
        local id=page.selected
        if id and C_QuestLog.GetLogIndexForQuestID(id) then run(id) end
    end)
    return b
end

do

-- Attunements uses the existing journal's live QuestieDB lookup, never a second
-- world index. All counts below belong to this character and this UI session.
-- Forever 16001. QuestieDB_Forever 1.1.17 supplies names, starters and objectives.
-- Order is intentional. A pair in braces is one step with alternate quest IDs.
local function Catalogue()
    return {
        {group="Raids", name="Onyxia's Lair", item=16309, key="Drakefire Amulet",
            kind="Personal attunement", personal=true, icon="INV_Jewelry_Talisman_11",
            rule="Every raider needs their own Drakefire Amulet. Bring it to the entrance in Dustwallow Marsh.",
            Alliance={4182,4183,4184,4185,4186,4223,4224,4241,4242,4264,4282,4322,6402,{6403,99435},6501,6502},
            Horde={98325,4903,4941,4974,6566,6567,6568,6569,6570,6582,6583,6584,6585,6601,6602},
            parallel={[6582]=true,[6583]=true,[6584]=true}},
        {name="Barrow Deeps", item=277136, key="Brooch of the Wardens", gate=true,
            kind="Internal raid gate", icon="INV_Misc_Gem_Amethyst_02",
            rule="Entry is open. One raider with the brooch can unlock Vord'anaar Prison for the last three bosses.",
            chain={96265,96266}},
        {name="Hyjal Summit", key="Open entry", kind="No attunement", icon="Spell_Nature_Regeneration",
            rule="No entry quest or key is required. Meet your raid near Nordrassil at the summit of Mount Hyjal.",
            note="The paths beyond the first guardian are part of the raid itself. Your character has no attunement chain to finish."},

        {group="Dungeon keys",name="City of Dalaran",item=277507,key="Dalaran Sewer Key",kind="Group key",
            rule="One key opens the outer sewer entrance. Alliance can also enter from inside the city. Accept Heart of Disruption to receive the key.",
            Alliance={92432,92458},Horde={544,93680,545,92434,96984},parallel={[544]=true,[93680]=true}},
        {name="Scarlet Monastery",item=7146,key="The Scarlet Key",kind="Group key",
            rule="Opens the Armory and Cathedral. The Library and Graveyard are open without it.",
            source="Doan's Strongbox",note="Defeat Arcanist Doan in the Library and open his strongbox in the final room."},
        {name="Blackrock Depths",item=11140,key="Prison Cell Key",kind="Prison cells",
            rule="Opens cells in the Detention Block, including Marshal Windsor's cell. The dungeon entrance is open.",
            source="High Interrogator Gerstahn",note="Enter the Detention Block in Blackrock Depths and loot Gerstahn before returning to the cells."},
        {name="Upper Blackrock Spire",item=12344,key="Seal of Ascension",kind="Group key",
            rule="One ring holder can open the upper wing for the group. The lower wing is open without it.",
            chain={4742,4743}},
        {name="Scholomance",item=13704,key="Skeleton Key",kind="Group key",
            rule="Opens the front door on Caer Darrow. One player can open it for the group. A skilled lockpicker can also help.",
            Alliance={5092,5097,5533,5537,5538,5801,5803,5505}, Horde={5096,5098,838,964,5514,5802,5804,5511}},
        {name="Dire Maul",item=18249,key="Crescent Key",kind="Group key",
            rule="Opens the West and North wings. Start in the East wing to obtain your own key.",
            source="Pusillin",note="Speak to Pusillin just inside Dire Maul East. Follow him through the wing and loot the key after the final encounter with him."},

        {group="Shortcuts and summons",name="Gnomeregan",item=6893,key="Workshop Key",kind="Optional shortcut",
            rule="Opens the workshop entrance. The main entrance remains open to everyone.",
            source="Electrocutioner 6000",note="Use the main entrance on your first run and loot Electrocutioner 6000. Bring the key on later runs to take the back entrance."},
        {name="Krol'dok Stronghold",item=267089,key="Krol'dok Compound Key",kind="Optional shortcut",
            rule="Opens a faster route to Overlord Mugg inside the stronghold. Look for the door behind Twilight Commander Zarmok.",
            Alliance={94980,94981},Horde={94973,94974}},
        {name="Maraudon",item=17191,key="Scepter of Celebras",kind="Optional portal",
            rule="The scepter opens a portal to Earth Song Falls, bypassing the early wings of Maraudon.",chain={7044,7046}},
        {name="Zul'Farrak",item=9240,key="Mallet of Zul'Farrak",kind="Optional summon",
            rule="Use the mallet at the gong by the pool to summon Gahz'rilla. It is not needed to enter the dungeon.",
            source="Qiaga the Keeper",note="Loot the Sacred Mallet from Qiaga at the Altar of Zul in the Hinterlands. Take it to the altar atop Jintha'Alor to transform it.",
            precursor=9241},
        {name="Blackrock Depths",item=11000,key="Shadowforge Key",kind="Optional shortcut",
            rule="Opens the Shadowforge gates and the route past the arena. This is a different key from the one for the prison cells.",chain={3801,3802}},
        {name="Stratholme",item=12382,key="Key to the City",kind="Optional shortcut",
            rule="Opens the service entrance to the undead side of Stratholme. The main gate remains open.",
            source="Magistrate Barthilas",note="Enter by the main gate with your group. Defeat Magistrate Barthilas and loot the key for future runs."},
    }
end

local starters={
    [4264]="Loot A Crumpled Up Note from enemies in Blackrock Depths and use it to begin the quest.",
    [4903]="Read Warlord Goretooth's Command in your bags after speaking with him in Kargath.",
    [94973]="Loot Krol'dok Moulding from Tunk in the stronghold. Use it to start the quest for Kreza Darkthorn in Rog'mar.",
    [94980]="Loot Krol'dok Moulding from Tunk in the stronghold. Use it to start the quest for Alphonse Dumas in Farholde Keep.",
    [3801]="Speak with Franclorn Forgewright as a ghost inside Blackrock Mountain.",
    [4742]="Find the Scarshield Infiltrator in Lower Blackrock Spire. Gather the Unadorned Seal and the three command gemstones.",
    [96265]="Combine the five different shards from the first five bosses. Use the Corrupted Gemstone to begin the quest.",
}
local shards={
    {277172,"Chillhowl"}, {277174,"Khalith the Dreadspinner"}, {277179,"Amethrax"},
    {277175,"Elder Tangleclaw"}, {277178,"Well of Sorrow"},
}
local supplies={{12360,"Arcanite Bar",2},{16203,"Greater Eternal Essence"},{277153,"Intricate Filigree"}}
local function Safe(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end
local function Ask(fn,...)
    if not fn then return end
    local ok,value=pcall(fn,...)
    if ok then return Safe(value) end
end
local function String(value)
    if type(value)=="string" and value~="" then return value end
end
local function Count(id,bank)
    local n=Ask(C_Item and C_Item.GetItemCount or GetItemCount,id,bank,false,false,false)
    if type(n)=="number" and n>=0 then return n end
end

-- A final quest flag is evidence of a turn-in, not of possessing a key.
-- Character bank counts, if the client knows them, never qualify as carried.
local function Inventory(f,id)
    local item=f.items[id]
    if not item then
        local count=Count(id,false)
        local exists=count==0 and Ask(C_Item and C_Item.DoesItemExistByID,id)
        if count==0 and exists==false then count=nil end
        local bank=count==0 and Count(id,true) or nil
        -- A failed bank query must never look like a confirmed zero.
        item={count=count,held=count and count>0,bank=bank and bank>0,missing=exists==true and bank==0}
        f.items[id]=item
    end
    return item
end

local function Icon(f,id,fallback)
    if id and not f.icons[id] then
        local file=Ask(C_Item and C_Item.GetItemIconByID or GetItemIcon,id)
        if type(file)=="number" and file>0 then f.icons[id]=file end
    end
    return f.icons[id] or ("Interface\\Icons\\"..(fallback or "INV_Misc_Key_01"))
end

local function Quest(f,id)
    if f.quests[id] then return f.quests[id] end
    local log=C_QuestLog or {}
    local lib=journal.QuestieDB()
    local db=lib and lib.Quest
    local entry=journal.byID and journal.byID[id]
    local title=entry and entry.name or String(Ask(db and db.name,id)) or String(Ask(log.GetTitleForQuestID,id))
    local finished=Ask(log.IsQuestFlaggedCompleted,id)
    local active=Ask(log.IsOnQuest,id)
    if active==nil and Ask(log.GetLogIndexForQuestID,id) then active=true end
    local state="unknown"
    if finished==true then state="done"
    elseif active then state=Ask(log.IsComplete,id) and "ready" or "active"
    elseif finished==false then state="open" end
    local q={id=id, name=title or ("Quest "..id), state=state, zone=entry and entry.zone or Ask(db and db.zoneOrSort,id),
        requiredLevel=entry and entry.requiredLevel or Ask(db and db.requiredLevel,id)}
    f.quests[id]=q
    return q
end

local function Step(f,id)
    if type(id)=="number" then return Quest(f,id) end
    local a,b=Quest(f,id[1]),Quest(f,id[2])
    if a.state=="done" or b.state=="done" then return a.state=="done" and a or b end
    if b.state=="active" or b.state=="ready" then return b end
    if a.state=="open" and b.state=="unknown" then return b end
    return a
end

local function Inspect(f,entry)
    local info={steps={},done=0,unknown=0}
    if not entry.item then info.status="Open"; return info end
    local key=Inventory(f,entry.item)
    info.key=key
    local ids=entry.chain or (f.faction and entry[f.faction])
    info.waitFaction=entry.Alliance and not ids
    local last=0
    for i,id in ipairs(ids or {}) do
        local q=Step(f,id)
        info.steps[i]=q
        if q.state=="done" then
            info.done=info.done+1
            -- Sibling objectives (skulls and Dalaran's opening pair) can
            -- be done in either order. Never skip the other siblings.
            if not (entry.parallel and entry.parallel[q.id]) then last=i end
        elseif q.state=="unknown" then info.unknown=info.unknown+1 end
        if q.state=="ready" and not info.ready then info.ready=i end
        if q.state=="active" and not info.active then info.active=i end
    end
    local total=#info.steps
    info.next=info.ready or info.active
    for i=last+1,total do
        if not info.next and info.steps[i].state~="done" then info.next=i end
    end
    info.finished=total>0 and last==total
    if key.held then info.status="Carried"
    elseif key.bank then info.status="In bank"
    elseif key.count==nil or info.waitFaction then info.status="Unknown"
    elseif info.finished then info.status="Turned in"
    elseif info.ready then info.status="Turn in"
    elseif info.active then info.status="In log"
    elseif info.unknown>0 then info.status="Unknown"
    elseif entry.gate then info.status="Open entry"
    elseif total>0 then info.status=("%d / %d"):format(info.done,total)
    else info.status="Not carried" end
    -- The badge tracks this character's item or personal chain, not group
    -- access. Leave it unset for open entry and inconclusive results.
    if key.held or key.bank or (entry.personal and info.finished and key.count~=nil) then
        info.earned=true
    elseif key.missing and not info.waitFaction and info.unknown==0 and info.status~="Open entry" then
        info.earned=false
    end
    return info
end

-- Blizzard_LFGUtil/Mainline/LFGEye.xml, EyeSearchingLoop. SetChecked resets
-- the stock icon's UVs. Keep the same masked FlipBook over it in both states.
local function Atlas(name)
    local lookup=C_Texture and C_Texture.GetAtlasInfo
    local info=Ask(lookup,name)
    if not info then name=name:lower().."-c60"; info=Ask(lookup,name) end
    if info then return name,info end
end
local function Eye(page)
    local tab=host.Window.sideStrip.buttons["quests:attunements"]
    local atlas=Atlas("groupfinder-eye-big-flipbook-searching")
    if not (tab and atlas) then return end
    local function Layer(name,level)
        local t=tab:CreateTexture(nil,"ARTWORK",nil,level)
        t:SetAllPoints(tab.pullArt)
        if tab.Mask then t:AddMaskTexture(tab.Mask) end
        t:SetAtlas(name,false)
        return t
    end
    local eye=Layer(atlas,3)
    local duration,frames=2,77
    local ok,group=pcall(function()
        local g=eye:CreateAnimationGroup()
        g:SetLooping("REPEAT")
        local anim=g:CreateAnimation("FlipBook")
        anim:SetFlipBookRows(7)
        anim:SetFlipBookColumns(12)
        anim:SetFlipBookFrames(frames)
        anim:SetFlipBookFrameWidth(0)
        anim:SetFlipBookFrameHeight(0)
        anim:SetDuration(duration)
        anim:SetOrder(1)
        return g
    end)
    if not ok then eye:Hide(); return end
    local base=Atlas("groupfinder-eye-frame")
    if base then Layer(base,1) end
    tab.pullArt:Hide()
    local function Sync(_,hidden)
        if not hidden and page.view=="attunements" and page:IsVisible() and tab:IsVisible() then
            if group:IsPaused() or not group:IsPlaying() then group:Play() end
        elseif not group:IsPaused() then
            -- Sample the middle of the first open-eye frame. Stop would
            -- reset the UVs to the entire sheet instead of holding the cell.
            group:Restart(false,duration/(2*frames))
            group:Pause()
        end
    end
    tab:HookScript("OnHide",function() Sync(nil,true) end)
    tab:HookScript("OnShow",function() Sync() end)
    page.syncAttunementEye=Sync
    Sync()
end

-- The standard Quests columns have independent dividers. Hide those along
-- with the columns so their artwork and hit targets cannot bleed through.
local function JournalVisible(page,show)
    for _,pane in ipairs({page.zones,page.list,page.detail}) do
        pane:SetShown(show)
        if pane.divider then pane.divider:SetShown(show) end
    end
end

local Panels=private.Panels
local LEFT,LIST,BODY=398,357,758
local ink={.19,.105,.047}
local forest={.13,.32,.12}
local link={.055,.21,.33}
local muted={.38,.25,.14}
local gold={r=.80,g=.54,b=.18}
local green={r=.44,g=.72,b=.28}
local function Text(parent,font,x,y,width,align,color)
    local label=Label(parent,font,"TOPLEFT",x,-y,width,align)
    label:SetTextColor(unpack(color or ink))
    label:SetShadowOffset(0,0)
    return label
end
local function Rule(parent,x,y,width)
    local line=parent:CreateTexture(nil,"BORDER")
    line:SetColorTexture(.32,.16,.04,.35)
    line:SetSize(width,1)
    line:SetPoint("TOPLEFT",x,-y)
    return line
end
local function Hint(self)
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    if self.item and GameTooltip.SetItemByID then
        if pcall(GameTooltip.SetItemByID,GameTooltip,self.item) then GameTooltip:Show(); return end
    end
    GameTooltip:SetText(self.tip)
    if self.note then GameTooltip:AddLine(self.note,.95,.84,.62,true) end
    GameTooltip:Show()
end
local function Leave() GameTooltip:Hide() end
local function Inset(parent,size,x,y)
    local box=CreateFrame("Frame",nil,parent)
    box:SetPoint("TOPLEFT",x,-y)
    box:SetSize(size,size)
    box.icon=private.BazShared.ActionIcon(box,size)
    box:EnableMouse(true)
    box:SetScript("OnEnter",Hint)
    box:SetScript("OnLeave",Leave)
    return box
end

local function Index(f)
    local left=f.left
    local scroll,body=Scroll(left,LIST,55,12)
    f.index=scroll
    local y=0
    for index,entry in ipairs(f.entries) do
        if entry.group then
            local head=Label(body,"GameFontNormal","TOPLEFT",8,-y-11,LIST-16)
            head:SetText(entry.group)
            local rule=Rule(body,8,y+30,LIST-16)
            rule:SetColorTexture(.90,.68,.29,.32)
            y=y+35
        end
        local row=CreateFrame("Button",nil,body)
        f.rows[index]=row
        row:SetSize(LIST,52)
        row:SetPoint("TOPLEFT",0,-y)
        row.bg=row:CreateTexture(nil,"BACKGROUND")
        row.bg:SetAllPoints()
        row.edge=row:CreateTexture(nil,"BORDER")
        row.edge:SetSize(3,52)
        row.edge:SetPoint("LEFT")
        row.edge:SetColorTexture(1,.74,.28,.9)
        row.icon=private.BazShared.ActionIcon(row,35)
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT",10,0)
        row.check=row:CreateTexture(nil,"OVERLAY",nil,1)
        row.check:SetSize(16,16)
        row.check:SetPoint("CENTER",row.icon,"BOTTOMRIGHT",-2,2)
        row.check:Hide()
        row.title=Label(row,"GameFontHighlight","TOPLEFT",55,-10,LIST-156)
        row.title:SetText(entry.name)
        row.key=Label(row,"GameFontHighlightSmall","TOPLEFT",55,-29,LIST-67)
        row.key:SetTextColor(.81,.73,.57)
        row.key:SetText(entry.key)
        row.status=Label(row,"GameFontNormalSmall","TOPRIGHT",-10,-11,90,"RIGHT")
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row:SetScript("OnClick",function() f:Select(index) end)
        y=y+54
    end
    body:SetHeight(y)
end

local function PaintIndex(f)
    local online=Ask(IsLoggedIn)==true and Ask(UnitIsConnected,"player")==true
    for i,e in ipairs(f.entries) do
        local b,s=f.rows[i],f.states[i]
        local chosen=i==f.selected
        Panels.PaintRow(b.bg,i,chosen)
        b.edge:SetShown(chosen)
        b.icon:SetTexture(Icon(f,e.item,e.icon))
        if online and s.earned~=nil then
            b.check:SetTexture(s.earned and "Interface\\RaidFrame\\ReadyCheck-Ready" or "Interface\\RaidFrame\\ReadyCheck-NotReady")
            b.check:Show()
        else b.check:Hide() end
        b.status:SetText(s.status)
        if s.key and s.key.held then b.status:SetTextColor(.61,.88,.49)
        elseif not e.item or e.gate and s.status=="Open entry" then b.status:SetTextColor(.57,.84,.91)
        elseif s.status=="Unknown" or s.status=="Not carried" then b.status:SetTextColor(.75,.71,.64)
        else b.status:SetTextColor(1,.81,.40) end
    end
end

local function Watchers(f)
    if not f.watchers then
        local data=Ask(C_Reputation and C_Reputation.GetFactionDataByID,2819)
        local rank=data and Safe(data.reaction)
        f.watchers={}
        if type(rank)=="number" and rank>=1 and rank<=8 then
            f.watchers.rank=rank
            f.watchers.name=_G["FACTION_STANDING_LABEL"..rank] or
                ({"Hated","Hostile","Unfriendly","Neutral","Friendly","Honored","Revered","Exalted"})[rank]
        end
    end
    return f.watchers
end
local function Objective(q)
    for _,obj in ipairs(Ask(C_QuestLog.GetQuestObjectives,q.id) or {}) do
        local line=String(Safe(obj.text))
        if line and not Safe(obj.finished) then return line end
    end
    local lib=journal.QuestieDB()
    local lines=lib and Ask(lib.Quest.objectivesText,q.id)
    return type(lines)=="table" and String(lines[1]) or nil
end
local function CanTrack()
    return BazGPS and BazGPS.TrackQuest and (not BazGPS.IsReady or Ask(BazGPS.IsReady,BazGPS))
end
local function CanPoint(spot)
    return spot and type(spot.uiMap)=="number" and spot.uiMap>0
        and type(spot.x)=="number" and spot.x>=0 and spot.x<=1
        and type(spot.y)=="number" and spot.y>=0 and spot.y<=1
        and (spot.x>0 or spot.y>0)
        and ((BazGPS and BazGPS.AddWaypoint and (not BazGPS.IsReady or Ask(BazGPS.IsReady,BazGPS)))
            or (UiMapPoint and C_Map and C_Map.SetUserWaypoint))
end

local function NextStep(f,e,s)
    local key=s.key
    if not key then return "Inside the raid", e.note end
    if key.bank then return "Collect your key", "Move "..e.key.." from your character bank into your bags before the run." end
    if key.held and not (s.active or s.ready) then
        return "Ready to use", e.gate and "Bring the brooch to the prison door after the fifth boss."
            or ("You are carrying "..e.key..". Keep it with you for the run.")
    end
    if s.waitFaction then return "Waiting for faction", "The quest chain will appear when the game confirms your faction." end
    if s.finished then
        if key.count==nil then return "Quest turned in", "The game has not confirmed whether you are carrying the item." end
        return "Quest turned in", "The quest is complete, but the item is not on you. Check your bank or contact the quest giver before travelling."
    end
    local q=s.steps[s.next]
    if not q then
        if e.precursor and Inventory(f,e.precursor).held then
            return "Finish the mallet", "Take your Sacred Mallet to the altar at the top of Jintha'Alor in the Hinterlands."
        end
        return e.source,e.note
    end
    if q.state=="unknown" then
        return "Checking quest progress", "Waiting for the game to confirm this character's turn-ins. You can still browse the chain below."
    end
    local turnIn=q.state=="ready"
    local spot=Ask(journal.Starter,journal,q,turnIn)
    local place=spot and spot.area and String(Ask(C_Map and C_Map.GetAreaInfo,spot.area))
    local who=spot and String(spot.name)
    local where=who and (who..(place and ("  •  "..place) or ""))
    local objective
    if turnIn then
        objective=where and ("Return to "..where) or "Return to the quest giver to collect your reward."
    elseif q.state=="active" then
        objective=Objective(q) or "Check the objectives in your quest log."
        if where then objective=objective.."\nQuest giver  •  "..where end
    elseif e.gate and q.id==96265 and Inventory(f,277154).held then
        objective="Use the Corrupted Gemstone to begin the quest, then take it to Thera Duskwhisper in Winterspring."
    elseif e.gate and q.id==96266 then
        objective="Visit Thera Duskwhisper in Winterspring. At Honored, buy the Intricate Filigree from Nelanna Keeneye."
    else
        objective=starters[q.id] or (where and ("Start with "..where)) or "Open the quest details to find the starting point."
    end
    if q.state=="open" and type(q.requiredLevel)=="number" and q.requiredLevel>0 then
        objective=objective.."  •  Level "..q.requiredLevel
    end
    if q.state=="active" and CanTrack() then f.route={track=true,q=q}
    elseif q.state~="active" and CanPoint(spot) then f.route={q=q,spot=spot} end
    f.quest=q
    return q.name,objective
end

local stateText={unknown="Unknown",done="Completed",active="In log",ready="Turn in",open="Pending"}
local stateIcon={unknown="questlog-questtypeicon-lock",done="worldquest-tracker-checkmark",
    ready="QuestTurnin",active="questlog-questtypeicon-quest",open="QuestNormal"}

local function QuestLink(page,q)
    if not (journal.byID and journal.byID[q.id]) and not Ask(C_QuestLog.GetLogIndexForQuestID,q.id) then
        host:Print("This quest is not in the current journal.")
        return
    end
    page:FocusQuest(q.id)
end

-- Rows use a stable pool. They are controls only when linked to a real
-- quest. The materials checklist is an observation of current inventory.
local function DetailRow(f,i,y)
    local b=f.lines[i]
    if not b then
        b=CreateFrame("Button",nil,f.body)
        f.lines[i]=b
        b:SetSize(BODY-32,34)
        b.bg=b:CreateTexture(nil,"BACKGROUND")
        b.bg:SetAllPoints()
        b.mark=b:CreateTexture(nil,"ARTWORK")
        b.mark:SetPoint("LEFT",9,0)
        b.mark:SetSize(20,20)
        b.name=Text(b,"GameFontHighlight",40,9,BODY-282)
        b.tag=Text(b,"GameFontHighlightSmall",BODY-235,10,91,"RIGHT",muted)
        b.status=Text(b,"GameFontHighlightSmall",BODY-140,10,96,"RIGHT")
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        b:SetScript("OnClick",function(self)
            if self.quest then QuestLink(f.page,self.quest) end
        end)
        b:SetScript("OnEnter",Hint)
        b:SetScript("OnLeave",Leave)
    end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT",16,-y)
    b:SetEnabled(true)
    b:Show()
    b.quest,b.item,b.note=nil,nil,nil
    b.tag:SetText("")
    b.name:SetTextColor(unpack(ink))
    b.status:SetTextColor(unpack(muted))
    b:GetHighlightTexture():SetAlpha(0)
    b.bg:SetColorTexture(.38,.20,.05,i%2==0 and .065 or .025)
    return b
end

local function StepRow(f,s,e,i,n,y)
    local q=s.steps[i]
    local b=DetailRow(f,n,y)
    local atlas=Atlas(stateIcon[q.state])
    if atlas then b.mark:SetAtlas(atlas,false)
    else b.mark:SetTexture("Interface\\Icons\\INV_Scroll_03") end
    b.quest,b.tip,b.note=q,q.name,"Open quest details"
    b:GetHighlightTexture():SetAlpha(1)
    local name=q.name
    -- Many consecutive steps share a title, especially The True Masters.
    if (s.steps[i-1] and s.steps[i-1].name==name) or (s.steps[i+1] and s.steps[i+1].name==name) then
        if q.turnIn==nil then q.turnIn=Ask(journal.Starter,journal,q,true) or false end
        if q.turnIn and q.turnIn.name then name=name.."  •  "..q.turnIn.name end
    end
    b.name:SetText(("%02d   %s"):format(i,name))
    b.name:SetTextColor(unpack(q.state=="done" and forest or link))
    b.status:SetText(stateText[q.state])
    if q.state=="done" then b.status:SetTextColor(unpack(forest)) end
    if e.parallel and e.parallel[q.id] then b.tag:SetText("Any order") end
    if i==s.next and not s.finished and not (s.key.held and not s.active and not s.ready) then
        b.bg:SetColorTexture(.86,.49,.06,.26)
        if not (e.parallel and e.parallel[q.id]) then b.tag:SetText("Next") end
    end
end

local function MaterialRow(f,item,n,y)
    local id,required=item[1],item[3] or 1
    local count=Inventory(f,id).count
    local b=DetailRow(f,n,y)
    b.item,b.tip=id,item[2]
    b.mark:SetTexture(Icon(f,id,"INV_Misc_Gem_Amethyst_02"))
    b.name:SetText(item[2])
    b.status:SetText(count and (math.min(count,required).." / "..required) or "Unknown")
    if count and count>=required then b.status:SetTextColor(unpack(forest)) end
end

local function Wrap(label,text)
    label:SetWordWrap(true)
    label:SetSpacing(3)
    label:SetText(text)
    return math.max(16,math.ceil(label:GetStringHeight()))
end
local function Move(region,x,y)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT",x,-y)
end
-- Same three-slice treatment as RewardInset. The scrolls in the 307-unit
-- Rewards header extend about 104 units in from either end (QuestlogFrame).
local function RewardHeader(parent,cap)
    local atlas="questlog-reward-header-top"
    local tile=C_Texture.GetAtlasInfo(atlas)
    local source=tile and tile.leftTexCoord and (tile.file or tile.filename)
    -- QuestlogFrame starts with 11 shadow rows out of 56 (22 of 112 at 2x).
    -- Crop the UVs and the displayed height together to keep the wood 1:1.
    local shadow=11/56
    local h=tile and tile.height or 56
    local visible=h*(1-shadow)
    local l,r="TOPLEFT","TOPRIGHT"
    if source and tile.width and tile.width>2*cap then
        local u,v=tile.leftTexCoord,tile.rightTexCoord
        local cut=(v-u)*cap/tile.width
        local top=tile.topTexCoord+(tile.bottomTexCoord-tile.topTexCoord)*shadow
        local function Slice(a,b)
            local t=parent:CreateTexture(nil,"BORDER")
            t:SetTexture(source)
            t:SetTexCoord(a,b,top,tile.bottomTexCoord)
            t:SetHeight(visible)
            return t
        end
        local left,mid,right=Slice(u,u+cut),Slice(u+cut,v-cut),Slice(v-cut,v)
        left:SetPoint(l,parent,l)
        left:SetWidth(cap)
        right:SetPoint(r,parent,r)
        right:SetWidth(cap)
        mid:SetPoint(l,left,r)
        mid:SetPoint(r,right,l)
    else
        -- Forever also exposes native slicing when the atlas has no file ID.
        local band=parent:CreateTexture(nil,"BORDER")
        band:SetAtlas(atlas,false)
        band:SetTextureSliceMargins(cap,0,cap,0)
        band:SetHeight(h)
        -- Without a source file, let the scroll viewport clip the same shadow.
        band:SetPoint(l,parent,l,0,h-visible)
        band:SetPoint(r,parent,r,0,h-visible)
    end
    return visible
end

local columnInset,textInset,carving=13,22,112
local function BuildBanner(f)
    local banner=CreateFrame("Frame",nil,f.sheet)
    f.banner=banner
    banner:SetPoint("TOPLEFT",f.sheet,"TOPLEFT")
    banner:SetPoint("TOPRIGHT",f.sheet,"TOPRIGHT")
    banner.top=RewardHeader(banner,carving)
    -- The native Rewards footer includes transparent space above its trim.
    -- End the leather at the content instead of reserving a second band.
    local leather=banner:CreateTexture(nil,"BACKGROUND")
    leather:SetAtlas("questlog-reward-tile-vertical")
    leather:SetPoint("TOPLEFT",banner,"TOPLEFT")
    leather:SetPoint("BOTTOMRIGHT",banner,"BOTTOMRIGHT")
    f.name=Label(banner,"GameFontNormalLarge","TOP",0,-math.floor((banner.top-17)/2),BODY,"CENTER")
    f.hero=Inset(banner,50,16,banner.top)
    f.rule=Label(banner,"GameFontHighlight","TOPLEFT",0,0,BODY)
    f.rule:SetTextColor(1,.93,.79)
    f.carried=Label(banner,"GameFontHighlight","TOPRIGHT",-16,0,166,"RIGHT")
end

local function LayoutBanner(f,rule)
    local banner=f.banner
    local width=f.sheet:GetWidth()
    f.name:SetWidth(width-2*carving)
    -- Keep the existing icon and status gutters inside the leather.
    local pad=columnInset+textInset
    local textX=pad+f.hero:GetWidth()+14
    local room=math.min(width-2*columnInset,BODY)-2*textInset-f.hero:GetWidth()-14
    local stack=room<400
    f.rule:SetWidth(stack and room or room-16-f.carried:GetWidth())
    local desc=Wrap(f.rule,rule)
    local status=math.ceil(f.carried:GetStringHeight())
    local content=stack and desc+6+status or desc
    local row=math.max(f.hero:GetHeight(),content,status)
    local y=banner.top+12
    Move(f.hero,pad,y+math.floor((row-f.hero:GetHeight())/2))
    local textY=y+math.floor((row-content)/2)
    Move(f.rule,textX,textY)
    f.carried:ClearAllPoints()
    f.carried:SetPoint("TOPRIGHT",banner,"TOPLEFT",textX+room,-(stack and textY+desc+6 or y+math.floor((row-status)/2)))
    banner:SetHeight(y+row+12)
    return banner:GetHeight()+15
end

local function Detail(f,reset)
    local s,e=f.states[f.selected],f.entries[f.selected]
    f.quest,f.route=nil,nil
    f.heading:SetText(e.name)
    f.kind:SetText(e.kind..(e.Alliance and f.faction and ("  •  "..f.faction) or ""))
    f.hero.icon:SetTexture(Icon(f,e.item,e.icon))
    f.hero.item,f.hero.tip=e.item,e.key
    f.name:SetText(e.key)
    local item=s.key
    local held=item and item.held
    f.carried:SetText(not item and "No key needed" or held and "Carried" or item.bank and "In character bank"
        or item.count==nil and "Inventory unknown" or "Not carried")
    if not item or held then f.carried:SetTextColor(.70,.93,.55)
    else f.carried:SetTextColor(1,.82,.45) end
    local y=LayoutBanner(f,e.rule)
    local title,objective=NextStep(f,e,s)
    local q=f.quest
    local caption
    if q then caption=q.state=="ready" and "Ready for turn-in" or q.state=="active" and "Current objective" or "Next quest"
    elseif not item then caption="Raid progression"
    elseif item.bank or held or s.finished or s.waitFaction then caption="Access"
    else caption=e.source and "Where to find it" or "Next step" end
    Move(f.caption,20,y)
    f.caption:SetText(caption)
    Move(f.nextTitle,20,y+20)
    y=y+26+Wrap(f.nextTitle,title)
    Move(f.objective,20,y)
    y=y+Wrap(f.objective,objective)+17
    f.rep:SetShown(e.gate or false)
    f.materials:SetShown(false)
    local n=0
    if e.gate then
        local watchers=Watchers(f)
        Move(f.rep,20,y)
        local rating=watchers.name or "Unknown"
        f.rep:SetText("The Watchers  •  "..rating.."     /     Honored required to buy Intricate Filigree")
        f.rep:SetTextColor(unpack(watchers.rank and watchers.rank>=6 and forest or ink))
        y=y+27
        if not (held or item.bank or s.finished) then
            local initial=s.steps[1]
            local forging=initial.state=="done" or initial.state=="active" or initial.state=="ready"
                or Inventory(f,277154).held or s.steps[2].state=="active" or s.steps[2].state=="ready"
            f.materials:SetText(forging and "Forging materials  •  In your bags" or "Corrupted shards  •  In your bags")
            Move(f.materials,20,y)
            f.materials:Show()
            y=y+23
            for _,part in ipairs(forging and supplies or shards) do
                n=n+1
                MaterialRow(f,part,n,y)
                y=y+34
            end
            y=y+12
        end
    end
    local total=#s.steps
    f.fold:SetShown(total>0)
    if total>0 then
        local collapsed=f.collapsed[e.item]
        Move(f.fold,12,y)
        f.fold.sign:SetText(collapsed and "+" or "-")
        f.fold.count:SetText(s.unknown>0 and ("%d confirmed  •  %d unknown"):format(s.done,s.unknown)
            or ("%d / %d turned in"):format(s.done,total))
        f.fold.track:SetShown(s.unknown==0)
        f.fold.track:SetProgress(s.done/total,nil,0,s.done==total and green or gold)
        y=y+45
        if not collapsed then
            for i=1,total do
                n=n+1
                StepRow(f,s,e,i,n,y)
                y=y+34
            end
        end
    end
    for i=n+1,#f.lines do f.lines[i]:Hide() end
    f.sheet:SetHeight(y+16)
    local maxScroll=math.max(0,y+16-f.scroll:GetHeight())
    local offset=reset and 0 or math.min(f.scroll:GetVerticalScroll() or 0,maxScroll)
    f.scroll:SetVerticalScroll(offset)
    f.open:SetShown(q~=nil)
    f.nav:SetShown(f.route~=nil)
    f.open:ClearAllPoints()
    f.open:SetPoint("BOTTOMRIGHT",f.route and -174 or -19,15)
    if f.route then f.nav:SetText(f.route.track and "Track in BazGPS" or "Set waypoint") end
    local foot="Key status  •  This character only"
    if item and item.bank then foot="This character  •  A banked item cannot open a door."
    elseif not item then foot="Entry  •  No personal quest requirement"
    elseif f.route and f.route.spot then
        local spot=f.route.spot
        foot=("%s  •  %.1f, %.1f"):format(spot.name or q.name,spot.x*100,spot.y*100)
    elseif total>0 then foot="Select a step to open its quest details." end
    f.foot:SetText(foot)
end

local function BuildDetail(f)
    local right=f.right
    f.heading=Label(right,"GameFontNormalLarge","TOP",0,-9,BODY,"CENTER")
    f.kind=Label(right,"GameFontHighlightSmall","TOP",0,-31,BODY,"CENTER")
    f.kind:SetTextColor(.85,.78,.65)
    -- The scroll viewport clips its child. Take it all the way to the
    -- header and panel edges, keeping just the journal text column inset.
    local scroll,sheet,bar=Scroll(right,BODY,60,55,8)
    f.scroll,f.sheet=scroll,sheet
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT",right.headerArt,"BOTTOMLEFT")
    scroll:SetPoint("BOTTOMRIGHT",right,"BOTTOMRIGHT",0,55)
    local function FitSheet(_,width)
        if width>0 then sheet:SetWidth(width) end
    end
    FitSheet(scroll,scroll:GetWidth())
    scroll:HookScript("OnSizeChanged",FitSheet)
    bar:ClearAllPoints()
    bar:SetPoint("TOPRIGHT",scroll,"TOPRIGHT",-2,-6)
    bar:SetPoint("BOTTOMRIGHT",scroll,"BOTTOMRIGHT",-2,0)
    bar:SetFrameLevel(scroll:GetFrameLevel()+4)
    local body=CreateFrame("Frame",nil,sheet)
    f.body=body
    body:SetWidth(BODY)
    body:SetPoint("TOPLEFT",sheet,"TOPLEFT",columnInset,0)
    body:SetPoint("BOTTOMLEFT",sheet,"BOTTOMLEFT",columnInset,0)
    local paper=right:CreateTexture(nil,"BORDER")
    paper:SetAtlas("QuestDetailsBackgrounds")
    paper:SetPoint("TOPLEFT",right.headerArt,"BOTTOMLEFT")
    paper:SetPoint("BOTTOMRIGHT",scroll,"BOTTOMRIGHT",0,-6)
    f.paper=paper
    BuildBanner(f)
    f.caption=Text(body,"GameFontHighlightSmall",20,106,BODY-40,"LEFT",muted)
    f.nextTitle=Text(body,"GameFontNormalLarge",20,126,BODY-40)
    f.objective=Text(body,"GameFontHighlight",20,152,BODY-40)
    f.rep=Text(body,"GameFontHighlight",20,190,BODY-40)
    f.materials=Text(body,"GameFontNormal",20,217,BODY-40)
    local fold=CreateFrame("Button",nil,body)
    f.fold=fold
    fold:SetSize(BODY-24,40)
    fold.bar=private.CharacterTitle(fold,BODY-24,0,0)
    fold.sign=Label(fold,"GameFontNormalLarge","LEFT",12,1,24,"CENTER")
    Label(fold,"GameFontHighlight","LEFT",40,1,170):SetText("Quest chain")
    fold.count=Label(fold,"GameFontHighlightSmall","RIGHT",-18,1,213,"RIGHT")
    fold.track=private.BazSkin.CreateProgressBar(fold,238,{thin=true})
    fold.track:SetPoint("CENTER",0,0)
    fold:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    fold:SetScript("OnClick",function()
        local id=f.entries[f.selected].item
        f.collapsed[id]=not f.collapsed[id]
        Detail(f,false)
    end)

    f.foot=Label(right,"GameFontHighlightSmall","BOTTOMLEFT",22,21,BODY-320)
    f.foot:SetTextColor(.85,.78,.65)
    f.open=Panels.Button(right,"Open quest",130,"BOTTOMRIGHT",-174,15,function()
        if f.quest then QuestLink(f.page,f.quest) end
    end)
    f.nav=Panels.Button(right,"Set waypoint",144,"BOTTOMRIGHT",-19,15,function()
        local old=f.route
        if not old or not f:IsVisible() then return end
        -- Revalidate the character and destination at click time. If the
        -- objective moved, show its replacement and require a fresh click.
        f.quests,f.items={},{}
        f:Refresh()
        local r=f.route
        if not r or old.q.id~=r.q.id or old.q.state~=r.q.state or old.track~=r.track then return end
        if r.track then
            if CanTrack() and not pcall(BazGPS.TrackQuest,BazGPS,r.q.id) then host:Print("Could not track this quest.") end
        elseif r.spot.uiMap==old.spot.uiMap and r.spot.x==old.spot.x and r.spot.y==old.spot.y then
            if Ask(journal.Navigate,journal,r.q,r.spot) then host:Print("Waypoint set for "..r.q.name..".")
            else host:Print("No waypoint is available for this location.") end
        end
    end)
end

local signals={
    QUEST_LOG_UPDATE="quests",QUEST_ACCEPTED="quests",QUEST_REMOVED="quests",
    QUEST_TURNED_IN="quests",QUEST_WATCH_UPDATE="quests",QUEST_DATA_LOAD_RESULT="quests",
    BAG_UPDATE_DELAYED="items",PLAYER_EQUIPMENT_CHANGED="items",PLAYERBANKSLOTS_CHANGED="items",
    BANKFRAME_OPENED="items",BANKFRAME_CLOSED="items",ITEM_DATA_LOAD_RESULT="items",
    UPDATE_FACTION="watchers",PLAYER_ENTERING_WORLD="all",
}

local function Build(page)
    local f=CreateFrame("Frame",nil,page)
    f:SetAllPoints(page)
    f.page,f.entries,f.selected=page,Catalogue(),1
    f.icons,f.lines,f.collapsed,f.rows,f.states={},{},{},{},{}
    local left,right=Panel(f,nil,true),Panel(f,nil,true)
    f.left,f.right=left,right
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(LEFT)
    right:SetPoint("TOPLEFT",left,"TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    left:Show()
    right:Show()
    f.divider=Panels.Divider(f,left,"RIGHT")
    Label(left,"GameFontNormalLarge","TOP",0,-17,LEFT-40,"CENTER"):SetText("Attunements")
    function f:Refresh(reset)
        local dirty=self.dirty
        if dirty then
            if dirty.quests or dirty.all then self.quests={} end
            if dirty.items or dirty.all then self.items={} end
            if dirty.watchers or dirty.all then self.watchers=nil end
            self.dirty=nil
        end
        local faction=Ask(UnitFactionGroup,"player")
        if faction~="Alliance" and faction~="Horde" then faction=nil end
        if self.faction~=faction then
            self.faction,self.quests,self.items,self.watchers=faction,{},{},nil
        end
        for i,e in ipairs(self.entries) do self.states[i]=Inspect(self,e) end
        PaintIndex(self)
        Detail(self,reset)
    end
    function f:Select(index)
        if index==self.selected then return end
        self.selected=index
        PaintIndex(self)
        Detail(self,true)
    end
    Index(f)
    BuildDetail(f)
    f:SetScript("OnEvent",function(self,event,id)
        if not self.listening or not self:IsVisible() then return end
        local what=signals[event]
        if event=="ITEM_DATA_LOAD_RESULT" and (not self.items[Safe(id)] or self.icons[Safe(id)]) then return end
        if event=="QUEST_DATA_LOAD_RESULT" and not self.quests[Safe(id)] then return end
        self.dirty=self.dirty or {}
        self.dirty[what]=true
        if self.queued then return end
        local token={}
        self.queued=token
        C_Timer.After(event=="QUEST_TURNED_IN" and .55 or .15,function()
            if self.queued~=token then return end
            self.queued=nil
            if self.listening and self:IsVisible() then self:Refresh() end
        end)
    end)
    return f
end
function Attunements.Show(page)
    local f=page.attunements
    if not f then f=Build(page); page.attunements=f end
    if not f.listening then
        page.search:ClearFocus()
        JournalVisible(page,false)
        f:Show()
        f.listening=true
        f.quests,f.items,f.watchers={},{},nil
        for event in pairs(signals) do f:RegisterEvent(event) end
        f:Refresh()
    end
    if page.syncAttunementEye then page.syncAttunementEye() end
end
function Attunements.Hide(page,leaving)
    local f=page.attunements
    if f and f.listening then
        f.listening,f.queued,f.dirty=nil,nil,nil
        for event in pairs(signals) do f:UnregisterEvent(event) end
        f:Hide()
    end
    if not leaving and f then JournalVisible(page,true) end
    if page.syncAttunementEye then page.syncAttunementEye(nil,true) end
end
Attunements.Bind=Eye
end

function host.BuildQuestsPage(page)
    private.Panels.Fit(page)
    page.view="active"
    local left=Column(page,nil,304,258)
    local mid=Column(page,left,404,358)
    local right=Column(page,mid,nil,461)
    page.zones,page.list,page.detail=left,mid,right
    left.title=Label(left,"GameFontNormalLarge","TOP",0,-17,270,"CENTER")
    BuildPaper(right)
    right.title=Label(right,"GameFontNormal","TOP",0,-19,446,"CENTER")
    local search = private.Panels.Search(mid,363,"TOP",0)
    page.search=search
    page.track=Action(page,"Track",128,function(id)
        if C_QuestLog.GetQuestWatchType(id)~=nil then C_QuestLog.RemoveQuestWatch(id)
        else C_QuestLog.AddQuestWatch(id) end
        Render(page,false)
    end)
    page.share=Action(page,"Share",0,function(id)
        if IsInGroup() and C_QuestLog.IsPushableQuest(id) then QuestMapQuestOptions_ShareQuest(id) end
    end)
    page.abandon=Action(page,"Abandon",-128,function(id)
        if C_QuestLog.CanAbandonQuest(id) then QuestMapQuestOptions_AbandonQuest(id) end
    end)
    page.actions={page.track,page.share,page.abandon}
    page:SetSideTabs(views,function(self,id)
        self.view=id
        self.pendingQuest=nil
        if id=="attunements" then
            self:SetSideTabSelected(id)
            Attunements.Show(self)
            return
        end
        Attunements.Hide(self)
        Render(self,true)
    end)
    Attunements.Bind(page)
    function page:FocusQuest(id)
        Attunements.Hide(self)
        self.view=id and C_QuestLog.GetLogIndexForQuestID(id) and "active" or "all"
        self.search:SetText("")
        self.search:ClearFocus()
        self.pendingQuest=not journal.ready and id or nil
        Render(self,true,id)
    end
    function page:Refresh()
        if self.view=="attunements" then Attunements.Show(self); return end
        if journal.ready then
            Render(self,false)
            return
        end
        Render(self,false)
        if journal.building then return end
        local started=journal:Build(function(done,total)
            left.footer:SetText(("Indexing quests  •  %d / %d"):format(done,total))
        end,function()
            local id=self.pendingQuest or self.selected
            self.pendingQuest=nil
            Render(self,true,id)
        end)
        if not started then left.footer:SetText("QuestieDB unavailable") end
    end
    function journal:OnChanged()
        if not page:IsVisible() then return end
        if page.view=="attunements" then
            local f=page.attunements
            if f and f.listening then f.quests={}; f:Refresh() end
        else Render(page,false) end
    end
    search:HookScript("OnTextChanged",function() Render(page,true) end)
    page:SetScript("OnShow",page.Refresh)
    page:SetScript("OnHide",function()
        search:ClearFocus()
        if page.view=="attunements" then Attunements.Hide(page,true) end
    end)
    page:RegisterEvent("QUEST_LOG_UPDATE")
    page:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
    page:RegisterEvent("SUPER_TRACKING_CHANGED")
    page:RegisterEvent("GROUP_ROSTER_UPDATE")
    page:SetScript("OnEvent",function(self)
        if self.view=="attunements" or self.queued or not self:IsVisible() then return end
        self.queued=true
        C_Timer.After(.15,function()
            self.queued=nil
            if self:IsVisible() then Render(self,false) end
        end)
    end)
end

function host:OpenQuestJournal(id,toggle)
    local window=self.Window
    if toggle and window.activeTab=="quests" and window.frame:IsShown() then
        window:Hide()
        return true
    end
    if not self:OpenTab("quests") then return false end
    if window.pages.quests then window.pages.quests:FocusQuest(id) end
    return true
end
