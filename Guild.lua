-- SPDX-License-Identifier: MIT
local _, private = ...
local host,ui = BazUI,private.Panels
local Label=ui.Label
local views={
    {id="chat",title="Chat",icon="Interface\\Icons\\UI_Chat"},
    {id="roster",title="Roster",icon="Interface\\Icons\\achievement_guildperk_everybodysfriend"},
    {id="info",title="Guild Information",icon="Interface\\Icons\\inv_misc_scrollunrolled01"},
    {id="log",title="Guild Log",icon="Interface\\Icons\\INV_Misc_Book_09"},
    {id="management",title="Guild Management",icon="Interface\\Icons\\INV_Misc_TabardPVP_01"},
}
local columns={
    {"name","Member",10,174},{"level","Level",190,63},{"class","Class",258,114},
    {"rank","Rank",377,136},{"zone","Location",518,192},
}
local function Restricted()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end
local function Safe(value)
    if not (issecretvalue and issecretvalue(value)) then return value end
end

-- Keep roster filters local. Never toggle Blizzard's show-offline preference.
local function Members()
    local members={}
    local function Add(name,level,class,file,rank,order,online,zone,note,away,guid,isSelf)
        name=Safe(name)
        if not name or name=="" then return end
        local m={name=name,level=Safe(level) or 0,class=Safe(class) or "",file=Safe(file),
            rank=Safe(rank) or "",order=Safe(order) or 999,online=Safe(online) or false,
            zone=Safe(zone) or "",note=Safe(note) or "",guid=Safe(guid),isSelf=Safe(isSelf)}
        m.status=m.online and (away or "Online") or "Offline"
        if not m.online then m.zone="" end
        m.search=table.concat({name,m.class,m.rank,m.zone}," "):lower()
        members[#members+1]=m
    end
    if C_Club and C_Club.IsEnabled() and (not BNConnected or BNConnected()) then
        local guild=C_Club.GetGuildClubId()
        local presence=Enum.ClubMemberPresence
        if guild then
            for _,id in ipairs(C_Club.GetClubMembers(guild) or {}) do
                local m=C_Club.GetMemberInfo(guild,id)
                if m then
                    local class=Safe(m.classID) and C_CreatureInfo.GetClassInfo(m.classID)
                    local p=Safe(m.presence)
                    local online=p and p~=presence.Offline and p~=presence.Unknown
                    local status=p==presence.Away and "Away" or p==presence.Busy and "Busy"
                        or p==presence.OnlineMobile and "Mobile"
                    Add(m.name,m.level,class and class.className,class and class.classFile,
                        m.guildRank,m.guildRankOrder,online,m.zone,m.memberNote,status,m.guid,m.isSelf)
                end
            end
        end
    end
    if #members==0 and GetGuildRosterInfo and GetNumGuildMembers then
        for i=1,GetNumGuildMembers() do
            local name,rank,order,level,class,zone,note,_,online,_,file=GetGuildRosterInfo(i)
            Add(name,level,class,file,rank,order,online,zone,note)
        end
    end
    return members
end

local Button=ui.Button

-- Permissions are re-read at confirmation; never send for a stale club.
function private.CanInviteGuild()
    if Restricted() or InCombatLockdown() or not IsInGuild() or not CanGuildInvite
        or not CanGuildInvite() or not C_GuildInfo or not C_GuildInfo.Invite then return false end
    if C_SocialRestrictions and C_SocialRestrictions.IsChatDisabled and C_SocialRestrictions.IsChatDisabled() then return false end
    local id=C_Club and C_Club.GetGuildClubId and Safe(C_Club.GetGuildClubId())
    local info=id and C_Club.GetClubInfo and Safe(C_Club.GetClubInfo(id))
    local count=info and Safe(info.memberCount)
    local capacity=C_Club and C_Club.GetClubCapacity and Safe(C_Club.GetClubCapacity())
    return not (count and capacity and count>=capacity)
end

function private.MemberInvite(parent)
    local dialog=host:CreateWindow({parent=parent,title="Invite Member",width=340,height=158,
        style="game",strata="FULLSCREEN_DIALOG",movable=false,escape=false})
    dialog:ClearAllPoints()
    dialog:SetPoint("CENTER",parent,"CENTER")
    local parchment=dialog.content:CreateTexture(nil,"BACKGROUND")
    parchment:SetAtlas("UI-Character-Info-Stat-BG")
    parchment:SetAllPoints(dialog.content)
    local caption=Label(dialog,"GameFontNormal","TOPLEFT",30,-42,280)
    caption:SetText("Character name")
    dialog.caption=caption
    local input=CreateFrame("EditBox",nil,dialog.content,"InputBoxTemplate")
    input:SetSize(280,26)
    input:SetPoint("TOP",dialog,"TOP",0,-63)
    input:SetAutoFocus(false)
    input:SetJustifyH("LEFT")
    input:SetTextInsets(8,8,0,0)
    input:SetMaxLetters(80)
    dialog.input=input
    local status=Label(dialog,"GameFontHighlightSmall","BOTTOM",0,44,280,"CENTER")
    status:SetTextColor(1,.55,.38)
    status:SetWordWrap(true)
    local function Send()
        if not dialog:IsVisible() or not dialog.commit then return end
        local name=Safe(input:GetText())
        name=name and name:match("^%s*(.-)%s*$")
        if not name or name=="" then status:SetText("Enter a character name."); return end
        local why=dialog.commit(name)
        if why then status:SetText(why) else dialog:Hide() end
    end
    dialog.send=Button(dialog.content,"Invite",134,"BOTTOM",0,0,Send)
    dialog.cancel=Button(dialog.content,"Cancel",134,"BOTTOM",0,0,function() dialog:Hide() end)
    dialog.send:ClearAllPoints()
    dialog.cancel:ClearAllPoints()
    dialog.send:SetPoint("BOTTOM",dialog,"BOTTOM",73,15)
    dialog.cancel:SetPoint("BOTTOM",dialog,"BOTTOM",-73,15)
    input:SetScript("OnEnterPressed",Send)
    input:SetScript("OnEscapePressed",function() dialog:Hide() end)
    dialog:HookScript("OnHide",function()
        dialog.commit=nil; input:ClearFocus(); input:SetText("")
    end)
    dialog:Hide()
    function dialog:Open(commit)
        self.commit=commit
        status:SetText("")
        input:SetText("")
        self:Show()
        input:SetFocus()
    end
    return dialog
end

-- Listen independently of the lazily built page. Only the guild channel is
-- recorded, and outgoing lines appear once, when the server echoes them.
local Cache=private.GuildHistory
local History,LineAt,PAGE_SIZE=Cache.Get,Cache.LineAt,Cache.pageSize
local listener=CreateFrame("Frame")
local function ChatGuild()
    if Restricted() or not IsInGuild() then return end
    if C_SocialRestrictions and C_SocialRestrictions.IsChatDisabled and C_SocialRestrictions.IsChatDisabled() then return end
    local name,_,_,realm=GetGuildInfo("player")
    name,realm=Safe(name),Safe(realm)
    if not name or name=="" then return end
    if realm=="" then realm=nil end
    if C_Club and C_Club.IsEnabled() and C_Club.IsAccountMuted then
        local club=C_Club.GetGuildClubId()
        if club and C_Club.IsAccountMuted(club) then return end
    end
    return name.."@"..(realm or GetRealmName())
end

listener:RegisterEvent("PLAYER_GUILD_UPDATE")
listener:SetScript("OnEvent",function()
    if not Restricted() and not IsInGuild() then BazUIGuildHistory=nil end
end)

local function GuildChat(page,left)
    local chat=ui.Panel(page,left)
    listener.chat=chat
    Label(chat,"GameFontNormalLarge","TOPLEFT",20,-17,300):SetText("Guild Chat")
    local log=CreateFrame("ScrollingMessageFrame",nil,chat)
    chat.log=log
    log:SetPoint("TOPLEFT",20,-72)
    log:SetPoint("BOTTOMRIGHT",-35,72)
    local chatFont=host.Theme.FontObject("GameFontHighlight")
    log:SetFontObject(chatFont)
    log:SetSpacing(5)
    log:SetJustifyH("LEFT")
    log:SetFading(false)
    log:SetMaxLines(Cache.Limit())
    log:SetIndentedWordWrap(true)
    log:SetHyperlinksEnabled(true)
    log:SetTextCopyable(true)
    log:SetScript("OnHyperlinkClick",function(_,link,text,button) SetItemRef(link,text,button,nil) end)
    local bar=host:CreateScrollBar(chat)
    bar:SetPoint("TOPLEFT",log,"TOPRIGHT",5,0)
    bar:SetPoint("BOTTOMLEFT",log,"BOTTOMRIGHT",5,0)
    ScrollUtil.InitScrollingMessageFrameWithScrollBar(log,bar)
    bar:Show()
    local empty=Label(chat,"GameFontHighlight","CENTER",0,0,640,"CENTER")
    local input=CreateFrame("EditBox",nil,chat,"InputBoxTemplate")
    chat.input=input
    input:SetFontObject(chatFont)
    input:SetJustifyH("LEFT")
    input:SetTextInsets(8,8,0,0)
    input:SetPoint("BOTTOMLEFT",27,19)
    input:SetPoint("BOTTOMRIGHT",-136,19)
    input:SetHeight(26)
    input:SetAutoFocus(false)
    input:SetMaxBytes(255)
    input:HookScript("OnEditFocusGained",function(self)
        if ChatFrameUtil.SetChatFocusOverride then ChatFrameUtil.SetChatFocusOverride(self) end
    end)
    input:HookScript("OnEditFocusLost",function(self)
        if ChatFrameUtil.GetChatFocusOverride and ChatFrameUtil.GetChatFocusOverride()==self then
            ChatFrameUtil.ClearChatFocusOverride()
        end
    end)
    input:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    local function CanWrite()
        return not C_GuildInfo.CanSpeakInGuildChat or C_GuildInfo.CanSpeakInGuildChat()
    end
    local function Send()
        local key=ChatGuild()
        if not chat:IsVisible() or not key or key~=chat.key or not CanWrite() then return end
        local text=Safe(input:GetText())
        if not text or not text:find("%S") then return end
        if text:match("^%s*/clear%s*$") then
            chat:ClearChat()
            input:SetText("")
            return
        end
        if not chat:SendGuildMessage(text) then return end
        input:SetText("")
        log:ScrollToBottom()
    end
    input:SetScript("OnEnterPressed",Send)
    chat.send=Button(chat,"Send",102,"BOTTOMRIGHT",-20,20,Send)
    function chat:ClearChat()
        if not self.key or self.key~=ChatGuild() then return end
        self:StopHistory()
        BazUIGuildHistory={guild=self.key,lines={},cleared=GetServerTime()}
        self:Refresh(true)
    end
    local function IconControl(title,description,atlas,x,fn,pushed)
        local button=CreateFrame("Button",nil,chat)
        button:SetSize(28,28)
        button:SetPoint("TOPRIGHT",x,-13)
        local art=button:CreateTexture(nil,"ARTWORK")
        art:SetAllPoints()
        art:SetAtlas(atlas)
        button:SetScript("OnEnter",function(self)
            art:SetVertexColor(1,1,1)
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(title)
            GameTooltip:AddLine(description,1,1,1,true)
            GameTooltip:Show()
        end)
        button:SetScript("OnLeave",function()
            art:SetVertexColor(.9,.86,.76)
            GameTooltip:Hide()
        end)
        button:SetScript("OnMouseDown",function()
            if pushed then art:SetAtlas(pushed) end
            art:SetAlpha(.7)
        end)
        button:SetScript("OnMouseUp",function()
            if pushed then art:SetAtlas(atlas) end
            art:SetAlpha(1)
        end)
        button:SetScript("OnClick",fn)
        button.art=art
        art:SetVertexColor(.9,.86,.76)
        return button
    end
    chat.clear=IconControl("Clear Chat","Clear only BazUI's local guild chat. The server history is unchanged.",
        "bags-button-autosort-up",-20,function() chat:ClearChat() end,"bags-button-autosort-down")
    chat.sync=IconControl("Sync Server Chat","Restore available guild messages from the server.",
        "UI-RefreshButton",-58,function()
            if chat:RestoreServerHistory() then
                chat:Refresh()
                log:ScrollToBottom()
            else
                GameTooltip:SetOwner(chat.sync,"ANCHOR_TOP")
                GameTooltip:SetText("Server history unavailable.")
                GameTooltip:Show()
            end
        end)
    local function Format(line,today)
        local name=line.author
        if GetPlayerLink and name~="Unknown" then name=GetPlayerLink(name,name,nil,"GUILD") end
        local stamp=line.stamp
        if #stamp>5 and stamp:sub(1,5)==today then stamp=stamp:sub(7) end
        return "|cff958e81"..stamp.."|r   |cffffd480"..name..":|r  "..line.text
            ..(line.edited and " |cffaaa394(edited)|r" or "")
    end
    local function Today() return date("%m/%d",GetServerTime()) end
    function chat:Append(line,today)
        empty:Hide()
        log:AddMessage(Format(line,today or Today()),.56,.95,.61,line)
    end
    local latest=Button(chat,"Latest",100,"TOPRIGHT",-96,-15,function() log:ScrollToBottom() end)
    latest:Hide()
    Cache.Attach(chat,ChatGuild)
    function chat:DisplayHistory(history,expand)
        local shown=log:GetNumMessages()
        local offset=log:GetScrollOffset() or 0
        local anchor=offset>0 and select(5,log:GetMessageInfo(shown-offset))
        local count=#history.lines
        local visible=math.max(PAGE_SIZE,shown+(expand and PAGE_SIZE or 0))
        if anchor then
            for i=count,1,-1 do
                local line=LineAt(history,i)
                if line==anchor or (line.epoch and line.epoch==anchor.epoch and line.position==anchor.position) then
                    offset=count-i
                    visible=math.max(visible,offset+30)
                    break
                end
            end
        end
        self.painting=true
        log:Clear()
        empty:SetShown(count==0)
        local today=Today()
        for i=math.max(1,count-visible+1),count do self:Append(LineAt(history,i),today) end
        log:SetScrollOffset(offset)
        latest:SetShown(offset>0)
        self.painting=nil
    end
    log:SetOnScrollChangedCallback(function(frame,offset)
        if chat.painting then return end
        latest:SetShown(offset>0)
        if offset<=0 or not chat:IsVisible() or not chat.key then return end
        local shown=frame:GetNumMessages()
        if shown>=Cache.Limit() or frame:GetMaxScrollRange()-offset>30 then return end
        if chat.key~=ChatGuild() then return end
        local history=History(chat.key)
        -- Offsets count from the newest message. Prepending keeps the reader
        -- on the same line, including after a new message wraps the buffer.
        local today=Today()
        local older=#history.lines-shown
        for i=older,math.max(1,older-PAGE_SIZE+1),-1 do
            local line=LineAt(history,i)
            frame:BackFillMessage(Format(line,today),.56,.95,.61,line)
        end
        chat:MoreHistory(older==0)
    end)
    function chat:Refresh(force)
        local key=ChatGuild()
        local write=key and CanWrite()
        input:SetEnabled(not not write)
        self.send:SetEnabled(not not write)
        self.send:SetText(write and "Send" or "Read only")
        self.clear:SetEnabled(key~=nil)
        self.sync:SetEnabled(key~=nil)
        if key~=self.key then
            input:SetText("")
            input:ClearFocus()
        end
        if force or key~=self.key then
            self.key=key
            log:Clear()
            local history=key and History(key)
            local count=history and #history.lines or 0
            empty:SetShown(count==0)
            local today=Today()
            for i=math.max(1,count-PAGE_SIZE+1),count do self:Append(LineAt(history,i),today) end
            log:ScrollToBottom()
            latest:Hide()
        end
        self:SyncHistory()
        write=write and self:UsesServerHistory(key)
        input:SetEnabled(not not write)
        self.send:SetEnabled(not not write)
        self.send:SetText(write and "Send" or "Read only")
        empty:SetText(key and (self:UsesServerHistory(key) and "No guild messages yet." or "Server history unavailable. Click Sync to retry.") or page.reason or "Guild chat is unavailable.")
    end
    host:OnSettingChanged(function(key)
        if key=="guildHistoryLimit" or key=="*" then
            log:SetMaxLines(Cache.Limit())
            if chat:IsVisible() then chat:StopHistory(); chat:Refresh(true) end
        end
    end)
    chat:SetScript("OnHide",function(self)
        self:StopHistory()
        input:ClearFocus()
    end)
    return chat
end

-- Guild event log uses the same read-only events and strings as the native
-- Guild Information log, without moving its protected Communities frame.
local function GuildLog(page)
    local area=ui.Panel(page,page)
    Label(area,"GameFontNormalLarge","TOPLEFT",20,-17,280):SetText("Guild Log")
    local log,body,bar=ui.Scroll(area,1,74,20,8)
    log:ClearAllPoints()
    log:SetPoint("TOPLEFT",16,-74)
    log.lines,log.rows={},{}
    local height,visible=22,1
    function bar:GetIntervalRange() return math.max(0,#log.lines-visible) end
    bar:SetInterpolateScroll(false)
    bar:EnableSnapToInterval()
    local function DrawRows()
        local offset=math.floor((log:GetVerticalScroll() or 0)/height+.5)
        offset=math.max(0,math.min(offset,bar:GetIntervalRange()))
        for i,row in ipairs(log.rows) do
            local index=offset+i
            local msg=i<=visible and log.lines[index]
            row:SetShown(not not msg)
            if msg then
                row:SetPoint("TOPLEFT",0,-(index-1)*height)
                row:SetSize(body:GetWidth(),height)
                row.text:SetWidth(body:GetWidth()-20)
                row.text:SetText(msg)
                row.shade:SetShown(index%2==0)
            end
        end
    end
    local measure=Label(area,"GameFontHighlight","TOPLEFT",0,0,1)
    measure:SetWordWrap(true)
    measure:Hide()
    local function LayoutRows()
        local width=area:GetWidth()-46
        if width<=20 or area:GetHeight()<116 then return end
        -- Use a common pitch so even a wrapped event fits a complete scroll step.
        measure:SetWidth(width-20)
        height=22
        for _,msg in ipairs(log.lines) do
            measure:SetText(msg)
            height=math.max(height,math.ceil(measure:GetStringHeight())+8)
        end
        visible=math.max(1,math.floor((area:GetHeight()-94)/height))
        log:SetSize(width,visible*height)
        log:SetPanExtent(height)
        body:SetSize(width,math.max(1,#log.lines*height))
        for i=#log.rows+1,visible do
            local row=CreateFrame("Frame",nil,body)
            row.shade=row:CreateTexture(nil,"BACKGROUND")
            row.shade:SetAllPoints()
            row.shade:SetColorTexture(1,.85,.65,.055)
            row.text=Label(row,"GameFontHighlight","LEFT",10,0,width-20)
            row.text:SetWordWrap(true)
            row.text:SetTextColor(1,.94,.8)
            log.rows[i]=row
        end
        log:SetVerticalScroll(bar:GetIntervalRange()*height)
        DrawRows()
    end
    log:HookScript("OnVerticalScroll",DrawRows)
    area:HookScript("OnSizeChanged",LayoutRows)
    local empty=Label(area,"GameFontHighlight","CENTER",0,0,640,"CENTER")
    area.log=log
    local function Available()
        return not Restricted() and IsInGuild() and GetNumGuildEvents and GetGuildEventInfo
    end
    local function Paint()
        log.lines={}
        if not Available() then
            LayoutRows()
            empty:SetText("Guild log is unavailable.")
            empty:Show()
            return
        end
        local count=Safe(GetNumGuildEvents()) or 0
        local emitted=0
        local args={invite=2,join=1,promote=3,demote=3,remove=2,quit=1}
        for i=count,1,-1 do
            local kind,a,b,rank,year,month,day,hour=GetGuildEventInfo(i)
            kind,a,b,rank=Safe(kind),Safe(a),Safe(b),Safe(rank)
            local size=args[kind]
            local template=size and _G["GUILDEVENT_TYPE_"..kind:upper()]
            if template then
                local values={a or UNKNOWN or "Unknown",b or UNKNOWN or "Unknown",rank or UNKNOWN or "Unknown"}
                local msg=template:format(unpack(values,1,size))
                year,month,day,hour=Safe(year),Safe(month),Safe(day),Safe(hour)
                if year and month and day and hour and TimeUtil and TimeUtil.GetRecentTimeDate and GUILD_BANK_LOG_TIME then
                    msg=msg..GUILD_BANK_LOG_TIME:format(TimeUtil.GetRecentTimeDate(year,month,day,hour))
                end
                emitted=emitted+1
                log.lines[emitted]=msg
            end
        end
        empty:SetText("No guild events to display.")
        empty:SetShown(emitted==0)
        LayoutRows()
    end
    function area:Refresh()
        Paint()
        if Available() and QueryGuildEventLog then QueryGuildEventLog() end
    end
    area.refresh=Button(area,"Refresh",110,"TOPRIGHT",-20,-15,function() area:Refresh() end)
    area:RegisterEvent("GUILD_EVENT_LOG_UPDATE")
    area:RegisterEvent("PLAYER_GUILD_UPDATE")
    area:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
    area:SetScript("OnEvent",function(self)
        if self:IsVisible() then Paint() end
    end)
    return area
end

-- Communities initializes protected avatars. Let Blizzard own its entire
-- window, including visibility and layout, through the native micro button.
local function CanManageGuild()
    return not Restricted() and IsInGuild() and
        not not ((IsGuildLeader and IsGuildLeader()) or (C_GuildInfo and C_GuildInfo.IsGuildOfficer and C_GuildInfo.IsGuildOfficer()))
end

local function GuildWorkspace(page)
    local area=ui.Panel(page,page)
    Label(area,"GameFontNormalLarge","TOP",0,-17,480,"CENTER"):SetText("Guild Management")
    Label(area,"GameFontHighlight","CENTER",0,42,660,"CENTER"):SetText(
        "Manage applications, ranks, permissions and logs in Guild & Communities.")
    local function Visible()
        return (CommunitiesFrame and CommunitiesFrame:IsShown()) or (GuildFrame and GuildFrame:IsVisible())
    end
    function page:OpenSeparate()
        if Visible() and not InCombatLockdown() then host.Window:Hide() end
    end
    function page:GuildClick(mouse)
        if not CanManageGuild() or mouse~="LeftButton" or InCombatLockdown() or Visible() or DISALLOW_FRAME_TOGGLING
            or not GuildMicroButton or not GuildMicroButton:IsEnabled()
            or (KeybindFrames_InQuickKeybindMode and KeybindFrames_InQuickKeybindMode()) then return end
        return "click",GuildMicroButton,function() self:OpenSeparate() end
    end
    local b=Button(area,"Open Guild & Communities",240,"CENTER",0,-4,function() page:OpenSeparate() end)
    b.actionKey="guild"
    private.BindClick(b,function(_,mouse) return page:GuildClick(mouse) end)
    page.management=b
    function page:ShowWorkspace(show)
        area:SetShown(show)
        if show then b:SetEnabled(CanManageGuild() and not InCombatLockdown()) end
    end
end

local function Banner(parent)
    local flag=CreateFrame("Frame",nil,parent)
    flag:SetSize(140,96)
    flag:SetPoint("TOP",0,-56)
    local function Layer(name,level)
        local t=flag:CreateTexture(nil,level)
        t:SetAtlas("guildfinder-card-guildbanner-"..name)
        t:SetAllPoints(flag)
        return t
    end
    local bg=Layer("background","BACKGROUND")
    Layer("shadow","BORDER")
    local edge=Layer("border","ARTWORK")
    local emblem=flag:CreateTexture(nil,"OVERLAY")
    emblem:SetSize(64,72)
    emblem:SetPoint("CENTER",0,12)
    function flag:Refresh(member)
        local data=member and SetLargeGuildTabardTextures and C_GuildInfo.GetGuildTabardInfo("player")
        self:SetShown(not not data)
        if data then SetLargeGuildTabardTextures("player",emblem,bg,edge,data) end
    end
    return flag
end

-- Only whole, direct invite addresses. Matching a substring here could
-- turn a different site's path, a username or a lookalike host into a link.
local function DiscordInvite(token)
    local scheme,address=token:match("^([a-zA-Z]+)://(.+)$")
    if scheme and scheme:lower()~="https" and scheme:lower()~="http" then return end
    address=address or token
    local domain,path=address:match("^([a-zA-Z.]+)/(.+)$")
    if not domain then return end
    domain=domain:lower()
    local code
    if domain=="discord.gg" then code=path:match("^([a-zA-Z0-9_%-]+)/?$")
    elseif domain=="discord.com" then code=path:match("^invite/([a-zA-Z0-9_%-]+)/?$") end
    if code then return "https://"..address,domain.."/"..code end
end

-- Keep paragraphs together so normal wrapping, blank lines and colors are
-- preserved. Replace a lone invite. Keep inline prose above its buttons.
local function DiscordParts(text)
    local parts,lines,seen,n={},{},{},0
    local color=""
    local function Flush()
        if #lines==0 then return end
        local run=color..table.concat(lines,"\n")
        parts[#parts+1]={text=run}
        -- A color span may continue below an inserted button.
        for pos in run:gmatch("()|[cr]") do
            color=run:match("^|c%x%x%x%x%x%x%x%x",pos) or run:match("^|cn[%w_]+:",pos) or ""
        end
        lines={}
    end
    for line in (text:gsub("\r\n?","\n").."\n"):gmatch("([^\n]*)\n") do
        lines[#lines+1]=line
        if line:lower():find("discord.",1,true) and not line:find("|[HTAK]") then
            local single=line:match("^%s*(%S+)%s*$")
            for word in line:gmatch("%S+") do
                local token=word:gsub("^[<%(\"'%[]+",""):gsub("[>%)\"'%].,;!]+$","")
                token=token:match("^|c%x%x%x%x%x%x%x%x(.+)|r$") or token
                local url,id=DiscordInvite(token)
                if url and single==word then lines[#lines]=nil end
                if url and not seen[id] then
                    Flush()
                    seen[id]=true
                    n=n+1
                    parts[#parts+1]={url=url,index=n}
                end
            end
        end
    end
    Flush()
    return parts,n
end

local function CopyDiscordDialog(page)
    local dialog=host:CreateWindow({parent=page,title="Copy Discord Link",width=434,height=148,
        style="game",strata="FULLSCREEN_DIALOG",movable=false,escape=false})
    local input=CreateFrame("EditBox",nil,dialog.content,"InputBoxTemplate")
    dialog.input=input
    input:SetSize(374,26)
    input:SetPoint("TOP",dialog,"TOP",0,-43)
    input:SetAutoFocus(false)
    input:SetJustifyH("LEFT")
    input:SetTextInsets(8,8,0,0)
    dialog.hint=Label(dialog.content,"GameFontHighlight","TOP",0,-49,388,"CENTER")
    dialog.hint:SetText("Press Ctrl+C or Cmd+C to copy.")
    local function Close() dialog:Hide() end
    dialog.done=Button(dialog.content,"Done",120,"BOTTOM",0,6,Close)
    input:SetScript("OnEscapePressed",Close)
    input:SetScript("OnEnterPressed",Close)
    input:SetScript("OnTextChanged",function(self,userInput)
        if userInput and dialog.url then
            self:SetText(dialog.url)
            self:HighlightText()
        end
    end)
    dialog:HookScript("OnHide",function()
        dialog.url=nil
        input:ClearFocus()
        input:SetText("")
    end)
    function dialog:Open(url)
        self.url=url
        input:SetMaxLetters(#url)
        input:SetText(url)
        self:Show()
        input:SetFocus()
        input:HighlightText()
    end
    return dialog
end

local function GuildDiscord(page,section)
    local view={buttons={},labels={}}
    function view:Clear()
        if self.dialog then self.dialog:Hide() end
        for _,b in ipairs(self.buttons) do b.url=nil; b:Hide() end
        for _,label in ipairs(self.labels) do label:SetText(""); label:Hide() end
        self.source,self.guild,self.height=nil,nil,nil
    end
    local function Copy(button)
        if not button.url or not button:IsVisible() or page.view~="info" then return end
        if Restricted() or not IsInGuild() or Safe(GetGuildInfo("player"))~=view.guild
            or Safe(C_GuildInfo.GetInfoText())~=view.source then
            view:Clear()
            return
        end
        if not view.dialog then view.dialog=CopyDiscordDialog(page) end
        view.dialog:Open(button.url)
    end
    function view:Layout(value)
        if self.source==value and self.guild==page.guild then return self.height end
        self.source,self.guild=value,page.guild
        if not value:lower():find("discord.",1,true) then return end
        local parts,count=DiscordParts(value)
        if count==0 then return end
        local y,labels=48,0
        for i,part in ipairs(parts) do
            if i>1 then y=y+7 end
            local widget
            if part.url then
                local index=part.index
                widget=self.buttons[index] or Button(section,"",196,"TOP",0,0,Copy)
                self.buttons[index]=widget
                widget.url=part.url
                widget:SetText(count==1 and "Copy Discord Link" or "Copy Discord Link "..index)
            else
                labels=labels+1
                widget=self.labels[labels] or Label(section,"GameFontHighlight","TOP",0,0,section:GetWidth()-24,"CENTER")
                self.labels[labels]=widget
                widget:SetWordWrap(true)
                widget:SetNonSpaceWrap(true)
                widget:SetSpacing(4)
                widget:SetTextColor(1,1,1)
                widget:SetText(part.text)
            end
            widget:ClearAllPoints()
            widget:SetPoint("TOP",section,"TOP",0,-y)
            widget:Show()
            y=y+(part.url and widget:GetHeight() or math.max(14,widget:GetStringHeight()))
        end
        self.height=y-48
        return self.height
    end
    return view
end

local function BuildDetails(page,right)
    local width=398
    local body=page.detailBody
    page.blocks={}
    for i=1,3 do
        local section=CreateFrame("Frame",nil,body)
        section:SetSize(width,40)
        private.CharacterTitle(section,width,0,0)
        local title=Label(section,"GameFontHighlight","CENTER",0,1,width-50,"CENTER")
        local text=Label(section,"GameFontHighlight","TOP",0,-48,width-24,"CENTER")
        text:SetWordWrap(true)
        text:SetSpacing(4)
        page.blocks[i]={frame=section,title=title,text=text}
    end
    page.discord=GuildDiscord(page,page.blocks[2].frame)
    local card=CreateFrame("Frame",nil,body)
    card:SetSize(width,150)
    private.EquipmentInset(card)
    page.profile=card
    local icon=card:CreateTexture(nil,"ARTWORK")
    icon:SetSize(44,44)
    icon:SetPoint("TOPLEFT",18,-16)
    card.icon=icon
    card.name=Label(card,"GameFontNormalLarge","TOPLEFT",76,-18,302)
    card.class=Label(card,"GameFontHighlight","TOPLEFT",76,-42,302)
    local rule=card:CreateTexture(nil,"BORDER")
    rule:SetColorTexture(.72,.52,.22,.45)
    rule:SetPoint("TOPLEFT",16,-73)
    rule:SetSize(width-32,1)
    card.values={}
    for i,key in ipairs({"Guild rank","Status","Location"}) do
        local y=-83-(i-1)*20
        Label(card,"GameFontNormal","TOPLEFT",18,y,100):SetText(key)
        card.values[i]=Label(card,"GameFontHighlight","TOPRIGHT",-18,y,254,"RIGHT")
    end
    page.detailDivider=host:CreateWindowDivider(right,host.Window.frame.NineSlice.TopEdge)
    page.detailDivider:SetPoint("LEFT",right,"BOTTOMLEFT",0,56)
    page.detailDivider:SetPoint("RIGHT",right,"BOTTOMRIGHT",0,56)
end

local function Profile(card,m)
    local coords=m.file and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[m.file]
    if coords then
        card.icon:SetTexture("Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes")
        card.icon:SetTexCoord(unpack(coords))
    else
        card.icon:SetTexture("Interface\\Icons\\INV_Misc_GroupLooking")
        card.icon:SetTexCoord(0,1,0,1)
    end
    local color=m.file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.file]
    card.name:SetText(m.name)
    if color then card.name:SetTextColor(color.r,color.g,color.b)
    else card.name:SetTextColor(1,.82,0) end
    local level=m.level>0 and ("Level %d"):format(m.level) or ""
    card.class:SetText(level..(level~="" and m.class~="" and "  •  " or "")..m.class)
    card.values[1]:SetText(m.rank~="" and m.rank or "Unknown")
    local status=card.values[2]
    status:SetText(m.status)
    if not m.online then status:SetTextColor(.65,.62,.58)
    elseif m.status=="Online" then status:SetTextColor(.5,1,.5)
    else status:SetTextColor(1,.75,.3) end
    card.values[3]:SetText(m.zone~="" and m.zone or "Unavailable")
end

local function Detail(page)
    local info=page.view=="info" or page.view=="chat"
    local member=not info and page.selected
    local discord=page.discord
    if discord.source and (page.about~=discord.source or page.guild~=discord.guild) then discord:Clear() end
    local y=0
    local function Block(i,title,value,placeholder)
        local b=page.blocks[i]
        b.frame:ClearAllPoints()
        b.frame:SetPoint("TOPLEFT",0,-y)
        b.frame:Show()
        b.title:SetText(title)
        local filled=value~=""
        local height=i==2 and page.view=="info" and filled and discord:Layout(value)
        if height then
            y=y+48+height+18
            return
        end
        b.text:SetText(filled and value or placeholder)
        if filled then b.text:SetTextColor(1,1,1)
        else b.text:SetTextColor(.72,.66,.56) end
        y=y+48+math.max(22,b.text:GetStringHeight())+18
    end
    for _,b in ipairs(page.blocks) do
        b.frame:Hide()
        b.text:SetText("")
    end
    page.profile:Hide()
    if page.guild then
        Block(1,"Message of the Day",page.motd,"No message posted.")
        if info then
            Block(2,"Guild Information",page.about,"No guild information posted.")
        elseif member then
            local card=page.profile
            card:ClearAllPoints()
            card:SetPoint("TOPLEFT",0,-y)
            Profile(card,member)
            card:Show()
            y=y+card:GetHeight()+16
            Block(3,"Public Note",member.note,"No public note.")
        end
    end
    page.detailBody:SetHeight(math.max(1,y))
    page.whisper:SetShown(not not (member and member.online and ChatFrameUtil and ChatFrameUtil.SendTell))
    page.edit:SetShown(not not (page.guild and ((member and member.guid and
        (member.isSelf or CanEditPublicNote and CanEditPublicNote())) or (info and
        (CanEditMOTD and CanEditMOTD() or CanEditGuildInfo and CanEditGuildInfo())))))
    page.edit:SetText(info and "Edit guild" or "Edit note")
    local actions={}
    if page.whisper:IsShown() then actions[#actions+1]=page.whisper end
    if page.edit:IsShown() then actions[#actions+1]=page.edit end
    actions[#actions+1]=page.open
    for i,button in ipairs(actions) do
        button:ClearAllPoints()
        button:SetPoint("BOTTOM",(i-(#actions+1)/2)*135,17)
    end
    if not page.guild then page.editor:Hide() end
end

-- Recycle just enough rows to cover the viewport, even for large guilds.
local HEIGHT,VISIBLE=32,15
local function Paint(page)
    local offset=math.floor((page.scroll:GetVerticalScroll() or 0)/HEIGHT+.5)
    local info=page.view=="info"
    for i,row in ipairs(page.rows) do
        local index=i+offset
        local m=page.results[index]
        row.entry=m
        row:SetShown(m~=nil)
        if m then
            row:SetPoint("TOPLEFT",0,-(index-1)*HEIGHT)
            private.Panels.PaintRow(row.bg,index,m==page.selected)
            local color=m.file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.file]
            for j,col in ipairs(columns) do
                local cell=row.cells[j]
                local value=m[col[1]]
                if info then
                    value=j==1 and m.name or j==2 and m.total or j==3 and m.count or ""
                elseif j==5 and (not m.online or value=="") then value=m.status end
                cell:SetText(value)
                if not info and not m.online then cell:SetTextColor(.59,.56,.52)
                elseif j==1 and color then cell:SetTextColor(color.r,color.g,color.b)
                elseif j==1 then cell:SetTextColor(1,.82,0)
                else cell:SetTextColor(1,1,1) end
            end
        end
    end
end

local function Render(page,reset)
    local info=page.view=="info"
    local query=(page.search:GetText() or ""):lower():match("^%s*(.-)%s*$")
    local results,ranks,online={}, {},0
    local selected
    for _,m in ipairs(page.members) do
        if m.online then online=online+1 end
        if info then
            local rank=ranks[m.rank]
            if not rank then
                rank={name=m.rank,order=m.order,total=0,count=0}
                ranks[m.rank]=rank
                results[#results+1]=rank
            end
            rank.total=rank.total+1
            if m.online then rank.count=rank.count+1 end
        elseif (not page.onlyOnline or m.online) and
            (page.exactRank and m.rank==page.exactRank or not page.exactRank and m.search:find(query,1,true)) then
            results[#results+1]=m
            if m.name==page.choice then selected=m end
        end
    end
    table.sort(results,function(a,b)
        if not info and a.online~=b.online then return a.online end
        local key=info and "order" or page.sort
        if a[key]==b[key] then return a.name<b.name end
        if not info and page.reverse then return a[key]>b[key] end
        return a[key]<b[key]
    end)
    page.results=results
    page.selected=not info and (selected or results[1]) or nil
    page.heading:SetText(info and "Guild Ranks" or "Guild Roster")
    page.invite:SetShown(page.view=="roster" and not not page.guild and private.CanInviteGuild())
    page.search:SetShown(not info)
    page.filter:SetShown(not info)
    for j,b in ipairs(page.headers) do
        local col=columns[j]
        b.title:SetText(info and (({"Rank","Total","Online"})[j] or "") or col[2])
        b.arrow:SetShown(not info and page.sort==col[1])
        b.arrow:SetRotation(page.reverse and 0 or math.pi)
        b:EnableMouse(not info)
    end
    page.count:SetText(page.guild and ("%d online   •   %d members"):format(online,#page.members) or "")
    page.empty:SetShown(#results==0)
    page.empty:SetText(page.reason or (#page.members==0 and "Waiting for the guild roster…" or "No matching members."))
    page.body:SetHeight(math.max(1,#results*HEIGHT))
    if reset then page.scroll:SetVerticalScroll(0); page.details:SetVerticalScroll(0) end
    Paint(page)
    Detail(page)
end

function host.BuildGuildPage(page)
    local left,right,divider = private.Panels.Split(page,760)
    page.divider=divider
    page.view,page.sort,page.members,page.results="roster","name",{},{}
    page.heading=Label(left,"GameFontNormalLarge","TOPLEFT",20,-17,270)
    page.count=Label(left,"GameFontHighlight","BOTTOMLEFT",20,24,440,"LEFT")
    page.inviteDialog=private.MemberInvite(page)
    page.invite=Button(left,"Invite Member",150,"BOTTOMRIGHT",-20,17,function()
        if page.view~="roster" or not private.CanInviteGuild() then return end
        local name,_,_,realm=GetGuildInfo("player")
        local club=C_Club and C_Club.GetGuildClubId and Safe(C_Club.GetGuildClubId())
        page.inviteDialog:Open(function(target)
            local current,_,_,server=GetGuildInfo("player")
            if page.view~="roster" or not private.CanInviteGuild() or not current or current~=name or server~=realm
                or club~=(C_Club and C_Club.GetGuildClubId and Safe(C_Club.GetGuildClubId())) then
                return "Guild or invitation permission changed."
            end
            C_GuildInfo.Invite(target)
        end)
    end)
    page.invite:Hide()
    page.empty=Label(left,"GameFontHighlight","CENTER",0,0,650,"CENTER")
    page.search = private.Panels.Search(left,260)
    page.search:HookScript("OnTextChanged",function()
        page.exactRank=nil
        Render(page,true)
    end)
    page.onlyOnline=false
    page.filter=CreateFrame("DropdownButton",nil,left,"WowStyle1DropdownTemplate")
    page.filter:SetSize(150,24)
    page.filter:SetPoint("RIGHT",page.search,"LEFT",-16,0)
    local function SelectFilter(online)
        page.onlyOnline=online
        Render(page,true)
    end
    page.filter:SetupMenu(function(_,root)
        root:CreateRadio("All members",function() return not page.onlyOnline end,function() SelectFilter(false) end)
        root:CreateRadio("Online only",function() return page.onlyOnline end,function() SelectFilter(true) end)
    end)
    page.scroll,page.body,page.rosterBar=ui.Scroll(left,712,94,48)
    page.scroll:ClearAllPoints()
    page.scroll:SetPoint("TOPLEFT",13,-94)
    page.scroll:SetHeight(VISIBLE*HEIGHT)
    page.scroll:SetPanExtent(HEIGHT)
    -- Blizzard defaults to page-sized intervals. Snap to individual members.
    function page.rosterBar:GetIntervalRange()
        return math.max(0,#page.results-VISIBLE)
    end
    page.rosterBar:SetInterpolateScroll(false)
    page.rosterBar:EnableSnapToInterval()
    page.rows,page.headers={},{}
    for j,col in ipairs(columns) do
        local b=CreateFrame("Button",nil,left)
        b:SetSize(col[4],28)
        b:SetPoint("TOPLEFT",13+col[3],-61)
        b.title=Label(b,"GameFontNormal","LEFT",0,0,col[4])
        b.title:SetText(col[2])
        b.arrow=b:CreateTexture(nil,"ARTWORK")
        b.arrow:SetAtlas("auctionhouse-ui-sortarrow",true)
        b.arrow:SetPoint("LEFT",b,"LEFT",b.title:GetStringWidth()+4,0)
        b:SetScript("OnClick",function()
            page.reverse=page.sort==col[1] and not page.reverse
            page.sort=col[1]
            Render(page,true)
        end)
        page.headers[j]=b
    end
    for i=1,VISIBLE do
        local row=CreateFrame("Button",nil,page.body)
        row:SetSize(712,HEIGHT-1)
        row.bg=row:CreateTexture(nil,"BACKGROUND")
        row.bg:SetAllPoints()
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.cells={}
        for j,col in ipairs(columns) do
            row.cells[j]=Label(row,"GameFontHighlight","LEFT",col[3],0,col[4]-4)
        end
        row:SetScript("OnClick",function(self)
            if not self.entry then return end
            if page.view=="info" then
                page.onlyOnline=false
                page.filter:GenerateMenu()
                page.search:SetText(self.entry.name)
                page.exactRank=self.entry.name
                page:Switch("roster")
            else
                page.choice=self.entry.name
                page.selected=self.entry
                page.details:SetVerticalScroll(0)
                Paint(page)
                Detail(page)
            end
        end)
        page.rows[i]=row
    end
    page.scroll:HookScript("OnVerticalScroll",function() Paint(page) end)
    page.guildTitle=Label(right,"GameFontNormalLarge","TOP",0,-17,400,"CENTER")
    page.flag=Banner(right)
    page.details,page.detailBody=ui.Scroll(right,398,156,62)
    page.details:ClearAllPoints()
    page.details:SetPoint("TOPLEFT",25,-156)
    page.details:SetPoint("BOTTOMLEFT",25,62)
    page.editor=ui.Editor(right,446)
    local function EditText(motd)
        local can=motd and CanEditMOTD or CanEditGuildInfo
        local get=motd and C_GuildInfo.GetMOTD or C_GuildInfo.GetInfoText
        local set=motd and C_GuildInfo.SetMOTD or C_GuildInfo.SetInfoText
        if Restricted() or not can or not can() then return end
        local guild,_,_,realm=GetGuildInfo("player")
        local original=Safe(get()) or ""
        page.editor:Edit(motd and "Message of the Day" or "Guild information",original,motd and 255 or 499,function(text)
            if Restricted() or not can() then return "Editing is unavailable." end
            local current,_,_,server=GetGuildInfo("player")
            if not current or current~=guild or realm~=server or (Safe(get()) or "")~=original then
                return "Guild information changed. Reopen the editor."
            end
            if text~=original then set(text) end
        end)
    end
    page.edit=Button(right,"Edit",125,"BOTTOM",0,17,function(owner)
        if Restricted() or InCombatLockdown() or not page.guild then return end
        if page.view=="roster" then
            local m=page.selected
            if m and m.guid and (m.isSelf or CanEditPublicNote()) then
                StaticPopup_Show("SET_GUILDPLAYERNOTE",m.name,nil,{guid=m.guid,currentNote=m.note})
            end
        else
            MenuUtil.CreateContextMenu(owner,function(_,menu)
                if CanEditMOTD and CanEditMOTD() then menu:CreateButton("Message of the Day",function() EditText(true) end) end
                if CanEditGuildInfo and CanEditGuildInfo() then menu:CreateButton("Guild information",function() EditText(false) end) end
            end)
        end
    end)
    BuildDetails(page,right)
    page.whisper=Button(right,"Whisper",125,"BOTTOM",-95,17,function()
        local m=page.selected
        if m and m.online and not Restricted() then ChatFrameUtil.SendTell(m.name) end
    end)
    GuildWorkspace(page)
    page.chat=GuildChat(page,left)
    page.guildLog=GuildLog(page)
    page.communities=private.BuildCommunities(page,ChatGuild)
    page.open=Button(right,"Chat",125,"BOTTOM",0,17,function()
        page:Switch(page.view=="chat" and "roster" or "chat")
    end)
    -- Complete the layout change before touching chat or guild data. A slow
    -- or interrupted refresh must never leave the last view underneath.
    local function Layout(id)
        local roster=id=="roster" or id=="info"
        -- Only clients without the club API need the guild-only chat layout.
        page.useCommunities=id=="chat" and C_Club and C_Club.GetSubscribedClubs~=nil
        local guildOnly=id=="chat" and not page.useCommunities
        local split=roster or guildOnly
        left:SetShown(roster)
        right:SetShown(split)
        divider:SetShown(split)
        page.detailDivider:SetShown(roster)
        page.chat:SetShown(guildOnly)
        page.guildLog:SetShown(id=="log")
        page.communities:SetShown(page.useCommunities)
        page:ShowWorkspace(id=="management")
    end
    local function UpdateViews()
        local manage=CanManageGuild()
        if page.canManage==manage then return end
        page.canManage=manage
        local available={}
        for _,view in ipairs(views) do
            if view.id~="management" or manage then available[#available+1]=view end
        end
        page:SetSideTabs(available,page.Switch)
        if page.view=="management" and not manage then
            page.view="roster"
            Layout("roster")
        end
        page:SetSideTabSelected(page.view)
        if host.Window.activeTab=="guild" then host.Window:UpdateSideTabs(page) end
    end
    function page:Switch(id)
        if id=="management" and not CanManageGuild() then return false end
        self.editor:Hide()
        self.inviteDialog:Hide()
        self.discord:Clear()
        self.search:ClearFocus()
        self.view=id
        Layout(id)
        self:SetSideTabSelected(id)
        if id~="chat" or self.useCommunities then self.chat:StopHistory() end
        if self.useCommunities then self.communities:Refresh(); return end
        self.communities:Stop()
        if id=="log" then self.guildLog:Refresh(); return end
        if id=="management" then return end
        if id=="chat" then self.chat:Refresh(true) end
        self.open:SetText(id=="chat" and "Guild Roster" or "Chat")
        self:Refresh()
        Render(self,true)
    end
    UpdateViews()
    page:SetSideTabSelected("roster")
    function page:Refresh()
        UpdateViews()
        if self.useCommunities then self.communities:Refresh(); return end
        if self.view=="management" then self:ShowWorkspace(true); return end
        if self.view=="log" then return end
        local locked=Restricted()
        local guild=not locked and IsInGuild() and Safe(GetGuildInfo("player"))
        local changed=self.guild~=guild
        self.guild=guild
        if changed then
            self.choice,self.onlyOnline,self.exactRank=nil,false,nil
            self.filter:GenerateMenu()
            if guild then C_GuildInfo.GuildRoster() end
        end
        self.reason=locked and "Guild data is unavailable during chat restrictions."
            or (not guild and (IsInGuild() and "Loading guild…" or "You are not in a guild.")) or nil
        self.guildTitle:SetText(guild or "Guild")
        self.flag:Refresh(guild)
        self.members=guild and Members() or {}
        self.motd=guild and Safe(C_GuildInfo.GetMOTD()) or ""
        self.about=guild and Safe(C_GuildInfo.GetInfoText()) or ""
        if self.view=="chat" then self.chat:Refresh() end
        if changed then self.search:SetText("") end
        Render(self,changed)
    end
    page:SetScript("OnShow",function(self)
        UpdateViews()
        Layout(self.view)
        if self.useCommunities then self.communities:Refresh(); return end
        if self.view=="chat" then self.chat:Refresh(true) end
        if self.view=="log" then self.guildLog:Refresh(); return end
        if self.guild and IsInGuild() and not Restricted() then C_GuildInfo.GuildRoster() end
        self:Refresh()
    end)
    page:SetScript("OnHide",function()
        page.editor:Hide()
        page.inviteDialog:Hide()
        page.discord:Clear()
        page.chat:StopHistory()
        page.search:ClearFocus()
        page.communities:Stop()
        if page.view=="management" then
            page.view="roster"
            Layout(page.view)
            page:SetSideTabSelected("roster")
        end
    end)
    for _,event in ipairs({"PLAYER_GUILD_UPDATE","GUILD_ROSTER_UPDATE","GUILD_MOTD","INITIAL_CLUBS_LOADED",
        "CLUB_MEMBERS_UPDATED","CLUB_MEMBER_ADDED","CLUB_MEMBER_REMOVED","CLUB_MEMBER_UPDATED",
        "CLUB_MEMBER_PRESENCE_UPDATED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","PLAYER_ENTERING_WORLD",
        "ADDON_RESTRICTION_STATE_CHANGED","CLUB_STREAMS_LOADED","CLUB_STREAM_ADDED","CLUB_ADDED",
        "CLUB_STREAM_REMOVED","CLUB_STREAM_SUBSCRIBED","CLUB_STREAM_UNSUBSCRIBED"}) do
        page:RegisterEvent(event)
    end
    page:SetScript("OnEvent",function(self)
        if self.queued or not self:IsVisible() then return end
        self.queued=true
        C_Timer.After(.2,function()
            self.queued=nil
            if self:IsVisible() then self:Refresh() end
        end)
    end)
end
