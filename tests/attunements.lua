-- Exercise the native large side tab in the live shell under tests/run.py.
-- The client draws the sheet. Instrument widget calls only for this texture.
local private=...
local widget=getmetatable(UIParent)
local low,create=C_Texture.GetAtlasInfo,widget.CreateAnimationGroup
local atlas="groupfinder-eye-big-flipbook-searching"
local group,flip
local points=widget.SetAllPoints
function widget:SetAllPoints(target,...)
    if target and self.parent and target==self.parent.pullArt then self.fill=target end
    if points then return points(self,target,...) end
end
function C_Texture.GetAtlasInfo(name)
    if name==atlas then return {width=600,height=350,leftTexCoord=.1,rightTexCoord=.7,topTexCoord=.2,bottomTexCoord=.9} end
    if name=="groupfinder-eye-frame" then return {width=50,height=50} end
    if name=="questlog-reward-header-top" or name=="questlog-reward-bottom" then
        local top=name=="questlog-reward-header-top"
        -- The footer has a large transparent area above the narrow visible trim.
        return {file=top and 81234 or 81235,width=307,height=top and 56 or 88,
            leftTexCoord=.15,rightTexCoord=.85,topTexCoord=480/1024,bottomTexCoord=592/1024}
    end
    return low(name)
end
function widget:CreateAnimationGroup(...)
    local g=create(self,...)
    if self.atlas==atlas then
        group=g
        g.samples,g.pauses,g.plays=0,0,0
        function g:Restart(reverse,offset)
            assert(reverse==false and offset>0)
            self.samples,self.offset=self.samples+1,offset
            widget.Play(self)
        end
        function g:Play()
            self.plays=self.plays+1
            widget.Play(self)
        end
        function g:Pause()
            assert(self:IsPlaying())
            self.playing=false
            self.pauses=self.pauses+1
            widget.Pause(self)
        end
        function g:SetLooping(v) self.loop=v end
        function g:CreateAnimation(kind)
            flip=widget.CreateAnimation(self,kind)
            function flip:SetFlipBookRows(v) self.rows=v end
            function flip:SetFlipBookColumns(v) self.columns=v end
            function flip:SetFlipBookFrames(v) self.n=v end
            function flip:SetFlipBookFrameWidth(v) self.width=v end
            function flip:SetFlipBookFrameHeight(v) self.height=v end
            function flip:SetDuration(v) self.duration=v end
            return flip
        end
    end
    return g
end

return function()
    widget.SetAllPoints,widget.CreateAnimationGroup=points,create
    local host,window,journal=BazUI,BazUI.Window,private.BazJournal
    local page=window.pages.quests
    local tab=window.sideStrip.buttons["quests:attunements"]
    assert(tab and tab.bazTitle=="Attunements" and #page.sideTabKeys==6 and not page.attunements)
    assert(flip and flip.kind=="FlipBook" and flip.duration==2 and group.loop=="REPEAT")
    assert(flip.rows==7 and flip.columns==12 and flip.n==77 and flip.width==0 and flip.height==0)
    local eye=group.parent
    local function checkEye(active)
        local copies=0
        for _,t in ipairs(tab.textures or {}) do
            if t.atlas==atlas then copies=copies+1 end
        end
        assert(copies==1,"inactive and animated eye must share a single texture")
        assert(eye.atlas==atlas and eye.layer=="ARTWORK" and eye.sub==3 and eye.mask==tab.Mask)
        assert(eye.fill==tab.pullArt and eye.fill:GetWidth()==50 and eye.fill:GetHeight()==50)
        assert(eye:IsShown() and not eye.coords and not tab.pullArt:IsShown())
        assert(not tab.scripts.OnUpdate and not group.scripts.OnUpdate and not flip.scripts.OnUpdate)
        assert(group:IsPlaying()==active and group:IsPaused()~=active)
        if not active then assert(group.offset==flip.duration/(2*flip.n) and group.pauses==group.samples) end
    end
    checkEye(false)
    local function pick(id)
        local button=window.sideStrip.buttons["quests:"..id]
        button.scripts.OnMouseUp(button,"LeftButton",true)
        assert(page.view==id and window.sideStrip.selected=="quests:"..id)
        tab:SetFillToInterior(true) -- SetChecked resets the stock Icon UVs in Forever.
        assert(tab.SelectedTexture:IsShown()==(id=="attunements"))
        checkEye(id=="attunements")
    end
    local saved={C_QuestLog,C_Item,C_Reputation,UnitFactionGroup,BazGPS,issecretvalue,journal.Starter,C_Map.GetAreaInfo}
    local faction,rank,secret="Alliance",5,{}
    local connected,oldConnection=true,UnitIsConnected
    function UnitIsConnected(unit) return unit=="player" and connected end
    local done,active,ready,bags,bank={},{},{},{},{}
    local checks,counts,repReads,points,tracks=0,0,0,{},{}
    local originalLog=C_QuestLog
    function UnitFactionGroup() return faction end
    function issecretvalue(v) return v==secret end
    local titles={[4182]="Dragonkin Menace",[4183]="The True Masters",[98325]="Blood and Thunder",
        [6502]="Drakefire Amulet",[6602]="Blood of the Black Dragon Champion"}
    local function index(id) if active[id] then return 1 end end
    local function flag(id)
        checks=checks+1
        if done[id]=="absent" then return nil end
        if done[id]=="error" then error("unavailable") end
        return done[id] or false
    end
    local function address(q,turn)
        if q.id==4182 or q.id==4183 then
            return {name=turn and "Magistrate Solomon" or "Helendis Riverhorn",area=46,uiMap=1428,x=.85,y=.68}
        end
    end
    C_QuestLog=setmetatable({
        IsQuestFlaggedCompleted=flag,IsOnQuest=function(id) return active[id] or false end,
        GetLogIndexForQuestID=index,GetTitleForQuestID=function(id) return titles[id] end,
        IsComplete=function(id) return ready[id] or false end,
        GetQuestObjectives=function() return {{finished=true,text="Done"},{text="Black Broodling 7/15"}} end,
        IsQuestFlaggedCompletedOnAccount=function() error("must not use account quest flags") end,
    },{__index=originalLog})
    C_Item={
        GetItemIconByID=function(id) return id+1000000 end,
        DoesItemExistByID=function(id) return id~=11000 or bags[id]~=nil end,
        GetItemCount=function(id,includeBank,uses,reagents,account)
            assert(not uses and not reagents and not account)
            counts=counts+1
            if includeBank and bank[id]=="unavailable" then return nil end
            if includeBank and bank[id]==secret then return secret end
            if bags[id]==secret then return secret end
            if bags[id]=="error" then error("unavailable") end
            return (bags[id] or 0)+(includeBank and bank[id] or 0)
        end,
    }
    C_Reputation={GetFactionDataByID=function(id)
        assert(id==2819)
        repReads=repReads+1
        if rank then return {reaction=rank} end
    end}
    C_Map.GetAreaInfo=function() return "Burning Steppes" end
    journal.Starter=function(_,q,turn) return address(q,turn) end
    BazGPS={IsReady=function() return true end,
        AddWaypoint=function(_,map,x,y,title) points[#points+1]={map,x,y,title}; return true end,
        TrackQuest=function(_,id) tracks[#tracks+1]=id end}
    host:OpenTab("quests")
    tab.scripts.OnShow(tab)
    checkEye(false)
    pick("attunements")
    C_Texture.GetAtlasInfo=low
    local f=page.attunements
    assert(f:IsVisible() and group:IsPlaying())
    local plays=group.plays
    page:Refresh()
    assert(group.plays==plays,"refresh restarted the eye")
    assert(not page.zones:IsVisible() and not page.zones.divider:IsVisible() and not page.list.divider:IsVisible())
    assert(not page.detail:IsVisible() and not page.search:IsVisible() and f.paper.atlas=="QuestDetailsBackgrounds")
    assert(not f.scripts.OnUpdate and not tab.scripts.OnUpdate and #f.rows==15)
    local function click(button) button.scripts.OnClick(button,"LeftButton") end
    local function refresh(event,...)
        TestFire(event,...)
        TestAdvance(.20)
    end
    local function select(i) click(f.rows[i]); assert(f.selected==i and f.heading:GetText()==f.entries[i].name) end
    local function step(i) return f.states[f.selected].steps[i].id end
    local function assertKeys(ids)
        for i,id in ipairs(ids) do
            if id then assert(f.entries[i].item==id and f.rows[i].icon.texture==1000000+id,tostring(id))
            else assert(not f.entries[i].item) end
        end
    end
    assertKeys({16309,277136,false,277507,7146,11140,12344,13704,18249,6893,267089,17191,9240,11000,12382})
    assert(f.name:GetText()=="Drakefire Amulet" and f.nextTitle:GetText()=="Dragonkin Menace")
    -- The same Rewards artwork as Active, with no scaling of the carvings.
    local banner=f.banner
    -- ScrollFrames clip their children. Both the viewport and the artwork
    -- must meet the inner panel edges without moving the inset quest rows.
    local function anchor(t,i,point,target,relative,x,y)
        local p=t.points[i]
        assert(p and p[1]==point and p[2]==target and p[3]==relative and (p[4] or 0)==(x or 0)
            and (p[5] or 0)==(y or 0),"unexpected gap at "..point)
    end
    local green="Interface\\RaidFrame\\ReadyCheck-Ready"
    local red="Interface\\RaidFrame\\ReadyCheck-NotReady"
    local function badge(i,earned,status)
        local row=f.rows[i]
        assert(row.check,"missing completion badge")
        if earned==nil then
            assert(not row.check:IsShown(),"expected neutral for "..f.entries[i].key)
        else
            assert(row.check:IsShown() and row.check.texture==(earned and green or red),
                "expected "..(earned and "green check" or "red X").." for "..f.entries[i].key)
        end
        if status then assert(row.status:GetText()==status,row.status:GetText()) end
    end
    local function initialBadges()
        for i=1,#f.rows do
            if i==2 or i==3 or i==14 then badge(i,nil) else badge(i,false) end
        end
    end
    initialBadges()
    for i,row in ipairs(f.rows) do
        assert(row.check.layer=="OVERLAY" and row.check.sub==1 and row.check.parent==row)
        assert(row.check:GetWidth()==16 and row.check:GetHeight()==16 and row:GetHeight()==52)
        anchor(row.check,1,"CENTER",row.icon,"BOTTOMRIGHT",-2,2)
    end
    badge(2,nil,"Open entry")
    badge(3,nil,"Open")
    badge(14,nil,"Unknown")
    anchor(f.scroll,1,"TOPLEFT",f.right.headerArt,"BOTTOMLEFT")
    anchor(f.scroll,2,"BOTTOMRIGHT",f.right,"BOTTOMRIGHT",0,55)
    assert(f.scroll:GetScrollChild()==f.sheet and f.sheet:GetWidth()==f.scroll:GetWidth())
    assert(banner.parent==f.sheet and f.hero.parent==banner and f.name.parent==banner)
    anchor(banner,1,"TOPLEFT",f.sheet,"TOPLEFT")
    anchor(banner,2,"TOPRIGHT",f.sheet,"TOPRIGHT")
    assert(#banner.textures==4 and not banner.bottom,"unexpected Rewards footer in Attunements")
    local leather=banner.textures[4]
    assert(leather.atlas=="questlog-reward-tile-vertical")
    anchor(leather,1,"TOPLEFT",banner,"TOPLEFT")
    anchor(leather,2,"BOTTOMRIGHT",banner,"BOTTOMRIGHT")
    anchor(f.body,1,"TOPLEFT",f.sheet,"TOPLEFT",13,0)
    anchor(f.body,2,"BOTTOMLEFT",f.sheet,"BOTTOMLEFT",13,0)
    assert(f.body:GetWidth()==758 and f.lines[1].parent==f.body)
    anchor(f.paper,1,"TOPLEFT",f.right.headerArt,"BOTTOMLEFT")
    anchor(f.paper,2,"BOTTOMRIGHT",f.scroll,"BOTTOMRIGHT",0,-6)
    local rail
    for _,frame in ipairs(TestFrames) do
        if frame.parent==f.right and frame.points[1] and frame.points[1][2]==f.scroll then rail=frame end
    end
    assert(rail and rail:GetFrameLevel()>f.scroll:GetFrameLevel())
    anchor(rail,1,"TOPRIGHT",f.scroll,"TOPRIGHT",-2,-6)
    anchor(rail,2,"BOTTOMRIGHT",f.scroll,"BOTTOMRIGHT",-2,0)
    f.scroll:SetSize(800,450)
    f:Refresh()
    assert(f.rule.parent==banner and f.carried.parent==banner and f.caption.parent==f.body)
    assert(f.hero.item==16309 and f.carried:GetText()=="Not carried" and f.carried.justifyH=="RIGHT")
    assert(f.name.justifyH=="CENTER" and f.rule.color[1]==1 and f.carried.color[1]==1)
    local function checkHeader(id,cap,h)
        local a,b,c=unpack(banner.textures,1,3)
        assert(a.texture==id and b.texture==id and c.texture==id)
        -- In QuestlogFrame2x the first wood pixel is y=502, after the
        -- shadow at 480..501. All three slices must start on the same row.
        for _,piece in ipairs({a,b,c}) do
            assert(piece.coords[3]==502/1024,"shadow above carved title")
            assert(piece.coords[4]==592/1024 and piece:GetHeight()==h)
            assert((piece.coords[4]-piece.coords[3])*1024==2*h)
        end
        assert(a:GetWidth()==cap and c:GetWidth()==cap and not b.w)
        anchor(a,1,"TOPLEFT",banner,"TOPLEFT")
        anchor(c,1,"TOPRIGHT",banner,"TOPRIGHT")
        assert(b.points[1][2]==a and b.points[2][2]==c)
        assert(a.coords[1]==.15 and c.coords[2]==.85)
        assert(a.coords[2]==b.coords[1] and b.coords[2]==c.coords[1])
        assert(math.abs((a.coords[2]-a.coords[1])/.7*307-cap)<.001)
    end
    checkHeader(81234,112,45)
    assert(banner.top==45 and f.name.points[1][5]==-14)
    local width,normal=f.sheet:GetWidth(),banner:GetHeight()
    local function top(t) local p=t.points[1]; return -(p[5] or p[3]) end
    local function bounds()
        assert(top(f.rule)>=banner.top and top(f.hero)>=banner.top)
        assert(top(f.caption)==banner:GetHeight()+15)
        assert(f.sheet:GetWidth()==f.scroll:GetWidth() and f.body:GetWidth()==758)
        assert(f.hero.points[1][2]==35 and f.rule.points[1][2]==99)
        local last=math.max(top(f.rule)+f.rule:GetStringHeight(),top(f.carried)+f.carried:GetStringHeight(),
            top(f.hero)+f.hero:GetHeight())
        assert(banner:GetHeight()-last==12,"empty area below the item row")
        assert(top(f.caption)-last==27,"spurious space before the next objective")
    end
    bounds()
    assert(width==800 and f.rule:GetWidth()==468 and f.carried.points[1][4]==749)
    assert(top(f.hero)==banner.top+12 and top(f.caption)==134)
    -- Eight-unit native thumb plus four-unit hit expansion on each side.
    for _,w in ipairs({792,800,809,842}) do
        f.scroll:SetSize(w,450)
        f:Refresh()
        bounds()
        assert(13+f.body:GetWidth()<w-2-8-4)
        assert(f.carried.points[1][4]<w-2-8-4)
    end
    function f.scroll:GetVerticalScroll() return self.scrollY or 0 end
    function f.scroll:SetVerticalScroll(v) self.scrollY=v end
    f.scroll:SetSize(458,450)
    function f.rule:GetStringHeight() return 82 end
    f:Refresh()
    bounds()
    assert(banner:GetHeight()>normal and top(f.carried)>=top(f.rule)+82+6)
    assert(f.rule:GetWidth()==458-2*35-50-14 and f.name:GetWidth()==458-224)
    f.rule.GetStringHeight=nil
    f.scroll:SetSize(width,450)
    f:Refresh()
    assert(banner:GetHeight()==normal and f.scroll:GetVerticalScroll()==0)
    f.scroll:SetVerticalScroll(45)
    f:Refresh()
    assert(f.scroll:GetVerticalScroll()==45 and f.sheet:GetHeight()>450)
    f.scroll:SetVerticalScroll(0)
    assert(f.objective:GetText():find("Helendis") and #f.states[1].steps==16 and step(16)==6502)
    assert(f.nav:IsVisible() and #points==0 and #tracks==0)
    click(f.nav)
    assert(#points==1 and points[1][1]==1428 and points[1][2]==.85)
    active[4182]=true
    refresh("QUEST_ACCEPTED",4182)
    badge(1,false,"In log")
    assert(f.objective:GetText():find("7/15") and f.nav:GetText()=="Track in BazGPS")
    click(f.nav)
    assert(#tracks==1 and tracks[1]==4182)
    ready[4182]=true
    click(f.nav)
    assert(#tracks==1 and #points==1,"a stale route changed the target")
    assert(f.caption:GetText()=="Ready for turn-in" and f.objective:GetText():find("Solomon"))
    badge(1,false,"Turn in")
    click(f.nav)
    assert(#points==2 and points[2][4]:find("Solomon"))
    active[4182],ready[4182],done[4182]=nil,nil,true
    refresh("QUEST_WATCH_UPDATE")
    assert(f.states[1].done==1 and f.nextTitle:GetText()=="The True Masters")
    TestAdvance(.55) -- let BazJournal's delayed QUEST_ACCEPTED refresh finish
    local read0,bags0=checks,counts
    for _=1,50 do TestFire("BAG_UPDATE_DELAYED") end
    TestAdvance(.20)
    assert(checks==read0 and counts-bags0<=30,("bag burst checked %d quests and %d items"):format(checks-read0,counts-bags0))
    read0,bags0=checks,counts
    for _=1,50 do TestFire("QUEST_LOG_UPDATE") end
    TestAdvance(.20)
    assert(checks-read0<=40 and counts==bags0,"quest storm rebuilt bags")
    done[99435]=true
    refresh("QUEST_LOG_UPDATE")
    assert(step(14)==99435 and f.states[1].done==2 and step(f.states[1].next)==6501)
    badge(1,false)
    done[6403],done[6502]=true,true
    refresh("QUEST_LOG_UPDATE")
    assert(f.states[1].done==3 and f.states[1].finished and not f.states[1].key.held)
    badge(1,true,"Turned in")
    bank[16309]=1
    refresh("PLAYERBANKSLOTS_CHANGED")
    assert(f.carried:GetText()=="In character bank" and not f.nav:IsVisible())
    badge(1,true,"In bank")
    bags[16309]=1
    refresh("PLAYER_EQUIPMENT_CHANGED")
    assert(f.carried:GetText()=="Carried" and f.states[1].key.held)
    badge(1,true,"Carried")
    local high=f.sheet:GetHeight()
    click(f.fold)
    assert(f.sheet:GetHeight()<high and not f.lines[1]:IsShown())
    click(f.fold)
    assert(f.lines[16]:IsShown() and f.sheet:GetHeight()==high)

    select(2)
    assert(f.rule:GetText():find("Entry is open") and f.rep:GetText():find("Friendly"))
    assert(f.materials:IsShown() and f.lines[1].item==277172 and f.lines[5].item==277178)
    bags[277172]=1
    refresh("BAG_UPDATE_DELAYED")
    assert(f.lines[1].status:GetText()=="1 / 1")
    read0,bags0=checks,counts
    rank=6
    refresh("UPDATE_FACTION")
    assert(f.rep:GetText():find("Honored") and checks==read0 and counts==bags0)
    badge(2,nil,"Open entry")
    rank=nil
    refresh("UPDATE_FACTION")
    assert(f.rep:GetText():find("Unknown"))
    bags[277154],bags[12360]=1,1
    refresh("BAG_UPDATE_DELAYED")
    assert(f.lines[1].item==12360 and f.lines[1].status:GetText()=="1 / 2")
    assert(f.lines[4].quest.id==96265 and not f.lines[6]:IsShown())
    done[96265],done[96266]=true,true
    refresh("QUEST_LOG_UPDATE")
    assert(not f.materials:IsShown() and not f.states[2].key.held)
    badge(2,false,"Turned in") -- the prison gate still needs the brooch
    bags[277136]=1
    refresh("BAG_UPDATE_DELAYED")
    assert(f.states[2].status=="Carried" and f.objective:GetText():find("prison door"))
    badge(2,true,"Carried")
    select(3)
    assert(not f.fold:IsShown() and not f.rep:IsShown() and not f.nav:IsVisible() and not f.lines[1]:IsShown())
    assert(f.carried:GetText()=="No key needed" and #f.states[3].steps==0)
    badge(3,nil,"Open")
    select(4)
    assert(step(1)==92432 and step(2)==92458)
    select(11)
    assert(step(1)==94980 and step(2)==94981 and f.objective:GetText():find("Farholde"))
    select(8)
    assert(step(1)==5092 and step(8)==5505)
    select(14)
    assert(f.carried:GetText()=="Inventory unknown")
    select(13)
    bags[9241]=1
    refresh("BAG_UPDATE_DELAYED")
    assert(f.nextTitle:GetText()=="Finish the mallet")
    badge(13,false,"Not carried")
    bank[7146],bags[9240]=1,1
    refresh("BAG_UPDATE_DELAYED")
    badge(5,true,"In bank")
    badge(13,true,"Carried")
    -- Reuse the exact same icon anchor for unknown, present and missing.
    local marker=f.rows[5].check
    bank[7146],bags[9240]="unavailable",nil
    refresh("BANKFRAME_CLOSED")
    badge(5,nil,"Not carried")
    badge(13,false,"Not carried")
    bank[7146]=secret
    refresh("PLAYERBANKSLOTS_CHANGED")
    badge(5,nil,"Not carried")
    bank[7146]=nil
    connected=false
    refresh("BAG_UPDATE_DELAYED")
    for i=1,#f.rows do badge(i,nil) end
    connected=true
    refresh("PLAYER_ENTERING_WORLD")
    assert(f.rows[5].check==marker)
    anchor(marker,1,"CENTER",f.rows[5].icon,"BOTTOMRIGHT",-2,2)
    badge(5,false,"Not carried")
    badge(13,false,"Not carried")
    faction=nil
    refresh("UPDATE_FACTION")
    select(4)
    assert(#f.states[4].steps==0 and not f.fold:IsShown() and f.nextTitle:GetText()=="Waiting for faction")
    faction="Horde"
    bags,bank,done,active={},{},{},{}
    refresh("PLAYER_ENTERING_WORLD")
    assert(step(1)==544 and step(2)==93680 and step(5)==96984)
    initialBadges()
    done[93680]=true
    refresh("QUEST_LOG_UPDATE")
    assert(f.states[4].next==1 and f.lines[1].tag:GetText()=="Any order")
    bags[279469]=1 -- quest object, not the usable sewer key
    refresh("BAG_UPDATE_DELAYED")
    assert(not f.states[4].key.held)
    badge(4,false)
    bags[277507]=1
    refresh("BAG_UPDATE_DELAYED")
    assert(f.states[4].key.held and not f.states[4].finished)
    badge(4,true,"Carried")
    select(8)
    assert(step(1)==5096 and step(8)==5511)
    select(11)
    assert(step(1)==94973 and step(2)==94974 and f.objective:GetText():find("Rog'mar"))
    select(1)
    assert(#f.states[1].steps==15 and step(1)==98325 and step(15)==6602)
    done[6570],done[6584],done[6583]=true,true,true
    refresh("QUEST_LOG_UPDATE")
    assert(step(f.states[1].next)==6582)
    done[6582]=true
    refresh("QUEST_LOG_UPDATE")
    assert(step(f.states[1].next)==6585)
    done[6585],done[6601],done[6602]="absent","error",secret
    refresh("QUEST_LOG_UPDATE")
    badge(1,nil,"Unknown") -- unknown quest flags even with a confirmed zero item count
    bags[16309]=secret
    refresh("PLAYER_ENTERING_WORLD")
    assert(f.states[1].unknown==3 and not f.fold.track:IsShown() and f.carried:GetText()=="Inventory unknown")
    badge(1,nil,"Unknown")
    assert(not f.nav:IsVisible() and f.nextTitle:GetText()=="Checking quest progress")
    assert(f.states[2].done==0 and not f.states[2].key.held,"previous character leaked")
    assert(not f.body.scripts.OnUpdate and not f.sheet.scripts.OnUpdate and not f.index.scripts.OnUpdate)
    local rows=#TestFrames
    for _=1,3 do for i=1,15 do select(i) end end
    assert(rows==#TestFrames,"unbounded row allocation")

    -- Native WoW sends OnHide and OnShow on ancestor visibility changes.
    -- The widget shim only toggles the visible flag, so deliver these hooks.
    TestFire("BAG_UPDATE_DELAYED")
    page.scripts.OnHide(page)
    tab.scripts.OnHide(tab)
    assert(not f.listening)
    checkEye(false)
    local samples=group.samples
    read0,bags0=checks,counts
    TestFire("BAG_UPDATE_DELAYED")
    TestFire("QUEST_LOG_UPDATE")
    TestFire("UPDATE_FACTION")
    TestAdvance(.65)
    assert(checks==read0 and counts==bags0 and not f.queued and group.samples==samples)
    checkEye(false)
    page.scripts.OnShow(page)
    tab.scripts.OnShow(tab)
    assert(f:IsVisible() and group:IsPlaying())
    pick("daily")
    assert(not f:IsVisible() and page.list:IsVisible() and page.zones.divider:IsVisible())
    checkEye(false)
    group:Stop() -- Simulate a client resetting animation groups on ancestor hide.
    tab.scripts.OnShow(tab)
    checkEye(false)
    for _=1,5 do pick("attunements"); pick("daily") end
    checkEye(false)
    faction,active,done="Alliance",{[4182]=true},{}
    bags,bank={},{}
    C_QuestLog.GetNumQuestLogEntries=function() return 1 end
    C_QuestLog.GetInfo=function(i) return {questID=4182,title=titles[4182],level=54} end
    pick("attunements")
    select(1)
    BazGPS=nil
    f:Refresh()
    assert(not f.nav:IsVisible() and f.open:IsVisible())
    click(f.open)
    assert(page.view=="active" and page.selected==4182 and page.track:IsVisible() and not group:IsPlaying())
    pick("attunements")
    click(f.lines[1])
    assert(page.view=="active" and page.selected==4182 and not f:IsVisible())
    pick("attunements")
    UnitIsConnected=oldConnection
    C_QuestLog,C_Item,C_Reputation,UnitFactionGroup,BazGPS,issecretvalue,journal.Starter,C_Map.GetAreaInfo=unpack(saved,1,8)
    host:OpenQuestJournal(99)
    assert(page.selected==99 and page.view=="active" and not f:IsVisible() and page.detail:IsVisible())
    host.Window:Hide()
    print("Attunements passed: 15 entries, character checks, red X and neutral states, single paused eye, sliced Rewards banner, both factions, branches, keys, reputation, events, links, GPS and hide/reopen")
end
