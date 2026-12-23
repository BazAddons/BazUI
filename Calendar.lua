-- SPDX-License-Identifier: MIT
local _,private=...
local host,ui=BazUI,private.Panels
local months={"January","February","March","April","May","June","July","August","September","October","November","December"}
local days={"Sun","Mon","Tue","Wed","Thu","Fri","Sat"}
local modes={
    {id="month",title="Day agenda",icon=134328},
    {id="invites",title="Invitations this month",icon=133473},
    {id="holidays",title="Holidays this month",icon=133743},
    {id="locks",title="Instance lockouts",icon=134376},
    {id="time",title="Clock & timers",icon=134063},
}
local function Restricted()
    return C_ChatInfo and C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown()
end
local function Duration(t)
    if not t then return "—" end
    local d=math.floor(t/86400)
    return (d>0 and d.."d " or "")..("%dh %02dm"):format(math.floor(t/3600)%24,math.floor(t/60)%60)
end
local function Lockouts()
    local list={}
    for i=1,GetNumSavedInstances() do
        local name,_,reset,_,locked,extended,_,raid,_,difficulty,total,killed=GetSavedInstanceInfo(i)
        if locked or extended then
            list[#list+1]={title=name.."   "..(difficulty or ""),rowIcon=134376,
                sub=("%s   •   %d/%d   •   %s"):format(raid and "Raid" or "Dungeon",killed or 0,total or 0,Duration(reset))}
        end
    end
    return list
end

-- The client calendar owns the editor and RSVP dialogs. Re-select the actual
-- date after opening it, since Calendar_Show resets the view to this month.
local function OpenNative(page,item)
    if InCombatLockdown() or Restricted() or DISALLOW_FRAME_TOGGLING or
        (Kiosk and Kiosk.IsEnabled()) or not Calendar_LoadUI or not Calendar_LoadUI() then return end
    host.Window:Hide()
    if not CalendarFrame:IsShown() then Calendar_Show() end
    if not CalendarFrame:IsShown() then return end
    local current=C_Calendar.GetMonthInfo()
    local offset=(page.year-current.year)*12+page.month-current.month
    if offset~=0 then CalendarFrame_OffsetMonth(offset) end
    local day=item and item.day or page.day
    local start=(C_Calendar.GetMonthInfo().firstWeekday-(CALENDAR_FIRST_WEEKDAY or 1))%7
    local button=_G["CalendarDayButton"..(start+day)]
    if not button or button.day~=day or button.monthOffset~=0 then return end
    CalendarDayButton_Click(button)
    if item then
        local e=C_Calendar.GetDayEvent(0,day,item.index)
        if e and e.eventID==item.id and e.title==item.title then
            C_Calendar.OpenEvent(0,day,item.index)
        end
    end
end

local function CalendarDate(year,month,day)
    return year*10000+month*100+day
end
local function CanSchedule(year,month,day)
    local now=C_DateAndTime.GetCurrentCalendarTime()
    local limit=C_Calendar.GetMaxCreateDate()
    local date=CalendarDate(year,month,day)
    return date>=CalendarDate(now.year,now.month,now.monthDay) and
        (not limit or date<=CalendarDate(limit.year,limit.month,limit.monthDay or 31))
end
local function EventMenu(item,owner)
    if InCombatLockdown() or Restricted() then return end
    local function Current()
        if InCombatLockdown() or Restricted() then return end
        local month=C_Calendar.GetMonthInfo()
        if not month or month.year~=item.year or month.month~=item.month then return end
        local e=C_Calendar.GetDayEvent(0,item.day,item.index)
        if e and e.eventID==item.id and e.title==item.title then return e end
    end
    local e=Current()
    if not e then return end
    MenuUtil.CreateContextMenu(owner,function(_,menu)
        menu:CreateButton("Event details",function() if Current() then item.click(item) end end)
        local status=Enum.CalendarStatus
        local s=e.inviteStatus
        local signup=e.calendarType=="GUILD_EVENT" or e.calendarType=="COMMUNITY_EVENT"
        if e.isLocked or e.modStatus=="CREATOR" or not (e.calendarType=="PLAYER" or signup)
            or not CanSchedule(item.year,item.month,item.day) then return end
        local function Reply(label,fn)
            menu:CreateButton(label,function()
                local v=Current()
                if not v or v.isLocked or v.inviteStatus~=s or v.modStatus~=e.modStatus
                    or v.calendarType~=e.calendarType or v.inviteType~=e.inviteType or C_Calendar.IsActionPending() then return end
                C_Calendar.ContextMenuSelectEvent(0,item.day,item.index)
                fn()
            end)
        end
        if signup and e.inviteType==Enum.CalendarInviteType.Signup then
            if s==status.NotSignedup then Reply("Sign up",C_Calendar.ContextMenuEventSignUp) end
        elseif s==status.Invited or s==status.Tentative or s==status.Available or s==status.Declined then
            if s~=status.Available then Reply("Accept",C_Calendar.ContextMenuInviteAvailable) end
            if s~=status.Tentative then Reply("Tentative",C_Calendar.ContextMenuInviteTentative) end
            if s~=status.Declined then Reply("Decline",C_Calendar.ContextMenuInviteDecline) end
        end
    end)
end
function host.BuildCalendarPage(page)
    local left,right=ui.Split(page,760)
    local clock=ui.Panel(page,right)
    clock:SetFrameLevel(right:GetFrameLevel()+5)
    local timer=private.BuildClock(clock)
    page.timer=timer
    local elapsed=0
    clock:SetScript("OnUpdate",function(_,dt)
        elapsed=elapsed+dt
        if elapsed>=.25 then elapsed=0; timer:Update() end
    end)
    clock:SetScript("OnHide",function() timer.duration:ClearFocus() end)
    local heading=ui.Label(left,"GameFontNormalLarge","TOP",0,-17,300,"CENTER")
    local title=ui.Label(right,"GameFontNormalLarge","TOP",0,-17,400,"CENTER")
    local agenda=ui.List(right,400,68,67)
    local editor=ui.Editor(right,446)
    page.editor=editor
    editor.nameBox:SetWidth(250)
    editor.nameBox:ClearAllPoints()
    editor.nameBox:SetPoint("TOPLEFT",33,-78)
    local timeBox=CreateFrame("EditBox",nil,editor,"InputBoxTemplate")
    editor.timeBox=timeBox
    timeBox:SetSize(92,26)
    timeBox:SetPoint("TOPRIGHT",-32,-78)
    timeBox:SetMaxLetters(5)
    timeBox:SetAutoFocus(false)
    ui.Label(editor,"GameFontNormalSmall","TOPLEFT",28,-60,200):SetText("Event title")
    ui.Label(editor,"GameFontNormalSmall","TOPRIGHT",-26,-60,105,"CENTER"):SetText("Realm time")
    ui.Label(editor,"GameFontNormalSmall","TOPLEFT",28,-108,320):SetText("Description")
    timeBox:SetScript("OnEscapePressed",function() editor:Hide() end)
    editor:HookScript("OnHide",function() timeBox:ClearFocus() end)
    page.create=ui.Button(right,"New event",146,"BOTTOM",-116,17,function()
        if Restricted() or InCombatLockdown() then return end
        local year,month,day=page.year,page.month,page.day
        if not CanSchedule(year,month,day) then return end
        timeBox:SetText("19:00")
        editor:Edit(months[month].." "..day..", "..year,"",255,function(description,name)
            local hour,minute=timeBox:GetText():match("^(%d%d?):(%d%d)$")
            hour,minute=tonumber(hour),tonumber(minute)
            if not name:find("%S") then return "Enter an event title." end
            if not hour or hour>23 or minute>59 then return "Use 24-hour time (HH:MM)." end
            local api=C_Calendar
            if Restricted() or api.IsActionPending() or api.IsEventOpen() or (CalendarFrame and CalendarFrame:IsShown())
                or not CanSchedule(year,month,day) then return "Calendar unavailable. Check the date or close other events." end
            api.CreatePlayerEvent()
            api.EventSetDate(month,day,year)
            api.EventSetTime(hour,minute)
            api.EventSetType(Enum.CalendarEventType.Other)
            api.EventSetTitle(name)
            api.EventSetDescription(description)
            if not api.CanAddEvent() then api.CloseEvent(); return "The game cannot create that event." end
            api.AddEvent()
        end,"",31)
    end)
    local empty=ui.Label(right,"GameFontHighlight","CENTER",0,0,385,"CENTER")
    local resets=ui.Label(left,"GameFontHighlight","BOTTOM",0,21,726,"CENTER")
    page.agenda,page.cells,page.mode=agenda,{},"month"
    local first=CALENDAR_FIRST_WEEKDAY or 1
    local function Select(item) OpenNative(page,item) end
    local function ShowAgenda(reset)
        local list={}
        local mode=page.mode
        if mode=="locks" then
            list=Lockouts()
            title:SetText("Instance lockouts")
        else
            title:SetText(mode=="month" and (months[page.month].." "..page.day)
                or mode=="invites" and "Invitations this month" or "Holidays this month")
            for day,entries in ipairs(page.byDay) do
                for _,item in ipairs(entries) do
                    if (mode=="month" and day==page.day) or (mode=="invites" and item.invite)
                        or (mode=="holidays" and item.holiday and not item.continuation) then
                        list[#list+1]=item
                    end
                end
            end
        end
        agenda:Set(list,reset)
        empty:SetShown(#list==0)
        empty:SetText(mode=="locks" and "No active lockouts." or Restricted() and "Calendar details are restricted."
            or mode=="invites" and "No pending invitations this month." or "No events to show.")
    end
    local function UpdateDays()
        local today=C_DateAndTime.GetCurrentCalendarTime()
        for _,b in ipairs(page.cells) do
            if b.day then
                local current=page.month==today.month and page.year==today.year and today.monthDay==b.day
                b.number:SetText(tostring(b.day))
                b.today:SetShown(current)
                b.selection:SetShown(b.day==page.day)
                ui.PaintRow(b.bg,math.floor((b.slot-1)/7)+1,b.day==page.day)
                if current and page.day~=b.day then b.bg:SetColorTexture(.15,.45,.52,.48) end
            end
        end
    end
    function page:Switch(id)
        editor:Hide()
        right:SetShown(id~="time")
        clock:SetShown(id=="time")
        if id=="time" then timer:Update() end
        self.create:SetEnabled(id=="month" and CanSchedule(self.year,self.month,self.day))
        self.mode=id
        self:SetSideTabSelected(id)
        UpdateDays()
        ShowAgenda(true)
    end
    for i=1,7 do
        ui.Label(left,"GameFontNormal","TOPLEFT",17+(i-1)*104,-67,102,"CENTER"):SetText(days[(first+i-2)%7+1])
    end
    for i=1,42 do
        local b=CreateFrame("Button",nil,left)
        b.slot=i
        b:SetWidth(102)
        b.bg=b:CreateTexture(nil,"BACKGROUND")
        b.bg:SetAllPoints(b)
        b.art=b:CreateTexture(nil,"BORDER")
        b.art:SetAllPoints(b)
        b.art:SetAlpha(.22)
        b.selection=b:CreateTexture(nil,"ARTWORK")
        b.selection:SetPoint("TOPLEFT")
        b.selection:SetPoint("TOPRIGHT")
        b.selection:SetHeight(2)
        b.selection:SetColorTexture(1,.8,.22,1)
        b.number=ui.Label(b,"GameFontNormal","TOPLEFT",7,-7,32)
        b.today=ui.Label(b,"GameFontNormalSmall","TOPRIGHT",-7,-8,54,"RIGHT")
        b.today:SetText("TODAY")
        b.event=ui.Label(b,"GameFontHighlightSmall","TOPLEFT",7,-26,89)
        b.event:SetWordWrap(true)
        b.event:SetHeight(29)
        b.more=ui.Label(b,"GameFontNormalSmall","BOTTOMLEFT",7,5,90)
        b:SetScript("OnEnter",function(self)
            local entries=page.byDay[self.day]
            if not entries or #entries==0 then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(months[page.month].." "..self.day)
            for _,entry in ipairs(entries) do
                GameTooltip:AddDoubleLine(entry.title,entry.time,1,1,1,1,.82,.3)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        ui.TileGlow(b)
        b:SetScript("OnClick",function(self) page.day=self.day; page:Switch("month") end)
        page.cells[i]=b
    end
    function page:Refresh(reset)
        local base=C_Calendar.GetMonthInfo()
        if not base then return end
        local offset=(self.year-base.year)*12+self.month-base.month
        local info=C_Calendar.GetMonthInfo(offset)
        if not info then return end
        self.day=math.min(self.day,info.numDays)
        self.create:SetEnabled(self.mode=="month" and CanSchedule(self.year,self.month,self.day))
        heading:SetText(months[self.month].." "..self.year)
        local start=(info.firstWeekday-first)%7
        local weeks=math.ceil((start+info.numDays)/7)
        local step=math.floor((left:GetHeight()>550 and left:GetHeight()-146 or 480)/weeks)
        local restricted=Restricted()
        self.byDay={}
        for i,b in ipairs(self.cells) do
            local day=i-start
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT",17+((i-1)%7)*104,-91-math.floor((i-1)/7)*step)
            b:SetHeight(step-2)
            b.event:SetHeight(step-48)
            b.day=day>=1 and day<=info.numDays and day or nil
            b:SetShown(b.day~=nil)
            if b.day then
                local entries={}
                self.byDay[day]=entries
                for n=1,restricted and 0 or C_Calendar.GetNumDayEvents(offset,day) do
                    local e=C_Calendar.GetDayEvent(offset,day,n)
                    if not (issecretvalue and issecretvalue(e)) and e and not (issecretvalue and issecretvalue(e.title)) then
                        local t=e.startTime
                        local holiday=e.calendarType=="HOLIDAY"
                        local invite=e.inviteStatus==Enum.CalendarStatus.Invited and
                            (e.calendarType=="PLAYER" or e.calendarType=="GUILD_EVENT" or e.calendarType=="COMMUNITY_EVENT")
                        local clock=holiday and "Holiday" or ("%02d:%02d"):format(t.hour,t.minute)
                        local kind=({PLAYER="Personal",GUILD_EVENT="Guild",COMMUNITY_EVENT="Community",
                            GUILD_ANNOUNCEMENT="Guild notice",RAID_RESET="Reset",RAID_LOCKOUT="Lockout"})[e.calendarType]
                        local detail=holiday and ((e.numSequenceDays or 0)>1 and
                            ("Day %d of %d"):format(e.sequenceIndex or 1,e.numSequenceDays) or "") or
                            (invite and "Invited" or kind or "Event")
                        entries[#entries+1]={day=day,index=n,id=e.eventID,title=e.title,click=Select,menu=EventMenu,
                            time=clock,art=e.iconTexture,rowIcon=e.iconTexture or (invite and 133473 or holiday and 133743 or 134328),
                            year=self.year,month=self.month,
                            invite=invite,holiday=holiday,continuation=(e.sequenceIndex or 1)>1 and day>1,
                            sub=months[self.month].." "..day.."   •   "..clock..(detail~="" and "   •   "..detail or "")}
                    end
                end
                local lead=entries[1]
                for _,entry in ipairs(entries) do
                    if entry.invite then lead=entry; break end
                    if lead.holiday and not entry.holiday then lead=entry end
                end
                b.art:SetTexture(lead and lead.art)
                b.event:SetText(lead and lead.title or "")
                if lead and lead.invite then b.event:SetTextColor(.48,1,.65)
                elseif lead and lead.holiday then b.event:SetTextColor(1,.87,.60)
                else b.event:SetTextColor(.8,.93,1) end
                b.more:SetText(#entries>1 and ("+"..(#entries-1).." more") or "")
            end
        end
        UpdateDays()
        ShowAgenda(reset)
        resets:SetText("|cffffd100Daily reset|r   "..Duration(C_DateAndTime.GetSecondsUntilDailyReset())..
            "        •        |cffffd100Weekly reset|r   "..Duration(C_DateAndTime.GetSecondsUntilWeeklyReset()))
    end
    local function Move(delta)
        local today=C_DateAndTime.GetCurrentCalendarTime()
        local serial=delta and page.year*12+page.month-1+delta or today.year*12+today.month-1
        local year,month=math.floor(serial/12),serial%12+1
        local native=CalendarFrame and CalendarFrame:IsShown()
        if native or Restricted() then return end
        local limit=C_Calendar.GetMaxCreateDate()
        if limit and serial>limit.year*12+limit.month-1 then return end
        if serial<today.year*12+today.month-13 then return end
        editor:Hide()
        page.year,page.month,page.day=year,month,delta and 1 or today.monthDay
        C_Calendar.SetAbsMonth(month,year)
        page:Refresh(true)
    end
    page.prev=ui.Button(left,"Previous",105,"TOPLEFT",20,-15,function() Move(-1) end)
    page.next=ui.Button(left,"Next",105,"TOPRIGHT",-20,-15,function() Move(1) end)
    page.today=ui.Button(left,"Today",85,"TOPRIGHT",-137,-15,function() Move() end)
    ui.Button(right,"Events & invitations",210,"BOTTOM",76,17,function() OpenNative(page) end)
    page:SetScript("OnHide",function() editor:Hide() end)
    page:SetSideTabs(modes,page.Switch)
    page:SetSideTabSelected("month")
    page:SetScript("OnShow",function()
        local now=C_DateAndTime.GetCurrentCalendarTime()
        if not page.year then page.year,page.month,page.day=now.year,now.month,now.monthDay end
        if not Restricted() and not (CalendarFrame and CalendarFrame:IsShown()) then
            C_Calendar.SetAbsMonth(page.month,page.year)
            C_Calendar.OpenCalendar()
        end
        RequestRaidInfo()
        page:Refresh(true)
    end)
    for _,event in ipairs({"CALENDAR_UPDATE_EVENT_LIST","CALENDAR_UPDATE_PENDING_INVITES","UPDATE_INSTANCE_INFO","ADDON_RESTRICTION_STATE_CHANGED"}) do
        page:RegisterEvent(event)
    end
    page:SetScript("OnEvent",function(self) if self:IsVisible() then self:Refresh(false) end end)
    local elapsed=0
    page:SetScript("OnUpdate",function(self,dt)
        elapsed=elapsed+dt
        if elapsed>=60 then elapsed=0; self:Refresh(false) end
    end)
end
