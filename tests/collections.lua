local widget=getmetatable(UIParent)
function widget:SetDisplayInfo(id) self.display=id end
function widget:SetDefaultText(text) self.default=text end
function widget:Dress() self.dressed=true end
function widget:TryOn(id,slot) self.appearance,self.hand=id,slot end
function widget:SetSheathed(value) self.sheathed=value end
function widget:SetItemAppearance(id) self.weaponVisual=id end
function widget:SetAutoDress(v) self.autoDress=v end
function widget:SetKeepModelOnHide(value) self.keep=value end
function widget:Undress() self.dressed=false end
function Model_ApplyUICamera(m,id) m.camera=id end
local ids={}
for i=1,22 do ids[i]=i end
ids[21]=9999 -- no guide entry, exercise native fallback on page two
C_MountJournal={
    GetMountIDs=function() return ids end,
    GetMountInfoByID=function(i)
        return ("Horse %02d"):format(i),100+i,123,false,true,1,i==2,false,nil,i==22,i<=5
    end,
    GetMountInfoExtraByID=function(id) return id+50,"A speedy mount","Westfall" end,
}
C_PetJournal={
    GetNumPets=function() return 1,1 end,
    GetPetInfoByIndex=function() return "p1",2,true,"Ginger",1,false,false,"Cat",44 end,
    GetPetInfoByPetID=function() return 2,"Ginger",1,0,0,70,false,"Cat",44,1,8,"Stormwind","Orange cat" end,
}
local owned=false
C_ToyBox={GetNumFilteredToys=function() return 1 end,GetToyFromIndex=function() return 13 end,
    GetToyInfo=function(id) return id,"Train",33,false end}
function PlayerHasToy() return owned end
C_HeirloomInfo={HeirloomsAvailable=function() return false end}
Enum.TransmogType={Appearance=0}
Enum.TransmogSearchType={Items=1}
C_SpecializationInfo={GetAllClassIDs=function() return {1,8} end}
C_CreatureInfo={GetClassInfo=function(id)
    return {classID=id,className=id==8 and "Mage" or "Warrior",classFile=id==8 and "MAGE" or "WARRIOR"}
end}
local classID,checked=8,{true,true}
CHECK_ALL,UNCHECK_ALL,TRANSMOG_SOURCE_1,TRANSMOG_SOURCE_2="Check All","Uncheck All","Boss Drop","Quest"
MenuResponse={Refresh=1}
Enum.TransmogCollectionType={Head=1,Shoulder=2,Back=3,Chest=4,Shirt=5,Tabard=6,Wrist=7,Hands=8,Waist=9,Legs=10,Feet=11,Wand=12}
TransmogUtil={GetTransmogLocation=function(slot)
    if slot=="HEADSLOT" or slot=="MAINHANDSLOT" or slot=="BACKSLOT" then
        return {GetArmorCategoryID=function() return slot=="BACKSLOT" and 3 or 1 end,GetData=function() return 4 end}
    end
end,GetWardrobeModelSetupData=function() end,GetCameraVariation=function() return 1 end}
FIRST_TRANSMOG_COLLECTION_WEAPON_TYPE,LAST_TRANSMOG_COLLECTION_WEAPON_TYPE=12,14
C_TransmogCollection={
    GetClassFilter=function() return classID end,
    SetClassFilter=function(id) classID=id end,
    GetNumTransmogSources=function() return 3 end,
    IsValidTransmogSource=function(i) return i<=2 end,
    IsSourceTypeFilterChecked=function(i) return checked[i] end,
    SetSourceTypeFilter=function(i,v) checked[i]=v end,
    SetAllSourceTypeFilters=function(v) checked={v,v} end,
    GetCategoryInfo=function(id)
        if id==12 and classID==8 then return "Wands",true,false,true,false,true end
        if id==13 then return "Axes",true,false,true end
        if id==14 then return "Shields",true,false,false,true end
    end,
    GetAppearanceCameraID=function(id,variation) return id+20+(variation or 0) end,
    GetCategoryAppearances=function(category)
        if not checked[1] then return {} end
        local list={{visualID=12},{visualID=13},{visualID=14,isHideVisual=true,isCollected=true}}
        if category==3 then
            for i=15,34 do list[#list+1]={visualID=i,isCollected=true} end
        end
        return list
    end,
    GetAppearanceSources=function(id)
        if id==34 then return {} end
        return {{sourceID=78+id,isCollected=id==12}}
    end,
    GetValidAppearanceSourcesForClass=function(id,class)
        assert(class==classID)
        if class==1 then return {{sourceID=199,isCollected=id==12}} end
    end,
    GetAllAppearanceSources=function(id) return {id+78} end,
    GetSourceInfo=function() return {itemID=77,name="Mage Hat",icon=88} end,
}
local activeCategory
function C_TransmogCollection.SetSearchAndFilterCategory(id) activeCategory=id end
local window=BazUI.Window
BazUI:OpenTab("professions")
assert(BazUI.tabs.professions.icon:find("INV_SideTab_Professions_c60"))
BazUI:OpenTab("collections")
local page=window.pages.collections
local function visit(id)
    local button=window.sideStrip.buttons["collections:"..id]
    assert(button:IsVisible())
    button.scripts.OnMouseUp(button,"LeftButton",true)
    assert(page.tab.id==id)
end
assert(#page.tabs==4 and #page.entries==21 and page.creature.display==51)
assert(page.creature.distance==1.5)
assert(select(5,page.creature:GetPoint())==-101 and page.creature:GetHeight()==308)
assert(select(2,page.infoScroll:GetPoint())==page.creature)
assert(page.count:GetText()=="5 / 21 collected")
assert(not page.sourceBox:IsShown())
assert(select(5,page.infoScroll:GetPoint(2))==68)
page.infoScroll:SetHeight(200)
page:Turn(1)
assert(page.sourceBox:IsShown() and page.sourceText:GetText()=="Westfall")
local top,model,edge,x=page.infoScroll:GetPoint()
assert(top=="TOP" and model==page.creature and edge=="BOTTOM" and x==0)
local bottom,panel,anchor,dx=page.infoScroll:GetPoint(2)
assert(bottom=="BOTTOM" and panel==model:GetParent() and anchor=="BOTTOM" and dx==0)
assert(select(5,page.infoScroll:GetPoint(2))==10)
local gap=-select(5,page.sourceBox:GetPoint())
assert(2+page.info:GetStringHeight()+2*gap+page.sourceBox:GetHeight()==200)
assert(not page.info:GetText():find("Westfall"))
page.infoScroll:SetHeight(50)
local extra=C_MountJournal.GetMountInfoExtraByID
C_MountJournal.GetMountInfoExtraByID=function(id) return id+50,"","" end
page:Refresh()
assert(not page.sourceBox:IsShown())
C_MountJournal.IsValidSourceFilter=function(i) return i==1 end
BATTLE_PET_SOURCE_1="Drop"
page:Refresh()
assert(page.sourceBox:IsShown() and page.sourceText:GetText()=="Drop")
assert(select(5,page.sourceBox:GetPoint())==-10 and page.infoBody:GetHeight()>50)
C_MountJournal.GetMountInfoExtraByID=extra
C_MountJournal.IsValidSourceFilter=nil
BATTLE_PET_SOURCE_1=nil
assert(page.selected==9999 and not page.cells[2]:IsShown())
assert(page.creature.distance==1.5)
page.filter.scripts.OnClick()
assert(page.number==1 and page.cells[5]:IsVisible() and not page.cells[6]:IsShown())
page.filter.scripts.OnClick()
assert(page.selected==6 and page.cells[1].icon.desaturated)
assert(page.sourceBox:IsShown() and page.sourceText:GetText():find("Katie Hunter"))
page.filter.scripts.OnClick()
assert(page.selected==2)
assert(not page.sourceBox:IsShown())
assert(select(5,page.infoScroll:GetPoint(2))==68)
local index,changed,picked=1
function C_MountJournal.GetNumDisplayedMounts() return 2 end
function C_MountJournal.GetDisplayedMountInfo(i) return nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,nil,i==index and 2 or 1 end
function C_MountJournal.GetIsFavorite() return true,true end
function C_MountJournal.SetIsFavorite(i,v) assert(not v); changed=i end
function C_MountJournal.Pickup(i) picked=i end
page:Render()
index=2
page.favorite.scripts.OnClick()
page.cells[1].scripts.OnDragStart(page.cells[1])
assert(changed==2 and picked==2)
visit("pets")
assert(not page.sourceBox:IsShown())
assert(select(5,page.creature:GetPoint())==-69)
function C_PetJournal.SummonPetByGUID(guid) picked=guid end
page.use.scripts.OnClick()
assert(picked=="p1")
page.search:SetText("cat")
page.search.scripts.OnTextChanged()
assert(page.selected=="p1" and page.creature.display==70)
assert(page.creature.distance==1)
page.search:SetText("zz")
page.search.scripts.OnTextChanged()
assert(not page.preview and not page.creature:IsShown())
visit("toys")
assert(page.art:IsVisible() and not page.preview.owned)
owned=true
TestFire("TOYS_UPDATED")
TestAdvance(.2)
assert(page.preview.owned)
assert(select(2,page.use:ResolveClick("LeftButton"))==13)
visit("looks")
assert(page.classMenu:IsVisible() and page.sources:IsVisible() and not page.dropdown:IsShown())
assert(#page.entries==1 and page.dressing.appearance==90)
local tile=page.lookCells[1]
assert(tile.model.appearance==90 and tile.model.camera==33 and tile.picked and tile.border.chamfer==7)
assert(not page.cells[1]:IsShown() and not page.progress:IsShown())
assert(page.dressing.distance==1.25 and page.dressing:GetHeight()==424)
assert(#page.slotButtons==14 and activeCategory==1)
local api=C_TransmogCollection
api.GetCategoryCollectedCount=function(id) return id==1 and 2 or 1 end
api.GetCategoryTotal=function() return 10 end
page:Refresh()
assert(page.slotMeter:IsVisible() and page.slotMeter.caption:GetText():find("2 / 10   (20.0%)",1,true))
assert(page.allMeter:IsVisible() and page.allMeter.caption:GetText():find("15 / 140",1,true))
page.search:SetText("no matches")
page.search.scripts.OnTextChanged()
assert(page.slotMeter:IsVisible() and not tile:IsShown())
page.search:SetText("")
api.GetCategoryTotal=function(id) return id~=12 and 10 or 0 end
page:Refresh()
assert(page.slotMeter:IsShown() and not page.allMeter:IsShown())
api.GetCategoryTotal=api.GetCategoryCollectedCount
page:Refresh()
assert(not page.slotMeter:IsShown() and not page.allMeter:IsShown() and page.count:GetText()=="1 collected")
api.GetCategoryTotal,api.GetCategoryCollectedCount=nil,nil
local function Menu(button)
    local options={}
    local function Add(_,label,selected,click,data)
        options[label]={selected=selected(data),click=function() return click(data) end}
    end
    button.menu(button,{CreateRadio=Add,CreateCheckbox=Add,CreateButton=function(_,label,click)
        options[label]={click=click}
    end})
    return options
end
local classes=Menu(page.classMenu)
assert(classes.Mage.selected and not classes.Warrior.selected)
local filters=Menu(page.sources)
assert(filters.Quest.selected and filters["Boss Drop"].selected)
filters["Uncheck All"].click()
assert(#page.entries==0 and not checked[1] and not checked[2])
TestAdvance(.2)
assert(not page.loadingLooks and page.count:GetText()=="0 collected")
filters["Boss Drop"].click()
assert(#page.entries==1 and checked[1] and not checked[2])
filters["Check All"].click()
assert(checked[1] and checked[2])
local back,wand=page.slotButtons[3],page.slotButtons[14]
assert(wand.category.slot=="RANGEDSLOT" and wand.category.name=="Wands")
local head,main=page.slotButtons[1],page.slotButtons[12]
local read=C_TransmogCollection.GetCategoryAppearances
local ready=false
C_TransmogCollection.IsSearchInProgress=function(kind) return kind==1 and not ready end
C_TransmogCollection.GetCategoryAppearances=function(category)
    if category~=1 then return read(category) end
    if ready then return {{visualID=12},{visualID=13,isCollected=true}} end
    return {}
end
back.scripts.OnClick(back)
head.scripts.OnClick(head)
assert(page.loadingLooks and page.count:GetText()=="")
TestAdvance(.2)
assert(page.loadingLooks and page.count:GetText()=="")
TestFire("TRANSMOG_SEARCH_UPDATED",1,3)
TestAdvance(.3)
assert(page.loadingLooks and #page.entries==0)
ready=true
TestFire("TRANSMOG_SEARCH_UPDATED",1,1)
TestAdvance(.13)
assert(#page.entries==2 and page.lookCells[2]:IsVisible() and page.count:GetText()=="2 collected")
ready=false
head.scripts.OnClick(head)
ready=true
TestAdvance(.2)
assert(#page.entries==2 and not page.loadingLooks)
ready=false
head.scripts.OnClick(head)
back.scripts.OnClick(back)
ready=true
TestFire("TRANSMOG_SEARCH_UPDATED",1,1)
TestAdvance(.2)
C_TransmogCollection.GetCategoryAppearances=read
C_TransmogCollection.IsSearchInProgress=nil
assert(activeCategory==3 and #page.entries==21 and page.entries[21].appearance==112)
assert(page.dressing.angle==math.pi and back.selected:IsShown())
main.scripts.OnClick(main)
local weapons=Menu(page.dropdown)
assert(weapons.Wands and weapons.Axes and not weapons.Shields)
weapons.Axes.click()
assert(activeCategory==13 and page.dressing.hand=="MAINHANDSLOT")
wand.scripts.OnClick(wand)
assert(page.dropdown:IsVisible() and not Menu(page.dropdown).Axes)
classes.Warrior.click()
assert(classID==1 and not wand:IsShown() and activeCategory==1 and page.dressing.appearance==199)
classes.Mage.click()
assert(wand:IsVisible() and page.dressing.appearance==90)
page:Hide()
classID=1
page:Show()
assert(not wand:IsShown() and page.wardrobeClass==1 and page.dressing.appearance==199)
classes.Mage.click()
wand.scripts.OnClick(wand)
assert(not page.dressing.sheathed and tile.model.weaponVisual==12 and wand.selected:IsShown())
tile.model.camera=nil
tile.model.scripts.OnModelLoaded(tile.model)
assert(activeCategory==12 and tile.model.camera==32 and tile.model.autoDress==false)
C_TransmogCollection.GetAppearanceCameraID=function() end
page:Refresh()
assert(tile.fallback:IsShown() and not tile.model:IsShown())
visit("mounts")
assert(not page.classMenu:IsShown() and not page.sources:IsShown() and page.search:GetWidth()==242)
assert(not tile:IsShown() and not wand:IsShown() and page.progress:IsShown())
FIRST_TRANSMOG_COLLECTION_WEAPON_TYPE,LAST_TRANSMOG_COLLECTION_WEAPON_TYPE=nil,nil
assert(not page.dropdown:IsShown() and not page.dressing:IsShown())
assert(not page.open)
assert(page.use:GetPoint()=="BOTTOM" and page.favorite:GetPoint()=="BOTTOM")
assert(select(4,page.use:GetPoint())==-select(4,page.favorite:GetPoint()))
print("Collections passed: previews, paging, search, ownership, wardrobe, events, footer actions")
