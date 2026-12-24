-- Simulate clicks on the real BazLib tab buttons and changing client data.
local host, window = BazUI, BazUI.Window
host:OpenTab("character")
local page = window.pages.character
local view = page.modes
local fitting=page.gear.railFitting
assert(fitting:IsVisible() and select(2,fitting:GetPoint())==page.leftDivider)
assert(select(4,fitting:GetPoint())==.5 and select(5,fitting:GetPoint())==-539.5)
assert(#page.gear.slots==19)
do
    local tooltip,link,suppress=GameTooltip,GetInventoryItemLink,GameTooltip_SuppressAutomaticCompareItem
    local slot=page.gear.slots[1]
    GetInventoryItemLink=function() return "item:1" end
    GameTooltip_SuppressAutomaticCompareItem=function(t) t.suppressed=true end
    GameTooltip={
        SetOwner=function(t,owner) t.owner=owner end,
        SetInventoryItem=function(t,unit,id)
            assert(t.suppressed and unit=="player" and id==slot.inventoryID)
            t.item=true
        end,
        Show=function(t) t.shown=true end,
    }
    slot.scripts.OnEnter(slot)
    assert(GameTooltip.owner==slot and GameTooltip.item and GameTooltip.shown)
    GameTooltip,GetInventoryItemLink,GameTooltip_SuppressAutomaticCompareItem=tooltip,link,suppress
end
for _,slot in ipairs(page.gear.slots) do
    local bg=slot.slotBackground
    assert(#bg==9 and bg[5]:GetWidth()==slot:GetWidth()-14 and bg[5]:GetHeight()==slot:GetHeight()-14)
    for i,piece in ipairs(bg) do
        assert(piece.texture==12347)
        if i%3~=2 then assert(piece:GetWidth()==7) end
        if i<=3 or i>=7 then assert(piece:GetHeight()==7) end
        if i%3~=0 then assert(piece.coords[2]==bg[i+1].coords[1]) end
        if i<=6 then assert(piece.coords[4]==bg[i+3].coords[3]) end
    end
end
do
    local banners={}
    for _,tex in ipairs(page.gear.textures) do
        if tex.texture==12346 then banners[#banners+1]=tex end
    end
    assert(#banners==18)
    for i=1,16,3 do
        local l,m,r=banners[i],banners[i+1],banners[i+2]
        assert(l:GetWidth()==22 and m:GetWidth()==370 and r:GetWidth()==22)
        assert(l.coords[2]==m.coords[1] and m.coords[2]==r.coords[1])
    end
end
local function visit(id)
    local key = "character:"..id
    local button = window.sideStrip.buttons[key]
    assert(button:IsVisible())
    button.scripts.OnMouseUp(button,"LeftButton",true)
    assert(window.sideStrip.selected==key and page.stage:IsVisible())
    assert(view.list:IsVisible()==(id~="equipment"))
    assert(fitting:IsVisible()==(id=="equipment"))
    for _,tex in ipairs(view.list.textures) do assert(tex.atlas~="common-insideframe") end
    assert(view.list.textures[1].atlas=="UI-Character-Info-Stat-BG")
    assert(page.gear.textures[1].atlas==view.list.textures[1].atlas)
    assert(select(2,view.list.headerArt:GetPoint())==view.list.textures[1])
    assert(page.sidebar:IsVisible()==(id=="equipment"))
end
function UnitSex() return 2 end
function GetText(key) return key end
local faction = {name="Ironforge",reaction=5,factionID=47,currentStanding=5000,
    currentReactionThreshold=3000,nextReactionThreshold=9000,description="Dwarves"}
C_Reputation = {
    GetNumFactions=function() return 1 end,GetFactionDataByIndex=function() return faction end,
    SetWatchedFactionByIndex=function(i) faction.isWatched=i==1 end,
}
page.sidebar.buttons[2].scripts.OnClick()
visit("reputation")
assert(GetPaperDollSideBarFrame(2):GetParent()==PaperDollFrame)
assert(view.body:GetText():find("2000 / 6000"))
local rep=view.rows[1]
assert(rep.bar:IsShown() and rep.bar.value:GetText()=="2000 / 6000   (33%)")
assert(view.list:GetWidth()==page.gear:GetWidth() and rep:GetWidth()==394)
assert(math.abs(rep.bar.earned:GetWidth()-376/3)<.001)
assert(not rep.fill or not rep.fill:IsShown())
view.action.scripts.OnClick()
assert(faction.isWatched)
local active=true
function C_Reputation.IsFactionActive(i) assert(i==1); return active end
function C_Reputation.SetFactionActive(i,v) assert(i==1); active=v end
function C_Reputation.ToggleFactionAtWar(i) assert(i==1); faction.atWarWith=not faction.atWarWith end
view.war.scripts.OnClick()
assert(not faction.atWarWith)
faction.canSetInactive,faction.canToggleAtWar=true,true
view.war.scripts.OnClick()
view.inactive.scripts.OnClick()
assert(faction.atWarWith and not active and view.inactive:GetText()=="Make active")
view.war.scripts.OnClick()
view.inactive.scripts.OnClick()
assert(not faction.atWarWith and active)
local header={name="Alliance",isHeader=true,isCollapsed=false}
function C_Reputation.GetFactionDataByIndex() return header end
function C_Reputation.CollapseFactionHeader() header.isCollapsed=true end
function C_Reputation.ExpandFactionHeader() header.isCollapsed=false end
local function checkHeader(row)
    assert(row:GetHeight()==40 and not row.bg:IsShown() and row.titleArt[1]:IsShown())
    assert(row.titleArt[1]:GetWidth()==22 and row.titleArt[2]:GetWidth()==350 and row.titleArt[3]:GetWidth()==22)
end
visit("equipment")
visit("reputation")
checkHeader(rep)
rep.scripts.OnClick(rep)
assert(header.isCollapsed and rep.minus:IsShown() and rep.plusStem:IsShown())
assert(rep.minus:GetWidth()==9 and rep.plusStem:GetHeight()==9)
for _,stroke in ipairs({rep.minus,rep.plusStem}) do
    local point,owner,edge,x,y=stroke:GetPoint()
    assert(point=="CENTER" and owner==rep and edge=="RIGHT" and x==-20 and y==1)
end
rep.scripts.OnClick(rep)
assert(not header.isCollapsed and rep.minus:IsShown() and not rep.plusStem:IsShown())
function C_Reputation.GetFactionDataByIndex() return faction end
local skills = {
    {parentSkillLineID=0,isHeader=true,skillID=10,name="Weapons"},
    {parentSkillLineID=0,skillID=50,name="Staves",rank=55,maxRank=100,modifier=3},
    {parentSkillLineID=0,skillID=51,name="Wands",rank=60,maxRank=100},
}
C_SkillInfo = {
    GetNumSkillLines=function() return skills[1].isCollapsed and 1 or 3 end,
    GetSkillLineInfo=function(i) return skills[i] end,
    CollapseSkillHeader=function() skills[1].isCollapsed=true end,
    ExpandSkillHeader=function() skills[1].isCollapsed=false end,
}
visit("skills")
checkHeader(rep)
assert(not view.war:IsShown() and not view.inactive:IsShown())
local skill=view.rows[2]
assert(skill:GetHeight()==40 and skill.fill:IsShown() and skill.fill:GetHeight()==12)
assert(not skill.fill.value and math.abs(skill.fill.earned:GetWidth()-206.8)<.001)
assert(not rep.bar:IsShown())
assert(select(4,rep.label:GetPoint())==31 and rep.minus:IsShown())
assert(view.body:GetText():find("Effective rank  58"))
view.rows[1].scripts.OnClick(view.rows[1])
assert(not view.rows[2]:IsShown())
view.rows[1].scripts.OnClick(view.rows[1])
assert(view.rows[2]:IsShown())
view.search:SetText("wand")
view.search.scripts.OnTextChanged()
assert(view.rows[1].item.name=="Wands")
assert(not rep.minus:IsShown() and not rep.plusStem:IsShown())
assert(not rep.titleArt[1]:IsShown() and rep.bg:IsShown())
skills[3].rank=73
TestFire("SKILL_LINES_CHANGED")
view.list.scripts.OnUpdate(view.list)
assert(view.body:GetText():find("73 / 100"))
Enum.PvPRanks = {Rank_1=1}
function GetCurrentArenaSeason() return 1 end
C_MajorFactions = {
    GetMajorFactionProgressionInfo=function() return {renownLevel=1,maxLevel=2,renownReputationEarned=40,renownLevelThreshold=100} end,
    GetTotalReputationForRenownLevel=function(_,i) return 100*i end,
    GetRenownRewardsForLevel=function() return {{description="Rank reward"}} end,
}
visit("pvp")
checkHeader(view.rows[2])
assert(view.body:GetText():find("40 / 100"))
view.rows[4].scripts.OnClick(view.rows[4])
assert(view.body:GetText():find("Rank reward"))
local token = {name="Marks",currencyID=123,quantity=42,maxQuantity=100,discovered=true}
C_CurrencyInfo = {GetCurrencyListSize=function() return 2 end,GetCurrencyListInfo=function(i)
    if i==2 then return {name="Other",isHeader=true,isHeaderExpanded=true} end
    return token
end}
C_CurrencyInfo.SetCurrencyBackpack=function(i,on) assert(i==1) token.isShowInBackpack=on end
visit("currency")
checkHeader(view.rows[2])
assert(view.body:GetText():find("Total cap   100"))
view.action.scripts.OnClick()
assert(token.isShowInBackpack)
C_CurrencyInfo.GetCurrencyListSize=function() return 0 end
TestFire("CURRENCY_DISPLAY_UPDATE")
view.list.scripts.OnUpdate(view.list)
assert(not view.action:IsShown() and not view.rows[1]:IsShown() and view.body:GetText()=="")
function GetStatisticsCategoryList() return {5,2} end
function GetCategoryInfo(id) if id==5 then return "Travel",2 end return "World",-1 end
function GetCategoryNumAchievements(id) return id==5 and 1 or 0 end
function GetStatistic() return "123",false,42 end
function GetAchievementInfo() return 42,"Flights" end
visit("statistics")
checkHeader(view.rows[1])
local stripe=view.rows[2]
assert(select(4,stripe:GetPoint())==16 and select(4,stripe.bg:GetPoint())==-16)
assert(stripe:GetWidth()==394 and stripe:GetParent():GetWidth()==427)
assert(select(4,stripe.bg:GetPoint(2))==17)
assert(view.rows[1].item.name=="World" and view.body:GetText():find("Flights"))
local group=view.rows[1]
group.scripts.OnClick(group)
assert(group.plusStem:IsShown() and not stripe:IsShown())
view.search:SetText("travel")
view.search.scripts.OnTextChanged()
assert(group.item.name=="World / Travel" and not group.minus:IsShown())
view.search:SetText("")
view.search.scripts.OnTextChanged()
assert(group.plusStem:IsShown() and not stripe:IsShown())
function GetCategoryNumAchievements(id) return id==5 and 1 or 2 end
group.scripts.OnClick(group)
assert(stripe.item.name=="General" and stripe.item.value=="2")
stripe.scripts.OnClick(stripe)
assert(view.rows[3].item.name=="Travel" and view.body:GetText():find("World / General"))
host:OpenTab("talents")
assert(not window.sideStrip.buttons["character:statistics"]:IsShown())
host:OpenTab("character")
assert(window.sideStrip.selected=="character:statistics" and view.detail:IsVisible())
visit("equipment")
assert(page.gear:IsVisible() and page.stats:IsVisible())
print("Character modes passed")
