-- SPDX-License-Identifier: MIT
local _,private=...
local ui=private.Panels
function BazUI:SocialAvailable(id)
    local rules=Enum and Enum.GameRule
    local rule=rules and (id=="raid" and rules.DisableRaidGroups or id=="quick" and rules.DisableQuickJoin)
    return not rule or not C_GameRules or not C_GameRules.IsGameRuleActive(rule)
end
local modes={
    raid={"Raid roster","Group details","Manage raid",function() ToggleRaidFrame() end,"You aren't in a group."},
    channels={"Chat channels","Channel details","Manage channels",function() ToggleChannelFrame() end,"No joined channels."},
    quick={"Quick Join","Activities","Open Quick Join",function() OpenFriendsFrame(FRIEND_TAB_QUICK_JOIN) end,"No groups available."},
}
local function CanCheck()
    return not InCombatLockdown() and GetNumGroupMembers()>0 and
        (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player"))
end
local function Roster(items)
    for i=1,GetNumGroupMembers() do
        local name,rank,group,level,class,_,zone,online,dead=GetRaidRosterInfo(i)
        if not (issecretvalue and issecretvalue(name)) and name then
            local role=rank==2 and "Leader" or rank==1 and "Assistant" or "Member"
            local state=not online and "Offline" or dead and "Dead" or zone or "Online"
            items[#items+1]={key=name,title=name,rank=rank,group=group,sub=("Group %d   •   %s   •   %s"):format(group or 1,role,state),
                detail=("Level %s   •   %s"):format(level or "?",class or "")}
        end
    end
end
local function Channels(items)
    local data={GetChannelList()}
    for i=1,#data,3 do
        local id,name,disabled=data[i],data[i+1],data[i+2]
        items[#items+1]={key=id,title=id..". "..name,sub=disabled and "Disabled" or "Joined",
            detail=disabled and "Manage this channel to review its settings." or "Type /"..id.." followed by a message in chat."}
    end
end
local function Groups(items)
    if not C_SocialQueue then return end
    for _,guid in ipairs(C_SocialQueue.GetAllGroups() or {}) do
        local join=C_SocialQueue.GetGroupInfo(guid)
        local names={}
        for _,queue in ipairs(C_SocialQueue.GetGroupQueues(guid) or {}) do
            names[#names+1]=SocialQueueUtil_GetQueueName and SocialQueueUtil_GetQueueName(queue.queueData) or "Group activity"
        end
        if #names>0 then
            items[#items+1]={key=guid,title=names[1],join=join,sub=join and "Accepting requests" or "Unavailable",
                detail=#names>1 and table.concat(names,"\n",2) or "Open Quick Join to review roles and requests."}
        end
    end
end
local load={raid=Roster,channels=Channels,quick=Groups}
local function RaidMenu(owner,member,restricted)
    local function Resolve()
        if InCombatLockdown() or restricted() or not IsInRaid() or not CanCheck() then return end
        for i=1,GetNumGroupMembers() do
            local name,rank=GetRaidRosterInfo(i)
            if name==member.key then return i,rank end
        end
    end
    MenuUtil.CreateContextMenu(owner,function(_,menu)
        menu:CreateTitle(member.title)
        if member.rank~=2 and UnitIsGroupLeader("player") then
            menu:CreateButton(member.rank==1 and "Remove assistant" or "Make assistant",function()
                local i,rank=Resolve()
                if not i or rank~=member.rank or not UnitIsGroupLeader("player") then return end
                if rank==1 then C_PartyInfo.DemoteAssistant(member.key,true)
                else C_PartyInfo.PromoteToAssistant(member.key,true) end
            end)
        end
        local groups=menu:CreateButton("Move to group")
        for group=1,8 do
            if group~=member.group then
                groups:CreateButton("Group "..group,function()
                    local i=Resolve()
                    if i then SetRaidSubgroup(i,group) end
                end)
            end
        end
    end)
end
function private.BuildSocialTools(page,left,right,restricted)
    local a,b=ui.Panel(page,left),ui.Panel(page,right)
    local tools={list=ui.List(a,568,68,32)}
    local heading=ui.Label(a,"GameFontNormalLarge","TOP",0,-17,530,"CENTER")
    local title=ui.Label(b,"GameFontNormalLarge","TOP",0,-17,510,"CENTER")
    local name=ui.Label(b,"GameFontNormalLarge","TOP",0,-134,510,"CENTER")
    local state=ui.Label(b,"GameFontHighlight","TOP",0,-176,510,"CENTER")
    local detail=ui.Label(b,"GameFontHighlight","TOP",0,-218,500,"CENTER")
    detail:SetWordWrap(true)
    detail:SetHeight(175)
    detail:SetJustifyV("TOP")
    local open=ui.Button(b,"Manage",198,"BOTTOM",0,42,function()
        if InCombatLockdown() or restricted() then return end
        local mode=modes[tools.active]
        if mode then BazUI.Window:Hide(); mode[4]() end
    end)
    tools.ready=ui.Button(b,"Ready check",170,"BOTTOM",0,80,function()
        if tools.active=="raid" and not restricted() and CanCheck() then C_PartyInfo.DoReadyCheck() end
    end)
    tools.manage=ui.Button(b,"Member options",198,"BOTTOM",0,118,function(owner)
        if restricted() or InCombatLockdown() or not tools.member then return end
        local m=tools.member
        if tools.active=="raid" and CanCheck() then
            if IsInRaid() then RaidMenu(owner,m,restricted)
            elseif UnitIsGroupLeader("player") then C_PartyInfo.ConvertToRaid() end
        elseif tools.active=="quick" and C_SocialQueue.GetGroupInfo(m.key) then
            for _,queue in ipairs(C_SocialQueue.GetGroupQueues(m.key) or {}) do
                if queue.queueData.queueType=="lfglist" then
                    if LFGListApplicationDialog_Show and LFGListApplicationDialog then
                        LFGListApplicationDialog_Show(LFGListApplicationDialog,queue.queueData.lfgListID)
                    else OpenFriendsFrame(FRIEND_TAB_QUICK_JOIN) end
                    return
                end
            end
            if QuickJoinRoleSelectionFrame then QuickJoinRoleSelectionFrame:ShowForGroup(m.key)
            else OpenFriendsFrame(FRIEND_TAB_QUICK_JOIN) end
        end
    end)
    tools.channel=CreateFrame("EditBox",nil,b,"InputBoxTemplate")
    tools.channel:SetSize(278,24)
    tools.channel:SetPoint("BOTTOM",-65,110)
    tools.channel:SetAutoFocus(false)
    tools.channel:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    ui.Label(tools.channel,"GameFontNormal","TOPLEFT",0,23,260):SetText("Channel name")
    tools.join=ui.Button(b,"Join",110,"BOTTOM",155,110,function()
        if restricted() or InCombatLockdown() or tools.active~="channels" then return end
        local text=(tools.channel:GetText() or ""):match("^%s*(.-)%s*$")
        if text~="" then
            JoinPermanentChannel(text,nil,DEFAULT_CHAT_FRAME:GetID(),1)
            tools.channel:ClearFocus()
        end
    end)
    tools.leave=ui.Button(b,"Leave channel",198,"BOTTOM",0,76,function()
        if tools.active~="channels" or not tools.member or restricted() or InCombatLockdown() then return end
        local id,channel=GetChannelName(tools.member.key)
        if id==tools.member.key and channel and id..". "..channel==tools.member.title then LeaveChannelByName(channel) end
    end)
    function tools:Show(id)
        self.channel:ClearFocus()
        self.active=modes[id] and id
        self.choice=nil
        a:SetShown(self.active~=nil)
        b:SetShown(self.active~=nil)
        return self.active~=nil
    end
    local function Select(item)
        tools.choice=item.key
        tools:Refresh()
    end
    function tools:Refresh(reset)
        local mode=modes[self.active]
        local blocked=restricted() or InCombatLockdown()
        local items={}
        if not blocked then load[self.active](items) end
        local selected=items[1]
        for _,item in ipairs(items) do
            item.click=Select
            if item.key==self.choice then selected=item end
        end
        if selected then selected.selected=true end
        self.member=selected
        local channels=self.active=="channels"
        self.channel:SetShown(channels and not blocked)
        self.join:SetShown(channels and not blocked)
        self.leave:SetShown(channels and selected~=nil)
        local raid=self.active=="raid"
        self.manage:SetShown(selected~=nil and (raid or self.active=="quick"))
        self.manage:SetText(raid and (IsInRaid and IsInRaid() and "Member options" or "Convert to raid") or "Request to join")
        self.manage:SetEnabled(not blocked and selected~=nil and (raid and CanCheck() or selected.join==true))
        self.list:Set(items,reset)
        heading:SetText(mode[1].."   ("..#items..")")
        title:SetText(mode[2])
        name:SetText(selected and selected.title or blocked and "Temporarily unavailable" or mode[5])
        state:SetText(selected and selected.sub or "")
        detail:SetText(selected and selected.detail or "")
        open:SetText(mode[3])
        open:SetEnabled(not blocked)
        self.ready:SetShown(self.active=="raid")
        self.ready:SetEnabled(self.active=="raid" and not blocked and CanCheck())
    end
    return tools
end
