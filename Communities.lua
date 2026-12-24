-- SPDX-License-Identifier: MIT
local _, private=...
local host,ui=BazUI,private.Panels
local function Safe(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end
local function Available()
    return not (C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown())
        and not (C_SocialRestrictions and C_SocialRestrictions.IsChatDisabled and C_SocialRestrictions.IsChatDisabled())
        and C_Club and C_Club.IsEnabled and C_Club.IsEnabled()
        and (not BNConnected or BNConnected()) and C_Club.GetSubscribedClubs
end
local function Array(v) return Safe(v) or {} end
local function Before(a,b)
    return a.epoch<b.epoch or (a.epoch==b.epoch and a.position<b.position)
end
local function AvailableStream(c,s)
    return Available() and c and s and C_Club.IsSubscribedToStream and C_Club.IsSubscribedToStream(c,s)
        and not (C_Club.IsAccountMuted and C_Club.IsAccountMuted(c))
end
local function Pane(area,previous,width)
    local pane=ui.Panel(area,nil,true)
    if previous then
        pane:SetPoint("TOPLEFT",previous,"TOPRIGHT")
    else
        pane:SetPoint("TOPLEFT")
    end
    if width then
        pane:SetPoint("BOTTOMLEFT",previous or area,previous and "BOTTOMRIGHT" or "BOTTOMLEFT")
        pane:SetWidth(width)
        ui.Divider(area,pane,"RIGHT")
    else
        pane:SetPoint("BOTTOMRIGHT")
    end
    pane:Show()
    return pane
end

local function Presence(value)
    local p=Enum.ClubMemberPresence or {}
    if not value or value==p.Unknown then return "Unknown",false end
    if value==p.Offline then return "Offline",false end
    if value==p.Away then return "Away",true end
    if value==p.Busy then return "Busy",true end
    if value==p.OnlineMobile then return "Mobile",true end
    return "Online",true
end

-- Use a fixed pool so a large guild only creates enough rows for one screen.
local function Directory(parent)
    local width,height,visible=250,44,11
    local scroll,body,bar=ui.Scroll(parent,width,98,48)
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT",13,-98)
    scroll:SetHeight(height*visible)
    scroll:SetPanExtent(height)
    local list={scroll=scroll,rows={},items={}}
    function bar:GetIntervalRange() return math.max(0,#list.items-visible) end
    bar:SetInterpolateScroll(false)
    bar:EnableSnapToInterval()
    for i=1,visible do
        local row=CreateFrame("Frame",nil,body)
        row:SetSize(width,height-1)
        row.bg=row:CreateTexture(nil,"BACKGROUND")
        row.bg:SetAllPoints()
        row.name=ui.Label(row,"GameFontHighlight","TOPLEFT",10,-5,width-20)
        row.detail=ui.Label(row,"GameFontHighlightSmall","TOPLEFT",10,-24,width-20)
        list.rows[i]=row
    end
    local function Paint()
        local offset=math.floor((scroll:GetVerticalScroll() or 0)/height+.5)
        offset=math.max(0,math.min(offset,#list.items-visible))
        for i,row in ipairs(list.rows) do
            local index=i+offset
            local item=list.items[index]
            row.item=item
            row:SetShown(item~=nil)
            if item then
                row:SetPoint("TOPLEFT",0,-(index-1)*height)
                ui.PaintRow(row.bg,index)
                row.name:SetText(item.title)
                local color=item.color
                if not item.online then row.name:SetTextColor(.65,.62,.57)
                elseif color then row.name:SetTextColor(color.r,color.g,color.b)
                else row.name:SetTextColor(1,1,1) end
                row.detail:SetText(item.sub)
            end
        end
    end
    function list:Set(items,reset)
        self.items=items
        body:SetHeight(math.max(1,#items*height))
        if reset then scroll:SetVerticalScroll(0) end
        Paint()
    end
    scroll:HookScript("OnVerticalScroll",Paint)
    return list
end

-- Forever's blue navigation sheet, in source pixels. Keep our own buttons
-- so the protected Blizzard club list never has to be moved or selected.
local function Blue(tex,x,y,w,h)
    tex:SetTexture("Interface\\Common\\bluemenu-main")
    tex:SetTexCoord(x/256,(x+w)/256,y/1024,(y+h)/1024)
end

local function CanJoin()
    local types=Enum.ClubType
    return Available() and types and C_Club.ShouldAllowClubType and AddCommunitiesFlow_Toggle
        and (C_Club.ShouldAllowClubType(types.Character) or C_Club.ShouldAllowClubType(types.BattleNet))
end

-- The Add/Create dialogs are forbidden native frames. Never move, hook or
-- reparent them. Lower only our own window for the entire native flow,
-- including avatar selection, then restore its previous layer.
local joinFlow
local function Join()
    if not CanJoin() or InCombatLockdown() then return end
    local window=host.Window and host.Window.frame
    if window and AddCommunitiesFlow_IsShown and not joinFlow then
        local flow={window=window,strata=window:GetFrameStrata()}
        joinFlow=flow
        -- Keep the MEDIUM HUD behind us and the native DIALOG above us.
        window:SetFrameStrata("HIGH")
        local function Check()
            if joinFlow~=flow then return end
            local ok,shown=pcall(AddCommunitiesFlow_IsShown)
            if ok and shown then
                C_Timer.After(.1,Check)
            else
                joinFlow=nil
                window:SetFrameStrata(flow.strata)
            end
        end
        C_Timer.After(.1,Check)
    end
    AddCommunitiesFlow_Toggle()
end

local function ClubRow(parent,index)
    local row=CreateFrame("Button",nil,parent)
    row:SetSize(171,68)
    row:SetPoint("TOPLEFT",0,-7-(index-1)*68)
    local function Plate(layer,level)
        local t=row:CreateTexture(nil,layer,nil,level)
        t:SetPoint("LEFT")
        t:SetPoint("RIGHT")
        t:SetHeight(80)
        return t
    end
    local normal=Plate("BACKGROUND",0)
    local selected=Plate("BACKGROUND",1)
    row.selected=selected
    local hover=Plate("HIGHLIGHT",0)
    Blue(hover,1,770,224,80)
    hover:SetBlendMode("ADD")
    hover:SetAlpha(.8)
    local function Art(layer,w,h,atlas)
        local t=row:CreateTexture(nil,layer)
        t:SetSize(w,h)
        t:SetPoint("CENTER",row,"LEFT",32,0)
        if atlas then t:SetAtlas(atlas) end
        return t
    end
    local banner=Art("BORDER",52,51,"communities-guildbanner-background")
    local emblem=Art("ARTWORK",36,42)
    emblem:ClearAllPoints()
    emblem:SetPoint("CENTER",row,"LEFT",32,5)
    local edge=Art("OVERLAY",52,51,"communities-guildbanner-border")
    local icon=Art("ARTWORK",38,38)
    local ring=Art("OVERLAY",48,48)
    local title=ui.Label(row,"GameFontNormal","LEFT",62,0,101)
    title:SetWordWrap(true)
    title:SetMaxLines(3)
    row:SetScript("OnClick",function(self) self.item.click(self.item) end)
    row:SetScript("OnEnter",function(self)
        if not self.item.sub or self.item.sub=="" then return end
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(self.item.title)
        GameTooltip:AddLine(self.item.sub,1,1,1)
        GameTooltip:Show()
    end)
    row:SetScript("OnLeave",function() GameTooltip:Hide() end)
    function row:Paint(item)
        self.item=item
        if item.guild then
            normal:SetAtlas("communities-nav-button-green-normal")
            selected:SetAtlas("communities-nav-button-green-pressed")
        else
            Blue(normal,1,770,224,80)
            Blue(selected,1,606,224,80)
        end
        selected:SetShown(not not item.selected)
        title:SetText(item.title)
        if item.guild or item.join then title:SetTextColor(.25,1,.25)
        else title:SetTextColor(1,.82,0) end
        local data=item.guild and SetLargeGuildTabardTextures and C_GuildInfo.GetGuildTabardInfo("player")
        banner:SetShown(not not data)
        emblem:SetShown(not not data)
        edge:SetShown(not not data)
        icon:SetShown(not data)
        ring:Hide()
        if data then
            SetLargeGuildTabardTextures("player",emblem,banner,edge,data)
        elseif item.join then
            icon:SetSize(30,30)
            icon:SetAtlas("communities-icon-addgroupplus")
        else
            icon:SetSize(38,38)
            icon:SetTexture("Interface\\Icons\\INV_Misc_TabardPVP_01")
            -- SetAvatarTexture is protected. Keep the generic tabard and
            -- community ring without triggering a blocked action on refresh.
            if item.avatar and item.kind then
                ring:SetAtlas(item.kind==Enum.ClubType.BattleNet and "communities-ring-blue" or "communities-ring-gold")
                ring:Show()
            end
        end
        local enabled=not item.join or not InCombatLockdown()
        self:SetEnabled(enabled)
        self:SetAlpha(enabled and 1 or .5)
        self:Show()
    end
    return row
end

local function ClubList(left)
    -- The blue sheet fills the pane independently of the scrollbar. The
    -- outer window already supplies the corners and vertical rails.
    local bg=left:CreateTexture(nil,"BORDER")
    bg:SetPoint("TOPLEFT",left.headerArt,"BOTTOMLEFT")
    bg:SetPoint("BOTTOMRIGHT",left,"BOTTOMRIGHT")
    Blue(bg,1,190,210,414)
    local ornament=left:CreateTexture(nil,"ARTWORK")
    ornament:SetSize(155,55)
    ornament:SetPoint("BOTTOM",0,5)
    Blue(ornament,67,67,185,55)

    local scroll,body,bar=ui.Scroll(left,171,57,6)
    local function Align()
        local x=bar:IsShown() and -9 or 0
        scroll:ClearAllPoints()
        scroll:SetPoint("TOP",left.headerArt,"BOTTOM",x,-3)
        scroll:SetPoint("BOTTOM",left,"BOTTOM",x,6)
    end
    bar:HookScript("OnShow",Align)
    bar:HookScript("OnHide",Align)
    Align()
    scroll:SetPanExtent(68)
    local list={rows={},scroll=scroll,bar=bar,background=bg}
    function list:Set(items)
        for i,item in ipairs(items) do
            local row=self.rows[i] or ClubRow(body,i)
            self.rows[i]=row
            row:Paint(item)
        end
        for i=#items+1,#self.rows do self.rows[i]:Hide() end
        body:SetHeight(14+#items*68)
    end
    return list
end

function private.BuildCommunities(page,chatGuild)
    local area=CreateFrame("Frame",nil,page)
    area:SetAllPoints(page)
    area:Hide()
    local left=Pane(area,nil,195)
    local chat=Pane(area,left,725)
    local directory=Pane(area,chat)
    ui.Label(left,"GameFontNormalLarge","TOPLEFT",20,-17,150):SetText("Chat")
    local clubs=ClubList(left)
    local noClubs=ui.Label(left,"GameFontHighlight","CENTER",0,-27,162,"CENTER")
    noClubs:SetWordWrap(true)
    local title=ui.Label(chat,"GameFontNormalLarge","TOPLEFT",20,-17,260)
    local channels=CreateFrame("DropdownButton",nil,chat,"WowStyle1DropdownTemplate")
    channels:SetSize(192,24)
    channels:SetPoint("TOPLEFT",288,-15)
    local reload=ui.Button(chat,"Refresh",100,"TOPRIGHT",-18,-15,function() area:Load(true) end)
    ui.Label(directory,"GameFontNormalLarge","TOPLEFT",18,-17,120):SetText("Members")
    local onlineOnly=false
    local search=ui.Search(directory,250,"TOPLEFT",15,-62)
    local memberList=Directory(directory)
    local noMembers=ui.Label(directory,"GameFontHighlight","CENTER",0,-27,266,"CENTER")
    local count=ui.Label(directory,"GameFontHighlightSmall","BOTTOM",0,34,266,"CENTER")
    area.inviteDialog=private.MemberInvite(area)
    local function CanInvite(id)
        if not area:IsVisible() or not Available() or InCombatLockdown() or not id or id~=area.club then return false end
        local info=C_Club.GetClubInfo and Safe(C_Club.GetClubInfo(id))
        if not info then return false end
        local n,cap=Safe(info.memberCount),C_Club.GetClubCapacity and Safe(C_Club.GetClubCapacity())
        if n and cap and n>=cap then return false end
        local guildID=C_Club.GetGuildClubId and Safe(C_Club.GetGuildClubId())
        if guildID==id then return private.CanInviteGuild() end
        local privileges=C_Club.GetClubPrivileges and Safe(C_Club.GetClubPrivileges(id))
        return info.clubType==Enum.ClubType.Character and C_Club.SendCharacterInvitation
            and privileges and Safe(privileges.canSendInvitation)
    end
    area.invite=ui.Button(directory,"Invite Member",140,"BOTTOM",0,5,function()
        local id=area.club
        if not CanInvite(id) then return end
        area.inviteDialog:Open(function(target)
            if not CanInvite(id) then return "Community or invitation permission changed." end
            if C_Club.GetGuildClubId and C_Club.GetGuildClubId()==id then
                C_GuildInfo.Invite(target)
            else
                C_Club.SendCharacterInvitation(id,target)
            end
        end)
    end)
    area.invite:Hide()
    local members,online={},0
    local function FilterMembers(reset)
        local query=(Safe(search:GetText()) or ""):lower()
        local shown={}
        for _,m in ipairs(members) do
            if (not onlineOnly or m.online) and m.title:lower():find(query,1,true) then shown[#shown+1]=m end
        end
        memberList:Set(shown,reset)
        noMembers:SetText(#members==0 and "No members available." or query~="" and "No matching members." or "No members online.")
        noMembers:SetShown(#shown==0)
        count:SetText(query~="" and ("%d of %d shown"):format(#shown,#members)
            or ("%d online  /  %d total"):format(online,#members))
    end
    local filter=CreateFrame("DropdownButton",nil,directory,"WowStyle1DropdownTemplate")
    filter:SetSize(137,24)
    filter:SetPoint("TOPRIGHT",-15,-15)
    filter:SetupMenu(function(_,root)
        for _,opt in ipairs({"All members","Online only"}) do
            local only=opt=="Online only"
            root:CreateRadio(opt,function() return onlineOnly==only end,function()
                onlineOnly=only
                FilterMembers(true)
            end)
        end
    end)
    search:HookScript("OnTextChanged",function() FilterMembers(true) end)
    area.search,area.filter,area.sync=search,filter,reload
    local log=CreateFrame("ScrollingMessageFrame",nil,chat)
    log:SetPoint("TOPLEFT",20,-68)
    log:SetPoint("BOTTOMRIGHT",-35,76)
    log:SetFontObject(host.Theme.FontObject("GameFontHighlight"))
    log:SetJustifyH("LEFT")
    log:SetFading(false)
    log:SetMaxLines(500)
    log:SetIndentedWordWrap(true)
    log:SetHyperlinksEnabled(true)
    log:SetTextCopyable(true)
    log:SetScript("OnHyperlinkClick",function(_,link,text,button) SetItemRef(link,text,button,nil) end)
    local bar=host:CreateScrollBar(chat)
    bar:SetPoint("TOPLEFT",log,"TOPRIGHT",15,0)
    bar:SetPoint("BOTTOMLEFT",log,"BOTTOMRIGHT",15,0)
    ScrollUtil.InitScrollingMessageFrameWithScrollBar(log,bar)
    -- Each pooled FontString holds one message, including all its wrapped lines.
    -- Space the anchors and account for the gap when computing scroll range.
    if log.RefreshLayout and log.MarkLayoutDirty and log.CalculateLineSpacing and type(log.visibleLines)=="table" then
        local gap=3
        local lineHeight=log.CalculateLineSpacing
        function log:CalculateLineSpacing()
            return lineHeight(self)+gap
        end
        hooksecurefunc(log,"RefreshLayout",function(frame)
            for i=2,#frame.visibleLines do
                local line=frame.visibleLines[i]
                local point,relative,anchor,x,y=line:GetPoint(1)
                if relative==frame.visibleLines[i-1] then
                    line:ClearAllPoints()
                    line:SetPoint(point,relative,anchor,x,y+(point=="TOPLEFT" and -gap or gap))
                end
            end
        end)
        log:MarkLayoutDirty()
    end
    -- RefreshDisplay shows the pooled lines again on each scroll. Suppress
    -- the partial message at the top without changing the history or offset.
    if log.RefreshDisplay and type(log.visibleLines)=="table" then
        hooksecurefunc(log,"RefreshDisplay",function(frame)
            local top=frame:GetTop()
            if not top then return end
            for i=#frame.visibleLines,2,-1 do
                local line=frame.visibleLines[i]
                if line:IsShown() then
                    local edge=line:GetTop()
                    if edge and edge<=top+.01 then break end
                    if edge then line:Hide() end
                end
            end
        end)
    end
    bar:Show()
    local latest=ui.Button(chat,"Latest",90,"TOPRIGHT",-126,-15,function() log:ScrollToBottom() end)
    area.latest=latest
    latest:Hide()
    local status=ui.Label(chat,"GameFontHighlightSmall","BOTTOM",0,52,600,"CENTER")
    local empty=ui.Label(chat,"GameFontHighlight","CENTER",0,0,570,"CENTER")
    area.empty,area.status=empty,status
    local function State(text)
        local blank=log:GetNumMessages()==0
        empty:SetText(blank and text or "")
        empty:SetShown(blank)
        bar:SetShown(not blank)
        status:SetText(blank and "" or text)
    end
    local input=CreateFrame("EditBox",nil,chat,"InputBoxTemplate")
    input:SetPoint("BOTTOMLEFT",27,19)
    input:SetPoint("BOTTOMRIGHT",-136,19)
    input:SetHeight(26)
    input:SetFontObject(host.Theme.FontObject("GameFontHighlight"))
    input:SetJustifyH("LEFT")
    input:SetTextInsets(8,8,0,0)
    input:SetAutoFocus(false)
    input:SetMaxBytes(255)
    input:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    area.clubs,area.channels,area.log,area.input,area.memberList=clubs,channels,log,input,memberList
    local records,session={},nil
    local function Stop()
        local old=session
        session=nil
        if old and old.focused and C_Club.UnfocusStream then C_Club.UnfocusStream(old.club,old.stream) end
    end
    local function Current()
        return session and area:IsVisible()
            and session.club==area.club and session.stream==area.stream and AvailableStream(area.club,area.stream)
    end
    local function Render()
        local sorted={}
        for _,r in pairs(records) do sorted[#sorted+1]=r end
        table.sort(sorted,Before)
        while #sorted>500 do
            local r=table.remove(sorted,1)
            records[r.key]=nil
        end
        local offset=log:GetScrollOffset() or 0
        if offset>0 then
            local _,_,_,_,anchor=log:GetMessageInfo(math.max(1,log:GetNumMessages()-offset))
            if anchor then
                for i,r in ipairs(sorted) do
                    if r.key==anchor.key then offset=#sorted-i; break end
                end
            end
        end
        area.painting=true
        log:Clear()
        local red,green,blue=.85,.95,1
        if area.guildChat then red,green,blue=.56,.95,.61 end
        for _,r in ipairs(sorted) do
            local stamp=date("%m/%d %H:%M",math.floor(r.epoch/1000000))
            log:AddMessage("|cffaaa090"..stamp.."|r  |cffffd480"..r.author.."|r  "..r.text,red,green,blue,r)
        end
        log:SetScrollOffset(offset)
        area.painting=nil
        latest:SetShown(offset>0)
        if session and #sorted>=500 then session.done=true end
        State(#sorted==0 and "No messages in this channel yet." or "")
    end
    local function Add(m)
        if not m then return end
        local id=Safe(m.messageId)
        if not id then return end
        local epoch,pos=Safe(id.epoch),Safe(id.position)
        if not epoch or not pos then return end
        local key=private.GuildHistory.MessageKey(epoch,pos)
        local author=Safe(m.author)
        local text=Safe(m.content)
        if Safe(m.destroyed) then text="[Message deleted]" end
        if not text then return end
        local name=author and Safe(author.name) or "Unknown"
        local old=records[key]
        if old and old.author==name and old.text==text then return end
        records[key]={key=key,epoch=epoch,position=pos,author=name,text=text}
        return true
    end
    local function Newest(s)
        local ranges=Array(C_Club.GetMessageRanges(s.club,s.stream))
        local r=ranges[#ranges]
        if r and r.newestMessageId and r.oldestMessageId and not Before(r.newestMessageId,r.oldestMessageId) then
            return r.newestMessageId
        end
    end
    -- The local history belongs exclusively to the player's public guild
    -- stream. Never show it for another club or an officer channel.
    local function ShowSavedGuild(s)
        if not (Enum.ClubStreamType and Enum.ClubStreamType.Guild and CommunitiesUtil
            and CommunitiesUtil.FindGuildStreamByType and C_Club.GetGuildClubId
            and C_Club.GetGuildClubId()==s.club) then return end
        local club,stream=CommunitiesUtil.FindGuildStreamByType(Enum.ClubStreamType.Guild)
        if club~=s.club or stream~=s.stream then return end
        local key=chatGuild()
        if not key or not BazUIGuildHistory or BazUIGuildHistory.guild~=key then return end
        local cache=private.GuildHistory
        local history=cache.Get(key)
        for i=math.max(1,#history.lines-499),#history.lines do
            local line=cache.LineAt(history,i)
            if line and line.text then
                log:AddMessage("|cffaaa090"..(line.stamp or "").."|r  |cffffd480"..(line.author or "Unknown").."|r  "..line.text,.56,.95,.61)
            end
        end
    end
    local function Receive()
        if not Current() then return end
        session.waiting=nil
        local newest=session.cursor or Newest(session)
        if newest then
            local messages=Array(C_Club.GetMessagesBefore(session.club,session.stream,newest,100))
            for _,m in ipairs(messages) do Add(m) end
            local first=messages[1] and messages[1].messageId
            if session.cursor and (not first or not Before(first,session.cursor)) then session.done=true end
            if first then session.cursor=first end
        end
        if next(records) then Render()
        elseif log:GetNumMessages()>0 then State("Showing saved guild messages.")
        else State("No messages in this channel yet.") end
    end
    local function Request()
        if not Current() or session.waiting or session.done then return end
        local s,ticket=session,{}
        s.waiting=ticket
        local ready=C_Club.RequestMoreMessagesBefore(s.club,s.stream,s.cursor,100)
        if session~=s or s.waiting~=ticket then return end
        if ready then Receive(); return end
        C_Timer.After(6,function()
            if session~=s or s.waiting~=ticket or not Current() then return end
            if not s.cursor and Newest(s) then Receive(); return end
            s.waiting=nil
            State("History unavailable. Click Refresh to try again.")
        end)
    end
    function area:Load(force)
        if not force and Current() then return end
        local same=Current()
        Stop()
        if not same then
            records={}
            log:Clear()
            latest:Hide()
        end
        if not AvailableStream(self.club,self.stream) then
            State(self.club and "No channels available for this community." or "Select a community to view chat.")
            return
        end
        if not (C_Club.GetMessagesBefore and C_Club.GetMessageRanges and C_Club.RequestMoreMessagesBefore) then
            State("Message history is unavailable.")
            reload:SetEnabled(false)
            return
        end
        session={club=self.club,stream=self.stream}
        if C_Club.FocusStream then session.focused=C_Club.FocusStream(self.club,self.stream) end
        if Newest(session) then Receive() end
        if log:GetNumMessages()==0 then ShowSavedGuild(session) end
        if force or not session.cursor then
            State("Loading messages...")
            Request()
        end
    end
    log:SetOnScrollChangedCallback(function(frame,offset)
        if area.painting then return end
        latest:SetShown(offset>0)
        if offset>0 and frame:GetMaxScrollRange()-offset<20 then Request() end
    end)
    local function CanWrite()
        if not AvailableStream(area.club,area.stream) then return false end
        local types=Enum and Enum.ClubStreamType or {}
        if area.streamType and (area.streamType==types.Guild or area.streamType==types.Discord) then
            return not C_GuildInfo.CanSpeakInGuildChat or C_GuildInfo.CanSpeakInGuildChat()
        elseif area.streamType and area.streamType==types.Officer then
            return C_GuildInfo.CanViewOfficerNote and C_GuildInfo.CanViewOfficerNote()
        end
        return true
    end
    local function Send()
        if not area:IsVisible() or not CanWrite() or not C_Club.SendMessage then return end
        local text=Safe(input:GetText())
        if not text or not text:find("%S") then return end
        C_Club.SendMessage(area.club,area.stream,text)
        log:ScrollToBottom()
        input:SetText("")
    end
    area.send=ui.Button(chat,"Send",102,"BOTTOMRIGHT",-20,19,Send)
    input:SetScript("OnEnterPressed",Send)
    local function UpdateSend()
        local text=Safe(input:GetText())
        area.send:SetEnabled(area.writable and text and text:find("%S")~=nil or false)
    end
    input:HookScript("OnTextChanged",UpdateSend)
    local function SelectClub(item)
        if item.id==area.club then return end
        area:Refresh(item.id)
    end
    local menuStreams={}
    channels:SetupMenu(function(_,root)
        for _,item in ipairs(menuStreams) do
            local id,club=item.id,area.club
            root:CreateRadio(item.title,function() return area.stream==id end,function()
                if area.club~=club or area.stream==id or not AvailableStream(club,id) then return end
                area.stream=id
                input:SetText("")
                input:ClearFocus()
                Stop()
                area:Refresh()
            end)
        end
    end)
    function area:Refresh(requestedClub)
        if not self:IsVisible() then return end
        requestedClub=requestedClub or self.club
        local choices,streams={},{}
        local selected,streamInfo
        local available=Available()
        if available then
            local guildID=C_Club.GetGuildClubId and Safe(C_Club.GetGuildClubId())
            for _,c in ipairs(Array(C_Club.GetSubscribedClubs())) do
                local id,name,count=Safe(c.clubId),Safe(c.name),Safe(c.memberCount)
                if id and name then
                    local sub=count and (count==1 and "1 member" or count.." members") or ""
                    local kind=Safe(c.clubType)
                    local item={id=id,title=name,sub=sub,click=SelectClub,kind=kind,
                        guild=id==guildID or (kind and Enum.ClubType and kind==Enum.ClubType.Guild),
                        avatar=Safe(c.avatarId)}
                    choices[#choices+1]=item
                    if not selected or id==requestedClub then selected=item end
                end
            end
        end
        local id=selected and selected.id
        local changed=id~=self.club
        if changed then
            self.inviteDialog:Hide()
            self.club,self.stream=id,nil
            search:SetText("")
        end
        if selected then
            selected.selected=true
            if C_Club.GetStreams then
                for _,s in ipairs(Array(C_Club.GetStreams(id))) do
                    local sid=Safe(s.streamId)
                    if AvailableStream(id,sid) then
                        local item={id=sid,title=Safe(s.name) or "Channel",
                            streamType=Safe(s.streamType)}
                        streams[#streams+1]=item
                        if not streamInfo or sid==self.stream then streamInfo=item end
                    end
                end
            end
        end
        local sid=streamInfo and streamInfo.id
        if changed or sid~=self.stream then
            input:SetText("")
            input:ClearFocus()
            Stop()
        end
        self.stream=sid
        self.streamType=streamInfo and streamInfo.streamType
        local types=Enum.ClubStreamType or {}
        self.guildChat=selected and selected.guild and not (self.streamType and self.streamType==types.Officer)
        if CanJoin() then
            choices[#choices+1]={join=true,title=COMMUNITIES_JOIN_COMMUNITY or "Join or Create Community",click=Join}
        end
        clubs:Set(choices)
        menuStreams=streams
        channels:SetShown(streamInfo~=nil)
        channels:GenerateMenu()
        noClubs:SetText(available and "No communities joined." or "Communities unavailable.")
        noClubs:SetShown(#choices==0)
        reload:SetEnabled(streamInfo~=nil)
        local canInvite=not not CanInvite(id)
        self.invite:SetShown(canInvite)
        count:ClearAllPoints()
        count:SetPoint("BOTTOM",directory,"BOTTOM",0,canInvite and 37 or 19)
        filter:SetEnabled(selected~=nil)
        search:SetEnabled(selected~=nil)
        input:SetShown(streamInfo~=nil)
        self.send:SetShown(streamInfo~=nil)
        self.writable=not not (CanWrite() and C_Club.SendMessage)
        input:SetEnabled(self.writable)
        if not self.writable then input:ClearFocus() end
        self.send:SetText(self.writable and "Send" or "Read only")
        UpdateSend()
        title:SetText(selected and selected.title or "Community Chat")
        members,online={},0
        if selected and C_Club.GetClubMembers and C_Club.GetMemberInfo then
            for _,memberID in ipairs(Array(C_Club.GetClubMembers(id))) do
                local m=C_Club.GetMemberInfo(id,memberID)
                local name=m and Safe(m.name)
                if name then
                    local state,connected=Presence(Safe(m.presence))
                    if connected then online=online+1 end
                    local rank=Safe(m.guildRank)
                    local sub=(connected and "|cff80ff80" or "|cffaaaaaa")..state.."|r"
                    if rank and rank~="" then sub=sub.."  -  "..rank end
                    local classID=Safe(m.classID)
                    local class=classID and C_CreatureInfo.GetClassInfo(classID)
                    local color=class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class.classFile]
                    members[#members+1]={title=name,sub=sub,online=connected,color=color,sort=name:lower()}
                end
            end
        end
        table.sort(members,function(a,b)
            if a.online~=b.online then return a.online end
            return a.sort<b.sort
        end)
        FilterMembers(changed)
        self:Load(false)
    end
    function area:Stop()
        self.inviteDialog:Hide()
        Stop()
        search:ClearFocus()
        input:ClearFocus()
        input:SetText("")
        records={}
        log:Clear()
    end
    area:SetScript("OnHide",function(self) self:Stop() end)
    for _,event in ipairs({"CLUB_MESSAGE_HISTORY_RECEIVED","CLUB_MESSAGE_ADDED","CLUB_MESSAGE_UPDATED"}) do area:RegisterEvent(event) end
    area:SetScript("OnEvent",function(_,event,club,stream)
        if not Current() or club~=session.club or stream~=session.stream then return end
        if event=="CLUB_MESSAGE_HISTORY_RECEIVED" then
            -- The server may still respond after the retry prompt appears.
            if session.waiting or not session.cursor then Receive() end
        else
            -- Opening a stream can replay many updates in one frame.
            -- Read the final state once. Never repaint a different session.
            local s=session
            if s.pending then return end
            s.pending=true
            C_Timer.After(.05,function()
                s.pending=nil
                if s~=session or not Current() then return end
                local newest=Newest(s)
                if not newest then return end
                local changed=false
                for _,m in ipairs(Array(C_Club.GetMessagesBefore(club,stream,newest,100))) do
                    if Add(m) then changed=true end
                end
                if changed then Render() end
            end)
        end
    end)
    return area
end