local window=BazUI.Window
function date() return "12:34" end
local now=1770000000
function GetServerTime() return now end
function GetRealmName() return "Realm" end
function ScrollUtil.InitScrollingMessageFrameWithScrollBar(log,bar)
    log.lines,log.records={},{}
    log.testBar=bar
    log.visibleLines={log:CreateFontString(),log:CreateFontString()}
    function log:RefreshDisplay()
        for _,line in ipairs(self.visibleLines) do line:Show() end
    end
    function log:CalculateLineSpacing() return 12 end
    function log:RefreshLayout()
        local first,second=unpack(self.visibleLines)
        second:ClearAllPoints()
        second:SetPoint("BOTTOMLEFT",first,"TOPLEFT",0,0)
    end
    function log:MarkLayoutDirty() self:RefreshLayout() end
    function log:AddMessage(text,r,g,b,line)
        self.lastColor={r,g,b}
        self.records[#self.records+1]=line
        self.lines[#self.lines+1]=text
        if #self.lines>5000 then table.remove(self.lines,1) end
    end
    function log:SetOnScrollChangedCallback(fn) self.scrollChanged=fn end
    function log:GetNumMessages() return #self.lines end
    function log:GetMaxScrollRange() return math.max(0,#self.lines-25) end
    function log:BackFillMessage(text,r,g,b,line)
        table.insert(self.lines,1,text)
        table.insert(self.records,1,line)
    end
    function log:Clear() self.lines,self.records,self.offset={},{},0 end
    function log:GetMessageInfo(i) return self.lines[i],1,1,1,self.records[i] end
    function log:GetScrollOffset() return self.offset end
    function log:SetScrollOffset(n) self.offset=n; if self.scrollChanged then self:scrollChanged(n) end end
    function log:ScrollToBottom() self:SetScrollOffset(0) end
end
local joined,locked,opened,whisper,requests=false,false,false,nil,0
function IsInGuild() return joined end
function ToggleGuildFrame() opened=true end
ChatFrameUtil={SendTell=function(name) whisper=name end}
C_ChatInfo={InChatMessagingLockdown=function() return locked end}
C_GuildInfo={
    GuildRoster=function() requests=requests+1 end,
    GetMOTD=function() return "Raid tonight" end,
    GetInfoText=function() return "Welcome!" end,
    GetGuildTabardInfo=function() return {} end,
}
function SetLargeGuildTabardTextures(unit) assert(unit=="player") end
Enum.ClubMemberPresence={Online=1,OnlineMobile=2,Offline=3,Away=4,Busy=5,Unknown=0}
C_CreatureInfo={GetClassInfo=function() return {className="Mage",classFile="MAGE"} end}
local ids,roster={},{}
for i=1,48 do
    ids[i]=i
    roster[i]={name=("Player%02d-Realm"):format(i),classID=8,level=i,presence=i%2==0 and 1 or 3,
        guildRank=i==1 and "Leader" or "Member",guildRankOrder=i==1 and 1 or 2,
        zone="Westfall",memberNote="Note "..i}
end
C_Club={IsEnabled=function() return true end,GetGuildClubId=function() return 5 end,
    GetClubMembers=function() assert(not locked); return ids end,
    GetMemberInfo=function(id,i) assert(id==5); return roster[i] end}
local function update(event)
    TestFire(event or "GUILD_ROSTER_UPDATE")
    TestAdvance(.3)
end
joined=true
TestFire("CHAT_MSG_GUILD","Before opening BazUI","Member")
assert(not BazUIGuildHistory)
joined=false
TestFire("PLAYER_GUILD_UPDATE","player")
assert(not BazUIGuildHistory)
BazUI:OpenTab("guild")
local p=window.pages.guild
assert(p.empty:IsShown() and not p.flag:IsShown() and #p.results==0)
joined=true
update("PLAYER_GUILD_UPDATE")
assert(p.guild=="Test" and #p.results==48 and p.flag:IsShown() and requests==1)
do
    local allowed,invited=true,nil
    CanGuildInvite=function() return allowed end
    C_GuildInfo.Invite=function(name) invited=name end
    p:Refresh()
    assert(p.invite:IsShown())
    local dlg=p.inviteDialog
    local _,parent,_,x,y=dlg.input:GetPoint()
    assert(parent==dlg and x==0 and y==-63)
    assert(dlg.input:GetWidth()==280 and dlg.send:GetWidth()==134 and dlg.cancel:GetWidth()==134)
    assert(select(4,dlg.caption:GetPoint())==30)
    assert(select(4,dlg.send:GetPoint())==73 and select(4,dlg.cancel:GetPoint())==-73)
    p.invite.scripts.OnClick()
    p.inviteDialog.input:SetText("  Recruit-Realm  ")
    allowed=false
    p.inviteDialog.send.scripts.OnClick()
    assert(not invited and p.inviteDialog:IsShown())
    allowed=true
    p.inviteDialog.send.scripts.OnClick()
    assert(invited=="Recruit-Realm" and not p.inviteDialog:IsShown())
    allowed=false
    p:Refresh()
    assert(not p.invite:IsShown())
    CanGuildInvite,C_GuildInfo.Invite=nil,nil
end
assert(p.selected==p.results[1] and p.selected.name=="Player02-Realm")
assert(p.blocks[1].text:GetText()=="Raid tonight")
assert(p.profile:IsVisible() and p.profile.name:GetText()==p.selected.name)
assert(p.profile.values[1]:GetText()=="Member" and p.profile.values[2]:GetText()=="Online")
assert(p.profile.values[3]:GetText()=="Westfall")
assert(p.profile.class:GetText():find("Mage") and p.profile.class:GetText():find("Level 2"))
assert(p.detailBody:GetHeight()>=p.profile:GetHeight()+150)
assert(#p.rows==15 and p.scroll:GetHeight()==15*32 and p.rosterBar:GetIntervalRange()==33)
p.scroll.GetVerticalScroll=function() return 32*p.rosterBar:GetIntervalRange() end
p.scroll.scripts.OnVerticalScroll(p.scroll,1056)
assert(p.rows[15].entry==p.results[48])
p.scroll.GetVerticalScroll=function() return 32*20-.00001 end
p.scroll.scripts.OnVerticalScroll(p.scroll,640)
assert(p.rows[1].entry==p.results[21])
p.scroll.GetVerticalScroll=function() return 0 end
local options={}
p.filter.menu(p.filter,{CreateRadio=function(_,name,selected,choose)
    options[name]={selected=selected,choose=choose}
end})
local all,online=options["All members"],options["Online only"]
assert(all.selected() and not online.selected())
online.choose()
assert(online.selected() and not all.selected())
assert(#p.results==24)
all.choose()
assert(#p.results==48)
online.choose()
assert(#p.results==24)
assert(p.rosterBar:GetIntervalRange()==9)
assert(p.headers[1].title:GetText()=="Member" and p.headers[1].arrow:IsShown())
p.headers[2].scripts.OnClick()
assert(not p.headers[1].arrow:IsShown() and p.headers[2].arrow:IsShown())
assert(p.headers[2].arrow.rotation==math.pi)
p.headers[2].scripts.OnClick()
assert(p.headers[2].arrow.rotation==0)
assert(p.results[1].level==48)
p.rows[2].scripts.OnClick(p.rows[2])
assert(p.blocks[3].text:GetText()=="Note 46")
assert(p.profile.name:GetText()=="Player46-Realm")
p.whisper.scripts.OnClick()
assert(whisper=="Player46-Realm")
p.search:SetText("player12")
p.search.scripts.OnTextChanged()
assert(#p.results==1 and p.selected.level==12)
roster[12].presence=3
update("CLUB_MEMBER_PRESENCE_UPDATED")
assert(#p.results==0 and not p.whisper:IsShown())
assert(not p.profile:IsShown() and not p.blocks[3].frame:IsShown())
roster[3].guildRank="Assistant Leader"
roster[3].guildRankOrder=3
update()
assert(table.concat(p.sideTabKeys,",")=="guild:chat,guild:roster,guild:info,guild:log")
local tab=window.sideStrip.buttons["guild:info"]
tab.scripts.OnMouseUp(tab,"LeftButton",true)
assert(p.view=="info" and #p.results==3 and p.results[2].count==23)
assert(p.blocks[2].text:GetText()=="Welcome!")
assert(p.blocks[2].frame:IsVisible() and not p.profile:IsShown())
-- Use invented invite codes only. Exercise the actual Guild Information
-- tab, native button callback, dialog focus and selection without a clipboard.
do
    local initial,oldInfo,oldSecret=C_GuildInfo.GetInfoText,GetGuildInfo,issecretvalue
    local view=assert(p.discord,"missing Discord copy control")
    local widget=getmetatable(UIParent)
    local focus,clear,selectAll=widget.SetFocus,widget.ClearFocus,widget.HighlightText
    local focused,selected
    function widget:SetFocus() focused=self end
    function widget:ClearFocus() if focused==self then focused=nil end end
    function widget:HighlightText(first,last)
        assert(self==focused and self:IsVisible() and not first and not last)
        selected=self:GetText()
    end
    local private={}
    function issecretvalue(v) return v==private or oldSecret(v) end
    local text
    C_GuildInfo.GetInfoText=function() assert(not locked and joined); return text end
    local function show(value)
        text=value
        update()
    end
    local function click(b) b.scripts.OnClick(b,"LeftButton") end
    local function copy(b,expected)
        selected=nil
        click(b)
        local d=view.dialog
        assert(d:IsVisible() and focused==d.input and selected==expected and d.input:GetText()==expected)
        assert(d.hint:GetText():find("Ctrl+C",1,true) and d.hint:GetText():find("Cmd+C",1,true))
        return d
    end
    local function closed()
        assert(not view.dialog:IsShown() and not view.dialog.url and view.dialog.input:GetText()=="" and not focused)
    end
    local a="https://DiScOrD.gg/Fake_Aa9-x"
    local b="https://discord.com/invite/MockZ9"
    local lead="|cffffcc66Guild Disc:|r"
    local tail="Guild bank\n\n  Ask an officer."
    local source=lead.."\r\n  "..a.."  \r\n"..tail
    show(source)
    local first=view.buttons[1]
    assert(first:IsVisible() and first:GetText()=="Copy Discord Link" and not view.dialog)
    assert(p.about==source and p.blocks[2].text:GetText()=="" and p.blocks[1].text:GetText()=="Raid tonight")
    assert(view.labels[1]:GetText()==lead and view.labels[2]:GetText()==tail)
    local function top(obj) return -select(5,obj:GetPoint(1)) end
    assert(top(view.labels[1])==48 and top(first)>48+view.labels[1]:GetStringHeight())
    assert(top(view.labels[2])>top(first)+first:GetHeight())
    local blockY=-p.blocks[2].frame.points[1][3]
    assert(p.detailBody:GetHeight()>=blockY+top(view.labels[2])+14)
    local d=copy(first,a)
    update("CLUB_MEMBER_PRESENCE_UPDATED")
    assert(d:IsVisible() and focused==d.input and d.input:GetText()==a)
    d.input:SetText("mistyped")
    d.input.scripts.OnTextChanged(d.input,true)
    assert(d.input:GetText()==a and selected==a)
    d.input.scripts.OnEscapePressed()
    closed()
    local inline="Meet here ("..b.."), then raid."
    show(inline.."\n<discord.gg/Fake_Aa9-x>\nhttps://DISCORD.gg/Fake_Aa9-x\nDISCORD.COM/invite/mockz9")
    assert(view.labels[1]:GetText()==inline and #view.buttons==3 and view.buttons[1]==first)
    assert(first:GetText()=="Copy Discord Link 1" and view.buttons[3]:GetText()=="Copy Discord Link 3")
    assert(copy(first,b)==d)
    copy(view.buttons[2],"https://discord.gg/Fake_Aa9-x")
    copy(view.buttons[3],"https://DISCORD.COM/invite/mockz9")
    click(d.done)
    closed()
    -- Simulate a wrapped paragraph above the button and a color span across it.
    local wrap=string.rep("Long guild notes ",19)
    local prefix="|cff00aa88"
    view.labels[1].GetStringHeight=function() return 164 end
    show(prefix..wrap.."\n"..a.."\nEnd|r")
    assert(view.labels[1]:GetText()==prefix..wrap and view.labels[2]:GetText()==prefix.."End|r")
    assert(top(first)==48+164+7 and p.detailBody:GetHeight()>=blockY+top(view.labels[2])+14)
    view.labels[1].GetStringHeight=nil
    show(prefix..a.."|r\n"..a)
    assert(first:GetText()=="Copy Discord Link" and not view.labels[1]:IsShown())
    copy(first,a)
    show("http://discord.com/invite/FakeTest/")
    closed()
    copy(first,"https://discord.com/invite/FakeTest/")
    d.input.scripts.OnEnterPressed()
    closed()
    local unsafe={
        "notdiscord.gg/Fake", "https://evil.discord.gg/Fake", "https://discord.gg.example/Fake",
        "https://example.org/discord.gg/Fake", "https://discord.gg@evil.test/Fake",
        "https://evil.test@discord.gg/Fake", "https://discord.com/invite/Fake/other",
        "https://discord.gg/Fake?next=evil", "discord.gg/Fake#x", "discord.gg/Fake%2Fother",
        "discord.gg/Fake.other", "discord.gg:443/Fake", "discord.gg/", "discord.com/Fake",
        "ftp://discord.gg/Fake", "//discord.gg/Fake", "|Hurl:x|h discord.gg/Fake |h",
    }
    for _,value in ipairs(unsafe) do
        show(value)
        assert(p.blocks[2].text:GetText()==value and not first:IsVisible() and not first.url)
        click(first)
        closed()
    end
    show(a)
    assert(not view.buttons[2]:IsVisible() and not view.buttons[2].url)
    text=b -- the guild notice changed before its event arrived
    click(first)
    closed()
    update()
    copy(first,b)
    show(private)
    closed()
    assert(not first:IsVisible() and p.blocks[2].text:GetText()=="No guild information posted.")
    show(a)
    locked=true
    click(first)
    closed()
    update("ADDON_RESTRICTION_STATE_CHANGED")
    assert(not first:IsVisible())
    locked=false
    update("ADDON_RESTRICTION_STATE_CHANGED")
    GetGuildInfo=function() return "Elsewhere" end
    click(first)
    closed()
    GetGuildInfo=oldInfo
    local long="https://discord.gg/"..string.rep("Ab",90)
    show(long)
    copy(first,long)
    p:Switch("roster")
    closed()
    assert(not first:IsVisible() and not first.url and not view.source)
    tab.scripts.OnMouseUp(tab,"LeftButton",true)
    copy(first,long)
    p.scripts.OnHide(p)
    closed()
    p.scripts.OnShow(p)
    local frames=#TestFrames
    for _=1,6 do show(source); show(a.."\n"..b); copy(first,a); click(d.done) end
    assert(#TestFrames==frames and view.dialog==d)
    widget.SetFocus,widget.ClearFocus,widget.HighlightText=focus,clear,selectAll
    C_GuildInfo.GetInfoText,issecretvalue=initial,oldSecret
    update()
    assert(p.blocks[2].text:GetText()=="Welcome!" and not first:IsVisible())
    print("Guild invite copy passed: direct hosts, case, duplicates, layout, selection, staleness, restrictions and reuse")
end
p.rows[1].scripts.OnClick(p.rows[1])
assert(p.view=="roster" and #p.results==1 and p.selected.level==1)
assert(all.selected() and not online.selected())
locked=true
update()
assert(#p.results==0 and not p.selected and not p.flag:IsShown())
locked=false
C_Club.IsEnabled=function() return false end
function GetNumGuildMembers() return 1 end
function GetGuildRosterInfo() return "Classic","Leader",0,20,"Mage","Westfall","Hi",nil,true,nil,"MAGE" end
update()
assert(p.selected.name=="Classic")
TestCombat=true
p:OpenSeparate()
assert(not opened)
TestCombat=false
local sent={}
C_ChatInfo.SendChatMessage=function(text,kind)
    assert(kind=="GUILD")
    sent[#sent+1]=text
end
TestFire("CHAT_MSG_GUILD","Earlier","Friend")
TestFire("CHAT_MSG_OFFICER","Private","Officer")
p.open.scripts.OnClick()
local chat=p.chat
local chatTab=window.sideStrip.buttons["guild:chat"]
local chatFont=BazUI.Theme.FontObject("GameFontHighlight")
assert(chatFont and chat.log.fontObject==chatFont and chat.input.fontObject==chatFont)
assert(p.view=="chat" and not opened and chat:IsVisible())
assert(not p.detailDivider:IsShown())
do
    local originalDate,originalLink=date,GetPlayerLink
    date=function() return "12/23" end
    GetPlayerLink=function(name) return "|Hplayer:"..name.."|h"..name.."|h" end
    chat:Append({author="Friend",stamp="12/23 18:04",text="Today"})
    chat:Append({author="Friend",stamp="12/22 18:04",text="Yesterday"})
    assert(chat.log.lines[1]:find("18:04") and not chat.log.lines[1]:find("12/23"))
    assert(chat.log.lines[1]:find("|Hplayer:Friend|hFriend|h:",1,true))
    assert(chat.log.lines[2]:find("12/22 18:04"))
    chat.log:Clear()
    date,GetPlayerLink=originalDate,originalLink
end
assert(#chat.log.lines==0 and chat.send.disabled)
chat.input:SetText("Hello")
chat.input.scripts.OnEnterPressed()
assert(#sent==0 and #chat.log.lines==0 and chat.input:GetText()=="Hello")
assert(chat.input.justifyH=="LEFT" and chat.input.insets[1]==8)
TestFire("CHAT_MSG_GUILD","Hello","Me")
assert(#chat.log.lines==0)
chat.input:SetText("   ")
chat.send.scripts.OnClick()
chat.input:SetText("Denied")
C_GuildInfo.CanSpeakInGuildChat=function() return false end
chat.send.scripts.OnClick()
C_GuildInfo.CanSpeakInGuildChat=function() return true end
locked=true
chat.send.scripts.OnClick()
TestFire("CHAT_MSG_GUILD","Restricted","Member")
update()
assert(#sent==0 and #chat.log.lines==0 and chat.send.disabled)
locked=false
update()
assert(#chat.log.lines==0)
p:Switch("roster")
for i=1,5005 do TestFire("CHAT_MSG_GUILD","Line "..i,"Friend") end
assert(not BazUIGuildHistory or #BazUIGuildHistory.lines==0)
p:Switch("roster")
local f=CreateFrame("Frame",nil,UIParent)
CommunitiesFrame=f
f:SetPoint("TOPLEFT",UIParent,"TOPLEFT",32,-25)
f:SetScale(.95)
f:SetToplevel(true)
f:Hide()
local modes={CHAT={},ROSTER={},MINIMIZED={},GUILD_FINDER={}}
COMMUNITIES_FRAME_DISPLAY_MODES=modes
Enum.ClubStreamType={Guild=9}
C_Club.IsEnabled=function() return true end
-- Guild stream is simulated. No game process or network is used.
do
    local remote,fetches,focused,read={},0,0,0
    local ready,subscribed=false,true
    local base=now-300
    local function message(i,text)
        remote[i]={messageId={epoch=(base+i)*1000000,position=0},
            author={name="Friend-Realm"},content=text or ("Post "..i)}
        return remote[i].messageId
    end
    for i=1,300 do message(i) end
    local function index(id) return id.epoch/1000000-base end
    CommunitiesUtil={FindGuildStreamByType=function(t) assert(t==9); return 5,17 end}
    function C_Club.IsSubscribedToStream(c,s) assert(c==5 and s==17); return subscribed end
    function C_Club.FocusStream(c,s) focused=focused+1;return true end
    function C_Club.UnfocusStream(c,s) focused=focused-1 end
    function C_Club.AdvanceStreamViewMarker(c,s) assert(c==5 and s==17);read=read+1 end
    function C_Club.GetMessageRanges()
        if not ready then return {} end
        return {{oldestMessageId=remote[1].messageId,newestMessageId=remote[#remote].messageId}}
    end
    function C_Club.IsBeginningOfStream(c,s,id) return index(id)==1 end
    function C_Club.RequestMoreMessagesBefore(c,s,id,count)
        assert(c==5 and s==17 and count==100)
        fetches=fetches+1
        return ready
    end
    function C_Club.GetMessagesBefore(c,s,id,count)
        local last=index(id)
        return {unpack(remote,math.max(1,last-count+1),last)}
    end
    function C_Club.GetMessageInfo(c,s,id) return remote[index(id)] end
    function C_Club.SendMessage(c,s,text)
        assert(c==5 and s==17 and text=="Guild only")
        sent[#sent+1]=text
    end
    TestFire("CHAT_MSG_GUILD","Post 300","Friend")
    p:Switch("chat")
    local log=chat.log
    assert(#log.lines==0 and fetches==1 and focused==1)
    TestFire("CLUB_MESSAGE_HISTORY_RECEIVED",5,18)
    assert(read==0)
    ready=true
    TestFire("CLUB_MESSAGE_HISTORY_RECEIVED",5,17)
    assert(read==1 and #log.lines==100 and #BazUIGuildHistory.lines==100)
    TestFire("CHAT_MSG_GUILD","Post 299","Friend")
    assert(#log.lines==100 and #BazUIGuildHistory.lines==100)
    assert(log.lines[1]:find("Post 201$") and log.lines[100]:find("Post 300$"))
    log:SetScrollOffset(70)
    assert(log.offset==70 and #log.lines==199 and log.lines[1]:find("Post 102$"))
    log:SetScrollOffset(160)
    assert(#log.lines==298 and log.lines[1]:find("Post 3$"))
    log:SetScrollOffset(270)
    assert(#log.lines==300 and log.lines[1]:find("Post 1$"))
    log:ScrollToBottom()
    chat.input:SetText("Guild only")
    chat.send.scripts.OnClick()
    assert(sent[1]=="Guild only" and #sent==1)
    for i=301,302 do
        now=base+i
        if i==301 then TestFire("CLUB_MESSAGE_ADDED",5,17,message(i,"Again")) end
        TestFire("CHAT_MSG_GUILD","Again","Friend")
        if i==302 then TestFire("CLUB_MESSAGE_ADDED",5,17,message(i,"Again")) end
    end
    TestAdvance(.4)
    assert(#log.lines==302 and #BazUIGuildHistory.lines==302)
    remote[301].content="Corrected"
    remote[302].destroyed=true
    TestFire("CLUB_MESSAGE_UPDATED",5,17,remote[301].messageId)
    TestFire("CLUB_MESSAGE_UPDATED",5,17,remote[302].messageId)
    TestAdvance(.4)
    assert(#log.lines==302 and log.lines[301]:find("Corrected") and log.lines[302]:find("deleted"))
    p:Switch("roster")
    assert(focused==0)
    local previous=read
    for i=303,525 do message(i) end
    now=base+525
    TestFire("CLUB_MESSAGE_ADDED",5,17,remote[525].messageId)
    TestAdvance(.4)
    assert(read==previous)
    p:Switch("chat")
    TestAdvance(.6)
    assert(#BazUIGuildHistory.lines==525 and log.lines[100]:find("Post 525$"))
    log:SetScrollOffset(70)
    assert(log.offset==70 and #log.lines==200 and log.lines[1]:find("Post 326$"))
    assert(log.lines[200]:find("Post 525$"))
    BazUI:Set("guildHistoryLimit","100")
    assert(#BazUIGuildHistory.lines==100 and log.lines[1]:find("Post 426$"))
    BazUI:Set("guildHistoryLimit","5000")
    subscribed=false
    update("CLUB_STREAM_UNSUBSCRIBED")
    assert(focused==0 and #log.lines==100)
    subscribed=true
    update("CLUB_STREAM_SUBSCRIBED")
    chat.input:SetText("/clear")
    chat.input.scripts.OnEnterPressed()
    assert(#sent==1 and chat.input:GetText()=="")
    assert(#log.lines==0 and #BazUIGuildHistory.lines==0)
    -- Explicit sync removes the clear cutoff, requests the newest page,
    -- and restores server history without duplicating existing records.
    assert(chat.clear.art.atlas=="bags-button-autosort-up" and chat.sync.art.atlas=="UI-RefreshButton")
    local before=fetches
    chat.sync.scripts.OnClick()
    assert(fetches==before+1 and not BazUIGuildHistory.cleared and #log.lines==100)
    assert(log.lines[100]:find("Post 525$"))
    chat.sync.scripts.OnClick()
    assert(#log.lines==100 and #BazUIGuildHistory.lines==100)
    chat.clear.scripts.OnClick()
    assert(#log.lines==0 and BazUIGuildHistory.cleared)
    -- With an active server stream, a delayed local echo cannot create a
    -- second line, even when two genuine server IDs have the same text.
    now=base+526
    local id=message(526,"Delayed repeat")
    TestFire("CLUB_MESSAGE_ADDED",5,17,id)
    now=base+550
    TestFire("CHAT_MSG_GUILD","Delayed repeat","Friend")
    TestFire("CHAT_MSG_GUILD","Delayed repeat","Friend")
    assert(#BazUIGuildHistory.lines==1 and #log.lines==1)
    now=base+551
    local nextID=message(551,"Delayed repeat")
    TestFire("CLUB_MESSAGE_ADDED",5,17,nextID)
    assert(#BazUIGuildHistory.lines==2 and #log.lines==2)
    chat.clear.scripts.OnClick(chat.clear)
    subscribed=false
    update("CLUB_STREAM_UNSUBSCRIBED")
    -- Local events are ignored even when the server stream is unavailable.
    for _,id in ipairs({81,81,82}) do
        TestFire("CHAT_MSG_GUILD","Repeat","Friend","","","","",0,0,"",0,id)
    end
    assert(#BazUIGuildHistory.lines==0)
    chat.clear.scripts.OnClick(chat.clear)
    p:Switch("roster")
    assert(focused==0)
    print("Guild sync passed: async history, paging, edits, permissions, offline gaps, local limits and clear")
end
C_Club.GetClubInfo=function(id) return id==5 and {} end
function f:GetSelectedClubId() return self.club end
function f:GetDisplayMode() return self.mode end
function f:SelectClub(id) self.club=id end
function f:ValidateDisplayMode() self.validated=true end
function f:IsChatAccessible() return not self.muted end
function f:SelectStream(id,stream) assert(id==self.club and self.validated and not self.muted); self.stream=stream end
function f:SetDisplayMode(mode) self.mode=mode end
do
    local queries=0
    GUILDEVENT_TYPE_JOIN="%s joined"
    GUILDEVENT_TYPE_PROMOTE="%s promoted %s to %s"
    function QueryGuildEventLog() queries=queries+1 end
    function GetNumGuildEvents() return 2 end
    function GetGuildEventInfo(i)
        if i==1 then return "promote","Leader","Member","Officer",0,0,0,1 end
        return "join","Member",nil,nil,0,0,0,2
    end
    local tab=window.sideStrip.buttons["guild:log"]
    p.guildLog:SetSize(1200,145)
    tab.scripts.OnMouseUp(tab,"LeftButton",true)
    assert(p.view=="log" and p.guildLog:IsVisible() and not p.chat:IsShown())
    assert(queries==1 and #p.guildLog.log.lines==2)
    local log=p.guildLog.log
    assert(log:GetHeight()==44 and #log.rows==2)
    assert(not log.rows[1].shade:IsShown() and log.rows[2].shade:IsShown())
    GetNumGuildEvents=function() return 3 end
    TestFire("GUILD_EVENT_LOG_UPDATE")
    log.GetVerticalScroll=function() return 22 end
    log.scripts.OnVerticalScroll()
    assert(log.rows[1].shade:IsShown() and not log.rows[2].shade:IsShown())
    assert(log.rows[2].text:GetText()=="Leader promoted Member to Officer")
    GetNumGuildEvents=function() return 2 end
    TestFire("GUILD_EVENT_LOG_UPDATE")
    assert(p.guildLog.log.lines[1]=="Member joined" and p.guildLog.log.lines[2]=="Leader promoted Member to Officer")
    locked=true
    TestFire("ADDON_RESTRICTION_STATE_CHANGED")
    assert(#p.guildLog.log.lines==0)
    locked=false
    p:Switch("roster")
    assert(not p.guildLog:IsShown())
end
do
    local c=p.communities
    local toggles=0
    Enum.ClubType={Character=1,BattleNet=2,Guild=3}
    C_Club.ShouldAllowClubType=function(kind) return kind==1 end
    local nativeFlow=false
    AddCommunitiesFlow_IsShown=function() return nativeFlow end
    AddCommunitiesFlow_Toggle=function() toggles=toggles+1; nativeFlow=not nativeFlow end
    local function selectChannel(index)
        local options={}
        c.channels.menu(c.channels,{CreateRadio=function(_,label,checked,click)
            options[#options+1]=click
        end})
        options[index]()
    end
    local focused,requests,sentMessage=0,0,nil
    local ready=false
    local groups={{clubId=50,name="Guild",memberCount=24},{clubId=60,name="Community",memberCount=12,avatarId=22,clubType=1}}
    local function message(club,stream,i)
        -- Consecutive server positions sharing the same microsecond.
        return {messageId={epoch=1798061720015000,position=149020488149535+i},author={name="Friend"},
            content=("Club %d channel %d message %d"):format(club,stream,i)}
    end
    C_Club.SetAvatarTexture=function() error("protected avatar API") end
    C_Club.GetSubscribedClubs=function() assert(not locked);return groups end
    C_Club.GetStreams=function(club) return {{streamId=1,name="General",streamType=0},{streamId=2,name="Off-topic",streamType=4}} end
    C_Club.IsSubscribedToStream=function() return true end
    C_Club.FocusStream=function() focused=focused+1;return true end
    C_Club.UnfocusStream=function() focused=focused-1 end
    C_Club.GetMessageRanges=function(club,stream)
        if not ready then return {} end
        return {{oldestMessageId=message(club,stream,1).messageId,newestMessageId=message(club,stream,2).messageId}}
    end
    C_Club.RequestMoreMessagesBefore=function() requests=requests+1;return ready end
    C_Club.GetMessagesBefore=function(club,stream) return {message(club,stream,1),message(club,stream,2)} end
    C_Club.SendMessage=function(club,stream,text) sentMessage={club,stream,text} end
    C_Club.GetClubMembers=function(club) return {1,2} end
    C_Club.GetMemberInfo=function(club,id) return {name="Member "..id,presence=1} end
    -- Retire the roster before any community API calls or history callbacks.
    local refresh=c.Refresh
    function c:Refresh(...)
        assert(not p.search:IsVisible() and not p.filter:IsVisible() and not p.scroll:IsVisible(),
            "roster still visible during Communities refresh")
        assert(not p.headers[1]:IsVisible() and not p.divider:IsVisible() and not p.chat:IsVisible())
        return refresh(self,...)
    end
    local previous=CommunitiesUtil.FindGuildStreamByType
    CommunitiesUtil.FindGuildStreamByType=function() return 50,1 end
    TestFire("CHAT_MSG_GUILD","Saved guild line","Friend")
    local guildID=C_Club.GetGuildClubId
    C_Club.GetGuildClubId=function() return 50 end
    chatTab.scripts.OnMouseUp(chatTab,"LeftButton",true)
    c.log:RefreshLayout()
    assert(select(5,c.log.visibleLines[2]:GetPoint(1))==3 and c.log:CalculateLineSpacing()==15)
    c.log.GetTop=function() return 100 end
    local upper=c.log.visibleLines[2]
    upper.GetTop=function() return 101 end
    c.log:RefreshDisplay()
    assert(not upper:IsShown() and c.log.visibleLines[1]:IsShown())
    upper.GetTop=function() return 100 end
    c.log:RefreshDisplay()
    assert(upper:IsShown())
    assert(select(4,c.log.testBar:GetPoint(1))==15 and select(4,c.log.testBar:GetPoint(2))==15)
    assert(p.view=="chat" and p.selectedSideTab=="guild:chat" and c:IsVisible())
    assert(#c.log.lines==0)
    local guild,join=c.clubs.rows[1],c.clubs.rows[3]
    local sidebar=c.clubs
    local pane=sidebar.scroll:GetParent()
    local top,header,edge=sidebar.background:GetPoint(1)
    assert(top=="TOPLEFT" and header==pane.headerArt and edge=="BOTTOMLEFT")
    assert(select(2,sidebar.background:GetPoint(2))==pane)
    sidebar.bar:Show()
    sidebar.bar.scripts.OnShow()
    assert(select(4,sidebar.scroll:GetPoint())==-9)
    sidebar.bar:Hide()
    sidebar.bar.scripts.OnHide()
    assert(select(4,sidebar.scroll:GetPoint())==0 and select(4,sidebar.scroll:GetPoint(2))==0)
    assert(guild.item.guild and guild.selected.atlas=="communities-nav-button-green-pressed")
    assert(join.item.join and not join.selected:IsShown() and toggles==0)
    join.scripts.OnClick(join)
    assert(toggles==1 and c.club==50 and focused==1)
    assert(window.frame:GetFrameStrata()=="HIGH")
    TestAdvance(.25)
    assert(window.frame:GetFrameStrata()=="HIGH")
    nativeFlow=false
    TestAdvance(.25)
    assert(window.frame:GetFrameStrata()=="DIALOG")
    AddCommunitiesFlow_IsShown=nil
    C_Club.ShouldAllowClubType=function() return false end
    c:Refresh()
    assert(not join:IsShown())
    AddCommunitiesFlow_Toggle=nil
    C_Club.ShouldAllowClubType=nil
    assert(c:IsVisible() and c.club==50 and c.stream==1 and requests==1 and focused==1)
    selectChannel(2)
    assert(#c.log.lines==0 and c.empty:IsVisible())
    TestAdvance(6.2)
    assert(c.empty:GetText():find("Refresh"))
    selectChannel(1)
    assert(#c.log.lines==0)
    CommunitiesUtil.FindGuildStreamByType=previous
    C_Club.GetGuildClubId=guildID
    ready=true
    TestFire("CLUB_MESSAGE_HISTORY_RECEIVED",50,1)
    assert(#c.log.lines==2 and c.log.lines[1]:find("Club 50"))
    assert(c.log.lastColor[1]==.56 and c.log.lastColor[2]==.95 and c.log.lastColor[3]==.61)
    assert(c.log.records[1].key=="1798061720015000:149020488149536")
    assert(c.log.records[2].key=="1798061720015000:149020488149537")
    c.clubs.rows[2].item.click(c.clubs.rows[2].item)
    assert(c.log.lastColor[1]==.85 and c.log.lastColor[2]==.95 and c.log.lastColor[3]==1)
    assert(c.club==60 and focused==1 and #c.log.lines==2 and c.log.lines[1]:find("Club 60"))
    do
        local oldInfo=C_Club.GetClubInfo
        local allowed,invited=true,nil
        C_Club.GetClubInfo=function(id) if id==60 then return {clubType=Enum.ClubType.Character,memberCount=12} end return oldInfo(id) end
        C_Club.GetClubPrivileges=function() return {canSendInvitation=allowed} end
        C_Club.SendCharacterInvitation=function(id,name) invited={id,name} end
        c:Refresh()
        assert(c.invite:IsShown())
        c.invite.scripts.OnClick()
        c.inviteDialog.input:SetText("Newfriend-Realm")
        allowed=false
        c.inviteDialog.send.scripts.OnClick()
        assert(not invited and c.inviteDialog:IsShown())
        allowed=true
        c.inviteDialog.send.scripts.OnClick()
        assert(invited[1]==60 and invited[2]=="Newfriend-Realm" and not c.inviteDialog:IsShown())
        C_Club.GetClubInfo=oldInfo
        C_Club.GetClubPrivileges,C_Club.SendCharacterInvitation=nil,nil
        c:Refresh()
        assert(not c.invite:IsShown())
    end
    selectChannel(2)
    assert(c.stream==2 and c.log.lines[1]:find("channel 2"))
    TestFire("CLUB_MESSAGE_ADDED",50,1)
    assert(#c.log.lines==2 and c.log.lines[1]:find("Club 60"))
    TestFire("CLUB_MESSAGE_ADDED",60,2)
    assert(#c.log.lines==2)
    assert(c.send.disabled and c.log.lines[1]:find("12:34"))
    c.input:SetText("   ")
    c.input.scripts.OnTextChanged()
    assert(c.send.disabled)
    c.input:SetText("Hello community")
    c.input.scripts.OnTextChanged()
    assert(not c.send.disabled)
    c.send.scripts.OnClick()
    assert(sentMessage[1]==60 and sentMessage[2]==2 and sentMessage[3]=="Hello community")
    c.input:SetText("Draft")
    assert(c.input:IsVisible() and c.search:IsVisible() and c.log:IsVisible())
    assert(c.memberList.scroll:IsVisible() and #c.memberList.rows==11)
    assert(c.memberList.rows[1]:IsShown() and c.memberList.rows[1].item.title=="Member 1" and focused==1)
    C_Club.GetMemberInfo=function(_,id) return {name="Member "..id,presence=id==1 and 3 or 4} end
    c:Refresh()
    assert(c.memberList.rows[1].item.title=="Member 2" and c.memberList.rows[1].item.sub:find("Away"))
    local options={}
    c.filter.menu(c.filter,{CreateRadio=function(_,name,_,choose) options[name]=choose end})
    options["Online only"]()
    assert(c.memberList.rows[1].item.title=="Member 2" and not c.memberList.rows[2]:IsShown())
    options["All members"]()
    c.search:SetText("MEMBER 1")
    c.search.scripts.OnTextChanged()
    assert(c.memberList.rows[1].item.sub:find("Offline") and not c.memberList.rows[2]:IsShown())
    assert(focused==1 and #c.log.lines==2 and c.input:GetText()=="Draft")
    assert(c.memberList.scroll:IsVisible() and c.search:IsVisible())
    selectChannel(1)
    assert(c.input:IsVisible() and c.input:GetText()=="" and focused==1 and c.stream==1)
    local count,reads=60,0
    C_Club.GetMessagesBefore=function(club,stream)
        reads=reads+1
        local lines={}
        for i=1,count do lines[i]=message(club,stream,i) end
        return lines
    end
    for i=1,50 do TestFire("CLUB_MESSAGE_ADDED",60,1) end
    TestAdvance(.1)
    assert(reads==1,"a burst should read the stream once")
    c.log:SetScrollOffset(6)
    count=61
    TestFire("CLUB_MESSAGE_ADDED",60,1)
    TestAdvance(.1)
    assert(c.log:GetScrollOffset()==7 and c.latest:IsVisible())
    c.latest.scripts.OnClick()
    assert(c.log:GetScrollOffset()==0 and not c.latest:IsVisible())
    c.search:SetText("")
    C_Club.GetClubMembers=function() return ids end
    c:Refresh()
    assert(#c.memberList.rows==11 and #c.memberList.items==48)
    c.memberList.scroll.GetVerticalScroll=function() return 44*37 end
    c.memberList.scroll.scripts.OnVerticalScroll()
    assert(c.memberList.rows[11].item==c.memberList.items[48])
    c.input:SetText("Private draft")
    locked=true
    update("ADDON_RESTRICTION_STATE_CHANGED")
    assert(c.club==nil and focused==0 and #c.log.lines==0 and c.send.disabled)
    assert(c.input:GetText()=="" and c.filter.disabled and c.sync.disabled)
    locked=false
    p:Switch("roster")
    assert(not c:IsShown() and focused==0)
    assert(p.search:IsVisible() and p.scroll:IsVisible() and p.divider:IsVisible())
    C_Club.GetSubscribedClubs=nil
    C_Club.GetClubMembers=function() return ids end
    C_Club.GetMemberInfo=function(id,i) assert(id==5);return roster[i] end
    print("Communities passed: selector, channels, history, message IDs, send, members and restrictions")
end
assert(not p.sideTabIDs.management)
assert(p:Switch("management")==false)
local leader=false
IsGuildLeader=function() return leader end
C_GuildInfo.IsGuildOfficer=function() return false end
leader=true
p:Refresh()
local native=assert(window.sideStrip.buttons["guild:management"])
assert(native:IsShown())
p:Switch("management")
leader=false
p:Refresh()
assert(p.view=="roster" and not native:IsShown())
leader=true
p:Refresh()
native.scripts.OnMouseUp(native,"LeftButton",true)
assert(p.management:IsVisible() and not f:IsShown() and f:GetParent()==UIParent)
update()
assert(not f:IsShown())
p:Switch("info")
do
    local oldMenu,oldGuild,oldMotd=MenuUtil,GetGuildInfo,C_GuildInfo.GetMOTD
    local allowed,saved=true,nil
    function GetGuildInfo() return "Guild" end
    function CanEditMOTD() return allowed end
    local message="original"
    C_GuildInfo.GetMOTD=function() return message end
    C_GuildInfo.SetMOTD=function(v) saved=v end
    MenuUtil={CreateContextMenu=function(owner,fn)
        fn(owner,{CreateButton=function(_,label,cb) if label=="Message of the Day" then cb() end end})
    end}
    p.edit.scripts.OnClick(p.edit)
    local commit=assert(p.editor.commit)
    allowed=false
    assert(commit("new") and not saved)
    allowed=true
    message="changed"
    assert(commit("new") and not saved)
    message="original"
    assert(not commit("new") and saved=="new")
    C_GuildInfo.GetMOTD=oldMotd
    MenuUtil,GetGuildInfo,CanEditMOTD=oldMenu,oldGuild,nil
    p.editor:Hide()
end
assert(not f:IsShown() and f:GetParent()==UIParent and f:GetScale()==.95 and f:IsToplevel())
local point,relative,_,x,y=f:GetPoint(1)
assert(point=="TOPLEFT" and relative==UIParent and x==32 and y==-25)
p:Switch("management")
assert(not f:IsShown() and f:GetParent()==UIParent)
p:Switch("roster")
chatTab.scripts.OnMouseUp(chatTab,"LeftButton",true)
assert(not f:IsShown() and f:GetParent()==UIParent and p.chat:IsVisible())
p:Switch("roster")
locked=true
p:Switch("management")
assert(not f:IsShown())
locked=false
p:Switch("roster")
f:Show()
p:Switch("management")
assert(f:GetParent()==UIParent and f:IsShown())
p:Switch("roster")
f:Hide()
p:Switch("management")
window:SelectTab("quests")
assert(not f:IsShown() and f:GetParent()==UIParent)
window:SelectTab("guild")
p:OpenSeparate()
assert(not opened and window.frame:IsShown())
GuildMicroButton={IsEnabled=function() return true end}
local kind,target,after=p:GuildClick("LeftButton")
assert(kind=="click" and target==GuildMicroButton)
f:Show()
after()
assert(not opened and not window.frame:IsShown())
f:Hide()
GuildMicroButton=nil
print("Guild passed: roster, ranks, embedded chat, history, permissions, separate management, muted accounts, tab changes and restoration")
