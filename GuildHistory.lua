-- SPDX-License-Identifier: MIT
local _, private = ...
local Cache = {pageSize=100}
private.GuildHistory=Cache

local function Safe(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end

function Cache.Limit()
    return math.max(100,math.min(5000,tonumber(BazUI:Get("guildHistoryLimit")) or 5000))
end

function Cache.LineAt(h,index)
    return h.lines[(h.first+index-2)%h.limit+1]
end

local Repair
local checked=setmetatable({},{__mode="k"})
function Cache.Get(key)
    local h=BazUIGuildHistory
    if type(h)~="table" or h.guild~=key or type(h.lines)~="table" then
        h={guild=key,lines={}}
        BazUIGuildHistory=h
    end
    h.first,h.limit=h.first or 1,h.limit or 5000
    if not checked[h] then Repair(h); checked[h]=true end
    local limit=Cache.Limit()
    if h.limit~=limit then
        local lines={}
        for i=math.max(1,#h.lines-limit+1),#h.lines do lines[#lines+1]=Cache.LineAt(h,i) end
        h.first,h.limit,h.lines=1,limit,lines
    end
    return h
end

function Cache.Append(h,line)
    if #h.lines==h.limit then
        h.lines[h.first]=line
        h.first=h.first%h.limit+1
    else
        h.lines[#h.lines+1]=line
    end
end

-- Save microseconds as digits so SavedVariables number formatting cannot
-- collapse two different message IDs into the same timestamp.
local function Convert(m)
    local id=Safe(m.messageId)
    if not id or not Safe(id.epoch) or not Safe(id.position) then return end
    local seconds=math.floor(id.epoch/1000000)
    local author=Safe(m.author)
    local text=Safe(m.content)
    if Safe(m.destroyed) then text="[Message deleted]" end
    if not text then return end
    return {epoch=("%.0f"):format(id.epoch),position=id.position,
        stamp=date("%m/%d %H:%M",seconds),author=author and Safe(author.name) or "Unknown",
        text=text,seconds=seconds,edited=Safe(m.edited) and not m.destroyed or nil}
end

local function Before(a,b)
    if a.epoch~=b.epoch then return a.epoch<b.epoch end
    return a.position<b.position
end

local function Matches(raw,line)
    if raw.text~=line.text then return false end
    if raw.author~=line.author then
        if raw.author:find("-",1,true) and line.author:find("-",1,true) then return false end
        if raw.author:match("^[^-]+")~=line.author:match("^[^-]+") then return false end
    end
    if raw.seconds then return math.abs(raw.seconds-line.seconds)<=5 end
    return raw.stamp==line.stamp or raw.stamp==line.stamp:sub(-5)
end

-- A historical page can already contain a live event before its guild
-- counterpart arrives. Pair a local line with at most one server ID.
Repair=function(h)
    local ordered,byText,removed,ids={},{},{},{}
    for i=1,#h.lines do
        local line=Cache.LineAt(h,i)
        ordered[i]=line
        if line.epoch then
            local id=line.epoch..":"..line.position
            if ids[id] then removed[ids[id]]=true end
            ids[id]=line
        else
            local bucket=byText[line.text] or {}
            byText[line.text]=bucket
            bucket[#bucket+1]=line
        end
    end
    for _,line in ipairs(ordered) do
        local bucket=byText[line.text]
        if line.epoch and not removed[line] and not line.paired and bucket then
            for j,raw in ipairs(bucket) do
                if Matches(raw,line) then
                    line.paired,removed[raw]=true,true
                    table.remove(bucket,j)
                    break
                end
            end
        end
    end
    if next(removed) then
        h.lines,h.first={},1
        for _,line in ipairs(ordered) do if not removed[line] then Cache.Append(h,line) end end
    end
end

-- The guild chat event and the club stream event can arrive in either order.
-- Consume only one counterpart per ID, never all identical messages.
local echoes=setmetatable({},{__mode="k"})
function Cache.IsEcho(h,line)
    for i=#h.lines,1,-1 do
        local stored=Cache.LineAt(h,i)
        if not stored.seconds or stored.seconds<line.seconds-5 then break end
        if echoes[stored] and not stored.paired and Matches(line,stored) then
            stored.paired=true
            echoes[stored]=nil
            return true
        end
    end
    return false
end

local function Live(h,message,chat)
    local line=Convert(message)
    if not line or (h.cleared and line.seconds<=h.cleared) then return end
    local last=Cache.LineAt(h,#h.lines)
    for i=#h.lines,1,-1 do
        local stored=Cache.LineAt(h,i)
        if not stored.seconds or stored.seconds<line.seconds-5 then break end
        if stored.epoch==line.epoch and stored.position==line.position then return end
        if not stored.epoch and Matches(stored,line) then
            for k,v in pairs(line) do stored[k]=v end
            stored.paired=true
            return
        end
    end
    if last and last.epoch and Before(line,last) then return false end
    echoes[line]=true
    Cache.Append(h,line)
    chat:Append(line)
end

-- Both GetMessagesBefore and the saved cache are chronological. The API
-- includes the cursor. Replace identical IDs, including edits and removals.
local function Merge(h,messages)
    local incoming,byID,raw={},{},{}
    for _,message in ipairs(messages) do
        local line=Convert(message)
        if line and (not h.cleared or line.seconds>h.cleared) then
            local id=line.epoch..":"..line.position
            if not byID[id] then byID[id]=#incoming+1 end
            incoming[byID[id]]=line
        end
    end
    if #incoming==0 then return false end
    local old,skip={},{}
    for i=1,#h.lines do
        local line=Cache.LineAt(h,i)
        if line.epoch then
            local id=line.epoch..":"..line.position
            if byID[id] then
                skip[line]=true
                incoming[byID[id]].paired=line.paired
            end
        else
            local bucket=raw[line.text] or {}
            raw[line.text]=bucket
            bucket[#bucket+1]=line
        end
        old[i]=line
    end
    for _,line in ipairs(incoming) do
        local bucket=raw[line.text]
        if bucket and not line.paired then
            for i,candidate in ipairs(bucket) do
                if Matches(candidate,line) then
                    skip[candidate]=true
                    line.paired=true
                    table.remove(bucket,i)
                    break
                end
            end
        end
    end
    local now=GetServerTime()
    for _,line in ipairs(incoming) do
        if not line.paired and math.abs(line.seconds-now)<=5 then echoes[line]=true end
    end
    local j=1
    h.lines,h.first={},1
    for _,line in ipairs(old) do
        if not skip[line] then
            while j<=#incoming do
                local nextLine=incoming[j]
                if line.epoch then
                    if not Before(nextLine,line) then break end
                elseif not line.seconds or nextLine.seconds>line.seconds then break end
                Cache.Append(h,nextLine)
                j=j+1
            end
            Cache.Append(h,line)
        end
    end
    for i=j,#incoming do Cache.Append(h,incoming[i]) end
    return true
end

local function Stream()
    if not (C_Club and C_Club.IsEnabled() and C_Club.GetMessageRanges and C_Club.GetMessagesBefore and
        C_Club.IsSubscribedToStream and C_Club.RequestMoreMessagesBefore and
        CommunitiesUtil and CommunitiesUtil.FindGuildStreamByType and Enum.ClubStreamType) then return end
    if BNConnected and not BNConnected() then return end
    local club,stream=CommunitiesUtil.FindGuildStreamByType(Enum.ClubStreamType.Guild)
    if club and stream and C_Club.IsSubscribedToStream(club,stream) then return club,stream end
end

local function Earlier(a,b)
    return a.epoch<b.epoch or (a.epoch==b.epoch and a.position<b.position)
end

function Cache.Attach(chat,chatGuild)
    local session
    local function Current(s)
        if not s or s~=session or not chat:IsVisible() or chatGuild()~=s.key then return false end
        local club,stream=Stream()
        return club==s.club and stream==s.stream
    end
    function chat:StopHistory()
        local s=session
        session=nil
        if s and s.focused then C_Club.UnfocusStream(s.club,s.stream) end
    end
    function chat:SendGuildMessage(text)
        if Current(session) then
            C_Club.SendMessage(session.club,session.stream,text)
        else
            local send=C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
            send(text,"GUILD")
        end
    end
    local Request
    local function Receive(s)
        if not Current(s) then return end
        s.waiting=nil
        local cursor=s.cursor
        local newest=cursor
        if not newest then
            local ranges=C_Club.GetMessageRanges(s.club,s.stream)
            local r=ranges and ranges[#ranges]
            if not r or Earlier(r.newestMessageId,r.oldestMessageId) then return end
            newest=r.newestMessageId
        end
        local messages=C_Club.GetMessagesBefore(s.club,s.stream,newest,Cache.pageSize)
        if not messages or not messages[1] then return end
        local first=messages[1].messageId
        if cursor and not Earlier(first,cursor) then s.done=true; return end
        s.cursor=first
        local h=Cache.Get(s.key)
        if Merge(h,messages) then chat:DisplayHistory(h,s.expand) end
        if not cursor then C_Club.AdvanceStreamViewMarker(s.club,s.stream) end
        s.expand=false
        s.done=(h.cleared and first.epoch/1000000<h.cleared+1)
            or C_Club.IsBeginningOfStream(s.club,s.stream,first)
        -- Bridge an offline gap before switching to scroll-driven loading.
        local gap=s.target and Earlier(s.target,first)
        local shortPage=#h.lines<Cache.pageSize
        if (gap or shortPage) and not s.done and s.pages*(Cache.pageSize-1)<h.limit then
            C_Timer.After(.1,function() if Current(s) then Request(s) end end)
        else
            s.target=nil
        end
    end
    Request=function(s)
        if s.waiting or s.done or not Current(s) then return end
        s.pages=s.pages+1
        local ticket={}
        s.waiting=ticket
        local ready=C_Club.RequestMoreMessagesBefore(s.club,s.stream,s.cursor,Cache.pageSize)
        if ready and s.waiting==ticket then Receive(s)
        elseif s.waiting==ticket then
            C_Timer.After(10,function()
                if session==s and s.waiting==ticket then s.waiting=nil; s.target=nil end
            end)
        end
    end
    function chat:MoreHistory(expand)
        if session and not session.waiting and not session.target then
            session.expand=expand
            Request(session)
        end
    end
    function chat:SyncHistory()
        if not self.key or not self:IsVisible() then self:StopHistory(); return end
        local club,stream=Stream()
        if session and session.key==self.key and session.club==club and session.stream==stream then return end
        self:StopHistory()
        if not club then return end
        local h=Cache.Get(self.key)
        local s={key=self.key,club=club,stream=stream,pages=0}
        for i=#h.lines,1,-1 do
            local line=Cache.LineAt(h,i)
            if line.epoch then
                s.target={epoch=tonumber(line.epoch),position=line.position}
                break
            end
            if not s.target and line.seconds then s.target={epoch=line.seconds*1000000,position=0} end
        end
        session=s
        s.focused=C_Club.FocusStream(club,stream)
        local ranges=C_Club.GetMessageRanges(club,stream)
        local r=ranges and ranges[#ranges]
        if r and not Earlier(r.newestMessageId,r.oldestMessageId) then
            s.pages=1
            Receive(s)
        else
            Request(s)
        end
    end
    chat:RegisterEvent("CLUB_MESSAGE_HISTORY_RECEIVED")
    chat:RegisterEvent("CLUB_MESSAGE_UPDATED")
    chat:RegisterEvent("CLUB_MESSAGE_ADDED")
    chat:SetScript("OnEvent",function(_,event,club,stream,id)
        local s=session
        if not s or s.club~=club or s.stream~=stream or not Current(s) then return end
        if event=="CLUB_MESSAGE_HISTORY_RECEIVED" then
            if s.waiting then Receive(s) end
            return
        end
        local message=C_Club.GetMessageInfo(club,stream,id)
        if not message then return end
        local h=Cache.Get(s.key)
        if event=="CLUB_MESSAGE_ADDED" then
            C_Club.AdvanceStreamViewMarker(club,stream)
            if Live(h,message,chat)~=false then return end
        end
        if Merge(h,{message}) then chat:DisplayHistory(h,false) end
    end)
end
