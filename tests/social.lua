local w=BazUI.Window
local restricted=false
C_ChatInfo.InChatMessagingLockdown=function() return restricted end
function GetRealZoneText() return "Wetlands" end
function UnitInParty() return false end
function UnitInRaid() return false end
function UnitLevel() return 20 end
local friends={
    {name="Aria",className="Mage",area="Wetlands",connected=true,level=25,notes="Fishing buddy"},
    {name="Brad",className="Warrior",area="Westfall",connected=true,level=27},
    {name="Cory",connected=false},
}
C_FriendList={
    ShowFriends=function() end, GetNumFriends=function() return #friends end,
    GetFriendInfoByIndex=function(i) return friends[i] end, GetNumIgnores=function() return 1 end,
    GetIgnoreName=function() return "Troll" end,
}
WOW_PROJECT_ID=15
BNET_CLIENT_WOW="WoW"
function BNConnected() return true end
function BNGetNumFriends() return 2 end
local accounts={
    {accountName="Amber",bnetAccountID=32,isFavorite=true,gameAccountInfo={
        isOnline=true,characterName="Ash",clientProgram="WoW",wowProjectID=15,characterLevel=20,areaName="Wetlands"}},
    {accountName="Other",bnetAccountID=44,gameAccountInfo={
        isOnline=true,characterName="Stone",clientProgram="WoW",wowProjectID=2,characterLevel=20,areaName="Wetlands"}},
}
C_BattleNet={GetFriendAccountInfo=function(i) return accounts[i] end}
function BNGetFriendIndex(id) for i,a in ipairs(accounts) do if a.bnetAccountID==id then return i end end end
function CanGroupWithAccount(id) return id==32 end
function FriendsFrame_GetDisplayedInviteTypeAndGuid() return "INVITE" end
local invited,whisper
function FriendsFrame_BattlenetInviteByIndex(i) invited=accounts[i].bnetAccountID end
C_PartyInfo={InviteUnit=function(n) invited=n end}
ChatFrameUtil.SendBNetTell=function(n) whisper=n end
BazUI:OpenTab("friends")
local p=w.pages.social
assert(w.activeTab=="social" and #p.results==5 and p.selected.name=="Amber")
assert(p.quick:IsShown() and p.add:GetWidth()==p.whisper:GetWidth())
local available=BazUI.SocialAvailable
BazUI.SocialAvailable=function(_,id) return id~="quick" end
p:Refresh()
assert(not p.quick:IsShown() and p.add:GetWidth()==p.social:GetWidth())
assert(p.add:GetWidth()*2+12==p.actions:GetWidth())
assert(select(4,p.add:GetPoint())==-select(4,p.social:GetPoint()))
BazUI.SocialAvailable=available
p:Refresh()
assert(p.quick:IsShown() and p.social:GetWidth()==p.invite:GetWidth())
p.whisper.scripts.OnClick()
assert(whisper=="Amber")
accounts[1],accounts[2]=accounts[2],accounts[1]
p.invite.scripts.OnClick(p.invite)
assert(invited==32)
for i,count in ipairs({5,4,2,2,1}) do
    p.filters[i].scripts.OnClick()
    assert(#p.results==count,i)
end
p.filters[1].scripts.OnClick()
p.search:SetText("FISHING")
p.search.scripts.OnTextChanged()
assert(#p.results==1 and p.selected.name=="Aria")
p.invite.scripts.OnClick(p.invite)
assert(invited=="Aria")
p:Switch("ignored")
assert(#p.results==1 and not p.actions:IsShown() and p.selected.name=="Troll")
restricted=true
p:Refresh()
assert(#p.results==0 and not p.selected)
restricted=false
Enum.PremadeGroupFinderStyle={Vanilla=1}
C_LFGList={GetPremadeGroupFinderStyle=function() return 1 end}
C_LFGInfo={CanPlayerUsePremadeGroup=function() return true end}
local f=CreateFrame("Frame",nil,UIParent)
f:SetPoint("CENTER",UIParent,"CENTER",8,-21)
f:SetScale(.9)
f:Hide()
local native,invited,listed,query
function GroupFinderVanillaStyle_LoadUI() error("Finder must not load the Blizzard window") end
function LFGVanilla_ShowFrame(id) native=id end
function IsInGroup() return false end
function GetUnitName() return "Self" end
function UnitIsGroupLeader() return true end
Constants=Constants or {}
Constants.LFGConstsExposed={GROUP_FINDER_MAX_ACTIVITY_CAPACITY=3}
Enum.SocialWhoOrigin={Social=1}
Enum.LFGEntryGeneralPlaystyle={Learning=1}
Enum.LFGEntryVoiceMode={None=0}
C_LFGListRoles={GetRoles=function() return {} end,SetRoles=function(r) assert(r.dps) end}
local api=C_LFGList
api.RequestAvailableActivities=function() end
api.GetAvailableCategories=function() return {2,120} end
api.GetAvailableActivities=function(id) return {id*10} end
api.GetLfgCategoryInfo=function(id) return {name="Category",autoChooseActivity=id==120} end
api.GetActivityInfoTable=function(id) return {shortName="Deadmines",categoryID=id/10,maxNumPlayers=5} end
api.HasActiveEntryInfo=function() return listed~=nil end
api.GetActiveEntryInfo=function() return listed end
api.ClearCreationTextFields=function() end
api.CreateListing=function(args) listed=args end
api.RemoveListing=function() listed=nil end
api.Search=function(cat,_,_,_,_,_,ids) assert(cat==2 and ids[1]==20) end
api.GetFilteredSearchResults=function() return 1,{7} end
local leader="Aria"
api.GetSearchResultInfo=function() return {activityIDs={20},leaderName=leader,numMembers=1} end
api.GetSearchResultMemberCounts=function() return {} end
api.GetSearchResultPlayerInfo=function() return {level=20,classFilename="MAGE",lfgRoles={dps=true}} end
local who
C_FriendList.SetWhoToUi=function(v) who=v end
local filtersSent
C_FriendList.SendWho=function(q,origin,filters) query,filtersSent=q,filters end
C_FriendList.GetNumWhoResults=function() return 1 end
C_FriendList.GetWhoInfo=function() return {fullName="Cory",level=20} end
local oldInvite=C_PartyInfo.InviteUnit
C_PartyInfo.InviteUnit=function(name) invited=name end
local function click(b) b.scripts.OnClick(b) end
BazUI:OpenTab("groups")
local finder=p.finder
local eye=w.sideStrip.buttons["social:finder"].pullArt
assert(eye:GetTexture()=="Interface\\ICONS\\INV_SideTab_GroupFinder_c60")
assert(eye.coords[1]==.03125 and eye.coords[2]==.96875)
assert(finder:IsVisible() and finder.cards[1].category==2 and #p.results==5)
assert(w.strip:GetPoint()=="TOP")
click(finder.roles[3])
click(finder.cards[1])
click(finder.activities.rows[1])
assert(finder.activities.rows[1].title:GetText():find("UI-CheckBox-Check",1,true))
click(finder.styleButton)
click(finder.submit)
assert(listed.activityIDs[1]==20 and listed.generalPlaystyle==1)
TestFire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
click(finder.remove)
TestFire("LFG_LIST_ACTIVE_ENTRY_UPDATE")
assert(not listed)
click(finder.nav.browse)
assert(not finder.cards[1]:IsVisible() and not finder.roles[1]:IsVisible())
assert(finder.categoryMenu:IsVisible() and finder.activityMenu.disabled and finder.refresh.disabled)
local menu={}
function menu:CreateRadio(label,selected,fn) self[#self+1]=fn end
function menu:CreateCheckbox(label,selected,fn) self.check=fn end
finder.categoryMenu.menu(nil,menu)
menu[1]()
assert(finder.pending and finder.category==2)
TestFire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
assert(not finder.activityMenu.disabled and finder.browseList.headers.players:IsVisible())
click(finder.browseList.headers.players)
assert(not finder.browseList.rows[1]:IsVisible())
click(finder.browseList.headers.players)
finder.activityMenu.menu(nil,menu)
menu.check()
assert(finder.selected[20] and finder.pending)
TestFire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
click(finder.refresh)
assert(finder.pending)
TestFire("LFG_LIST_SEARCH_RESULTS_RECEIVED")
click(finder.browseList.rows[1])
leader="Brad"
click(finder.invite)
assert(not invited)
leader="Aria"
click(finder.invite)
assert(invited=="Aria")
local previousResults,previousInfo=api.GetFilteredSearchResults,api.GetSearchResultInfo
api.GetFilteredSearchResults=function() return 2,{7,8} end
api.GetSearchResultInfo=function(id)
    if id==8 then return {activityIDs={20},leaderName="Bea",numMembers=3} end
    return previousInfo(id)
end
TestFire("LFG_LIST_SEARCH_RESULT_UPDATED")
assert(finder.browseList.headers.groups:IsVisible() and finder.browseList.headers.players:IsVisible())
assert(finder.browseList.rows[1].item.name=="Bea" and finder.browseList.rows[2].item.name=="Aria")
api.GetFilteredSearchResults,api.GetSearchResultInfo=previousResults,previousInfo
click(finder.nav.list)
assert(finder.cards[1]:IsVisible() and not finder.categoryMenu:IsVisible())
click(finder.nav.who)
assert(not finder.browseList.headers.groups:IsVisible() and finder.query:IsVisible())
finder.query:SetText("Cory")
finder.whoFilters.classIDs[8]=true
click(finder.go)
assert(who and query=="Cory")
assert(filtersSent.classIDs[1]==8 and #filtersSent.raceIDs==0)
TestFire("WHO_LIST_UPDATE")
assert(not who and finder.entries[1].name=="Cory")
C_PartyInfo.InviteUnit=oldInvite
TestFire("FRIENDLIST_UPDATE")
TestAdvance(.3)
assert(finder.mode=="who")
w.original.scripts.PreClick(w.original,"LeftButton")
w.original.scripts.PostClick(w.original,"LeftButton")
assert(native==3 and not w.frame:IsShown() and not f:IsShown())
BazUI:OpenTab("friends")
TestCombat=true
p:Switch("finder")
assert(not f:IsShown())
TestCombat=false
p:Switch("friends")
local bound={}
function RegisterStateDriver() end
function GetBindingKey(action)
    if action=="TOGGLERAIDTAB" then return "SHIFT-R" end
    if action=="TOGGLECHATTAB" then return "SHIFT-C" end
    if action=="TOGGLEFRIENDSTAB" then return "O","SHIFT-F" end
    if action=="TOGGLEWHOTAB" then return "CTRL-O" end
    if action=="TOGGLECHARACTER2" then return "U" end
end
function ClearOverrideBindings() bound={} end
function SetOverrideBindingClick(_,priority,key,name) assert(not priority); bound[key]=_G[name] end
LFDMicroButton=CreateFrame("Button",nil,UIParent)
function LFDMicroButton:IsEnabled() return true end
TestFire("UPDATE_BINDINGS")
assert(bound.O and bound.O==bound["SHIFT-F"])
bound.O.scripts.OnClick()
assert(not w.frame:IsShown())
GetChannelList=function() return 1,"General",false end
GetNumGroupMembers=function() return 0 end
bound["SHIFT-R"].scripts.OnClick()
assert(p.tools.active=="raid")
bound["SHIFT-C"].scripts.OnClick()
assert(p.tools.active=="channels")
bound["CTRL-O"].scripts.OnClick()
assert(w.activeTab=="social" and finder:IsVisible() and finder.mode=="who")
bound.U.scripts.OnClick()
assert(w.activeTab=="character" and w.pages.character.selectedSideTab=="character:reputation" and not f:IsShown())
local hit=LFDMicroButton:GetChildren()
hit.scripts.OnClick()
assert(finder:IsVisible() and w.activeTab=="social")
TestCombat=true
TestFire("PLAYER_REGEN_DISABLED")
assert(not hit:IsShown())
bound.U.scripts.OnClick()
assert(w.activeTab=="social")
TestCombat=false
TestFire("PLAYER_REGEN_ENABLED")
assert(hit:IsShown() and bound.U)
BazUI:Set("panelMenu",false)
assert(not hit:IsShown() and bound.O)
BazUI:Set("panelKeys",false)
assert(not next(bound))
w:SelectTab("quests")
w:Hide()
print("Social passed: filters, notes, stable invites, restricted data, finder, hotkeys and micro menu")
