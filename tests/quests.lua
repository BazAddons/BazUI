local host= BazUI
local page=host.Window.pages.quests
local log=C_QuestLog
local quests={"Old Road","Westfall Stew","Next Step","Daily Bread","Orcs only","Redridge"}
local done={[1]=true,[4]=true}
local active={2,99}
local watched,shared,abandoned
local function noop() end
function UnitRace() return "Human","Human",1 end
function UnitClass() return "Mage","MAGE",8 end
function GetProfessions() end
C_Map={GetAreaInfo=function(id) return id==40 and "Westfall" or "Redridge" end}
local db={
    Enum={raceMaskById={[1]=1}},
    Npc={name=function() return "Guard" end},
    Quest={
        startedBy=function(i) if i==2 then return {{1}} end end,
        finishedBy=function(i) if i==2 then return {{2}} end end,
        GetAllIds=function()
            local ids={1,2,3,4,5,6}
            for i=7,302 do ids[i]=i end
            return ids
        end,
        name=function(i) return quests[i] end,
        questLevel=function(i) return i end,
        requiredLevel=function() return 1 end,
        zoneOrSort=function(i) return i==6 and 44 or 40 end,
        requiredRaces=function(i) return i==5 and 2 or 1 end,
        requiredClasses=noop,requiredSkill=noop,questFlags=noop,
        specialFlags=function(i) return i==4 and 1 end,
        exclusiveTo=noop,breadcrumbForQuestId=noop,availableUntilCompleted=noop,
        nextQuestInChain=function(i) if i<3 then return i+1 end end,
        objectivesText=function(i) return {"Talk to the guard."} end,
    }
}
function GetLibQuestieDB(version,name) assert(version==6 and name=="BazUI"); return db end
function log.GetLogIndexForQuestID(id) for i,q in ipairs(active) do if q==id then return i end end end
function log.GetNumQuestLogEntries() return #active end
function log.GetInfo(i) local id=active[i]; return {questID=id,title=quests[id] or "New arrival"} end
function log.IsQuestFlaggedCompleted(id) return done[id] end
function log.GetQuestObjectives() return {{text="Cook stew 1/2"}} end
function log.GetQuestWatchType() if watched then return 0 end end
function log.AddQuestWatch(id) watched=id end
function log.RemoveQuestWatch() watched=nil end
function log.IsPushableQuest() return true end
function log.CanAbandonQuest() return true end
function log.IsComplete() return false end
function IsInGroup() return true end
function GetQuestLogQuestText(i) return "Description "..i,"Find ingredients" end
function GetQuestLogRewardXP() return 300 end
function GetQuestLogRewardMoney() return 0 end
function GetNumQuestLogRewards() return 1 end
function GetNumQuestLogChoices() return 1 end
function GetQuestLogRewardInfo() return "Shield",1234,1 end
function GetQuestLogChoiceInfo() return "Sword",456,1 end
function QuestMapQuestOptions_ShareQuest(id) shared=id end
function QuestMapQuestOptions_AbandonQuest(id) abandoned=id end
local function view(id)
    local b=host.Window.sideStrip.buttons["quests:"..id]
    b.scripts.OnMouseUp(b,"LeftButton",true)
    assert(page.view==id)
end
local function find(value)
    for _,r in ipairs(page.detail.rows) do
        if r:IsShown() and (r.text:GetText():find(value,1,true)
            or (r.location and r.location:IsShown() and r.location:GetText()==value)) then return r end
    end
end
local oldTag,oldAtlas,oldTexture=log.GetQuestTagInfo,QuestUtils_GetQuestTagAtlas,C_Texture.GetAtlasInfo
local dungeonID=Enum.QuestTag and Enum.QuestTag.Dungeon or 81
function log.GetQuestTagInfo(id)
    if id==2 then return {tagID=dungeonID,tagName="Dungeon"} end
end
function QuestUtils_GetQuestTagAtlas(tag) assert(tag==dungeonID); return "DungeonSpiral" end
function C_Texture.GetAtlasInfo(name)
    if name=="DungeonSpiral" then return {} end
    return oldTexture(name)
end
assert(not BazQuest)
host:OpenQuestJournal(2)
assert(page.pendingQuest==2)
TestAdvance(.1)
assert(page.selected==2 and page.view=="active" and page.zone==40)
local originalFrame,oldUtil,oldSuper=CreateFrame,POIButtonUtil,C_SuperTrack
local oldComplete=log.IsComplete
POIButtonUtil={Style={QuestInProgress="dots",QuestComplete="turnin"}}
C_SuperTrack={GetSuperTrackedQuestID=function() return 2 end}
function CreateFrame(kind,name,parent,template)
    local f=originalFrame(kind,name,parent,template)
    if template=="POIButtonTemplate" then
        function f:SetQuestID(id) self.markerID=id end
        function f:SetStyle(style) self.markerStyle=style end
        function f:SetSelected(v) self.highlighted=v end
        function f:UpdateButtonStyle() self.updated=true end
    end
    return f
end
page:Refresh()
local first=page.list.rows[1]
local poi=first.poi
assert(poi.markerID==2 and poi.markerStyle=="dots" and poi.highlighted and poi.updated)
assert(not first.icon:IsShown() and poi.canClick==false)
log.IsComplete=function(id) return id==2 end
C_SuperTrack.GetSuperTrackedQuestID=function() return 99 end
page:Refresh()
assert(first.poi==poi and poi.markerStyle=="turnin" and not poi.highlighted)
CreateFrame,POIButtonUtil,C_SuperTrack,log.IsComplete=originalFrame,oldUtil,oldSuper,oldComplete
page:Refresh()
assert(not poi:IsShown() and first.icon:IsShown() and first.icon.atlas:lower():find("in%-progress"))
local track=page.zones.rows[1].track
assert(track:GetHeight()==12 and not track.value)
local zoneRow=page.zones.rows[1]
for _,pane in ipairs({page.zones,page.list,page.detail}) do
    for _,tex in ipairs(pane.textures) do assert(tex.atlas~="common-insideframe") end
end
for _,pane in ipairs({page.zones,page.list}) do
    assert(pane.scroll:GetWidth()==pane:GetWidth() and pane.rows[1].bg:GetWidth()==pane:GetWidth())
end
assert(track:GetWidth()==zoneRow:GetWidth()-18 and zoneRow.count:GetPoint()=="TOPRIGHT")
page.zones.scroll:SetHeight(500)
page:Refresh()
assert(zoneRow:GetWidth()==278 and track:GetWidth()==260)
page.zones.scroll:SetHeight(40)
page:Refresh()
assert(zoneRow:GetWidth()==258 and track:GetWidth()==240)
local sides=host.Window.sideStrip
assert(sides.buttons["quests:active"].restY==host.Window.tabArea:GetHeight()+45)
for _,tab in ipairs(sides.order) do
    local u,v,s,t=unpack(tab.pullArt.coords)
    assert(u==.1 and v==.9 and s==.1 and t==.9)
    assert(tab.pullArt:GetWidth()==50 and tab.pullArt:GetHeight()==50)
end
assert(find("Cook stew") and find("Description 1"))
assert(page.detail.paper.atlas=="QuestDetailsBackgrounds")
local titleRow=page.detail.rows[1]
assert(titleRow.title:GetText()=="Westfall Stew")
assert(titleRow.dungeon:IsShown() and titleRow.dungeon.atlas=="DungeonSpiral")
local _,parent,anchor,_,offsetY=titleRow.dungeon:GetPoint()
assert(parent==titleRow and anchor=="CENTER" and offsetY==2)
assert(page.list.rows[1].name:GetText()=="|A:DungeonSpiral:16:16|a Westfall Stew")
log.GetQuestTagInfo,QuestUtils_GetQuestTagAtlas,C_Texture.GetAtlasInfo=oldTag,oldAtlas,oldTexture
page:Refresh()
assert(titleRow.title:GetText()=="Westfall Stew" and page.list.rows[1].name:GetText()=="Westfall Stew")
assert(titleRow.title:IsShown() and not titleRow.rule:IsShown())
assert(titleRow.title:GetPoint()=="CENTER" and titleRow.title.justifyH=="CENTER")
assert(not titleRow.dungeon:IsShown())
local pieces=titleRow.titleBar
assert(#pieces==9 and titleRow:GetHeight()>=40)
pieces:SetHeight(64)
for i,piece in ipairs(pieces) do
    assert(piece:IsShown() and piece:GetHeight()==(i>=4 and i<=6 and 28 or 18))
    assert(piece.coords[3]<piece.coords[4])
    if i>3 then
        assert(select(2,piece:GetPoint())==pieces[i-3])
        assert(piece.coords[3]==pieces[i-3].coords[4])
    end
end
pieces:SetHeight(titleRow:GetHeight())
assert(find("Location").heading:IsShown() and find("Location").rule:IsShown())
assert(find("Start").icon.atlas:lower():find("questnormal"))
assert(find("Turn in").icon.atlas:lower():find("questturnin"))
for _,row in ipairs({find("Start"),find("Turn in")}) do
    assert(row.text:GetText()=="Guard" and row.location:IsShown())
    assert(row.text:GetPoint()== "TOPLEFT" and select(2,row.text:GetPoint())==97)
    local point,parent,relative,x,y=row.icon:GetPoint()
    assert(point=="LEFT" and parent==row and relative=="TOPLEFT" and x==12 and y==-9)
end
assert(find("Old Road").step:GetText()=="1" and find("Next Step").step:GetText()=="3")
assert(find("Next Step").band:IsShown()==false)
local dock=page.detail.rewards
local inset=dock.rows[1].inset
for _,slice in ipairs(inset) do
    local point,icon,relative,offset,y=slice:GetPoint()
    assert(point=="LEFT" and icon==dock.rows[1].icon and relative=="RIGHT" and offset>=2 and y==0)
    assert(slice:GetHeight()==icon:GetHeight())
end
assert(#inset==3 and inset[1]:GetWidth()==7 and inset[2]:GetWidth()==165 and inset[3]:GetWidth()==7)
assert(inset[1].coords[2]==inset[2].coords[1] and inset[2].coords[2]==inset[3].coords[1])
assert(dock:IsShown() and dock.rows[1].text:GetText()=="300 XP")
assert(dock.rows[2].text:GetText()=="Shield" and dock.rows[2].kind=="reward")
assert(dock.rows[3].text:GetText()=="Sword" and dock.rows[3].kind=="choice")
assert(dock.rows[3].quest==2 and dock.rows[3].slot==1)
do
    local xp,money,items,choices,coins=GetQuestLogRewardXP,GetQuestLogRewardMoney,GetNumQuestLogRewards,GetNumQuestLogChoices,GetMoneyString
    GetNumQuestLogChoices=function() return 10 end
    GetQuestLogRewardMoney=function() return 3500 end
    GetMoneyString=function(n) assert(n==3500); return "35 silver" end
    page:Refresh()
    assert(dock:GetHeight()==212 and dock.body:GetHeight()>212)
    assert(dock.rows[2].text:GetText()=="35 silver" and dock.rows[13].slot==10)
    local function zero() return 0 end
    GetQuestLogRewardXP,GetQuestLogRewardMoney,GetNumQuestLogRewards,GetNumQuestLogChoices=zero,zero,zero,zero
    page:Refresh()
    assert(not dock:IsShown() and not dock.rows[13]:IsShown() and page.track:IsShown())
    GetQuestLogRewardXP,GetQuestLogRewardMoney,GetNumQuestLogRewards,GetNumQuestLogChoices,GetMoneyString=xp,money,items,choices,coins
    page:Refresh()
    assert(dock:IsShown() and dock:GetHeight()<212 and not dock.rows[4]:IsShown())
end
page.track.scripts.OnClick()
assert(watched==2)
page.track.scripts.OnClick()
assert(not watched)
page.share.scripts.OnClick()
page.abandon.scripts.OnClick()
assert(shared==2 and abandoned==2)
find("Next Step").scripts.OnClick()
assert(page.view=="all" and page.selected==3 and not page.track:IsShown())
assert(not dock:IsShown() and not dock.rows[1]:IsShown())
assert(find("Talk to the guard."))
assert(not find("Location") and not find("Start") and not find("Turn in"))
assert(find("Talk to the guard.").icon:IsShown()==false)
assert(page.zones.footer:GetText():find("1/4",1,true))
view("remaining")
assert(page.list.rows[2]:IsShown() and not page.list.rows[3]:IsShown())
view("done")
assert(page.selected==1)
view("daily")
assert(page.selected==4)
view("all")
page.search:SetText("REDRIDGE")
page.search.scripts.OnTextChanged()
assert(page.selected==6)
host:OpenQuestJournal(99)
assert(page.selected==99 and page.track:IsVisible())
host:OpenQuestJournal(2)
active={99}
done[2]=true
TestFire("QUEST_TURNED_IN",2)
TestAdvance(.6)
view("done")
assert(page.zones.footer:GetText():find("2/4",1,true))
host:OpenQuestJournal(nil,true)
assert(not host.Window.frame:IsShown())
print("Quest journal passed: standalone, indexing, five views, action callbacks, chain, rewards, progress")
