-- SPDX-License-Identifier: MIT
local _, private = ...
local host = BazUI
local Label, Scroll = private.Panels.Label, private.Panels.Scroll
local PAGE = 20
local LOOKS_PAGE = 18
local UNKNOWN = "Interface\\Icons\\INV_Misc_QuestionMark"
local tabs = {
    {id="mounts",title="Mounts",icon="Interface\\Icons\\INV_Horse3Saddle008_Chestnut",index=1},
    {id="pets",title="Pets",icon="Interface\\Icons\\INV_ArfusPet_Classic",index=2},
    {id="toys",title="Toy Box",icon="Interface\\Icons\\INV_SideTab_ToyBox_c60",index=3},
    {id="heirlooms",title="Heirlooms",icon="Interface\\Icons\\INV_Misc_Bag_EnchantedRunecloth",index=4},
    {id="looks",title="Appearances",icon="Interface\\Icons\\UI_Transmog_ShowEquippedGear",index=5},
}
local readers = {}
function readers.mounts(add)
    for _,id in ipairs(C_MountJournal.GetMountIDs() or {}) do
        local name,spell,icon,active,usable,sourceType,favorite,_,_,hidden,owned=C_MountJournal.GetMountInfoByID(id)
        if name and not hidden then
            add({id=id,name=name,spell=spell,icon=icon,sourceType=sourceType,owned=owned,favorite=favorite,active=active,usable=usable,
                wrapped=C_MountJournal.NeedsFanfare and C_MountJournal.NeedsFanfare(id)})
        end
    end
end

function readers.pets(add)
    for i=1,C_PetJournal.GetNumPets() do
        local pet,species,owned,custom,_,favorite,revoked,name,icon=C_PetJournal.GetPetInfoByIndex(i)
        if species and name then
            add({id=pet or species,pet=pet,species=species,name=custom or name,alias=name,
                owned=owned and not revoked,icon=icon,favorite=favorite,
                wrapped=pet and C_PetJournal.PetNeedsFanfare and C_PetJournal.PetNeedsFanfare(pet)})
        end
    end
end

function readers.toys(add)
    for i=1,C_ToyBox.GetNumFilteredToys() do
        local id=C_ToyBox.GetToyFromIndex(i)
        if id and id>0 then
            local _,name,icon,favorite,wrapped=C_ToyBox.GetToyInfo(id)
            add({id=id,item=id,name=name,icon=icon,owned=PlayerHasToy(id),favorite=favorite,wrapped=wrapped})
        end
    end
end

function readers.heirlooms(add)
    for i=1,C_Heirloom.GetNumDisplayedHeirlooms() do
        local id=C_Heirloom.GetHeirloomItemIDFromDisplayedIndex(i)
        if id and id>0 then
            local name,_,_,icon,rank,source=C_Heirloom.GetHeirloomInfo(id)
            add({id=id,item=id,name=name,icon=icon,owned=C_Heirloom.PlayerHasHeirloom(id),
                description=rank and "Upgrade level "..rank,source=source})
        end
    end
end

local function Categories()
    local categories={}
    if not (TransmogUtil and C_TransmogCollection) then return categories end
    local types=Enum.TransmogCollectionType or {}
    local function Add(slot,id,name,weapon)
        local loc=TransmogUtil.GetTransmogLocation(slot,Enum.TransmogType.Appearance,false)
        if not weapon and loc then
            local armor=loc:GetArmorCategoryID()
            if armor and armor>0 then id=armor end
        end
        if id then
            local variation=loc and TransmogUtil.GetCameraVariation and TransmogUtil.GetCameraVariation(loc)
            table.insert(categories,{id=id,name=name,slot=slot,weapon=weapon,location=loc and loc:GetData(),variation=variation})
        end
    end
    -- Armor labels belong to inventory slots. Category names are for weapon subtypes.
    for _,key in ipairs({"Head","Shoulder","Back","Chest","Shirt","Tabard","Wrist","Hands","Waist","Legs","Feet"}) do
        local slot=key:upper().."SLOT"
        Add(slot,types[key],_G[slot] or key,false)
    end
    if FIRST_TRANSMOG_COLLECTION_WEAPON_TYPE and LAST_TRANSMOG_COLLECTION_WEAPON_TYPE then
        local hands,offhands,rangedItems={},{},{}
        for id=FIRST_TRANSMOG_COLLECTION_WEAPON_TYPE,LAST_TRANSMOG_COLLECTION_WEAPON_TYPE do
            local name,weapon,_,main,off,ranged=C_TransmogCollection.GetCategoryInfo(id)
            if name and weapon then
                -- The client can offer a subtype in more than one slot.
                if main then hands[id]=name end
                if off then offhands[id]=name end
                if ranged or (ranged==nil and (id==types.Wand or id==types.Bow or id==types.Gun or id==types.Crossbow)) then
                    rangedItems[id]=name
                end
            end
        end
        for i,group in ipairs({hands,offhands,rangedItems}) do
            local slot=({"MAINHANDSLOT","SECONDARYHANDSLOT","RANGEDSLOT"})[i]
            for id=FIRST_TRANSMOG_COLLECTION_WEAPON_TYPE,LAST_TRANSMOG_COLLECTION_WEAPON_TYPE do
                if group[id] then Add(slot,id,group[id],true) end
            end
        end
    end
    return categories
end

local function AppearanceSource(api,visual,category,classID)
    local sources
    if classID and api.GetValidAppearanceSourcesForClass then
        sources=api.GetValidAppearanceSourcesForClass(visual.visualID,classID,category.id,category.location)
    end
    if not sources or #sources==0 then
        sources=api.GetAppearanceSources(visual.visualID,category.id,category.location) or {}
    end
    for _,source in ipairs(sources) do
        if source.isCollected then return source.sourceID,source end
    end
    if visual.isCollected then
        if sources[1] then return sources[1].sourceID,sources[1] end
        if api.GetAllAppearanceSources then
            local ids=api.GetAllAppearanceSources(visual.visualID) or {}
            for _,id in ipairs(ids) do
                local info=api.GetSourceInfo(id)
                if info and info.isCollected then return id,info end
            end
            return ids[1],{}
        end
    end
end

function readers.looks(add,category)
    if not category then return end
    local api=C_TransmogCollection
    local classID=api.GetClassFilter and api.GetClassFilter()
    for _,visual in ipairs(api.GetCategoryAppearances(category.id,category.location) or {}) do
        if not visual.isHideVisual then
            local id,source=AppearanceSource(api,visual,category,classID)
            if id then
                local info=api.GetSourceInfo(id) or source
                add({id=visual.visualID,item=info.itemID or source.itemID,name=info.name or source.name,
                    icon=info.icon or source.icon,appearance=id,owned=true})
            end
        end
    end
end

local function PlaceModel(model,parent,top)
    model:ClearAllPoints()
    model:SetPoint("TOPLEFT",parent,"TOPLEFT",13,-top)
    model:SetPoint("TOPRIGHT",parent,"TOPRIGHT",-13,-top)
end

local function Model(parent,kind)
    local model=CreateFrame(kind,nil,parent)
    PlaceModel(model,parent,69)
    model:SetHeight(308)
    model:EnableMouse(true)
    local function Stop(self) self:SetScript("OnUpdate",nil) end
    model:SetScript("OnMouseDown",function(self,button)
        if button~="LeftButton" then return end
        local start=GetCursorPosition()
        self:SetScript("OnUpdate",function(m)
            if not IsMouseButtonDown("LeftButton") then Stop(m); return end
            local x=GetCursorPosition()
            m.angle=m.angle+(x-start)*.012/m:GetEffectiveScale()
            m:SetFacing(m.angle)
            start=x
        end)
    end)
    model:SetScript("OnMouseUp",Stop)
    model:SetScript("OnHide",Stop)
    model:Hide()
    return model
end

-- Mount favorites and pickup use the current journal index, not the mount ID.
local function MountIndex(id)
    if not C_MountJournal.GetNumDisplayedMounts then return end
    for i=1,C_MountJournal.GetNumDisplayedMounts() do
        if select(12,C_MountJournal.GetDisplayedMountInfo(i))==id then return i end
    end
end
local function Available(page,e)
    if not e or not e.owned or e.wrapped then return end
    if page.tab.id=="mounts" then return e.active and "Dismount" or "Mount" end
    if page.tab.id=="toys" then return "Use toy" end
    if e.pet then return C_PetJournal.IsCurrentlySummoned and C_PetJournal.IsCurrentlySummoned(e.pet) and "Dismiss" or "Summon" end
end
-- WoW Forever Mount Acquisition Guide, 2026-12-22. Keys are journal mount IDs.
-- These hints never determine which mounts are visible or usable.
local mountNotes = {
    [17]="Ask your Warlock trainer about Felsteed, then complete the quest with Strahad Farsan in Ratchet.",
    [41]="Complete The Tome of Nobility through a Paladin trainer in Stormwind Cathedral or Ironforge.",
    [83]="Complete the Warlock quest chain Dreadsteed of Xoroth, ending with the ritual in Dire Maul West.",
    [84]="Complete the Paladin mount quest chain ending with Judgment and Redemption in Scholomance.",
    [2923]="Visit Danitha Morr at Bandarion Keep and complete A Paladin's Steed.",
    [3001]="Complete the Forsaken Paladin quest chain from A Worthy Endeavor through Justice and Retribution.",
    [55]="Complete Rivern Frostwind's repeatable quests at Frostsaber Rock in Winterspring. Buy the reins at Exalted with Wintersaber Trainers.",
    [69]="Deathcharger's Reins are a rare drop from Baron Rivendare in the undead wing of Stratholme.",
    [108]="Reach Exalted with Frostwolf Clan in Alterac Valley. Buy from Jekyll Flandring in Alterac Mountains or Grunnda Wolfheart in the battleground.",
    [109]="Reach Exalted with Stormpike Guard in Alterac Valley. Buy from Thanthaldis Snowgleam in Alterac Mountains or Gaelden Hammersmith in the battleground.",
    [311]="Complete Mor'vek's repeatable quests in Un'Goro Crater. Buy the whistle at Exalted with Ravasaur Trainers.",
    [3067]="Reach Exalted with Azeroth Commerce Authority or Durotar Supply and Logistics. Trade 6,000 Merchant's Favor to Huey Sunnydale in Redridge or Okamache in the Barrens.",
    [3085]="Earn 55 Legacy Points across your account and claim the reward on the Legacy Track.",
    [3111]="Included with the Skyborne Heroic Pack, Skyborne Epic Pack or Warcraft Forever Collection.",
    [3117]="Reach Exalted with The Watchers through Barrow Deeps, then buy from Nelanna Keeneye in Winterspring.",
    [3129]="Rare drop from Valdrus Blackthorne, the final boss of Hyjal Summit.",
    [3130]="Included with the Skyborne Epic Pack or Warcraft Forever Collection.",
}
local function MountGroup(ids,hint)
    for _,id in ipairs(ids) do mountNotes[id]=hint end
end
local function Stable(apprentice,journeyman,vendor)
    MountGroup(apprentice,"After learning Apprentice Riding at level 40, visit "..vendor..".")
    MountGroup(journeyman,"After learning Journeyman Riding at level 60, visit "..vendor..".")
end
Stable({6,11,18},{91,92,93},"Katie Hunter at Eastvale Logging Camp in Elwynn Forest")
Stable({9},{},"Unger Statforth at Menethil Harbor in the Wetlands")
Stable({21,24,25},{94,95,96},"Veron Amberstill at Amberstill Ranch in Dun Morogh")
Stable({26,31,34,2995},{85,87,107},"Lelanai in the Cenarion Enclave in Darnassus")
Stable({39,40,57,58},{88,89,90},"Milli Featherwhistle near Kharanos in Dun Morogh")
Stable({12,14,19,20},{104,105,106},"Ogunaro Wolfrunner in the Valley of Honor in Orgrimmar")
Stable({27,36,38},{97,98,99},"Zjolnir in Sen'jin Village in Durotar")
Stable({65,66,67,3038},{68,100,2996},"Zachariah Post in Brill, Tirisfal Glades")
Stable({71,72,3037},{101,102,103},"Harb Clawhoof in Bloodhoof Village, Mulgore")
Stable({3089},{},"Tylana Clawhoof at Sun Rock Retreat in Stonetalon Mountains")
Stable({2955,2958,2997},{2952,2954,2998},"Genn Fairweather at Fairweather Stables on Zephras Isle")
MountGroup({75,77,78,81},"Reach PvP Rank 11, then buy from Lieutenant Karter in Champion's Hall, Stormwind.")
MountGroup({76,79,80,82},"Reach PvP Rank 11, then buy from Raider Bork in the Hall of Legends, Orgrimmar.")

-- Use journal text first for sources drawn from Classic or player reports.
local leads={
    [110]="Defeat Bloodlord Mandokir in Zul'Gurub.",
    [111]="Defeat High Priest Thekal in Zul'Gurub.",
    [116]="Complete Bang a Gong! during the Ahn'Qiraj gate event.",
    [125]="Check Madam Swyndle's Black Market Auction House in Powderfuse Port, Riverglades.",
}
for id=117,120 do
    leads[id]="Collect the resonating crystal from enemies in the Temple of Ahn'Qiraj. This mount only works inside the temple."
end
local function MountHint(e,source)
    if mountNotes[e.id] then return mountNotes[e.id] end
    if type(source)=="string" and source:find("%S") then return source end
    if leads[e.id] then return leads[e.id] end
    local index=e.sourceType
    if index and index>0 and C_MountJournal.IsValidSourceFilter and C_MountJournal.IsValidSourceFilter(index) then
        local category=_G["BATTLE_PET_SOURCE_"..index]
        if category and category~="" then return category end
    end
end

local function Preview(page,e)
    local old=page.preview
    page.preview=e
    page.heading:SetText(e and e.name or page.tab.title)
    local text=Available(page,e)
    page.use:SetShown(text~=nil)
    page.favorite:SetShown(text~=nil)
    page.use.actionKey=text and page.tab.id=="toys" and e.item or nil
    if text then
        page.use:SetText(text)
        local usable,canFav=true,true
        if page.tab.id=="mounts" then
            usable=e.active or e.usable
            local index=MountIndex(e.id)
            canFav=index and select(2,C_MountJournal.GetIsFavorite(index))
        elseif e.pet and C_PetJournal.PetIsSummonable then
            usable=text=="Dismiss" or C_PetJournal.PetIsSummonable(e.pet)
        end
        page.use:SetEnabled(not InCombatLockdown() and not not usable)
        page.favorite:SetEnabled(not InCombatLockdown() and not not canFav)
        page.favorite:SetText(e.favorite and "Unfavorite" or "Favorite")
    end
    if old==e and e then return end
    local display,description,source
    if e then
        if page.tab.id=="mounts" then
            display,description,source=C_MountJournal.GetMountInfoExtraByID(e.id)
        elseif e.species then
            if e.pet then
                local _,_,_,_,_,model,_,_,_,_,_,origin,text=C_PetJournal.GetPetInfoByPetID(e.pet)
                display,source,description=model,origin,text
            else
                local _,_,_,_,origin,text,_,_,_,_,_,model=C_PetJournal.GetPetInfoBySpeciesID(e.species)
                display,source,description=model,origin,text
            end
        else
            description,source=e.description,e.source
        end
    end
    page.creature:Hide()
    page.dressing:Hide()
    page.art:Hide()
    if display and display>0 then
        local model=page.creature
        model.angle=.55
        model:Show()
        model:SetDisplayInfo(display)
        -- Mounts and pets share this viewer. Reset the camera on every swap.
        model:SetCamDistanceScale(page.tab.id=="mounts" and 1.5 or 1)
        model:SetFacing(model.angle)
    elseif e and e.appearance then
        local model=page.dressing
        local slot=page.category.slot
        model.angle=slot=="BACKSLOT" and math.pi or .25
        model:Show()
        model:SetUnit("player")
        model:Dress()
        model:TryOn(e.appearance,page.category.weapon and page.category.slot or nil)
        model:SetSheathed(not page.category.weapon)
        model:SetCamDistanceScale(1.25)
        model:SetPortraitZoom(0)
        model:SetFacing(model.angle)
    elseif e then
        page.art.icon:SetTexture(e.icon)
        page.art:Show()
    end
    local hint
    if e and page.tab.id=="mounts" and not e.owned then
        hint=MountHint(e,source)
        source=nil
    end
    local lines={}
    if e then
        lines[1]=e.appearance and page.category.name.."   •   |cff8dec79Collected|r"
            or e.owned and "|cff8dec79Collected|r" or "|cffc4b7a1Not collected|r"
        if e.favorite then lines[1]=lines[1].."   |cffffd474★ Favorite|r" end
        if e.alias and e.alias~=e.name then lines[#lines+1]=e.alias end
        for _,text in ipairs({description or "",source or ""}) do
            if type(text)=="string" and text~="" then lines[#lines+1]=text end
        end
        if e.item and C_Item.GetItemSpell then
            local spell=C_Item.GetItemSpell(e.item)
            if spell then lines[#lines+1]="Use  •  "..spell end
        end
    end
    page.info:SetText(table.concat(lines,"\n\n"))
    -- Uncollected mounts can use the space normally reserved for the buttons.
    local scroll=page.infoScroll
    scroll:ClearAllPoints()
    scroll:SetPoint("TOPLEFT",page.tab.id=="looks" and page.dressing or page.creature,"BOTTOMLEFT",0,-9)
    scroll:SetPoint("BOTTOMLEFT",scroll:GetParent(),"BOTTOMLEFT",13,hint and 10 or 68)
    local height=2+page.info:GetStringHeight()
    page.sourceBox:SetShown(hint~=nil)
    if hint then
        page.sourceText:SetText(hint)
        local boxHeight=page.sourceText:GetStringHeight()+48
        local gap=math.max(10,(scroll:GetHeight()-height-boxHeight)/2)
        page.sourceBox:SetHeight(boxHeight)
        page.sourceBox:ClearAllPoints()
        page.sourceBox:SetPoint("TOP",page.info,"BOTTOM",0,-gap)
        height=height+boxHeight+gap
    end
    page.infoBody:SetHeight(height+6)
    if not old or not e or old.id~=e.id then page.infoScroll:SetVerticalScroll(0) end
end

local function Tooltip(self)
    local e=self.entry
    if not e then return end
    GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
    if e.item then GameTooltip:SetItemByID(e.item)
    elseif e.spell then GameTooltip:SetSpellByID(e.spell)
    else GameTooltip:SetText(e.name) end
    GameTooltip:Show()
end
local function Leave(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function Tile(parent,page,i)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(132,111)
    b:SetPoint("TOPLEFT",parent,"TOPLEFT",14+(i%5)*137,-72-math.floor(i/5)*116)
    b.bg=b:CreateTexture(nil,"BACKGROUND")
    b.bg:SetAllPoints(b)
    b.icon=private.BazShared.ActionIcon(b,54)
    b.icon:ClearAllPoints()
    b.icon:SetPoint("TOP",0,-9)
    b.name=Label(b,"GameFontHighlight","TOP",0,-70,122,"CENTER")
    b.name:SetWordWrap(true)
    b.name:SetMaxLines(2)
    private.Panels.TileGlow(b)
    b:SetScript("OnClick",function(self)
        if self.entry then page.selected=self.entry.id; page:Render() end
    end)
    b:SetScript("OnEnter",Tooltip)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart",function(self)
        local e=self.entry
        if InCombatLockdown() or not Available(page,e) then return end
        if page.tab.id=="mounts" then
            local index=MountIndex(e.id)
            if index then C_MountJournal.Pickup(index) end
        elseif e.pet then C_PetJournal.PickupPet(e.pet)
        else C_ToyBox.PickupToyBoxItem(e.item) end
    end)
    b:SetScript("OnLeave",Leave)
    b:SetScript("OnHide",Leave)
    return b
end

-- Use the wardrobe's per-visual camera. The item icon stays available when
-- the client has no camera for a particular appearance.
local function DressTile(b,e,category)
    local api=C_TransmogCollection
    local camera=Model_ApplyUICamera and api.GetAppearanceCameraID and api.GetAppearanceCameraID(e.id,category.variation)
    if not camera or camera<=0 then
        if b.model then b.model:Hide() end
        b.fallback:SetTexture(e.icon)
        b.fallback:Show()
        return
    end
    b.fallback:Hide()
    if not b.model then
        local model=CreateFrame("DressUpModel",nil,b)
        model:SetSize(93,124)
        model:SetPoint("CENTER")
        model:SetAutoDress(false)
        if CreateColor and CreateVector3D then
            model:SetLight(true,{
                omnidirectional=false,point=CreateVector3D(-1,1,-1),
                ambientIntensity=1.05,ambientColor=CreateColor(1,1,1),
                diffuseIntensity=0,diffuseColor=CreateColor(1,1,1),
            })
        end
        model:SetScript("OnModelLoaded",function(self)
            if self.cameraID then Model_ApplyUICamera(self,self.cameraID) end
        end)
        model:EnableMouse(false)
        model:SetKeepModelOnHide(true)
        b.model=model
    end
    local m=b.model
    m:Show()
    if m.visual==e.id and m.slot==category.slot and m.source==e.appearance and m.cameraID==camera then return end
    m.cameraID=camera
    if not category.weapon and m.slot~=category.slot then
        local setup=TransmogUtil.GetWardrobeModelSetupData and TransmogUtil.GetWardrobeModelSetupData(category.slot)
        if setup then
            m:SetUseTransmogSkin(TransmogUtil.GetUseTransmogSkin(category.slot))
            m:SetUseTransmogChoices(setup.useTransmogChoices)
            m:SetObeyHideInTransmogFlag(setup.obeyHideInTransmogFlag)
        end
        m:SetUnit("player")
        m:Undress()
        for slot,equip in pairs(setup and setup.slots or {}) do
            if equip then m:TryOn(TransmogUtil.GetWardrobeModelSetupGearData(slot)) end
        end
    end
    if category.weapon then m:SetItemAppearance(e.id) else m:TryOn(e.appearance) end
    Model_ApplyUICamera(m,camera)
    m.visual,m.slot,m.source=e.id,category.slot,e.appearance
end

local bronze={{thickness=1,color={.35,.25,.14}},{thickness=1,color={.08,.05,.03}}}
local gold={{thickness=2,color={.55,.31,.04}},{thickness=1,color={1,.85,.28}}}
local pink={{thickness=2,color={.51,.16,.52}},{thickness=1,color={1,.63,1}}}
local function PaintAppearance(b)
    local bands=b.picked and pink or b.hovered and gold or bronze
    if b.border.bands~=bands then
        b.border.bands=bands
        b.border:Draw()
    end
end

local function AppearanceTile(parent,page,i)
    local b=CreateFrame("Button",nil,parent)
    b:SetSize(102,134)
    b:SetPoint("TOP",parent,"TOP",(i%6-2.5)*112,-119-math.floor(i/6)*142)
    b.border=private.BazSkin.CreateBorder(b,{chamfer=7,bands=bronze,fill={.025,.018,.012},fillAlpha=.92})
    b.fallback=b:CreateTexture(nil,"ARTWORK")
    b.fallback:SetSize(54,54)
    b.fallback:SetPoint("CENTER")
    b:SetScript("OnEnter",function(self)
        self.hovered=true
        PaintAppearance(self)
        Tooltip(self)
    end)
    local function ClearHover(self)
        self.hovered=false
        PaintAppearance(self)
        Leave(self)
    end
    b:SetScript("OnLeave",ClearHover)
    b:SetScript("OnHide",ClearHover)
    b:SetScript("OnClick",function(self)
        page.selected=self.entry.id
        page:Render()
    end)
    return b
end

local function AppearanceMeter(parent,x)
    local bar=private.BazSkin.CreateProgressBar(parent,220,{thin=true})
    bar:SetPoint("BOTTOMLEFT",x,17)
    bar.caption=Label(bar,"GameFontHighlightSmall","BOTTOM",0,15,220,"CENTER")
    function bar:Update(name,owned,total)
        local percent=math.floor(owned*1000/total)/10
        self.caption:SetText(("|cffffd100%s|r   %d / %d   (%.1f%%)"):format(name,owned,total,percent))
        self:SetProgress(owned/total,nil,0,{r=.45,g=.75,b=.32})
        self:Show()
    end
    bar:Hide()
    return bar
end

-- The wardrobe grid only lists learned appearances. Use the unfiltered
-- category counts so changing a search or source filter keeps the same goal.
local function UpdateAppearanceMeters(page,visible)
    local api=C_TransmogCollection
    if not (page.category and api.GetCategoryTotal and api.GetCategoryCollectedCount) then return end
    local seen,owned,total={},0,0
    local current,maximum
    local complete=true
    for _,c in ipairs(page.categories) do
        if not seen[c.id] then
            seen[c.id]=true -- A weapon may be listed for more than one slot.
            local n,limit=api.GetCategoryCollectedCount(c.id),api.GetCategoryTotal(c.id)
            if not n or not limit or limit<=0 or n<0 or n>limit or (c.id==page.category.id and n<visible) then
                complete=false
            else
                owned,total=owned+n,total+limit
                if c.id==page.category.id then current,maximum=n,limit end
            end
        end
    end
    -- A collected-only catalogue can report the same number for both calls.
    if owned==total then return end
    if current then page.slotMeter:Update(page.category.name,current,maximum) end
    if complete then page.allMeter:Update("All categories",owned,total) end
end

local function SetupClasses(button,selectClass)
    local api=C_TransmogCollection
    if not (api and api.GetClassFilter and api.SetClassFilter and C_SpecializationInfo
        and C_SpecializationInfo.GetAllClassIDs and C_CreatureInfo and C_CreatureInfo.GetClassInfo) then
        button:Hide()
        return
    end
    button:SetSelectionTranslator(function(selection)
        local info=selection.data
        local color=GetClassColorObj and GetClassColorObj(info.classFile)
        return color and color:WrapTextInColorCode(info.className) or info.className
    end)
    button:SetupMenu(function(_,root)
        local function IsSelected(info) return api.GetClassFilter()==info.classID end
        for _,id in ipairs(C_SpecializationInfo.GetAllClassIDs()) do
            local info=C_CreatureInfo.GetClassInfo(id)
            if info then root:CreateRadio(info.className,IsSelected,selectClass,info) end
        end
    end)
    button:Show()
end

local function SetupSources(button,refresh)
    local api=C_TransmogCollection
    if not (api and api.GetNumTransmogSources) then
        button:Hide()
        return
    end
    local function All(checked)
        api.SetAllSourceTypeFilters(checked)
        refresh()
        return MenuResponse.Refresh
    end
    local function Checked(id) return api.IsSourceTypeFilterChecked(id) end
    local function Toggle(id)
        api.SetSourceTypeFilter(id,not Checked(id))
        refresh()
    end
    button:SetIsDefaultCallback(function()
        for i=1,api.GetNumTransmogSources() do
            if api.IsValidTransmogSource(i) and not Checked(i) then return false end
        end
        return true
    end)
    button:SetDefaultCallback(function() All(true) end)
    button:SetupMenu(function(_,root)
        root:CreateButton(CHECK_ALL,function() return All(true) end)
        root:CreateButton(UNCHECK_ALL,function() return All(false) end)
        for i=1,api.GetNumTransmogSources() do
            if api.IsValidTransmogSource(i) then
                root:CreateCheckbox(_G["TRANSMOG_SOURCE_"..i],Checked,Toggle,i)
            end
        end
    end)
    button:Show()
end

function host.BuildCollectionsPage(page)
    local left,right = private.Panels.Split(page,708)
    local title=Label(left,"GameFontNormalLarge","TOPLEFT",20,-17,174)
    page.heading=Label(right,"GameFontNormalLarge","TOP",0,-17,455,"CENTER")
    page.progress=private.BazSkin.CreateProgressBar(left,240,{thin=true})
    page.progress:SetPoint("BOTTOMLEFT",20,25)
    page.count=Label(left,"GameFontHighlightSmall","BOTTOMLEFT",270,24,185)
    page.slotMeter=AppearanceMeter(left,20)
    page.allMeter=AppearanceMeter(left,254)
    local search = private.Panels.Search(left,242)
    page.search=search
    local toggle=private.Panels.Button(left,nil,168,"TOPRIGHT",-278,-15)
    page.filter=toggle
    local dropdown=CreateFrame("DropdownButton",nil,left,"WowStyle1DropdownTemplate")
    dropdown:SetSize(190,24)
    dropdown:SetPoint("TOPRIGHT",-328,-15)
    page.dropdown=dropdown
    local classMenu=CreateFrame("DropdownButton",nil,left,"WowStyle1DropdownTemplate")
    classMenu:SetSize(150,24)
    classMenu:SetPoint("TOPLEFT",20,-74)
    page.classMenu=classMenu
    local sources=CreateFrame("DropdownButton",nil,left,"WowStyle1FilterDropdownTemplate")
    sources.resizeToText=false
    sources:SetSize(90,18)
    sources:SetPoint("TOPRIGHT",-20,-18)
    page.sources=sources
    local empty=Label(left,"GameFontHighlight","CENTER",0,0,590,"CENTER")
    local counter=Label(left,"GameFontHighlight","BOTTOMRIGHT",-65,23,111,"CENTER")
    local function Arrow(delta,template,x)
        local b=CreateFrame("Button",nil,left,template)
        b:SetSize(32,32)
        b:SetPoint("BOTTOMRIGHT",x,15)
        b:SetScript("OnClick",function() page:Turn(delta) end)
        return b
    end
    local prev=Arrow(-1,"PagingControlsPrevPageButtonTemplate",-177)
    local nextPage=Arrow(1,"PagingControlsNextPageButtonTemplate",-31)
    page.cells={}
    for i=1,PAGE do page.cells[i]=Tile(left,page,i-1) end
    page.creature=Model(right,"PlayerModel")
    page.dressing=Model(right,"DressUpModel")
    page.dressing:SetHeight(424)
    page.lookCells,page.slotButtons={},{}
    local rotate=Label(right,"GameFontHighlightSmall","BOTTOMLEFT",30,25,200)
    rotate:SetText("Drag to rotate")
    rotate:SetTextColor(.76,.68,.54)
    local art=CreateFrame("Button",nil,right)
    page.art=art
    art:SetSize(120,120)
    art:SetPoint("TOP",0,-154)
    art.icon=private.BazShared.ActionIcon(art,114)
    art:SetScript("OnEnter",Tooltip)
    art:SetScript("OnLeave",Leave)
    art:SetScript("OnHide",Leave)
    page.infoScroll,page.infoBody=Scroll(right,448,386,68)
    page.info=Label(page.infoBody,"GameFontHighlight","TOP",0,-2,422,"CENTER")
    page.info:SetWordWrap(true)
    page.info:SetSpacing(3)
    local box=CreateFrame("Frame",nil,page.infoBody)
    page.sourceBox=box
    box:SetSize(398,64)
    private.BazSkin.CreateBorder(box,{chamfer=7,scale=.8,fill={.10,.063,.038},fillAlpha=.9})
    Label(box,"GameFontNormal","TOP",0,-11,364,"CENTER"):SetText("How to obtain")
    page.sourceText=Label(box,"GameFontHighlight","TOP",0,-32,364,"CENTER")
    page.sourceText:SetWordWrap(true)
    page.sourceText:SetSpacing(3)
    box:Hide()
    page.use=private.Panels.Button(right,"Summon",120,"BOTTOM",-66,17,function()
        local e=page.preview
        if InCombatLockdown() or not Available(page,e) then return end
        if e.pet then C_PetJournal.SummonPetByGUID(e.pet)
        elseif page.tab.id=="mounts" then
            local _,_,_,active,usable=C_MountJournal.GetMountInfoByID(e.id)
            if active then C_MountJournal.Dismiss()
            elseif usable then C_MountJournal.SummonByID(e.id) end
        end
    end)
    private.BindClick(page.use,function(b,mouse)
        if mouse=="LeftButton" and b.actionKey and PlayerHasToy(b.actionKey) then return "toy",b.actionKey end
    end)
    page.favorite=private.Panels.Button(right,"Favorite",120,"BOTTOM",66,17,function()
        local e=page.preview
        if InCombatLockdown() or not Available(page,e) then return end
        if e.pet then C_PetJournal.SetFavorite(e.pet,e.favorite and 0 or 1)
        elseif page.tab.id=="toys" then C_ToyBox.SetIsFavorite(e.item,not e.favorite)
        else
            local i=MountIndex(e.id)
            if not i then return end
            local favorite,allowed=C_MountJournal.GetIsFavorite(i)
            if allowed then C_MountJournal.SetIsFavorite(i,not favorite) end
        end
        page:Refresh()
    end)
    local filters={"All","Collected","Not collected","Favorites"}
    function page:Render()
        local query=(search:GetText() or ""):lower():match("^%s*(.-)%s*$")
        local results={}
        for _,e in ipairs(self.entries) do
            if (self.mode==1 or self.mode==2 and e.owned or self.mode==3 and not e.owned or self.mode==4 and e.favorite)
                and e.search:find(query,1,true) then results[#results+1]=e end
        end
        local looks=self.tab.id=="looks"
        local limit=looks and LOOKS_PAGE or PAGE
        local pages=math.max(1,math.ceil(#results/limit))
        self.number=math.max(1,math.min(pages,self.number))
        local start=(self.number-1)*limit
        local chosen=results[start+1]
        for i=1,limit do
            local e=results[start+i]
            if e and e.id==self.selected then chosen=e end
        end
        for i,b in ipairs(looks and self.lookCells or self.cells) do
            local e=results[start+i]
            if b.entry~=e then Leave(b) end
            b.entry=e
            b:SetShown(e~=nil)
            if e and looks then
                DressTile(b,e,self.category)
                b.picked=chosen==e
                PaintAppearance(b)
            elseif e then
                b.icon:SetTexture(e.icon)
                b.icon:SetDesaturated(not e.owned)
                b.name:SetText(e.name)
                private.Panels.PaintRow(b.bg,nil,chosen==e)
                if e.owned then b.name:SetTextColor(1,.84,.3) else b.name:SetTextColor(.73,.68,.62) end
            end
        end
        empty:SetShown(not chosen)
        empty:SetText(looks and self.loadingLooks and "Loading appearances..." or
            #self.entries>0 and "No matches. Try a different search or filter." or
            looks and "No matching appearances for this slot." or "No entries available in this collection.")
        rotate:SetShown(looks and chosen~=nil)
        for _,b in ipairs(self.slotButtons) do
            b.selected:SetShown(looks and self.category~=nil and b.category.slot==self.category.slot)
            if looks and b.selected:IsShown() then b.category=self.category end
        end
        counter:SetText(("Page %d / %d"):format(self.number,pages))
        prev:SetEnabled(self.number>1)
        nextPage:SetEnabled(self.number<pages)
        toggle:SetText(filters[self.mode])
        self.selected=chosen and chosen.id
        art.entry=chosen
        Preview(self,chosen)
    end
    function page:Turn(delta)
        self.number=self.number+delta
        self:Render()
    end
    function page:Refresh()
        local entries,owned={},0
        self.pending={}
        readers[self.tab.id](function(e)
            if e.item and not e.name then
                e.name=C_Item.GetItemNameByID(e.item)
                if not e.name then
                    self.pending[e.item]=true
                    C_Item.RequestLoadItemDataByID(e.item)
                end
            end
            e.name=e.name or ("Item #"..(e.item or e.id))
            e.icon=e.icon or (e.item and C_Item.GetItemIconByID(e.item)) or UNKNOWN
            e.search=(e.name.." "..(e.alias or "")):lower()
            if e.owned then owned=owned+1 end
            entries[#entries+1]=e
        end,self.category)
        table.sort(entries,function(a,b)
            if a.name==b.name then return tostring(a.id)<tostring(b.id) end
            return a.name<b.name
        end)
        self.entries=entries
        if #entries>0 then self.loadingLooks=nil end
        self.slotMeter:Hide()
        self.allMeter:Hide()
        if self.tab.id=="looks" then
            if not self.loadingLooks then UpdateAppearanceMeters(self,owned) end
            self.count:SetText((self.loadingLooks or self.slotMeter:IsShown()) and "" or ("%d collected"):format(owned))
        else
            self.progress:SetProgress(#entries>0 and owned/#entries or 0,nil,0,{r=.45,g=.75,b=.32})
            self.count:SetText(("%d / %d collected"):format(owned,#entries))
        end
        self:Render()
    end
    local function RefreshLooks()
        page.number,page.selected=1,nil
        -- Slot changes can return an empty list until TRANSMOG_SEARCH_UPDATED.
        -- Some cached categories finish without an event. Recheck only this request.
        local request={deadline=GetTime()+3}
        page.loadingLooks=request
        page:Refresh()
        local function Recheck()
            if page.loadingLooks~=request then return end
            local api=C_TransmogCollection
            local busy=api and ((api.IsSearchDBLoading and api.IsSearchDBLoading()) or
                (api.IsSearchInProgress and api.IsSearchInProgress(Enum.TransmogSearchType.Items)))
            if busy and GetTime()<request.deadline then
                C_Timer.After(.3,Recheck)
            else
                page.loadingLooks=nil
            end
            page:Refresh()
        end
        if page.loadingLooks then
            C_Timer.After(.15,Recheck)
        end
    end
    local function PickCategory(c)
        page.category=c
        if c and C_TransmogCollection.SetSearchAndFilterCategory then
            C_TransmogCollection.SetSearchAndFilterCategory(c.id)
        end
        if c and c.weapon then
            dropdown:SetDefaultText(c.name)
            dropdown:SetupMenu(function(_,root)
                for _,category in ipairs(page.categories) do
                    if category.slot==c.slot then
                        root:CreateRadio(category.name,function(v) return page.category==v end,PickCategory,category)
                    end
                end
            end)
        end
        dropdown:SetShown(c~=nil and c.weapon)
        RefreshLooks()
    end
    local function SlotButton()
        local b=CreateFrame("Button",nil,left)
        b:SetSize(32,32)
        b.icon=b:CreateTexture(nil,"ARTWORK")
        b.icon:SetAllPoints(b)
        b.selected=b:CreateTexture(nil,"OVERLAY")
        b.selected:SetAtlas("transmog-nav-slot-selected",true)
        b.selected:SetPoint("CENTER")
        local hover=b:CreateTexture(nil,"HIGHLIGHT")
        hover:SetAtlas("bags-roundhighlight")
        hover:SetAllPoints(b)
        hover:SetBlendMode("ADD")
        b:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_TOP")
            GameTooltip:SetText(_G[self.category.slot] or self.category.name)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",Leave)
        b:SetScript("OnHide",Leave)
        b:SetScript("OnClick",function(self)
            PickCategory(self.category)
        end)
        return b
    end
    local function BuildSlots(categories)
        local seen,n={},0
        for _,c in ipairs(categories) do
            if not seen[c.slot] then
                seen[c.slot]=true
                n=n+1
                local b=page.slotButtons[n] or SlotButton()
                page.slotButtons[n]=b
                b.category=c
                b.icon:SetAtlas("transmog-nav-slot-"..c.slot:lower():gsub("slot$",""))
            end
        end
        local x=classMenu:IsShown() and 198 or 354-(n-1)*17-16
        for i,b in ipairs(page.slotButtons) do
            if i==8 or i==12 then x=x+16 end
            b:ClearAllPoints()
            b:SetPoint("TOP",left,"TOPLEFT",x,-70)
            x=x+34
            b:SetShown(i<=n)
        end
    end
    local function RebuildSlots(previous)
        local api=C_TransmogCollection
        page.wardrobeClass=api and api.GetClassFilter and api.GetClassFilter()
        page.categories=Categories()
        BuildSlots(page.categories)
        local chosen=page.categories[1]
        for _,c in ipairs(page.categories) do
            if previous and previous.slot==c.slot and previous.id==c.id then chosen=c end
        end
        PickCategory(chosen)
    end
    local function SelectClass(info)
        local api=C_TransmogCollection
        if info.classID==api.GetClassFilter() then return end
        api.SetClassFilter(info.classID)
        RebuildSlots(page.category)
    end
    local function Switch(self,id)
        for _,tab in ipairs(self.tabs) do if tab.id==id then self.tab=tab end end
        local looks=id=="looks"
        PlaceModel(self.creature,right,id=="mounts" and 101 or 69)
        self.progress:SetShown(not looks)
        self.count:ClearAllPoints()
        self.count:SetPoint("BOTTOMLEFT",left,"BOTTOMLEFT",looks and 20 or 270,24)
        for _,cell in ipairs(looks and self.cells or self.lookCells) do cell:Hide() end
        for _,b in ipairs(self.slotButtons) do b:Hide() end
        self.number,self.mode,self.selected=1,1,nil
        self.loadingLooks=nil
        self.entries={}
        search:SetText("")
        search:ClearFocus()
        title:SetText(self.tab.title)
        toggle:SetShown(not looks)
        dropdown:Hide()
        classMenu:Hide()
        sources:Hide()
        search:ClearAllPoints()
        search:SetWidth(looks and 192 or 242)
        search:SetPoint("TOPRIGHT",looks and -124 or -20,-15)
        self:SetSideTabSelected(id)
        if looks then
            if #self.lookCells==0 then
                for i=1,LOOKS_PAGE do self.lookCells[i]=AppearanceTile(left,page,i-1) end
            end
            if not TransmogUtil and CollectionsJournal_LoadUI and not InCombatLockdown() then CollectionsJournal_LoadUI() end
            SetupClasses(classMenu,SelectClass)
            SetupSources(sources,RefreshLooks)
            RebuildSlots()
        else
            self:Refresh()
        end
    end
    toggle:SetScript("OnClick",function()
        page.mode=page.mode%(page.tab.id=="heirlooms" and 3 or 4)+1
        page.number=1
        page:Render()
    end)
    search:HookScript("OnTextChanged",function() page.number=1; page:Render() end)
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel",function(_,d) page:Turn(d>0 and -1 or 1) end)
    page.tabs={}
    for _,tab in ipairs(tabs) do
        if tab.id~="heirlooms" or (C_HeirloomInfo and C_HeirloomInfo.HeirloomsAvailable() and C_Heirloom) then
            table.insert(page.tabs,tab)
        end
    end
    page:SetSideTabs(page.tabs,Switch)
    Switch(page,"mounts")
    page:SetScript("OnShow",function(self)
        if self.tab.id=="looks" then
            local api=C_TransmogCollection
            if classMenu:IsShown() and self.wardrobeClass~=api.GetClassFilter() then
                classMenu:GenerateMenu()
                RebuildSlots(self.category)
                return
            end
            if self.category and api.SetSearchAndFilterCategory then
                api.SetSearchAndFilterCategory(self.category.id)
            end
        end
        self:Refresh()
    end)
    page:SetScript("OnHide",function(self)
        self.loadingLooks=nil
        search:ClearFocus()
    end)
    local updates={NEW_MOUNT_ADDED="mounts",MOUNT_JOURNAL_USABILITY_CHANGED="mounts",COMPANION_UPDATE="companion",
        PET_JOURNAL_LIST_UPDATE="pets",TOYS_UPDATED="toys",
        HEIRLOOMS_UPDATED="heirlooms",TRANSMOG_COLLECTION_UPDATED="looks",ITEM_DATA_LOAD_RESULT="item",
        TRANSMOG_SEARCH_UPDATED="looks",SEARCH_DB_LOADED="looks",TRANSMOG_COLLECTION_CAMERA_UPDATE="looks",
        PLAYER_REGEN_ENABLED="combat",PLAYER_REGEN_DISABLED="combat"}
    for event in pairs(updates) do page:RegisterEvent(event) end
    page:SetScript("OnEvent",function(self,event,id,detail)
        if not self:IsVisible() then return end
        local update=updates[event]
        if event=="TRANSMOG_SEARCH_UPDATED" then
            if Enum.TransmogSearchType and id~=Enum.TransmogSearchType.Items then return end
            if detail and self.category and detail~=self.category.id then return end
        end
        if update=="combat" then Preview(self,self.preview); return end
        if update=="companion" and (self.tab.id=="pets" or self.tab.id=="mounts") then update=self.tab.id end
        if update=="item" then
            if not detail or not self.pending[id] then return end
        elseif update~=self.tab.id then return end
        if self.queued then return end
        self.queued=true
        C_Timer.After(.1,function()
            self.queued=nil
            if self:IsVisible() then self:Refresh() end
        end)
    end)
end
