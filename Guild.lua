-- SPDX-License-Identifier: MIT
local _, private = ...
local host,ui = BazUI,private.Panels
local Label=ui.Label
local views={
    {id="roster",title="Roster",icon="Interface\\Icons\\INV_Misc_GroupLooking"},
    {id="info",title="Guild Information",icon="Interface\\Icons\\INV_Misc_Note_01"},
    {id="chat",title="Guild Chat",icon="Interface\\Icons\\UI_Chat"},
    {id="community",title="Guild Management",icon="Interface\\Icons\\INV_Misc_TabardPVP_01"},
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

listener:RegisterEvent("CHAT_MSG_GUILD")
listener:RegisterEvent("PLAYER_GUILD_UPDATE")
local recent,order,cursor={},{},0
listener:SetScript("OnEvent",function(_,event,text,author,...)
    if event=="PLAYER_GUILD_UPDATE" then
        if not Restricted() and not IsInGuild() then BazUIGuildHistory=nil end
        return
    end
    local key=ChatGuild()
    if not key then return end
    text,author=Safe(text),Safe(author)
    if not text or not author or text=="" then return end
    -- CHAT_MSG_GUILD argument 11 is unique within this session.
    local id=select(9,...)
    if id and id>0 then
        if recent[id] then return end
        cursor=cursor%128+1
        if order[cursor] then recent[order[cursor]]=nil end
        recent[id],order[cursor]=true,id
    end
    local history=History(key)
    local now=GetServerTime()
    local line={stamp=date("%m/%d %H:%M",now),author=author,text=text,seconds=now}
    if Cache.IsEcho(history,line) then return end
    Cache.Append(history,line)
    local chat=listener.chat
    if chat and chat:IsVisible() and chat.key==key then chat:Append(line) end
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
        chat:SendGuildMessage(text)
        input:SetText("")
        log:ScrollToBottom()
    end
    input:SetScript("OnEnterPressed",Send)
    chat.send=Button(chat,"Send",102,"BOTTOMRIGHT",-20,20,Send)
    chat.clear=Button(chat,"Clear history",146,"TOPRIGHT",-20,-15,function(self)
        if not chat.key or chat.key~=ChatGuild() then return end
        if not self.confirm then
            self.confirm=true
            self:SetText("Confirm clear")
            C_Timer.After(4,function() self.confirm=nil; self:SetText("Clear history") end)
            return
        end
        self.confirm=nil
        self:SetText("Clear history")
        chat:StopHistory()
        BazUIGuildHistory={guild=chat.key,lines={},cleared=GetServerTime()}
        chat:Refresh(true)
    end)
    local function Format(line)
        local name=line.author
        if GetPlayerLink and name~="Unknown" then name=GetPlayerLink(name,name,nil,"GUILD") end
        return "|cffaaa394"..line.stamp.."|r  |cffffd480"..name.."|r  "..line.text
            ..(line.edited and " |cffaaa394(edited)|r" or "")
    end
    function chat:Append(line)
        empty:Hide()
        log:AddMessage(Format(line),.35,1,.42,line)
    end
    local latest=Button(chat,"Latest",100,"TOPRIGHT",-176,-15,function() log:ScrollToBottom() end)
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
        for i=math.max(1,count-visible+1),count do self:Append(LineAt(history,i)) end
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
        local older=#history.lines-shown
        for i=older,math.max(1,older-PAGE_SIZE+1),-1 do
            local line=LineAt(history,i)
            frame:BackFillMessage(Format(line),.35,1,.42,line)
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
        if key~=self.key then
            input:SetText("")
            input:ClearFocus()
            self.clear.confirm=nil
            self.clear:SetText("Clear history")
        end
        if force or key~=self.key then
            self.key=key
            log:Clear()
            local history=key and History(key)
            local count=history and #history.lines or 0
            empty:SetShown(count==0)
            for i=math.max(1,count-PAGE_SIZE+1),count do self:Append(LineAt(history,i)) end
            log:ScrollToBottom()
            latest:Hide()
        end
        self:SyncHistory()
        empty:SetText(key and "No guild messages yet." or page.reason or "Guild chat is unavailable.")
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
        self.clear.confirm=nil
        self.clear:SetText("Clear history")
    end)
    return chat
end

-- Communities initializes protected avatars. Let Blizzard own its entire
-- window, including visibility and layout, through the native micro button.
local function GuildWorkspace(page,left,right)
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
        if mouse~="LeftButton" or InCombatLockdown() or Visible() or DISALLOW_FRAME_TOGGLING
            or not GuildMicroButton or not GuildMicroButton:IsEnabled()
            or (KeybindFrames_InQuickKeybindMode and KeybindFrames_InQuickKeybindMode()) then return end
        return "click",GuildMicroButton,function() self:OpenSeparate() end
    end
    local b=Button(area,"Open Guild & Communities",240,"CENTER",0,-4,function() page:OpenSeparate() end)
    b.actionKey="guild"
    private.BindClick(b,function(_,mouse) return page:GuildClick(mouse) end)
    page.management=b
    function page:ShowWorkspace(show)
        left:SetShown(not show)
        right:SetShown(not show)
        self.divider:SetShown(not show)
        area:SetShown(show)
        if show then b:SetEnabled(not InCombatLockdown()) end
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

local function Detail(page)
    local info=page.view=="info" or page.view=="chat"
    local member=not info and page.selected
    local y=0
    local function Block(i,title,text)
        local block=page.blocks[i]
        block.title:SetPoint("TOP",0,-y)
        block.title:SetText(title)
        block.text:SetPoint("TOP",0,-y-24)
        block.text:SetText(text)
        y=y+block.text:GetStringHeight()+46
    end
    for _,b in ipairs(page.blocks) do b.title:SetText(""); b.text:SetText("") end
    if page.guild then
        Block(1,"Message of the Day",page.motd~="" and page.motd or "No message posted.")
        if info then
            Block(2,"Guild Information",page.about~="" and page.about or "No guild information posted.")
        elseif member then
            Block(2,member.name,("Level %d  •  %s\n%s\n%s"):format(member.level,member.class,
                member.rank,member.zone~="" and member.status.."  •  "..member.zone or member.status))
            Block(3,"Public Note",member.note~="" and member.note or "No public note.")
        end
    end
    page.detailBody:SetHeight(math.max(1,y))
    page.whisper:SetShown(not not (member and member.online and ChatFrameUtil and ChatFrameUtil.SendTell))
    page.edit:SetShown(not not (page.guild and ((member and member.guid and
        (member.isSelf or CanEditPublicNote and CanEditPublicNote())) or (info and
        (CanEditMOTD and CanEditMOTD() or CanEditGuildInfo and CanEditGuildInfo())))))
    page.edit:SetText(info and "Edit guild" or "Edit note")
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
    page.count=Label(left,"GameFontHighlight","BOTTOM",0,24,600,"CENTER")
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
    page.details,page.detailBody=ui.Scroll(right,398,164,95)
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
    page.edit=Button(right,"Edit",150,"BOTTOM",0,51,function(owner)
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
    page.blocks={}
    for i=1,3 do
        local title=Label(page.detailBody,"GameFontNormalLarge","TOP",0,0,385,"CENTER")
        local text=Label(page.detailBody,"GameFontHighlight","TOP",0,0,380,"CENTER")
        text:SetWordWrap(true)
        page.blocks[i]={title=title,text=text}
    end
    page.whisper=Button(right,"Whisper",125,"BOTTOM",-95,17,function()
        local m=page.selected
        if m and m.online and not Restricted() then ChatFrameUtil.SendTell(m.name) end
    end)
    GuildWorkspace(page,left,right)
    page.chat=GuildChat(page,left)
    page.open=Button(right,"Guild Chat",180,"BOTTOM",72,17,function()
        page:Switch(page.view=="chat" and "roster" or "chat")
    end)
    function page:Switch(id)
        self.editor:Hide()
        self.view=id
        self:SetSideTabSelected(id)
        if id~="chat" then self.chat:StopHistory() end
        self:ShowWorkspace(id=="community")
        left:SetShown(id=="roster" or id=="info")
        self.chat:SetShown(id=="chat")
        if id=="chat" then self.chat:Refresh(true) end
        self.open:SetText(id=="chat" and "Guild Roster" or "Guild Chat")
        self.search:ClearFocus()
        if id~="community" then
            self:Refresh()
            Render(self,true)
        end
    end
    page:SetSideTabs(views,page.Switch)
    page:SetSideTabSelected("roster")
    function page:Refresh()
        if self.view=="community" then self:ShowWorkspace(true); return end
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
        if self.view=="chat" then self.chat:Refresh(true) end
        if self.guild and IsInGuild() and not Restricted() then C_GuildInfo.GuildRoster() end
        self:Refresh()
    end)
    page:SetScript("OnHide",function()
        page.editor:Hide()
        page.chat:StopHistory()
        page.search:ClearFocus()
        if page.view=="community" then
            page:ShowWorkspace(false)
            page.view="roster"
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
