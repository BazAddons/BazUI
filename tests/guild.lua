local window=BazUI.Window
function date() return "12:34" end
local now=1770000000
function GetServerTime() return now end
function GetRealmName() return "Realm" end
function ScrollUtil.InitScrollingMessageFrameWithScrollBar(log,bar)
    log.lines,log.records={},{}
    function log:AddMessage(text,r,g,b,line)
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
    function log:SetScrollOffset(n) self.offset=n; self:scrollChanged(n) end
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
assert(BazUIGuildHistory.lines[1].text=="Before opening BazUI")
joined=false
TestFire("PLAYER_GUILD_UPDATE","player")
assert(not BazUIGuildHistory)
BazUI:OpenTab("guild")
local p=window.pages.guild
assert(p.empty:IsShown() and not p.flag:IsShown() and #p.results==0)
joined=true
update("PLAYER_GUILD_UPDATE")
assert(p.guild=="Test" and #p.results==48 and p.flag:IsShown() and requests==1)
assert(p.selected==p.results[1] and p.selected.name=="Player02-Realm")
assert(p.blocks[1].text:GetText()=="Raid tonight")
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
p.whisper.scripts.OnClick()
assert(whisper=="Player46-Realm")
p.search:SetText("player12")
p.search.scripts.OnTextChanged()
assert(#p.results==1 and p.selected.level==12)
roster[12].presence=3
update("CLUB_MEMBER_PRESENCE_UPDATED")
assert(#p.results==0 and not p.whisper:IsShown())
roster[3].guildRank="Assistant Leader"
roster[3].guildRankOrder=3
update()
local tab=window.sideStrip.buttons["guild:info"]
tab.scripts.OnMouseUp(tab,"LeftButton",true)
assert(p.view=="info" and #p.results==3 and p.results[2].count==23)
assert(p.blocks[2].text:GetText()=="Welcome!")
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
local chatFont=BazUI.Theme.FontObject("GameFontHighlight")
assert(chatFont and chat.log.fontObject==chatFont and chat.input.fontObject==chatFont)
assert(p.view=="chat" and not opened and chat:IsVisible())
assert(#chat.log.lines==1 and chat.log.lines[1]:find("Earlier"))
chat.input:SetText("Hello")
chat.input.scripts.OnEnterPressed()
assert(sent[1]=="Hello" and #chat.log.lines==1 and chat.input:GetText()=="")
TestFire("CHAT_MSG_GUILD","Hello","Me")
assert(#chat.log.lines==2)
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
assert(#sent==1 and #chat.log.lines==0 and chat.send.disabled)
locked=false
update()
assert(#chat.log.lines==2)
p:Switch("roster")
for i=1,5005 do TestFire("CHAT_MSG_GUILD","Line "..i,"Friend") end
assert(#BazUIGuildHistory.lines==5000)
-- Simulate reloading the persisted array and oldest slot.
BazUIGuildHistory={guild=BazUIGuildHistory.guild,first=BazUIGuildHistory.first,lines={unpack(BazUIGuildHistory.lines)}}
local chatTab=window.sideStrip.buttons["guild:chat"]
chatTab.scripts.OnMouseUp(chatTab,"LeftButton",true)
assert(#chat.log.lines==100 and chat.log.lines[1]:find("Line 4906$"))
assert(chat.log.lines[100]:find("Line 5005$"))
chat.log:scrollChanged(1)
assert(#chat.log.lines==100)
chat.log:scrollChanged(70)
assert(#chat.log.lines==200 and chat.log.lines[1]:find("Line 4806$"))
TestFire("CHAT_MSG_GUILD","Line 5006","Friend")
for i=1,49 do chat.log:scrollChanged(chat.log:GetMaxScrollRange()) end
assert(#chat.log.lines==5000)
for i,text in ipairs(chat.log.lines) do assert(text:match("Line (%d+)$")==tostring(i+6)) end
chat.clear.scripts.OnClick(chat.clear)
assert(#chat.log.lines==5000)
chat.clear.scripts.OnClick(chat.clear)
assert(#chat.log.lines==0)
TestFire("CHAT_MSG_GUILD","First guild","Friend")
local originalGuild=GetGuildInfo
function GetGuildInfo() return "Other Guild" end
update("PLAYER_GUILD_UPDATE")
assert(#chat.log.lines==0 and #BazUIGuildHistory.lines==0)
GetGuildInfo=originalGuild
update("PLAYER_GUILD_UPDATE")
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
    assert(#log.lines==1 and fetches==1 and focused==1)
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
    assert(sent[2]=="Guild only" and #sent==2)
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
    chat.clear.scripts.OnClick(chat.clear)
    chat.clear.scripts.OnClick(chat.clear)
    assert(#log.lines==0 and #BazUIGuildHistory.lines==0)
    for _,id in ipairs({81,81,82}) do
        TestFire("CHAT_MSG_GUILD","Repeat","Friend","","","","",0,0,"",0,id)
    end
    assert(#BazUIGuildHistory.lines==2)
    chat.clear.scripts.OnClick(chat.clear)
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
local native=window.sideStrip.buttons["guild:community"]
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
p:Switch("community")
assert(not f:IsShown() and f:GetParent()==UIParent)
p:Switch("roster")
chatTab.scripts.OnMouseUp(chatTab,"LeftButton",true)
assert(not f:IsShown() and f:GetParent()==UIParent and p.chat:IsVisible())
p:Switch("roster")
locked=true
p:Switch("community")
assert(not f:IsShown())
locked=false
p:Switch("roster")
f:Show()
p:Switch("community")
assert(f:GetParent()==UIParent and f:IsShown())
p:Switch("roster")
f:Hide()
p:Switch("community")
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
