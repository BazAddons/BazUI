local api,window = C_TradeSkillUI,BazUI.Window
function api.GetProfessionInfoBySkillLineID(line)
    return {profession=line==164 and Enum.Profession.Blacksmithing or Enum.Profession.Cooking}
end
local getAtlas=C_Texture.GetAtlasInfo
function C_Texture.GetAtlasInfo(name)
    if name=="Profession-overview-Card" or name=="Profession-overview-Card-Smithing" or name=="Profession-overview-card-generic-cooking" then
        local primary=name~="Profession-overview-card-generic-cooking"
        return {file=12345,width=primary and 664 or 225,height=primary and 142 or 275,
            leftTexCoord=.1,rightTexCoord=.9,topTexCoord=.2,bottomTexCoord=.8}
    end
    if name=="Profession-background-card-Blacksmithing" or name=="Profession-background-card-Cooking" then
        return {width=360,height=500,leftTexCoord=.1,rightTexCoord=.9,topTexCoord=.2,bottomTexCoord=.8}
    end
    return getAtlas(name)
end
local copper,known,opened,active,cache,linked=3,false,nil,nil,nil,false
function GetProfessions()
    if known then return nil,2,nil,nil,5 end
end
function GetProfessionInfo(index)
    if index==2 then return "Smithing",100,40,75,1,12,164,5 end
    return "Cooking",101,20,75,1,28,185,0
end
function C_SpellBook.GetSpellBookItemInfo(slot) return {spellID=slot} end
function api.CanTradeSkillShowCraftingUI(id) return id==13 or id==29 end
function api.GetBaseProfessionInfo() return active and {professionID=active} end
function api.GetProfessionSpells(id)
    if id==164 then return {12,11,13,14,11} end
    return {}
end
function api.GetRecipeInfo(id)
    if id==14 then return nil end
    return {recipeID=id,name=({[11]="Axe",[12]="Belt",[13]="Dagger",[15]="Soup"})[id],learned=id~=13}
end
function api.GetCraftableCount(id) return id==11 and math.floor(copper/2) or 0 end
function api.GetRecipeDescription(id) return "Recipe "..id end
function api.GetRecipeRequirements(id) return {{met=false,name="Anvil"}} end
function api.GetRecipeSchematic(id)
    return {quantityMin=1,quantityMax=2,reagentSlotSchematics={
        {required=true,quantityRequired=2,reagents={{itemID=88}}},
        {hiddenInCraftingForm=true,quantityRequired=1,reagents={{itemID=89}}}
    }}
end
function C_Item.GetItemNameByID(id) return cache end
function C_Item.GetItemIconByID(id) return 345 end
function C_Item.RequestLoadItemDataByID(id) assert(id==88) end
function C_Item.GetItemCount(id,bank) assert(id==88 and not bank); return copper end
function api.IsTradeSkillLinked() return linked end
function api.IsTradeSkillGuild() return false end
function api.IsNPCCrafting() return false end
function api.GetFilteredRecipeIDs() return {15} end
function api.OpenRecipe(id) opened=id end
function api.OpenTradeSkill(id) opened=id; return true end
local function fire(...)
    TestFire(...)
    TestAdvance(.01)
end
function api.GetProfessionInfoByRecipeID(id)
    if id==16 then return {professionID=1001,parentProfessionID=171} end
    if id==17 then return {professionID=171} end
end
fire("NEW_RECIPE_LEARNED",16,2,10)
fire("NEW_RECIPE_LEARNED",16,2,10)
assert(BazUIWindowDB.recipeIDs[171][16] and BazUIWindowDB.recipeIDs[171][10] and not opened)
BazUI:OpenTab("professions")
local p=window.pages.professions
assert(not p.skill and p.overview and p.cards[1].empty:IsVisible() and not p.action:IsVisible())
known=true
fire("SKILL_LINES_CHANGED")
assert(not p.cards[1].skill and p.cards[2].skill.line==164 and p.cards[3].skill.line==185)
assert(p.cards[2].atlas=="Profession-overview-Card-Smithing")
assert(p.cards[3].atlas=="Profession-overview-card-generic-cooking")
do
    local smith,cook=p.cards[2],p.cards[3]
    assert(smith:GetHeight()==364 and cook:GetHeight()==242)
    assert(#smith.training==3 and #cook.training==1 and not p.cards[1].training[1]:IsShown())
    assert(cook.training[1].entry.sub=="Journeyman" and cook.training[1].entry.rank==50)
    assert(not p.cards[1].illustration:IsShown())
    for _,c in ipairs(p.cards) do
        assert(#c.trim==9)
        for _,i in ipairs({1,3,7,9}) do
            assert(c.trim[i]:GetWidth()==16 and c.trim[i]:GetHeight()==16)
        end
        assert(c.trim[5]:GetWidth()==c:GetWidth()-32 and c.trim[5]:GetHeight()==c:GetHeight()-32)
    end
    assert(cook.fade:IsShown() and not smith.fade:IsShown())
    for _,c in ipairs({smith,cook}) do
        local tile=C_Texture.GetAtlasInfo(c.atlas)
        local l,r,t,b=unpack(c.illustration.coords)
        local aspect=((r-l)*tile.width/.8)/((b-t)*tile.height/.6)
        assert(math.abs(aspect-c.illustration:GetWidth()/c.illustration:GetHeight())<.001)
        assert(c.illustration:GetHeight()==c:GetHeight()-32 and c.illustration:GetWidth()<=c:GetWidth()-32)
    end
    local guid,money=UnitGUID,GetMoneyString
    local who="smith"
    UnitGUID=function() return who end
    GetMoneyString=function(v) return tostring(v).." copper" end
    local offers={{"Buckle","available",30},{"Axe","unavailable",60},{"Hammer","unavailable",55},
        {"Blade","unavailable",70},{"Cooking","unavailable",50,"Journeyman"}}
    function GetNumTrainerServices() return #offers end
    function GetTrainerServiceInfo(i) return offers[i][1],offers[i][2],123,10,offers[i][4] end
    function GetTrainerServiceSkillReq(i) return i==5 and "Cooking" or "Smithing",offers[i][3] end
    function GetTrainerServiceNumAbilityReq() return 0 end
    function GetTrainerServiceCost(i) return i*100 end
    fire("TRAINER_SHOW")
    assert(smith.training[1].entry.name=="Buckle" and smith.training[2].entry.name=="Hammer")
    assert(smith.training[3].entry.name=="Axe" and cook.training[1].entry.cost==500)
    assert(cook.training[1].cost:GetText()=="500 copper" and cook.training[1].entry.level==10)
    offers[1][2]="used"
    fire("TRAINER_UPDATE")
    assert(smith.training[1].entry.name=="Hammer")
    fire("TRAINER_CLOSED")
    who="another"
    p:Refresh()
    assert(not cook.training[1].entry.cost and not smith.training[2]:IsShown())
    UnitGUID,GetMoneyString=guid,money
    p:Refresh()
end
p.cards[2].abilities[1].scripts.OnClick(p.cards[2].abilities[1])
assert(#p.skills==2 and p.line==164 and #p.recipes==2 and p.selected==11)
assert(BazUIWindowDB.recipeIDs[164][11] and BazUIWindowDB.recipeIDs[164][13])
do
    local info,form=api.GetRecipeInfo,api.GetRecipeSchematic
    function api.GetRecipeInfo(id)
        local r=info(id)
        if r then r.icon=700+id end
        return r
    end
    function api.GetRecipeSchematic(id)
        local s=form(id)
        s.icon=id==11 and 0 or ""
        return s
    end
    p:Refresh()
    assert(p.result:GetTexture()==711 and p.result:GetTexture()==p.rows[1].icon:GetTexture(),"selected recipe icon missing")
    p.search:SetText("belt")
    p:Refresh()
    assert(p.result:GetTexture()==712 and p.result:GetTexture()==p.rows[1].icon:GetTexture(),"stale recipe icon")
    api.GetRecipeInfo,api.GetRecipeSchematic=info,form
    p.search:SetText("")
    p:Refresh()
end
assert(not BazUIWindowDB.recipeIDs[164][14] and BazUIWindowDB.partialRecipeLists[171])
do
    local spells,info=api.GetProfessionSpells,api.GetRecipeInfo
    api.GetProfessionSpells=function() return {} end
    api.GetRecipeInfo=function(id)
        local r=info(id)
        if r then r.learned=id==13 end
        return r
    end
    p:Refresh()
    assert(#p.recipes==1 and p.selected==13 and not opened)
    api.GetProfessionSpells,api.GetRecipeInfo=spells,info
    p:Refresh()
end
local made,popup
local originalPopup=StaticPopup_Show
StaticPopup_Show=function(dialog,name,_,id) popup={dialog,name,id} end
p.unlearn.scripts.OnClick()
assert(popup[1]=="UNLEARN_SKILL" and popup[3]==164)
StaticPopup_Show=originalPopup
assert(select(2,p.spellButtons[1]:ResolveClick("LeftButton"))==13)
Enum.TradeskillRecipeType={Item=1}
local schematic,requirements=api.GetRecipeSchematic,api.GetRecipeRequirements
function api.GetRecipeSchematic(id)
    local s=schematic(id)
    s.recipeType=1
    s.outputItemID=888
    return s
end
function api.CraftRecipe(id,n) assert(id==11 and n==1); made=(made or 0)+1 end
function api.IsRecipeInSkillLine(id,line) return line==164 and id==11 end
p.craft.scripts.OnClick()
assert(not made)
api.GetRecipeRequirements=function() return {} end
p.craft.scripts.OnClick()
linked=true
p.craft.scripts.OnClick()
linked=false
assert(made==1)
do
    local single=api.CraftRecipe
    local casts={}
    function api.CraftRecipe(id,n) assert(id==11); casts[#casts+1]=n end
    copper=10
    p:Refresh()
    p.quantity:SetText("3")
    p.quantity.scripts.OnTextChanged()
    assert(p.yield:GetText():find("3–6") and p.materials[1].count:GetText()=="10 / 6")
    p.craft.scripts.OnClick()
    p.all.scripts.OnClick()
    assert(casts[1]==3 and casts[2]==5)
    copper=3
    p.craft.scripts.OnClick()
    assert(#casts==2 and p.materials[1].count:GetText():find("Need 3 more"))
    p.quantity:SetText("1")
    function api.GetRecipeCooldown() return 26,false,0,1 end
    p:Refresh()
    p.craft.scripts.OnClick()
    assert(p.status:GetText():find("Cooldown") and #casts==2)
    api.GetRecipeCooldown=nil
    local simple=api.GetRecipeSchematic
    function api.GetRecipeSchematic(id)
        local form=simple(id)
        form.reagentSlotSchematics[1].reagents[2]={itemID=88}
        return form
    end
    p.craft.scripts.OnClick()
    assert(#casts==2)
    api.GetRecipeSchematic,api.CraftRecipe=simple,single
    local info=api.GetRecipeInfo
    local favorite,tracked
    function api.GetRecipeInfo(id)
        local r=info(id)
        if r then r.categoryID=id; r.favorite=id==favorite; r.relativeDifficulty=1; r.canSkillUp=id==11 end
        return r
    end
    function api.GetCategoryInfo(id) return {name=id==12 and "Armor" or "Weapons",uiOrder=id} end
    function api.SetRecipeFavorite(id,v) favorite=v and id end
    function api.SetRecipeTracked(id,v) tracked=v and id end
    function api.IsRecipeTracked(id) return tracked==id end
    p:Refresh()
    assert(p.headers[1].title:GetText()=="Weapons" and p.headers[2].title:GetText()=="Armor")
    assert(#p.headers[1].titleArt==9 and p.headers[1]:GetHeight()==40 and p.rows[1].recipe.rowY==42)
    p.headers[1].scripts.OnClick()
    assert(p.headers[1].plusStem:IsShown())
    assert(p.rows[1].recipe.id==12 and not p.rows[2]:IsShown())
    p.search:SetText("axe")
    p:Refresh()
    assert(p.rows[1].recipe.id==11 and not p.headers[2]:IsShown())
    assert(not p.headers[1].minus:IsShown() and not p.headers[1].plusStem:IsShown())
    p.search:SetText("")
    p:Refresh()
    assert(p.rows[1].recipe.id==12)
    p.headers[1].scripts.OnClick()
    p.favorite.scripts.OnClick()
    p.track.scripts.OnClick()
    assert(p.current.favorite and p.current.tracked)
    p.onlySkill=true
    p:Refresh()
    assert(not p.rows[2]:IsShown())
    p.onlySkill=false
    p.view="unknown"
    p:Refresh()
    assert(p.selected==13 and not p.batch:IsShown())
    p.view="all"
    p.category="Armor"
    p:Refresh()
    assert(p.selected==12 and #p.recipes==3)
    p.view,p.category="learned",nil
    p.selected=11
    api.GetRecipeInfo=info
    p:Refresh()
end
api.GetRecipeRequirements,api.GetRecipeSchematic,api.CraftRecipe=requirements,schematic,nil
assert(p.professionArt:IsShown() and p.professionArt.atlas=="Profession-background-card-Blacksmithing")
assert(p.professionArt.coords[3]>.2 and p.professionArt.coords[4]<.8)
assert(p.rankBar:IsShown() and not p.rankBar.value and p.rankBar:GetHeight()==12)
p.rankBar.scripts.OnEnter(p.rankBar)
assert(GameTooltip:IsShown() and GameTooltip:GetText()=="Smithing   40 / 75   (53%)")
p.rankBar.scripts.OnLeave(p.rankBar)
assert(not GameTooltip:IsShown())
assert(p.materials[1].count:GetText()=="3 / 2" and p.pending[88])
cache="Copper Bar"
fire("ITEM_DATA_LOAD_RESULT",88,true)
assert(p.materials[1].name:GetText()==cache and not p.pending[88])
p.rows[2].scripts.OnClick(p.rows[2])
assert(p.selected==12)
p.search:SetText("AX")
p.search.scripts.OnTextChanged()
assert(p.selected==11 and not p.rows[2]:IsShown())
p.ready.GetChecked=function() return true end
p.ready.scripts.OnClick(p.ready)
copper=1
fire("BAG_UPDATE_DELAYED")
assert(not p.selected and p.message:IsVisible())
copper=4
fire("BAG_UPDATE_DELAYED")
assert(p.selected==11 and p.materials[1].count:GetText()=="4 / 2")
TestCombat=true
p.action.scripts.OnClick()
assert(not opened)
TestCombat=false
p.action.scripts.OnClick()
assert(opened==11 and not window.frame:IsShown())
BazUI:OpenTab("professions")
p.ready.GetChecked=function() return false end
p.ready.scripts.OnClick(p.ready)
local tab=window.sideStrip.buttons["professions:2"]
local originalFrame=ProfessionsFrame
ProfessionsFrame=CreateFrame("Frame")
ProfessionsFrame:SetPoint("TOPLEFT",UIParent,"TOPLEFT",50,-30)
ProfessionsFrame:SetClampedToScreen(true)
function ProfessionsFrame:IsClampedToScreen() return self.clamped end
local function CheckBook(parked)
    local point,parent,relative,x,y=ProfessionsFrame:GetPoint()
    assert(parent==UIParent and ProfessionsFrame:GetNumPoints()==1)
    if parked then
        assert(p.book and ProfessionsFrame:IsShown() and not ProfessionsFrame.clamped)
        assert(point=="BOTTOMLEFT" and relative=="TOPRIGHT" and x==64 and y==64)
    else
        assert(not p.book and ProfessionsFrame.clamped)
        assert(point=="TOPLEFT" and relative=="TOPLEFT" and x==50 and y==-30)
    end
end
local alpha=.85
function ProfessionsFrame:GetAlpha() return alpha end
function ProfessionsFrame:SetAlpha(value) alpha=value end
ProfessionsFrame:Hide()
opened=nil
do
    local oldInfo,oldFiltered,oldProf=api.GetRecipeInfo,api.GetFilteredRecipeIDs,GetProfessionInfo
    local oldGuid=UnitGUID
    UnitGUID=function() return "Alchemist" end
    local all,filtered={},{}
    for i=1,197 do
        all[i]=1230563+i
        if i<=13 then filtered[i]=all[i] end
    end
    local readable=false
    function GetProfessionInfo(index)
        if index==5 then return "Alchemy",101,67,75,1,28,171,0 end
        return oldProf(index)
    end
    function api.GetAllRecipeIDs() return active==171 and all or {} end
    function api.GetFilteredRecipeIDs() return active==171 and filtered or {} end
    function api.GetRecipeInfo(id)
        if id<1230564 then return oldInfo(id) end
        if readable then
            return {recipeID=id,name=id==1230564 and "Mana Well" or "Potion "..id,
                learned=id<1230577,isDummyRecipe=false}
        end
    end
    p:Refresh()
    local kind,spell=tab:ResolveClick("LeftButton")
    assert(kind=="spell" and spell==29 and not opened and p.loading and alpha==0)
    active=171
    ProfessionsFrame:Show()
    TestFire("TRADE_SKILL_CLOSE")
    fire("TRADE_SKILL_SHOW")
    assert(p.loading and p.line==171 and ProfessionsFrame:IsShown())
    readable=true
    -- No second event when the client finishes resolving learned flags.
    TestAdvance(.3)
    assert(not p.loading and #p.recipes==13 and p.selected==1230564 and alpha==.85)
    CheckBook(true)
    assert(BazUIWindowDB.recipeIDs[171][all[197]])
    ProfessionsFrame:Hide()
    active=nil
    fire("TRADE_SKILL_CLOSE")
    CheckBook(false)
    assert(#p.recipes==13 and p.current.name=="Mana Well")
    readable=false
    p:Refresh()
    assert(#p.recipes==13 and p.current.cached and not p.batch:IsShown())
    assert(p.action:GetText()=="Refresh Recipes")
    UnitGUID=function() return "Other" end
    p:Refresh()
    assert(#p.recipes==0)
    UnitGUID=function() return "Alchemist" end
    p:Refresh()
    local kind2,spell2=p.action:ResolveClick("LeftButton")
    assert(kind2=="spell" and spell2==29 and p.loading)
    active,readable=171,true
    ProfessionsFrame:Show()
    fire("TRADE_SKILL_LIST_UPDATE")
    assert(not p.loading and not p.current.cached and p.batch:IsShown() and window.frame:IsShown())
    CheckBook(true)
    ProfessionsFrame:Hide()
    active=nil
    UnitGUID=oldGuid
    api.GetRecipeInfo,api.GetFilteredRecipeIDs,GetProfessionInfo=oldInfo,oldFiltered,oldProf
    api.GetAllRecipeIDs=nil
    p:Refresh()
end
tab.scripts.OnMouseUp(tab,"LeftButton",true)
assert(p.line==185 and not p.selected and p.search:GetText()=="")
assert(opened==185 and p.loading and window.frame:IsShown())
assert(alpha==0)
active=185
ProfessionsFrame:Show()
fire("TRADE_SKILL_LIST_UPDATE")
assert(not p.loading and p.selected==15)
CheckBook(true)
assert(alpha==.85)
assert(BazUIWindowDB.recipeIDs[185][15])
opened=nil
tab.scripts.OnMouseUp(tab,"LeftButton",true)
assert(p.selected==15 and not opened)
window.sideActions["professions:overview"]()
CheckBook(false)
assert(not ProfessionsFrame:IsShown())
active=nil
-- A readable cached list still needs a live book. Forever can report a
-- sub-profession for the session while the tab uses its parent.
do
    local base,req,form,member=api.GetBaseProfessionInfo,api.GetRecipeRequirements,api.GetRecipeSchematic,api.IsRecipeInSkillLine
    local casts={}
    function api.GetBaseProfessionInfo()
        if active==164 then return {professionID=1000,parentProfessionID=164} end
        return base()
    end
    function api.IsRecipeInSkillLine(id,line) return id==11 and line==1000 end
    function api.GetRecipeRequirements() return {} end
    function api.GetRecipeSchematic(id)
        local s=form(id)
        s.recipeType,s.outputItemID=1,888
        return s
    end
    function api.CraftRecipe(id,n)
        assert(id==11 and active==164)
        CheckBook(true)
        casts[#casts+1]=n
    end
    local function OpenSmith()
        window.sideActions["professions:1"]()
        assert(opened==164 and p.loading)
        active=164
        ProfessionsFrame:Show()
        fire("TRADE_SKILL_LIST_UPDATE")
        CheckBook(true)
    end
    local oldFiltered=api.GetFilteredRecipeIDs
    api.GetFilteredRecipeIDs=function() return {11} end
    OpenSmith()
    p.craft.scripts.OnClick()
    p.all.scripts.OnClick()
    assert(#casts==2 and casts[1]==1 and casts[2]==2)
    TestCombat=true
    p.craft.scripts.OnClick()
    p.scripts.OnHide(p)
    assert(#casts==2 and p.book.pending and p.overview)
    TestCombat=false
    fire("PLAYER_REGEN_ENABLED")
    CheckBook(false)
    assert(not ProfessionsFrame:IsShown())
    active=nil
    p.scripts.OnShow(p)
    assert(p.overview and not p.loading)
    OpenSmith()
    tab.scripts.OnMouseUp(tab,"LeftButton",true)
    CheckBook(false)
    assert(opened==185 and p.loading and not ProfessionsFrame:IsShown())
    active=185
    ProfessionsFrame:Show()
    api.GetFilteredRecipeIDs=oldFiltered
    fire("TRADE_SKILL_LIST_UPDATE")
    CheckBook(true)
    linked=true
    fire("TRADE_SKILL_DATA_SOURCE_CHANGED")
    CheckBook(false)
    assert(ProfessionsFrame:IsShown())
    linked=false
    ProfessionsFrame:Hide()
    active=nil
    api.GetFilteredRecipeIDs=function() return {11} end
    OpenSmith()
    p.action.scripts.OnClick()
    CheckBook(false)
    assert(opened==11 and ProfessionsFrame:IsShown())
    ProfessionsFrame:Hide()
    active,opened=nil,nil
    api.GetBaseProfessionInfo,api.GetRecipeRequirements,api.GetRecipeSchematic,api.IsRecipeInSkillLine=base,req,form,member
    api.GetFilteredRecipeIDs,api.CraftRecipe=oldFiltered,nil
    BazUI:OpenTab("professions")
    window.sideActions["professions:overview"]()
end
BazUIWindowDB.recipeIDs[185]=nil
ProfessionsFrame:Show()
tab.scripts.OnMouseUp(tab,"LeftButton",true)
assert(not opened and ProfessionsFrame:IsShown())
assert(alpha==.85)
ProfessionsFrame:Hide()
TestCombat=true
tab.scripts.OnMouseUp(tab,"LeftButton",true)
TestCombat=false
assert(not opened)
tab.scripts.OnMouseUp(tab,"LeftButton",true)
assert(p.loading)
window.sideActions["professions:overview"]()
active=185
ProfessionsFrame:Show()
fire("TRADE_SKILL_LIST_UPDATE")
assert(not p.loading and p.overview and ProfessionsFrame:IsShown())
assert(alpha==.85)
active=nil
ProfessionsFrame:Hide()
BazUIWindowDB.recipeIDs[185]=nil
tab.scripts.OnMouseUp(tab,"LeftButton",true)
TestAdvance(2.1)
assert(not p.loading and alpha==.85)
ProfessionsFrame=originalFrame
assert(p.professionArt.atlas=="Profession-background-card-Cooking")
p.action.scripts.OnClick()
assert(opened==185 and p.loading and window.frame:IsShown())
window:Hide()
active=164
function api.GetFilteredRecipeIDs() return active==164 and {11} or {15} end
fire("TRADE_SKILL_LIST_UPDATE")
BazUI:OpenTab("professions")
assert(not p.selected)
active=185
linked=true
fire("TRADE_SKILL_LIST_UPDATE")
assert(not p.selected)
linked=false
window:Hide()
fire("NEW_RECIPE_LEARNED",17)
assert(BazUIWindowDB.recipeIDs[171][17] and not window.frame:IsShown())
fire("TRADE_SKILL_LIST_UPDATE")
active=nil
BazUI:OpenTab("professions")
-- The widget stub doesn't propagate a parent's OnShow to visible children.
p.scripts.OnShow(p)
assert(p.selected==15 and #p.recipes==1)
local abilities=api.CanTradeSkillShowCraftingUI
local professions=GetProfessionInfo
function GetProfessionInfo() return "Herbalism",100,40,75,2,12,182,5 end
function GetProfessions() if known then return 2 end end
api.CanTradeSkillShowCraftingUI=function() return false end
fire("SKILL_LINES_CHANGED")
assert(p.abilityPanel:IsVisible() and p.abilityPanel.abilities[2]:IsShown() and not p.selected)
window.sideActions["professions:overview"]()
assert(p.overview and not p.abilityPanel:IsShown())
GetProfessionInfo,api.CanTradeSkillShowCraftingUI=professions,abilities
known=false
fire("SKILL_LINES_CHANGED")
assert(not p.selected and not tab:IsShown())
assert(not p.professionArt:IsShown())
C_Texture.GetAtlasInfo=getAtlas
print("Professions passed: overview, gathering, filters, tracking, favorites, quantities, cooldowns and native handoff")
