-- SPDX-License-Identifier: MIT
local _, private = ...
local host, journal = BazUI, private.BazJournal
local Label, Panel, Scroll = private.Panels.Label, private.Panels.Panel, private.Panels.Scroll
local views = {
    {id="active",title="Active",icon="Interface\\Icons\\INV_Scroll_03"},
    {id="all",title="All Quests",icon="Interface\\Icons\\INV_Misc_Book_07"},
    {id="remaining",title="Uncompleted",icon="Interface\\Icons\\INV_Misc_QuestionMark"},
    {id="done",title="Completed",icon="Interface\\Icons\\INV_Letter_17"},
    {id="daily",title="Repeatable",icon="Interface\\Icons\\INV_Misc_PocketWatch_01"},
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

local function Render(page,reset,reveal)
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
    for i,q in ipairs(quests) do
        local row=Row(mid,i,false)
        Paint(row,i,selected==q)
        local atlas=statuses[q.status][1]
        if C_Texture and C_Texture.GetAtlasInfo and not C_Texture.GetAtlasInfo(atlas) then
            atlas=atlas:lower().."-c60"
        end
        row.icon:SetAtlas(atlas)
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
        Render(self,true)
    end)
    function page:FocusQuest(id)
        self.view=id and C_QuestLog.GetLogIndexForQuestID(id) and "active" or "all"
        self.search:SetText("")
        self.search:ClearFocus()
        self.pendingQuest=not journal.ready and id or nil
        Render(self,true,id)
    end
    function page:Refresh()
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
        if page:IsVisible() then Render(page,false) end
    end
    search:HookScript("OnTextChanged",function() Render(page,true) end)
    page:SetScript("OnShow",page.Refresh)
    page:SetScript("OnHide",function() search:ClearFocus() end)
    page:RegisterEvent("QUEST_LOG_UPDATE")
    page:RegisterEvent("QUEST_WATCH_LIST_CHANGED")
    page:RegisterEvent("GROUP_ROSTER_UPDATE")
    page:SetScript("OnEvent",function(self)
        if self.queued or not self:IsVisible() then return end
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
