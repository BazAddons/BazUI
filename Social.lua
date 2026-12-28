-- SPDX-License-Identifier: MIT
local _,private=...
local host,ui=BazUI,private.Panels
local Label=ui.Label
local views={
    {id="friends",title="Friends",icon="Interface\\Icons\\INV_Misc_GroupLooking"},
    {id="raid",title="Raid",icon=132486},
    {id="channels",title="Chat Channels",icon=2056011},
    {id="quick",title="Quick Join",icon=134148},
    {id="finder",title="Dungeon Finder",icon="Interface\\ICONS\\INV_SideTab_GroupFinder_c60",iconInset=.03125},
    {id="ignored",title="Ignored Players",icon="Interface\\Icons\\Spell_Shadow_ConeOfSilence"},
}
local filters={"All","Online","Same zone","Within 5 levels","Favorites"}
local classTokens={}
for _,names in ipairs({LOCALIZED_CLASS_NAMES_MALE or {},LOCALIZED_CLASS_NAMES_FEMALE or {}}) do
    for token,name in pairs(names) do classTokens[name]=token end
end
local function Restricted()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end
local function Read(v)
    if not (issecretvalue and issecretvalue(v)) then return v end
end
local Button=ui.Button

local function Directory(ignored)
    local list={}
    if Restricted() then return list end
    local api=C_FriendList
    if ignored then
        for i=1,api.GetNumIgnores() or 0 do
            local name=Read(api.GetIgnoreName(i))
            if name then list[#list+1]={key=name,name=name,ignored=true,status="Ignored",search=name:lower()} end
        end
        return list
    end
    local zone,level=Read(GetRealZoneText()),Read(UnitLevel("player"))
    local function Add(m)
        if not m.name or m.name=="" then return end
        m.status=not m.online and "Offline" or m.dnd and "Busy" or m.afk and "Away" or "Online"
        m.classToken=m.classToken or classTokens[m.class]
        m.here=m.online and m.localGame and zone and zone~="" and zone==m.zone or false
        m.near=m.online and m.localGame and m.level and level and m.level>0 and math.abs(level-m.level)<=5 or false
        m.matches={true,m.online,m.here,m.near,m.favorite}
        m.search=table.concat({m.name,m.character or "",m.class or "",m.zone or "",m.realm or "",
            m.note or "",m.source}," "):lower()
        list[#list+1]=m
    end
    if not api.IsLegacyFriendSystemEnabled or api.IsLegacyFriendSystemEnabled() then
        for i=1,api.GetNumFriends() or 0 do
            local f=api.GetFriendInfoByIndex(i)
            if f and Read(f.name) then
                Add({name=f.name,key="wow:"..f.name,source="WoW",guid=Read(f.guid),localGame=true,
                    class=Read(f.className),level=Read(f.level),zone=Read(f.area),online=Read(f.connected),
                    note=Read(f.notes),afk=Read(f.afk),dnd=Read(f.dnd)})
            end
        end
    end
    if C_BattleNet and BNConnected() then
        for i=1,BNGetNumFriends() or 0 do
            local a=C_BattleNet.GetFriendAccountInfo(i)
            if a and Read(a.bnetAccountID) and Read(a.accountName) then
                local g=a.gameAccountInfo or {}
                local wow=Read(g.clientProgram)==BNET_CLIENT_WOW
                local online=Read(g.isOnline) and not Read(g.isAppearOffline)
                Add({name=BNet_GetBNetAccountName and BNet_GetBNetAccountName(a) or a.accountName,
                    key="bn:"..a.bnetAccountID,bnet=a.bnetAccountID,account=a.accountName,tag=Read(a.battleTag),
                    source="Battle.net",online=online,localGame=wow and Read(g.wowProjectID)==WOW_PROJECT_ID,
                    favorite=Read(a.isFavorite),afk=Read(a.isAFK) or Read(g.isGameAFK),
                    dnd=Read(a.isDND) or Read(g.isGameBusy),note=Read(a.note),broadcast=Read(a.customMessage),
                    character=online and Read(g.characterName),class=wow and Read(g.className),
                    classToken=wow and Read(g.classFilename),
                    level=wow and Read(g.characterLevel),realm=wow and Read(g.realmName),
                    zone=wow and Read(g.areaName),activity=online and Read(g.richPresence)})
            end
        end
    end
    table.sort(list,function(a,b)
        if (not not a.online)~=(not not b.online) then return not not a.online end
        if (not not a.favorite)~=(not not b.favorite) then return not not a.favorite end
        if a.name==b.name then return a.key<b.key end
        return a.name<b.name
    end)
    return list
end

local function More(m)
    if not m or m.ignored or Restricted() then return end
    if m.bnet then
        FriendsFrame_ShowBNDropdown(m.account,m.online,nil,nil,nil,1,m.bnet,nil,nil,nil,nil,m.tag)
    else
        FriendsFrame_ShowDropdown(m.name,m.online,nil,nil,nil,1,nil,nil,nil,nil,m.guid)
    end
end
local function InviteIndex(m)
    if not m.bnet or not CanGroupWithAccount or not CanGroupWithAccount(m.bnet) then return end
    -- Battle.net changes indices as friends come online. Verify the live ID.
    local i=BNGetFriendIndex(m.bnet)
    local a=i and C_BattleNet.GetFriendAccountInfo(i)
    if a and a.bnetAccountID==m.bnet then return i end
end
local function InviteLabel(m)
    if not m or not m.online or m.ignored or Restricted() or InCombatLockdown() then return end
    if not m.bnet then
        if not UnitInParty(m.name) and not UnitInRaid(m.name) then return "Invite" end
        return
    end
    local i=InviteIndex(m)
    if not i then return end
    local kind=FriendsFrame_GetDisplayedInviteTypeAndGuid(i)
    if kind and kind:find("^REQUEST_INVITE") then return "Request to Join",i end
    if kind and kind:find("^SUGGEST_INVITE") then return "Suggest Invite",i end
    return "Invite",i
end
local function Summary(m)
    if m.ignored then return "Ignored player" end
    if not m.online then return m.source end
    local parts={}
    if m.character and m.character~="" then parts[#parts+1]=m.character end
    if m.class and m.class~="" then parts[#parts+1]=(m.level and m.level.." " or "")..m.class end
    local place=m.zone or m.activity
    if place and place~="" then parts[#parts+1]=place end
    return #parts>0 and table.concat(parts,"  •  ") or m.source
end

local ROW=50
local function Paint(page)
    local offset=math.floor((page.scroll:GetVerticalScroll() or 0)/ROW)
    for i,row in ipairs(page.rows) do
        local m=page.results[offset+i]
        row.entry=m
        row:SetShown(m~=nil)
        if m then
            row:SetPoint("TOPLEFT",0,-(offset+i-1)*ROW)
            private.Panels.PaintRow(row.bg,offset+i,m==page.selected)
            row.dot:SetTexture(m.ignored and views[3].icon or not m.online and FRIENDS_TEXTURE_OFFLINE
                or m.dnd and FRIENDS_TEXTURE_DND or m.afk and FRIENDS_TEXTURE_AFK or FRIENDS_TEXTURE_ONLINE)
            row.title:SetText((m.favorite and "|A:PetJournal-FavoritesIcon:14:14|a " or "")..m.name)
            if m.bnet then row.title:SetTextColor(.39,.81,1)
            else row.title:SetTextColor(1,.83,.18) end
            row.line:SetText(Summary(m))
            row.state:SetText(m.here and m.status=="Online" and "Same zone" or m.status)
            row.state:SetTextColor(m.online and .5 or .65,m.online and 1 or .62,.51)
            row:SetAlpha((m.online or m.ignored or m==page.selected) and 1 or .65)
        end
    end
    local m=page.selected
    page.actions:SetShown(m~=nil and not m.ignored)
    if m and not m.ignored then
        local label=InviteLabel(m)
        page.invite:SetText(label or "Invite")
        page.invite:SetEnabled(label~=nil)
        page.whisper:SetEnabled(not not (m.online or m.bnet))
    end
    page.profile:SetShown(m~=nil)
    page.prompt:SetShown(not m)
    if not m then return end
    local icon=m.ignored and views[3].icon or m.bnet and "Interface\\FriendsFrame\\Battlenet-Portrait"
        or views[1].icon
    local atlas=m.classToken and GetClassAtlas and GetClassAtlas(m.classToken)
    if atlas and C_Texture.GetAtlasInfo(atlas) then page.icon:SetAtlas(atlas)
    else page.icon:SetTexture(icon); page.icon:SetTexCoord(0,1,0,1) end
    page.person:SetText(m.name)
    local color=m.classToken and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.classToken]
    if color then page.person:SetTextColor(color.r,color.g,color.b)
    else page.person:SetTextColor(1,.82,0) end
    page.about:SetText(m.ignored and "Ignored player" or m.source.."  •  "..m.status..
        (m.here and "  •  |cff87ee77Same zone|r" or ""))
    page.place:SetText(m.ignored and "Manage this player through your ignore list." or
        Summary(m)..(m.realm and m.realm~="" and "\n"..m.realm or ""))
    page.broadcast:SetText(m.broadcast or "")
    page.noteTitle:SetText(m.ignored and "" or "Friend Note")
    page.note:SetText(m.note and m.note~="" and m.note or m.ignored and "" or "No note yet.")
end

local function Filter(page,reset)
    local ignored=page.view=="ignored"
    local query=(page.search:GetText() or ""):lower():match("^%s*(.-)%s*$")
    local results,counts,selected={},{0,0,0,0,0}
    for _,m in ipairs(page.entries) do
        if m.search:find(query,1,true) then
            if not ignored then
                for i=1,#filters do if m.matches[i] then counts[i]=counts[i]+1 end end
            end
            if ignored or m.matches[page.filter] then
                results[#results+1]=m
                if m.key==page.choice then selected=m end
            end
        end
    end
    page.results=results
    page.selected=selected or results[1]
    for i,b in ipairs(page.filters) do
        b:SetShown(not ignored)
        b.title:SetText(filters[i].."  "..counts[i])
        b.line:SetShown(page.filter==i)
    end
    page.body:SetHeight(math.max(1,#results*ROW))
    if reset then page.scroll:SetVerticalScroll(0) end
    page.empty:SetShown(#results==0)
    page.empty:SetText(Restricted() and "Social data is temporarily restricted." or
        #page.entries>0 and "No matches. Try another filter or search." or
        ignored and "Your ignore list is empty." or "No friends to show yet.")
    Paint(page)
end

function host.BuildSocialPage(page)
    local left,right = private.Panels.Split(page,616)
    page.left=left
    page.tools=private.BuildSocialTools(page,left,right,Restricted)
    page.view,page.filter,page.entries,page.results="friends",1,{},{}
    private.BuildFinder(page,right,Restricted)
    page.title=Label(left,"GameFontNormalLarge","TOPLEFT",20,-17,270)
    local search = private.Panels.Search(left,278)
    page.search=search
    page.filters,page.rows={},{}
    local x=14
    for i,w in ipairs({85,105,126,151,119}) do
        local b=CreateFrame("Button",nil,left)
        b:SetSize(w,30)
        b:SetPoint("TOPLEFT",x,-61)
        b.title=Label(b,"GameFontHighlight","CENTER",0,1,w,"CENTER")
        b.line=b:CreateTexture(nil,"ARTWORK")
        b.line:SetColorTexture(1,.78,.03,1)
        b.line:SetPoint("BOTTOMLEFT",5,0)
        b.line:SetPoint("BOTTOMRIGHT",-5,0)
        b.line:SetHeight(2)
        b:SetScript("OnClick",function() page.filter=i; Filter(page,true) end)
        page.filters[i]=b
        x=x+w
    end
    page.scroll,page.body=ui.Scroll(left,568,98,100)
    page.empty=Label(left,"GameFontHighlight","CENTER",0,0,520,"CENTER")
    for i=1,11 do
        local row=CreateFrame("Button",nil,page.body)
        row:SetSize(568,ROW-2)
        row.bg=row:CreateTexture(nil,"BACKGROUND")
        row.bg:SetAllPoints()
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        row.dot=row:CreateTexture(nil,"ARTWORK")
        row.dot:SetSize(17,17)
        row.dot:SetPoint("LEFT",9,0)
        row.title=Label(row,"GameFontHighlight","LEFT",35,9,392)
        row.line=Label(row,"GameFontHighlightSmall","LEFT",35,-10,502)
        row.line:SetTextColor(.81,.76,.67)
        row.state=Label(row,"GameFontHighlightSmall","RIGHT",-12,9,113,"RIGHT")
        row:RegisterForClicks("LeftButtonUp","RightButtonUp")
        row:SetScript("OnClick",function(self,button)
            if not self.entry then return end
            page.choice,page.selected=self.entry.key,self.entry
            Paint(page)
            if button=="RightButton" then More(self.entry) end
        end)
        page.rows[i]=row
    end
    page.scroll:HookScript("OnVerticalScroll",function() Paint(page) end)
    local gap,step=12,184
    local width=step-gap
    page.actions=CreateFrame("Frame",nil,left)
    page.actions:SetPoint("BOTTOM",0,52)
    page.actions:SetSize(3*step-gap,24)
    page.whisper=Button(page.actions,"Whisper",width,"CENTER",-step,0,function()
        local m=page.selected
        if not m or Restricted() then return end
        if m.bnet then ChatFrameUtil.SendBNetTell(m.account)
        elseif m.online then ChatFrameUtil.SendTell(m.name) end
    end)
    page.invite=Button(page.actions,"Invite",width,"CENTER",0,0,function(self)
        local m=page.selected
        local label,index=InviteLabel(m)
        if not label or label~=self:GetText() then Paint(page); return end
        if index then FriendsFrame_BattlenetInviteByIndex(index)
        else C_PartyInfo.InviteUnit(m.name) end
    end)
    Button(page.actions,"More",width,"CENTER",step,0,function() More(page.selected) end)
    page.add=Button(left,"Add Friend",width,"BOTTOM",-step,16,function()
        if Restricted() then return end
        if page.view=="ignored" then StaticPopup_Show("ADD_IGNORE")
        else AddFriendFrame_Show() end
    end)
    page.social=Button(left,"Friend Requests",width,"BOTTOM",0,16,function()
        if InCombatLockdown() then return end
        host.Window:Hide()
        if page.view=="ignored" then ToggleIgnorePanel() else OpenFriendsFrame(FRIEND_TAB_FRIENDS) end
    end)
    page.quick=Button(left,"Quick Join",width,"BOTTOM",step,16,function()
        page:Switch("quick")
    end)
    local function LayoutFooter(showQuick)
        local count=showQuick and 3 or 2
        local spacing=(page.actions:GetWidth()+gap)/count
        for i,button in ipairs({page.add,page.social}) do
            button:SetWidth(spacing-gap)
            button:ClearAllPoints()
            button:SetPoint("BOTTOM",left,"BOTTOM",(i-(count+1)/2)*spacing,16)
        end
        page.quick:SetShown(showQuick)
    end
    page.cardTitle=Label(right,"GameFontNormalLarge","TOP",0,-17,510,"CENTER")
    page.prompt=Label(right,"GameFontHighlight","CENTER",0,0,460,"CENTER")
    page.prompt:SetText("Select a player to see their details.")
    local card=CreateFrame("Frame",nil,right)
    card:SetAllPoints(right)
    page.profile=card
    local portrait=CreateFrame("Frame",nil,card)
    portrait:SetSize(76,76)
    portrait:SetPoint("TOP",0,-93)
    page.icon=private.BazShared.ActionIcon(portrait,76)
    page.person=Label(card,"GameFontNormalLarge","TOP",0,-191,520,"CENTER")
    page.about=Label(card,"GameFontHighlight","TOP",0,-224,510,"CENTER")
    page.place=Label(card,"GameFontHighlight","TOP",0,-258,510,"CENTER")
    page.broadcast=Label(card,"GameFontHighlight","TOP",0,-324,475,"CENTER")
    page.broadcast:SetTextColor(.5,.81,1)
    page.noteTitle=Label(card,"GameFontNormalLarge","TOP",0,-416,450,"CENTER")
    page.note=Label(card,"GameFontHighlight","TOP",0,-447,475,"CENTER")
    for _,text in ipairs({page.place,page.broadcast,page.note}) do
        text:SetWordWrap(true)
        text:SetHeight(62)
        text:SetJustifyV("TOP")
    end
    Button(right,"Dungeon Finder",192,"BOTTOM",0,43,function() page:Switch("finder") end)
    function page:Refresh(reset)
        if self.tools.active then self.tools:Refresh(reset); return end
        local ignored=self.view=="ignored"
        self.entries=Directory(ignored)
        self.title:SetText(ignored and "Ignored Players" or "Friends")
        self.cardTitle:SetText(ignored and "Ignored Player" or "Friend Details")
        self.add:SetText(ignored and "Ignore Player" or "Add Friend")
        self.add:SetEnabled(not Restricted())
        local pending=not Restricted() and BNGetNumFriendInvites and BNGetNumFriendInvites() or 0
        self.social:SetText(ignored and "Manage Ignores" or pending>0 and "Requests ("..pending..")" or "Manage Friends")
        self.social:SetEnabled(not InCombatLockdown())
        LayoutFooter(host:SocialAvailable("quick"))
        self.quick:SetEnabled(not InCombatLockdown())
        Filter(self,reset==true)
        if self.view=="finder" and self:IsVisible() then self:Finder(true) end
    end
    function page:Switch(id)
        if not host:SocialAvailable(id) then return end
        local clear=(id=="ignored")~=(self.view=="ignored")
        self.view=id
        self:SetSideTabSelected(id)
        if id~="finder" then self:Finder(false) end
        local tool=self.tools:Show(id)
        left:SetShown(not tool)
        right:SetShown(not tool and id~="finder")
        if clear then search:SetText(""); self.choice=nil end
        search:ClearFocus()
        self:Refresh(clear or tool)
    end
    local available={}
    for _,view in ipairs(views) do
        if host:SocialAvailable(view.id) then available[#available+1]=view end
    end
    page:SetSideTabs(available,page.Switch)
    page:SetSideTabSelected("friends")
    search:HookScript("OnTextChanged",function() Filter(page,true) end)
    page:SetScript("OnShow",function(self)
        if not Restricted() and (not C_FriendList.IsLegacyFriendSystemEnabled or C_FriendList.IsLegacyFriendSystemEnabled()) then
            C_FriendList.ShowFriends()
        end
        self:Refresh()
    end)
    page:SetScript("OnHide",function(self) self:Finder(false); search:ClearFocus() end)
    for _,event in ipairs({"FRIENDLIST_UPDATE","IGNORELIST_UPDATE","BN_CONNECTED","BN_DISCONNECTED",
        "BN_FRIEND_INFO_CHANGED","BN_FRIEND_ACCOUNT_ONLINE","BN_FRIEND_ACCOUNT_OFFLINE",
        "BN_FRIEND_LIST_SIZE_CHANGED","BN_FRIEND_INVITE_ADDED","BN_FRIEND_INVITE_REMOVED",
        "CHANNEL_UI_UPDATE","SOCIAL_QUEUE_UPDATE",
        "GROUP_ROSTER_UPDATE","ZONE_CHANGED_NEW_AREA","PLAYER_LEVEL_UP","PLAYER_REGEN_ENABLED",
        "PLAYER_REGEN_DISABLED","ADDON_RESTRICTION_STATE_CHANGED","PLAYER_ENTERING_WORLD"}) do
        page:RegisterEvent(event)
    end
    page:SetScript("OnEvent",function(self)
        if not self:IsVisible() or self.queued then return end
        self.queued=true
        C_Timer.After(.2,function()
            self.queued=nil
            if self:IsVisible() then self:Refresh() end
        end)
    end)
end
