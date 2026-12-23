local w=BazUI.Window
local month=2
CALENDAR_FIRST_WEEKDAY=1
Enum.CalendarStatus={Invited=0}
C_DateAndTime={
 GetCurrentCalendarTime=function() return {year=2028,month=2,monthDay=29,hour=9,minute=1} end,
 GetSecondsUntilDailyReset=function() return 3600 end,
 GetSecondsUntilWeeklyReset=function() return 86400 end,
}
C_Calendar={
 SetAbsMonth=function(m) month=m end,OpenCalendar=function() end,
 GetMonthInfo=function() return {year=2028,month=month,numDays=month==2 and 29 or 31,firstWeekday=month==2 and 3 or 4} end,
 GetNumDayEvents=function(_,day) return day==29 and 2 or 0 end,
 GetDayEvent=function(_,_,i) return {title="Event "..i,calendarType=i==1 and "PLAYER" or "HOLIDAY",inviteStatus=0,startTime={hour=9,minute=15}} end,
 GetMaxCreateDate=function() return {year=2029,month=1} end,
}
function RequestRaidInfo() end
function GetNumSavedInstances() return 1 end
function GetSavedInstanceInfo() return "Test Raid",1,3600,0,true,false,0,true,0,"Normal",7,3 end
BazUI:OpenTab("calendar")
local c=w.pages.calendar
local added,when
Enum.CalendarEventType={Other=4}
C_Calendar.IsActionPending=function() return false end
C_Calendar.IsEventOpen=function() return false end
C_Calendar.CreatePlayerEvent=function() added=0 end
C_Calendar.EventSetDate=function(m,d,y) assert(m==2 and d==29 and y==2028) end
C_Calendar.EventSetTime=function(h,m) when=h*60+m end
C_Calendar.EventSetTitle=function(v) assert(v=="Run") end
C_Calendar.EventSetDescription=function() end
C_Calendar.EventSetType=function() end
C_Calendar.CanAddEvent=function() return true end
C_Calendar.AddEvent=function() added=added+1 end
c.create.scripts.OnClick()
c.editor.timeBox:SetText("25:60")
assert(c.editor.commit("","Run") and not added)
c.editor.timeBox:SetText("19:20")
assert(not c.editor.commit("","Run") and added==1 and when==1160)
assert(c.cells[31].day==29 and not c.cells[32].day and #c.byDay[29]==2)
assert(c.cells[31]:GetHeight()==94)
assert(not c.byDay[29][2].sub:lower():match("holiday.*holiday"))
date=date or os.date
c:Switch("time")
assert(c.timer and c.mode=="time")
c.timer.toggle.scripts.OnClick(c.timer.toggle)
assert(c.timer.start)
c.timer.reset.scripts.OnClick()
c:Switch("month")
c:Switch("invites")
assert(c.agenda.rows[1].item.title=="Event 1" and not c.agenda.rows[2]:IsShown())
c:Switch("holidays")
assert(c.agenda.rows[1].item.title=="Event 2")
c:Switch("locks")
assert(c.agenda.rows[1].item.sub:find("3/7"))
c.next.scripts.OnClick()
assert(c.month==3 and c.day==1)
c.today.scripts.OnClick()
assert(c.day==29 and month==2)
local oldFrame=CalendarFrame
CalendarFrame=CreateFrame("Frame",nil,UIParent)
CalendarFrame:Hide()
Calendar_LoadUI=function() return true end
Calendar_Show=function() CalendarFrame:Show() end
CalendarDayButton31={day=29,monthOffset=0}
local picked,opened
CalendarDayButton_Click=function(b) picked=b.day end
C_Calendar.OpenEvent=function(_,d,i) opened=d*10+i end
c:Switch("invites")
local row=c.agenda.rows[1]
local oldMenu,accept,accepted=MenuUtil
MenuUtil={CreateContextMenu=function(owner,fn)
    fn(owner,{CreateButton=function(_,label,cb) if label=="Accept" then accept=cb end end})
end}
C_Calendar.ContextMenuSelectEvent=function(_,day,i) assert(day==29 and i==1) end
C_Calendar.ContextMenuInviteAvailable=function() accepted=true end
row.scripts.OnClick(row,"RightButton")
month=3
accept()
assert(not accepted)
month=2
accept()
assert(accepted)
MenuUtil=oldMenu
row.scripts.OnClick(row)
assert(picked==29 and opened==291 and not w.frame:IsShown())
CalendarFrame=oldFrame
local oldRules,oldAPI=Enum.GameRule,C_GameRules
Enum.GameRule={DisableRaidGroups=1,DisableQuickJoin=2}
C_GameRules={IsGameRuleActive=function(rule) return rule==2 end}
assert(not BazUI:OpenTab("quick") and BazUI:SocialAvailable("raid"))
Enum.GameRule,C_GameRules=oldRules,oldAPI
function GetChannelList() return 1,"General",false,2,"Trade",true end
function GetNumGroupMembers() return 2 end
function UnitIsGroupLeader() return true end
function GetRaidRosterInfo(i) return "Player"..i,1,1,20,"Mage",nil,"Westfall",true,false end
C_SocialQueue={GetAllGroups=function() return {"a"} end,GetGroupInfo=function() return true end,
 GetGroupQueues=function() return {{queueData={}}} end}
function SocialQueueUtil_GetQueueName() return "Dungeon" end
BazUI:OpenTab("channels")
local s=w.pages.social
local tools=s.tools
local joined,left
local previous=DEFAULT_CHAT_FRAME
DEFAULT_CHAT_FRAME={GetID=function() return 1 end}
function JoinPermanentChannel(name) joined=name end
function GetChannelName(id) return id,"General" end
function LeaveChannelByName(name) left=name end
tools.channel:SetText(" Test ")
tools.join.scripts.OnClick()
tools.leave.scripts.OnClick()
assert(joined=="Test" and left=="General")
DEFAULT_CHAT_FRAME=previous
assert(tools.list.rows[2].item.title=="2. Trade" and not s.left:IsShown())
s:Switch("raid")
assert(tools.ready:IsShown() and tools.list.rows[2].item.title=="Player2")
s:Switch("quick")
assert(tools.list.rows[1].item.title=="Dungeon" and not tools.list.rows[2]:IsShown())
s:Switch("friends")
assert(s.left:IsShown() and not tools.active)
Constants=Constants or {}
Constants.MacroConsts={MAX_ACCOUNT_MACROS=120,MAX_CHARACTER_MACROS=18}
local db={[1]={"Heal",789,"/cast Heal"},[121]={"Frost",123,"/cast Frostbolt"}}
function GetNumMacros() return 1,db[122] and 2 or 1 end
function GetMacroInfo(id) if db[id] then return unpack(db[id]) end end
C_Macro={GetSelectedMacroIcon=function(id) return id==1 and 134400 or db[id][2] end}
local picked
function PickupMacro(id) picked=id end
function EditMacro(id,name,icon,body)
    db[id]={name,icon or db[id][2],body}
    return id
end
function CreateMacro(name,icon,body,character)
    assert(character)
    db[122]={name,icon,body}
    return 122
end
function DeleteMacro(id) assert(id==122); db[id]=nil end
local oldTexture=C_Texture
local oldBook=C_SpellBook
C_SpellBook={GetNumSpellBookSkillLines=function() return 1 end,
    GetSpellBookSkillLineInfo=function() return {numSpellBookItems=1,itemIndexOffset=0} end,
    GetSpellBookItemInfo=function() return {iconID=222,name="Frostbolt"} end}
C_Texture.GetFilenameFromFileDataID=function(id) return id==222 and "Interface\\Icons\\Spell_Frost_Ice.blp" or "" end
IconDataProviderMixin={}
local oldSpellInfo=C_Spell.GetSpellInfo
function C_Spell.GetSpellInfo(id)
    if id==6770 then return {name="Sap",iconID=132310} end
    if id==100 then return {name="Shared name",iconID=222} end
end
IconDataProviderExtraType={Spellbook=1}
local init=CreateAndInitFromMixin
local released
function CreateAndInitFromMixin()
    return {GetNumIcons=function() return 99 end,GetIconByIndex=function(_,i) return i==3 and 3528279 or 220+i end,
        Release=function() released=true end}
end
BazUI:OpenTab("macros")
local u=w.pages.macros
local function click(b) b.scripts.OnClick(b) end
assert(u.draft.id==1 and u.icon==134400 and released)
u.search:SetText("/cast heal")
u:Refresh(true)
assert(u.list.rows[1]:IsShown() and u.list.rows[1].item.id==1)
u.search:SetText("unmatched")
u:Refresh(true)
assert(not u.list.rows[1]:IsShown())
u.search:SetText("")
u:Refresh(true)
click(u.next)
assert(u.prev.disabled==false)
for term,id in pairs({sap=132310,["shared name"]=222,["ardenweald nova"]=3528279,["3528279"]=3528279}) do
    u.iconSearch:SetText(term)
    u.iconSearch.scripts.OnTextChanged(u.iconSearch)
    assert(u.tiles[1].item.id==id and not u.tiles[2]:IsShown())
    if id==3528279 then assert(u.tiles[1].item.label=="Anima Ardenweald Nova") end
    if id==132310 then assert(u.tiles[1].item.label=="Sap") end
    if id==222 then assert(u.tiles[1].item.label=="Frostbolt") end
end
C_Spell.GetSpellInfo=oldSpellInfo
u.iconSearch:SetText("frost ice")
u.iconSearch.scripts.OnTextChanged(u.iconSearch)
assert(u.tiles[1].item.id==222 and not u.tiles[2]:IsShown())
u.iconSearch:SetText("frostbolt")
u.iconSearch.scripts.OnTextChanged(u.iconSearch)
assert(u.tiles[1].item.id==222 and not u.tiles[2]:IsShown())
click(u.personal)
assert(u.draft.id==121)
u.preview.scripts.OnDragStart()
assert(picked==121)
click(u.tiles[1])
local tile=u.tiles[1]
assert(tile.glow:IsShown() and tile.glow.mask==tile:GetHighlightTexture().mask)
assert(tile.glow.mask:GetWidth()>tile.icon.mask:GetWidth())
u.body:SetText("/test")
u:Changed()
assert(u.counter:GetText()=="5 / 255" and u.counter:GetPoint()=="BOTTOMRIGHT")
click(u.account)
assert(u.draft.id==121)
db[121][3]="changed"
click(u.save)
assert(db[121][3]=="changed")
click(u.cancel)
click(u.tiles[1])
click(u.save)
assert(db[121][2]==222)
click(u.new)
u.nameBox:SetText("New")
u.body:SetText("/example")
u:Changed()
TestCombat=true
click(u.save)
assert(not db[122])
TestCombat=false
click(u.save)
assert(db[122][1]=="New" and u.draft.id==122)
click(u.delete)
assert(db[122])
click(u.delete)
assert(not db[122])
C_Texture,CreateAndInitFromMixin=oldTexture,init
C_SpellBook=oldBook
w:Hide()
print("Calendar, Social tools, macro scopes, safety checks, drag and icon search passed")
