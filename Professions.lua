-- SPDX-License-Identifier: MIT
local _, private = ...
local host = BazUI
local Label, Scroll = private.Panels.Label, private.Panels.Scroll
local TOOL = "Interface\\Icons\\INV_SideTab_Professions_c60"
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local api = C_TradeSkillUI
local LIST_WIDTH, DETAIL_WIDTH = 400, 712

-- Match the Forever crafting schematic even before Blizzard_Professions loads.
local kits = {}
for name,id in pairs(Enum.Profession or {}) do kits[id]=name end
local function UpdateArtwork(art,skill)
    if not skill then art:Hide(); return end
    local info=api.GetProfessionInfoBySkillLineID(skill.line)
    local kit=info and (kits[info.profession] or info.professionName) or skill.title
    local atlas="Profession-background-card-"..kit
    local tile=C_Texture.GetAtlasInfo(atlas)
    if not tile then
        atlas="Professions-Recipe-Background"
        tile=C_Texture.GetAtlasInfo(atlas)
    end
    if not tile then art:Hide(); return end
    art:SetAtlas(atlas)
    -- Center-crop the card to the wider detail pane, keeping its proportions.
    local w,h=art:GetWidth(),art:GetHeight()
    if w>0 and h>0 and tile.width and tile.height then
        local ratio=(w/h)/(tile.width/tile.height)
        local dx,dy=(1-math.min(1,ratio))/2,(1-math.min(1,1/ratio))/2
        local l,r,t,b=tile.leftTexCoord,tile.rightTexCoord,tile.topTexCoord,tile.bottomTexCoord
        art:SetTexCoord(l+(r-l)*dx,r-(r-l)*dx,t+(b-t)*dy,b-(b-t)*dy)
    end
    art:Show()
end

local function ConfirmUnlearn(page)
    local skill=page.skill
    if not skill or not skill.primary or InCombatLockdown() then return end
    local name,_,_,_,_,_,line=GetProfessionInfo(skill.index)
    if line==skill.line then
        local pad=InputUtil and InputUtil.IsGamepadUIEnabled()
        StaticPopup_Show(pad and "UNLEARN_SKILL_GAMEPAD" or "UNLEARN_SKILL",name,nil,line)
    end
end

-- GetProfessions can return holes between the primary and secondary skills.
local function Skills(...)
    local result = {}
    for i=1,select("#",...) do
        local index = select(i,...)
        if index then
            local name,icon,rank,maxRank,numSpells,offset,line,bonus = GetProfessionInfo(index)
            if name and line and line>0 then
                local spell = offset and numSpells and numSpells>0 and
                    C_SpellBook.GetSpellBookItemInfo(offset+1,Enum.SpellBookSpellBank.Player)
                result[#result+1] = {
                    id=tostring(#result+1),title=name,icon=icon or TOOL,line=line,
                    index=index,position=i,primary=i<=2,offset=offset,spells=numSpells or 0,
                    rank=rank or 0,cap=maxRank or 0,bonus=bonus or 0,
                    spellID=spell and spell.spellID,
                    canOpen=spell and spell.spellID and api.CanTradeSkillShowCraftingUI(spell.spellID),
                }
            end
        end
    end
    return result
end

-- Some recipe IDs are only enumerated while their trade skill is open.
-- The ID index is shared. Learned previews are private to each character.
local function Index(line)
    local db=BazUIWindowDB
    db.recipeIDs=db.recipeIDs or {}
    db.recipeIDs[line]=db.recipeIDs[line] or {}
    return db.recipeIDs[line]
end
local function LearnedLists()
    local guid=UnitGUID and UnitGUID("player")
    if (issecretvalue and issecretvalue(guid)) or not guid then return end
    local db=BazUIWindowDB
    db.learnedPreviews=db.learnedPreviews or {}
    db.learnedPreviews[guid]=db.learnedPreviews[guid] or {}
    return db.learnedPreviews[guid]
end

local function MatchesLine(id,line)
    local info=api.GetProfessionInfoByRecipeID(id)
    if not info or not info.professionID or info.professionID<=0 then return true end
    return info.professionID==line or info.parentProfessionID==line
end

-- The page is built lazily. Capture trainer and recipe-item learns even
-- before the first visit, without opening the trade skill window.
local learned=CreateFrame("Frame")
learned:RegisterEvent("NEW_RECIPE_LEARNED")
local function RememberRecipe(id,base)
    if not BazUIWindowDB then return false end
    local info=api.GetProfessionInfoByRecipeID(id)
    local line=info and info.professionID
    if not line or line<=0 then return false end
    if info.parentProfessionID and info.parentProfessionID>0 then line=info.parentProfessionID end
    local ids=Index(line)
    -- A single learn does not establish a baseline for this profession.
    if not next(ids) then
        local db=BazUIWindowDB
        db.partialRecipeLists=db.partialRecipeLists or {}
        db.partialRecipeLists[line]=true
    end
    ids[id]=true
    if base and base>0 then ids[base]=true end
    return true
end
learned:SetScript("OnEvent",function(_,_,id,_,base)
    if not id or id<=0 then return end
    if not RememberRecipe(id,base) then
        C_Timer.After(.25,function()
            if RememberRecipe(id,base) then
                local page=host.Window and host.Window.pages.professions
                if page and page:IsVisible() then page:Refresh() end
            end
        end)
    end
end)

local function ExternalSource()
    return api.IsTradeSkillLinked() or api.IsTradeSkillGuild() or api.IsNPCCrafting()
end
local function ObserveOpenSkill()
    local current = api.GetBaseProfessionInfo()
    if not current or not current.professionID or current.professionID<=0 or ExternalSource() then return end
    local line = current.parentProfessionID and current.parentProfessionID>0 and current.parentProfessionID or current.professionID
    local ids = api.GetAllRecipeIDs and api.GetAllRecipeIDs()
    local filtered = api.GetFilteredRecipeIDs and api.GetFilteredRecipeIDs()
    local known = Index(line)
    local lists=LearnedLists()
    local snapshot,seen={},{}
    local complete=ids and #ids>0
    local function Capture(list)
        for _,id in ipairs(list or {}) do
            if not seen[id] and MatchesLine(id,line) then
                seen[id]=true
                known[id]=true
                local info=api.GetRecipeInfo(id)
                if not info or not info.name then complete=false end
                if info and info.learned and info.name and not info.isDummyRecipe and not info.isRecraft then
                    snapshot[id]={name=info.name,icon=info.icon,categoryID=info.categoryID,learned=true}
                end
            end
        end
    end
    Capture(ids)
    Capture(filtered)
    -- Switching books can briefly return IDs without readable recipe data.
    if lists and next(snapshot) then
        local saved=not complete and lists[line] or {}
        for id,info in pairs(snapshot) do saved[id]=info end
        lists[line]=saved
    end
    local loaded=next(seen)~=nil
    if loaded and BazUIWindowDB.partialRecipeLists then
        BazUIWindowDB.partialRecipeLists[line]=nil
    end
    return line,loaded
end

-- The native list can be opened before BazUI has built its Professions tab.
local observer=CreateFrame("Frame")
observer:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
observer:RegisterEvent("TRADE_SKILL_SHOW")
observer:RegisterEvent("TRADE_SKILL_DATA_SOURCE_CHANGED")
observer:SetScript("OnEvent",function()
    if BazUIWindowDB then ObserveOpenSkill() end
end)

local difficulty={
    [0]={"Optimal",1,.55,.18},[1]={"Medium",1,.86,.2},
    [2]={"Easy",.42,.95,.35},[3]={"Trivial",.66,.64,.61},
}
local function Recipes(skill,view)
    local categories={}
    local index=Index(skill.line)
    local lists=LearnedLists()
    local saved=lists and lists[skill.line]
    local external=ExternalSource()
    local recipes,seen = {},{}
    local function Include(ids)
        for _,id in ipairs(ids or {}) do
            if not seen[id] then
                seen[id] = true
                local info = not external and api.GetRecipeInfo(id)
                local cached=saved and saved[id] and (external or not info or not info.name or not info.learned)
                if cached then info=saved[id] end
                if info and info.name and not info.isDummyRecipe and not info.isRecraft then
                    index[id]=true
                    -- Upgrade a readable legacy ID index even when the book is closed.
                    if lists and info.learned and not cached then
                        saved=saved or {}
                        lists[skill.line]=saved
                        saved[id]={name=info.name,icon=info.icon,categoryID=info.categoryID,learned=true}
                    end
                end
                if info and info.name and not info.isDummyRecipe and not info.isRecraft
                    and (view=="all" or (view=="unknown")==(not info.learned)) then
                    local category=info.categoryID
                    if category and not categories[category] and api.GetCategoryInfo then
                        categories[category]=api.GetCategoryInfo(category) or {}
                    end
                    local data=categories[category] or {}
                    local group=data.name or ""
                    recipes[#recipes+1] = {id=id,name=info.name,icon=info.icon or skill.icon,
                        order=data.uiOrder or math.huge,
                        info=info,cached=cached,count=not cached and info.learned and api.GetCraftableCount(id) or 0,
                        category=group,difficulty=difficulty[info.relativeDifficulty],
                        favorite=not cached and (info.favorite or (api.IsRecipeFavorite and api.IsRecipeFavorite(id))),
                        tracked=not cached and api.IsRecipeTracked and api.IsRecipeTracked(id,false),
                        match=(info.name.." "..group):lower()}
                end
            end
        end
    end
    local spells=api.GetProfessionSpells(skill.line)
    Include(spells)
    if skill.canOpen and (not spells or #spells==0) then
        Include(api.GetProfessionSpells(skill.line,skill.line))
    end
    if next(seen) and BazUIWindowDB.partialRecipeLists then
        BazUIWindowDB.partialRecipeLists[skill.line]=nil
    end
    local extra = {}
    for id in pairs(index) do
        if not seen[id] and MatchesLine(id,skill.line) then extra[#extra+1]=id end
    end
    Include(extra)
    table.sort(recipes,function(a,b)
        if a.name==b.name then return a.id<b.id end
        return a.name<b.name
    end)
    return recipes
end

local function Icon(parent,size,x)
    local icon = private.BazShared.ActionIcon(parent,size)
    icon:ClearAllPoints()
    icon:SetPoint("LEFT",x,0)
    return icon
end

local function Leave(self)
    if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
end

local function Row(parent,width,index,step)
    local b = CreateFrame("Button",nil,parent)
    b:SetSize(width,step-2)
    b:SetPoint("TOPLEFT",0,-(index-1)*step)
    b.bg = b:CreateTexture(nil,"BACKGROUND")
    b.bg:SetAllPoints()
    b.icon = Icon(b,step-12,6)
    b.name = Label(b,"GameFontHighlight","LEFT",step+5,0,width-step-110)
    b.count = Label(b,"GameFontNormal","RIGHT",-12,0,90,"RIGHT")
    b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
    b:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        if self.item then GameTooltip:SetItemByID(self.item)
        elseif self.recipe then GameTooltip:SetSpellByID(self.recipe.id)
        else GameTooltip:SetText(self.name:GetText()) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",Leave)
    b:SetScript("OnHide",Leave)
    return b
end

local function Materials(page,schematic,quantity)
    local rows, count = page.materials,0
    page.pending = {}
    for _,slot in ipairs(schematic and schematic.reagentSlotSchematics or {}) do
        if not slot.hiddenInCraftingForm then
            for option,reagent in ipairs(slot.reagents or {}) do
                local id = reagent.itemID
                local name,icon,owned
                if id and id>0 then
                    name = C_Item.GetItemNameByID(id)
                    icon = C_Item.GetItemIconByID(id)
                    owned = C_Item.GetItemCount(id,false)
                    if not name then
                        page.pending[id]=true
                        C_Item.RequestLoadItemDataByID(id)
                        name = "Item #"..id
                    end
                elseif reagent.currencyID then
                    local currency = C_CurrencyInfo.GetCurrencyInfo(reagent.currencyID)
                    if currency then name,icon,owned=currency.name,currency.iconFileID,currency.quantity end
                end
                if name then
                    count=count+1
                    local row = rows[count]
                    if not row then
                        row=Row(page.materialArea,DETAIL_WIDTH,count,46)
                        rows[count]=row
                        row:SetScript("OnClick",function(self)
                            if not self.item or not IsModifiedClick("CHATLINK") then return end
                            local _,link=C_Item.GetItemInfo(self.item)
                            if link then ChatFrameUtil.InsertLink(link) end
                        end)
                    end
                    row.item = id and id>0 and id or nil
                    row.icon:SetTexture(icon or UNKNOWN_ICON)
                    private.Panels.PaintRow(row.bg,count)
                    local need = (slot.quantityRequired or 0)*quantity
                    row.name:SetWidth(DETAIL_WIDTH-302)
                    row.count:SetWidth(225)
                    local suffix = slot.required==false and "  |cffaaa299(Optional)|r" or ""
                    row.name:SetText((option>1 and "or  " or "")..name..suffix)
                    local missing=need-(owned or 0)
                    local shortage=missing>0 and slot.required~=false and #(slot.reagents or {})==1
                    row.count:SetText((shortage and ("Need "..missing.." more    •    ") or "")..(owned or 0).." / "..need)
                    if (owned or 0)>=need then row.count:SetTextColor(.45,1,.4)
                    else row.count:SetTextColor(1,.48,.35) end
                    row:Show()
                end
            end
        end
    end
    for i=count+1,#rows do rows[i]:Hide() end
    page.materialArea:SetHeight(math.max(1,count*46))
    page.matLabel:SetText(count>0 and "Materials" or schematic and "No materials required" or "Material data unavailable")
    page.matCount:SetShown(count>0)
end

-- Recipes needing a target, a reagent choice or the order UI stay in Blizzard's form.
local function Capacity(skill,id)
    if not skill or not id or not api.CraftRecipe then return 0,"Open the profession to craft." end
    if InCombatLockdown() then return 0,"Unavailable in combat." end
    local info=api.GetRecipeInfo(id)
    if not info or not info.learned then return 0,"Recipe not learned." end
    local current=api.GetBaseProfessionInfo()
    if ExternalSource() then return 0,"Choose your own profession to craft." end
    local line=current and current.professionID
    if line and line>0 and line~=skill.line and current.parentProfessionID~=skill.line then
        return 0,"Select "..skill.title.." to craft."
    end
    if not api.IsRecipeInSkillLine(id,skill.line)
        and not (line and line>0 and line~=skill.line and api.IsRecipeInSkillLine(id,line)) then
        return 0,"Select "..skill.title.." to craft."
    end
    if info.disabledReason and info.disabledReason~="" then return 0,info.disabledReason end
    if info.disabled then return 0,"Recipe unavailable." end
    local form=api.GetRecipeSchematic(id,false)
    local complex="Choose the target or materials in Open Recipe."
    if info.isRecraft or info.supportsQualities or not form or form.recipeType~=Enum.TradeskillRecipeType.Item
        or not form.outputItemID or form.outputItemID==0 then return 0,complex end
    for _,req in ipairs(api.GetRecipeRequirements(id) or {}) do
        if not req.met then return 0,"Requires "..req.name end
    end
    for _,slot in ipairs(form.reagentSlotSchematics or {}) do
        if not slot.hiddenInCraftingForm and (not slot.required or #(slot.reagents or {})~=1) then
            return 0,complex
        end
    end
    local count=api.GetCraftableCount(id) or 0
    if api.GetRecipeCooldown then
        local cd,_,charges,max=api.GetRecipeCooldown(id)
        if cd and cd>0 and (charges or 0)==0 then
            return 0,("Cooldown   %dm %02ds"):format(math.floor(cd/60),math.floor(cd%60)),true
        end
        if max and max>0 and charges then count=math.min(count,charges) end
    end
    if count<1 then return 0,"Not enough materials." end
    if info.craftable==false then return 0,"Open Recipe to check crafting restrictions." end
    if info.canCreateMultiple==false or (api.HasNoReagentCost and api.HasNoReagentCost(id)) then count=1 end
    return math.min(count,9999)
end

local function UpdateBatch(page)
    local recipe=page.current
    if not recipe then return end
    local n=tonumber(page.quantity:GetText()) or 0
    local cap,reason,waiting=Capacity(page.skill,recipe.id)
    page.waiting=waiting
    page.craft:SetEnabled(n>=1 and n<=cap)
    page.all:SetEnabled(cap>1)
    page.minus:SetEnabled(n>1)
    page.plus:SetEnabled(n<cap)
    page.status:SetText(reason or (n<1 and "Enter a quantity." or n>cap and "Maximum available   "..cap or "Ready to craft"))
    if reason or n<1 or n>cap then page.status:SetTextColor(1,.72,.45)
    else page.status:SetTextColor(.56,1,.47) end
    local form=page.form
    n=math.max(1,n)
    local amount=(form and form.quantityMin or 1)*n
    if form and form.quantityMax and form.quantityMax*n>amount then
        amount=amount.."–"..form.quantityMax*n
    end
    page.yield:SetText("Makes  |cffffffff"..amount.."|r     •     Craftable  |cffffffff"..recipe.count.."|r")
    Materials(page,form,n)
end

local function Craft(page,all)
    local cap=Capacity(page.skill,page.selected)
    if all and cap<2 then UpdateBatch(page); return end
    local n=all and cap or tonumber(page.quantity:GetText())
    if n and n>=1 and n<=cap and n==math.floor(n) then
        page.quantity:ClearFocus()
        api.CraftRecipe(page.selected,n)
    else
        UpdateBatch(page)
    end
end

local function ValidIcon(icon)
    if type(icon)=="number" and icon>0 or type(icon)=="string" and icon~="" then return icon end
end

local function Detail(page,recipe)
    local skill = page.skill
    local old = page.current and page.current.id
    page.current=recipe
    page.selected = recipe and recipe.id
    if old~=page.selected then
        page.detailScroll:SetVerticalScroll(0)
        page.settingQuantity=true
        page.quantity:SetText("1")
        page.settingQuantity=nil
    end
    page.detailTitle:SetText(recipe and recipe.name or skill and skill.title or "Professions")
    local cached=recipe and recipe.cached
    if cached then recipe=nil end
    page.summary:SetShown(recipe~=nil)
    page.detailScroll:SetShown(recipe~=nil)
    page.message:SetShown(not recipe)
    page.action:SetShown(recipe~=nil or not not (skill and skill.canOpen))
    page.action:SetEnabled(not InCombatLockdown() and not page.loading)
    page.action:SetText(recipe and "Open Recipe" or "Refresh Recipes")
    page.action.actionKey=not recipe and skill and skill.canOpen and skill.spellID
    page.batch:SetShown(recipe~=nil and not not recipe.info.learned)
    page.track:SetShown(recipe~=nil and api.SetRecipeTracked~=nil)
    page.favorite:SetShown(recipe~=nil and api.SetRecipeFavorite~=nil)
    page.favorite:SetText(recipe and recipe.favorite and "Unfavorite" or "Favorite")
    page.track:SetText(recipe and recipe.tracked and "Untrack" or "Track")
    page.track:SetEnabled(not InCombatLockdown())
    page.favorite:SetEnabled(not InCombatLockdown())
    page.unlearn:SetShown(skill and skill.primary or false)
    page.unlearn:SetEnabled(not InCombatLockdown())
    if not recipe then
        page.waiting,page.form=nil,nil
        page.pending={}
        local message = "Learn a profession to see your skills and recipes here."
        if skill then
            if page.loading then message="Loading "..skill.title.." recipes…"
            elseif cached then message="Refresh recipes to load materials and crafting details."
            elseif #page.recipes>0 then message="No matches. Clear the search or reset your filters."
            elseif page.view=="unknown" then message="No unlearned recipes are listed."
            elseif skill.canOpen then message="Refresh recipes to load "..skill.title.."."
            else message=skill.title.."  •  "..skill.rank.." / "..skill.cap end
        end
        page.message:SetText(message)
        return
    end
    local schematic = api.GetRecipeSchematic(recipe.id,false)
    -- Use the same art as the recipe list. Empty schematic icons (0 or "")
    -- are truthy in Lua and would otherwise blank the detail slot.
    local icon=ValidIcon(recipe.info.icon) or ValidIcon(schematic and schematic.icon)
    local output=schematic and schematic.outputItemID
    if not icon and output and output>0 then icon=ValidIcon(C_Item.GetItemIconByID(output)) end
    page.result:SetTexture(icon or ValidIcon(recipe.icon) or UNKNOWN_ICON)
    page.summary.recipe = recipe
    page.summary.item = output
    page.form=schematic
    local meta={}
    if recipe.category~="" then meta[#meta+1]=recipe.category end
    if not recipe.info.learned then meta[#meta+1]="Not learned"
    elseif recipe.difficulty then meta[#meta+1]=recipe.difficulty[1] end
    if recipe.info.canSkillUp and (recipe.info.numSkillUps or 0)>0 then
        meta[#meta+1]="+"..recipe.info.numSkillUps.." skill"
    end
    page.meta:SetText(table.concat(meta,"   •   "))
    local desc = api.GetRecipeDescription(recipe.id,{}) or ""
    local reqs = {}
    for _,req in ipairs(api.GetRecipeRequirements(recipe.id) or {}) do
        reqs[#reqs+1]=(req.met and "|cff8fe778" or "|cffff8264")..req.name.."|r"
    end
    if recipe.info.disabledReason then reqs[#reqs+1]=recipe.info.disabledReason end
    if not recipe.info.learned and api.GetRecipeSourceText then
        local source=api.GetRecipeSourceText(recipe.id)
        if source and source~="" then desc=desc..(desc~="" and "\n\n" or "")..source end
    end
    page.description:SetText(desc)
    page.requirements:SetText(table.concat(reqs,"   •   "))
    UpdateBatch(page)
    local y = 114 + page.description:GetStringHeight()+page.requirements:GetStringHeight()
    page.matLabel:SetPoint("TOPLEFT",12,-y)
    page.matCount:SetPoint("TOPRIGHT",-12,-y)
    page.materialArea:SetPoint("TOPLEFT",0,-y-29)
    page.detailBody:SetHeight(y+35+page.materialArea:GetHeight())
end

local function CategoryHeader(page,index)
    local header=page.headers[index]
    if header then return header end
    header=CreateFrame("Button",nil,page.listBody)
    header:SetSize(LIST_WIDTH,40)
    header.title=Label(header,"GameFontHighlight","LEFT",31,0,LIST_WIDTH-88)
    page.headers[index]=header
    return header
end

local function Render(page,reset)
    local filtered=page.category or page.view~="learned" or page.onlyFav or page.onlyTracked or page.onlySkill
    page.filters:SetText(filtered and "Filters *" or "Filters")
    local q = string.lower(page.search:GetText() or ""):match("^%s*(.-)%s*$")
    local visible,chosen = {},nil
    for _,recipe in ipairs(page.recipes) do
        if (not page.onlyReady or recipe.count>0) and recipe.match:find(q,1,true)
            and (not page.category or recipe.category==page.category)
            and (not page.onlyFav or recipe.favorite) and (not page.onlyTracked or recipe.tracked)
            and (not page.onlySkill or recipe.info.canSkillUp) then
            visible[#visible+1]=recipe
            if recipe.id==page.selected then chosen=recipe end
        end
    end
    table.sort(visible,function(a,b)
            if a.order~=b.order then return a.order<b.order end
            if a.category~=b.category then return a.category<b.category end
            local x,y=a.count,b.count
            if page.sort=="difficulty" then
                x,y=-(a.info.relativeDifficulty or 4),-(b.info.relativeDifficulty or 4)
            end
            if page.sort and x~=y then return x>y end
            if a.name~=b.name then return a.name<b.name end
            return a.id<b.id
    end)
    page.headers=page.headers or {}
    page.collapsed=page.collapsed or {}
    local y,n,groups,previous=0,0,0,nil
    chosen = chosen or visible[1]
    for _,recipe in ipairs(visible) do
        local key=page.line..":"..recipe.category
        local closed=q=="" and page.collapsed[key]
        if previous~=key and recipe.category~="" then
            groups=groups+1
            local h=CategoryHeader(page,groups)
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT",0,-y)
            h.title:SetText(recipe.category)
            private.PaintGroupHeader(h,true,q=="",closed)
            h:SetEnabled(q=="")
            h:SetScript("OnClick",function()
                page.collapsed[key]=not page.collapsed[key]
                Render(page,false)
            end)
            h:Show()
            y=y+h:GetHeight()+2
        end
        previous=key
        if not closed then
            n=n+1
            visible[n]=recipe
            recipe.rowY=y
            y=y+48
        end
    end
    for i=groups+1,#page.headers do page.headers[i]:Hide() end
    for i=1,n do
        local recipe=visible[i]
        local row = page.rows[i]
        if not row then
            row = Row(page.listBody,LIST_WIDTH,i,48)
            row.name:ClearAllPoints()
            row.name:SetPoint("TOPLEFT",54,-6)
            row.name:SetWidth(276)
            row.count:SetWidth(55)
            row.meta=Label(row,"GameFontHighlightSmall","TOPLEFT",54,-25,290)
            row.meta:SetTextColor(.79,.73,.61)
            page.rows[i]=row
            row:SetScript("OnClick",function(self)
                if IsModifiedClick("CHATLINK") then
                    local link=api.GetRecipeLink(self.recipe.id)
                    if link then ChatFrameUtil.InsertLink(link) end
                    return
                end
                page.selected=self.recipe.id
                page.detailScroll:SetVerticalScroll(0)
                Render(page,false)
            end)
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT",0,-recipe.rowY)
        row.recipe=recipe
        row.name:SetText(recipe.name)
        local color=recipe.difficulty
        if not recipe.info.learned then row.name:SetTextColor(.72,.7,.68)
        elseif color then row.name:SetTextColor(color[2],color[3],color[4])
        else row.name:SetTextColor(1,1,1) end
        local tags={}
        if recipe.favorite then tags[#tags+1]="|cffffd100Favorite|r" end
        if recipe.tracked then tags[#tags+1]="|cff8edfffTracked|r" end
        if not recipe.info.learned then tags[#tags+1]="Not learned" end
        if #tags==0 then tags[1]=recipe.difficulty and recipe.difficulty[1] or page.skill.title end
        row.meta:SetText(table.concat(tags,"  •  "))
        row.icon:SetTexture(recipe.icon)
        row.count:SetText(recipe.count>0 and recipe.count or "")
        row.count:SetTextColor(.5,1,.4)
        private.Panels.PaintRow(row.bg,i,recipe==chosen)
        row:Show()
    end
    for i=n+1,#page.rows do page.rows[i]:Hide() end
    page.listBody:SetHeight(math.max(1,y))
    if reset then page.listScroll:SetVerticalScroll(0) end
    page.total:SetText(#visible.." / "..#page.recipes.." recipes")
    Detail(page,chosen)
end

local function FinishRequest(page)
    local request=page.loading
    page.loading=nil
    if request and request.frame then request.frame:SetAlpha(request.alpha) end
end

-- Hiding ProfessionsFrame calls CloseTradeSkill. Keep only a book opened
-- by this page offscreen while crafting, with its original layout saved.
local function ParkBook(page,request)
    local frame=request.frame
    if not frame or frame~=ProfessionsFrame or not frame:IsShown() or InCombatLockdown() then return end
    local book={frame=frame,line=request.line,points={},clamped=frame:IsClampedToScreen()}
    for i=1,frame:GetNumPoints() do book.points[i]={frame:GetPoint(i)} end
    page.book=book
    if book.clamped then frame:SetClampedToScreen(false) end
    frame:ClearAllPoints()
    frame:SetPoint("BOTTOMLEFT",UIParent,"TOPRIGHT",64,64)
end

local function ReleaseBook(page,close)
    local book=page.book
    if not book then return end
    if InCombatLockdown() then
        book.pending=true
        book.close=close
        return
    end
    page.book=nil
    local frame=book.frame
    local point,parent,relative,x,y=frame:GetPoint(1)
    if point=="BOTTOMLEFT" and parent==UIParent and relative=="TOPRIGHT" and x==64 and y==64 then
        frame:ClearAllPoints()
        for _,anchor in ipairs(book.points) do frame:SetPoint(unpack(anchor,1,5)) end
    end
    if book.clamped then frame:SetClampedToScreen(true) end
    if close and frame:IsShown() and not ExternalSource() then
        local current=api.GetBaseProfessionInfo()
        if current and (current.professionID==book.line or current.parentProfessionID==book.line) then
            HideUIPanel(frame)
        end
    end
end

-- Only user clicks start a session. A cached list does not activate crafting.
local function RequestList(page,clickedSkill,selectSkill,force)
    local skill=clickedSkill or page.skill
    if not skill or not skill.canOpen or (page.overview and not clickedSkill) or page.loading or InCombatLockdown()
        or ExternalSource() then return end
    if page.book then
        if page.book.line==skill.line and page.book.frame:IsShown() and not force then return end
        ReleaseBook(page,true)
    end
    if ProfessionsFrame and ProfessionsFrame:IsShown() then return end
    if not api.CraftRecipe and not force then
        local partial=BazUIWindowDB.partialRecipeLists
        local recipes=clickedSkill and Recipes(skill,page.view) or page.recipes
        if #recipes>0 and not (partial and partial[skill.line]) then
            local stale=false
            for _,r in ipairs(recipes) do if r.cached then stale=true; break end end
            if not stale then return end
        end
    end
    -- Prepare the frame before TRADE_SKILL_SHOW without moving its anchors.
    if not ProfessionsFrame and ProfessionsFrame_LoadUI then ProfessionsFrame_LoadUI() end
    local frame=ProfessionsFrame
    if frame and frame:IsShown() then return end
    local request={line=skill.line,selecting=selectSkill~=nil}
    page.loading=request
    -- IDs can arrive a few frames before learned flags, without another list event.
    for _,delay in ipairs({.15,.45,1}) do
        C_Timer.After(delay,function()
            if page.loading==request and not request.selecting and page:IsVisible() then page:Refresh() end
        end)
    end
    -- Arm cleanup before opening, even if a client callback fails.
    C_Timer.After(2,function()
        if page.loading==request then
            if frame and frame:IsShown() and not ExternalSource() and not InCombatLockdown() then
                local current=api.GetBaseProfessionInfo()
                if current and (current.professionID==skill.line or current.parentProfessionID==skill.line) then
                    HideUIPanel(frame)
                end
            end
            FinishRequest(page)
            page:Refresh()
        end
    end)
    if frame then
        request.alpha=frame:GetAlpha()
        request.frame=frame
        frame:SetAlpha(0)
    end
    if not clickedSkill and not api.OpenTradeSkill(skill.line) then FinishRequest(page); return end
    if not page.current then page.message:SetText("Loading "..skill.title.." recipes…") end
    C_Timer.After(0,function()
        if page.loading~=request then return end
        request.selecting=false
        if selectSkill then selectSkill(request) else page:Refresh() end
    end)
    if clickedSkill then return "spell",skill.spellID end
end

local function Filters(page,b)
    MenuUtil.CreateContextMenu(b,function(_,menu)
        local function Pick(parent,label,key,value)
            parent:CreateRadio(label,function() return page[key]==value end,function()
                page[key]=value
                if key=="view" then
                    page.category=nil
                    page:Refresh(true)
                    RequestList(page)
                else Render(page,true) end
            end)
        end
        local function Check(label,key)
            menu:CreateCheckbox(label,function() return page[key] end,function()
                page[key]=not page[key]
                Render(page,true)
            end)
        end
        Pick(menu,"Learned","view","learned")
        Pick(menu,"Unlearned","view","unknown")
        Pick(menu,"All recipes","view","all")
        menu:CreateDivider()
        Check("Favorites","onlyFav")
        Check("Tracked","onlyTracked")
        Check("Can improve skill","onlySkill")
        menu:CreateDivider()
        local names,seen={},{}
        for _,r in ipairs(page.recipes) do
            if r.category~="" and not seen[r.category] then
                seen[r.category]=true
                names[#names+1]=r.category
            end
        end
        if #names>0 then
            table.sort(names)
            local categories=menu:CreateButton("Category")
            Pick(categories,"All categories","category",nil)
            for _,name in ipairs(names) do Pick(categories,name,"category",name) end
        end
        local sort=menu:CreateButton("Sort by")
        Pick(sort,"Name","sort",nil)
        Pick(sort,"Difficulty","sort","difficulty")
        Pick(sort,"Most craftable","sort","count")
        menu:CreateDivider()
        menu:CreateButton("Reset filters",function()
            page.view,page.category,page.sort="learned",nil,nil
            page.onlySkill,page.onlyTracked,page.onlyFav,page.onlyReady=false,false,false,false
            page.ready:SetChecked(false)
            page.search:SetText("")
            page:Refresh(true)
        end)
    end)
end

local function Choose(page,id,request)
    if not request then FinishRequest(page) end
    if id=="overview" then
        ReleaseBook(page,true)
        page.overview=true
        page.search:ClearFocus()
        page.quantity:ClearFocus()
        page:Refresh(true)
        return
    end
    local skill = page.skills[tonumber(id)]
    if not skill then return false end
    if page.book and page.book.line~=skill.line then ReleaseBook(page,true) end
    page.overview=false
    page.category=nil
    page.quantity:ClearFocus()
    page.line=skill.line
    page.selected=nil
    page.search:ClearFocus()
    page.search:SetText("")
    page:Refresh(true)
    if not request then RequestList(page) end
end

-- Forever's right tabs cast the profession's first spell. Keep the clicked
-- control visible until the secure cast has run, then switch our own page.
local function ClickProfession(page,skill)
    if not skill or not skill.canOpen then return end
    return RequestList(page,skill,function(request)
        Choose(page,skill.id,request)
    end)
end

local function BindAbility(b)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetSpellBookItem(self.slot,Enum.SpellBookSpellBank.Player)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave",function() GameTooltip:Hide() end)
    b:SetScript("OnDragStart",function(self)
        if not InCombatLockdown() then C_SpellBook.PickupSpellBookItem(self.slot,Enum.SpellBookSpellBank.Player) end
    end)
    b:SetScript("OnClick",function(self)
        if not IsModifiedClick("CHATLINK") then
            if self.openBook then self.openBook() end
            return
        end
        local bank=Enum.SpellBookSpellBank.Player
        local link=C_SpellBook.GetSpellBookItemTradeSkillLink(self.slot,bank) or C_SpellBook.GetSpellBookItemLink(self.slot,bank)
        if link then ChatFrameUtil.InsertLink(link) end
    end)
    private.BindClick(b,function(self,mouse)
        if self.openBook and mouse=="LeftButton" and not IsModifiedClick("CHATLINK") then
            return ClickProfession(self.card.page,self.card.skill)
        end
        if not self.openBook and mouse=="LeftButton" and not IsModifiedClick("CHATLINK") then return "spell",self.actionKey end
    end)
end

-- Forever uses two wide primary cards and three portrait secondary cards.
-- Their slots are stable even if the character has not trained a skill yet.
local slots={1,2,5,4,3}
local defaults={"Primary profession","Primary profession","Cooking","Fishing","First Aid"}
local secondary={"","","cooking","fishing","firstaid"}
-- Only record services explicitly reported for one of our professions.
-- Filtered-out entries say nothing about whether the character learned them.
local function TrainerData()
    local guid=UnitGUID and UnitGUID("player")
    if (issecretvalue and issecretvalue(guid)) or not guid or not BazUIWindowDB then return end
    local db=BazUIWindowDB
    db.training=db.training or {}
    db.training[guid]=db.training[guid] or {}
    return db.training[guid]
end

local trainer=CreateFrame("Frame")
for _,event in ipairs({"TRAINER_SHOW","TRAINER_UPDATE","TRAINER_SERVICE_INFO_NAME_UPDATE",
    "TRAINER_CLOSED","NEW_RECIPE_LEARNED"}) do trainer:RegisterEvent(event) end
trainer:SetScript("OnEvent",function(self,event,id)
    if event=="TRAINER_CLOSED" then self.open=false; return end
    if event=="TRAINER_SHOW" then self.open=true end
    if event=="NEW_RECIPE_LEARNED" then
        local info=api.GetRecipeInfo(id)
        local data=TrainerData()
        local skill=info and api.GetProfessionInfoByRecipeID(id)
        local line=skill and (skill.parentProfessionID and skill.parentProfessionID>0 and skill.parentProfessionID or skill.professionID)
        local offers=data and line and data[line]
        if offers then
            for key,row in pairs(offers) do
                if row.name==info.name then offers[key]=nil end
            end
        end
        return
    end
    if not self.open or not GetNumTrainerServices then return end
    local data=TrainerData()
    if not data then return end
    local lines={}
    for _,s in ipairs(Skills(GetProfessions())) do lines[s.title]=s.line end
    for i=1,GetNumTrainerServices() or 0 do
        local name,state,icon,level,sub=GetTrainerServiceInfo(i)
        local skill,rank=GetTrainerServiceSkillReq(i)
        local line=lines[skill] or lines[name]
        if line and name and name~=UNKNOWN and name~="" then
            local key=name.."\t"..(sub or "")
            data[line]=data[line] or {}
            if state=="used" then
                data[line][key]=nil
            elseif state=="available" or state=="unavailable" then
                local missing={}
                for j=1,GetTrainerServiceNumAbilityReq(i) or 0 do
                    local ability,met=GetTrainerServiceAbilityReq(i,j)
                    if ability and not met then missing[#missing+1]=ability end
                end
                data[line][key]={name=name,sub=sub,icon=icon,rank=rank or 0,level=level or 0,
                    cost=GetTrainerServiceCost(i),missing=table.concat(missing,", "),available=state=="available"}
            end
        end
    end
    local page=host.Window and host.Window.pages and host.Window.pages.professions
    if page and page.overview and page:IsVisible() then page:Refresh() end
end)

-- Rank milestones from Forever's trainer tiers and secondary book/quest data.
local function TrainingOptions(skill)
    local list={}
    local data=TrainerData()
    for _,entry in pairs(data and data[skill.line] or {}) do
        local isRank=entry.name==skill.title
        if not isRank or entry.rank>skill.cap-75 then
            list[#list+1]=entry
        end
    end
    if #list==0 then
        local secondarySkill=not skill.primary
        local tier,rank,source,level
        if skill.cap==75 then tier,rank,source="Journeyman",50,"Trainer"
        elseif skill.cap==150 then tier,rank,source="Expert",125,secondarySkill and "Skill book" or "Trainer"
        elseif skill.cap==225 then
            tier,rank,source="Artisan",secondarySkill and 225 or 200,secondarySkill and "Quest" or "Trainer"
            if secondarySkill then level=35 end
        end
        if tier then
            list[#list+1]={name=skill.title,sub=tier,icon=skill.icon,rank=rank,source=source,level=level or 0}
        end
    end
    table.sort(list,function(a,b)
        if (a.available==true)~=(b.available==true) then return a.available==true end
        if a.rank~=b.rank then return a.rank<b.rank end
        if a.name~=b.name then return a.name<b.name end
        return (a.sub or "")<(b.sub or "")
    end)
    return list
end

local function TrainingPreview(card,width,limit,barHeight)
    local top=44+barHeight+15
    local heading=Label(card,"GameFontNormal","TOPLEFT",21,-top,width-42)
    heading:SetText("Next Training")
    card.training={}
    for i=1,limit do
        local row=CreateFrame("Button",nil,card)
        card.training[i]=row
        row:SetSize(width-42,30)
        row:SetPoint("TOPLEFT",21,-top-21-(i-1)*36)
        row.icon=Icon(row,26,0)
        row.title=Label(row,"GameFontHighlight","LEFT",35,0,width-255)
        row.skill=Label(row,"GameFontNormalSmall","RIGHT",-111,0,64,"RIGHT")
        row.cost=Label(row,"GameFontHighlightSmall","RIGHT",0,0,106,"RIGHT")
        row:SetScript("OnClick",function() Choose(card.page,card.skill.id) end)
        row:SetScript("OnEnter",function(self)
            local e=self.entry
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(self.title:GetText())
            GameTooltip:AddLine(e.source or "Last seen at a trainer",1,.82,.2)
            if e.rank>0 then GameTooltip:AddLine(card.skill.title.." "..e.rank,1,1,1) end
            if e.level>1 then GameTooltip:AddLine("Requires level "..e.level,1,1,1) end
            if e.missing and e.missing~="" then GameTooltip:AddLine("Requires "..e.missing,1,.45,.3,true) end
            if e.cost then GameTooltip:AddLine(self.cost:GetText(),1,1,1) end
            GameTooltip:Show()
        end)
        row:SetScript("OnLeave",Leave)
    end
    function card:UpdateTraining(skill)
        local options=skill and TrainingOptions(skill) or {}
        heading:SetShown(#options>0)
        for i,row in ipairs(self.training) do
            local e=options[i]
            row.entry=e
            row:SetShown(e~=nil)
            if e then
                row.icon:SetTexture(e.icon or skill.icon)
                row.title:SetText(e.sub and e.sub~="" and (e.sub.." "..e.name) or e.name)
                row.skill:SetText(e.rank>0 and "Skill "..e.rank or "")
                if skill.rank<e.rank or (UnitLevel("player") or 0)<e.level or (e.missing and e.missing~="") then
                    row.skill:SetTextColor(1,.39,.28)
                elseif e.available==false then row.skill:SetTextColor(1,.82,.2)
                else row.skill:SetTextColor(.49,.92,.38) end
                row.cost:SetText(e.cost and (e.cost==0 and "Free" or GetMoneyString(e.cost)) or e.source or "")
            end
        end
    end
end

-- The native art includes its own bevel and shadow. Use the blank card for
-- all nine frame pieces so no part of a profession motif gets stretched.
local rim=16
local function CardFrame(card)
    local tile=C_Texture.GetAtlasInfo("Profession-overview-Card")
    local source=tile and (tile.file or tile.filename)
    if not source or not tile.leftTexCoord or not tile.width or not tile.height then
        local bg=card:CreateTexture(nil,"BACKGROUND")
        bg:SetAllPoints(card)
        bg:SetColorTexture(.12,.09,.07,1)
        return
    end
    local w,h=card:GetWidth(),card:GetHeight()
    local x,y={0,rim,w-rim,w},{0,rim,h-rim,h}
    local l,r,t,b=tile.leftTexCoord,tile.rightTexCoord,tile.topTexCoord,tile.bottomTexCoord
    local dx,dy=rim*(r-l)/tile.width,rim*(b-t)/tile.height
    local u,v={l,l+dx,r-dx,r},{t,t+dy,b-dy,b}
    card.trim={}
    for row=1,3 do
        for col=1,3 do
            local part=card:CreateTexture(nil,"BACKGROUND")
            part:SetPoint("TOPLEFT",x[col],-y[row])
            part:SetSize(x[col+1]-x[col],y[row+1]-y[row])
            part:SetTexture(source)
            part:SetTexCoord(u[col],u[col+1],v[row],v[row+1])
            card.trim[#card.trim+1]=part
        end
    end
end

local function CardArt(card,atlas)
    if card.atlas==atlas then return end
    card.atlas=atlas
    card.illustration:Hide()
    card.fade:Hide()
    if atlas=="Profession-overview-Card" then return end
    local tile=C_Texture.GetAtlasInfo(atlas)
    local source=tile and (tile.file or tile.filename)
    if not source or not tile.width or not tile.height or not tile.leftTexCoord then return end
    local h=card:GetHeight()-2*rim
    local scale=h/(tile.height-2*rim)
    local w=math.min(card:GetWidth()-2*rim,(tile.width-2*rim)*scale)
    local dx=(tile.rightTexCoord-tile.leftTexCoord)/tile.width
    local dy=(tile.bottomTexCoord-tile.topTexCoord)/tile.height
    local right=tile.rightTexCoord-rim*dx
    local top,bottom=tile.topTexCoord+rim*dy,tile.bottomTexCoord-rim*dy
    -- Fade the left edge of narrow illustrations into the plain leather.
    local fade=w<card:GetWidth()-2*rim and math.min(36,w/3) or 0
    local split=right-(w-fade)*dx/scale
    card.illustration:SetTexture(source)
    card.illustration:SetSize(w-fade,h)
    card.illustration:SetTexCoord(split,right,top,bottom)
    card.illustration:Show()
    if fade>0 then
        card.fade:SetTexture(source)
        card.fade:SetSize(fade,h)
        card.fade:SetTexCoord(right-w*dx/scale,split,top,bottom)
        card.fade:SetGradient("HORIZONTAL",CreateColor(1,1,1,0),CreateColor(1,1,1,1))
        card.fade:Show()
    end
end

local function BuildOverview(page)
    local overview=CreateFrame("Frame",nil,page)
    overview:SetAllPoints(page)
    page.cards={}
    for index,position in ipairs(slots) do
        local wide=index<=2
        local width=wide and 588 or 388
        local card=CreateFrame("Button",nil,overview)
        page.cards[index]=card
        card.page=page
        card:SetSize(width,wide and 364 or 242)
        if wide then
            card:SetPoint("TOP",(index-1.5)*600,-10)
        else
            card:SetPoint("TOP",(index-4)*400,-386)
        end
        CardFrame(card)
        card.illustration=card:CreateTexture(nil,"BACKGROUND",nil,1)
        card.illustration:SetPoint("BOTTOMRIGHT",-rim,rim)
        card.fade=card:CreateTexture(nil,"BACKGROUND",nil,1)
        card.fade:SetPoint("RIGHT",card.illustration,"LEFT")
        card.title=Label(card,"GameFontNormalLarge","TOPLEFT",20,-17,width-166)
        card.rank=Label(card,"GameFontHighlight","TOPRIGHT",-21,-19,127,"RIGHT")
        local barHeight=wide and 26 or 12
        card.progress=private.BazSkin.CreateProgressBar(card,width-40,{thin=not wide,height=barHeight})
        card.progress:SetPoint("TOPLEFT",20,-44)
        card.empty=Label(card,"GameFontHighlight","TOPLEFT",20,-68,width-40)
        card.empty:SetText(wide and "Visit a profession trainer to learn a primary skill." or "Not learned")
        card.empty:SetTextColor(.76,.69,.57)
        TrainingPreview(card,width,wide and 3 or 1,barHeight)
        card.abilities={}
        for j=1,(wide and 2 or 4) do
            local b=CreateFrame("Button",nil,card)
            card.abilities[j]=b
            b.card=card
            b:SetSize(wide and 267 or 170,wide and 46 or 40)
            b:SetPoint("BOTTOMLEFT",20+((j-1)%2)*(wide and 280 or 178),18+math.floor((j-1)/2)*44)
            b.icon=Icon(b,wide and 42 or 34,1)
            b.name=Label(b,"GameFontHighlight","LEFT",wide and 54 or 42,9,wide and 208 or 126)
            b.rank=Label(b,"GameFontNormalSmall","LEFT",wide and 54 or 42,-9,wide and 208 or 126)
            BindAbility(b)
        end
        local function OpenBook()
            if card.skill then Choose(page,card.skill.id) end
        end
        card:SetScript("OnClick",OpenBook)
        card:SetScript("OnEnter",function(self)
            if not self.skill then return end
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(self.skill.title)
            GameTooltip:AddLine("View profession",1,.82,.2)
            GameTooltip:Show()
        end)
        card:SetScript("OnLeave",Leave)
        card:SetScript("OnHide",Leave)
        private.BindClick(card,function(self,mouse)
            if mouse=="LeftButton" then return ClickProfession(page,self.skill) end
        end)
        function card:Update(skill)
            self.skill=skill
            self.actionKey=skill and skill.canOpen and skill.spellID
            self:EnableMouse(skill~=nil)
            local atlas=wide and (skill and "Profession-overview-Card-"..skill.title or "Profession-overview-Card")
                or ("Profession-overview-card-generic-"..secondary[index])
            if not C_Texture.GetAtlasInfo(atlas) then atlas="Profession-overview-Card" end
            CardArt(self,atlas)
            self.title:SetText(skill and skill.title or defaults[index])
            self.empty:SetShown(not skill)
            self:UpdateTraining(skill)
            self.progress:SetShown(skill~=nil and skill.cap>0)
            self.rank:SetText(skill and skill.rank..(skill.bonus>0 and " |cff89ec70+"..skill.bonus.."|r" or "").." / "..skill.cap or "")
            if skill and skill.cap>0 then self.progress:SetProgress(math.min(1,skill.rank/skill.cap),nil,0,{r=.35,g=.7,b=.92}) end
            for j,b in ipairs(self.abilities) do
                b.slot=skill and skill.offset and j<=skill.spells and skill.offset+j
                local entry=b.slot and C_SpellBook.GetSpellBookItemInfo(b.slot,Enum.SpellBookSpellBank.Player)
                b.actionKey=entry and not entry.isPassive and entry.spellID
                b.openBook=b.actionKey and api.CanTradeSkillShowCraftingUI(b.actionKey) and OpenBook or nil
                b:SetShown(not not entry)
                if entry then
                    b.icon:SetTexture(entry.iconID or skill.icon)
                    b.name:SetText(entry.name or skill.title)
                    b.rank:SetText(entry.subName or "")
                end
            end
        end
    end
    return overview
end

-- Gathering skills have abilities instead of a recipe list.
local function AbilityPanel(page)
    local panel=private.Panels.Panel(page,page)
    local title=Label(panel,"GameFontNormalLarge","TOP",0,-17,620,"CENTER")
    local art=panel:CreateTexture(nil,"BACKGROUND",nil,1)
    art:SetPoint("TOPLEFT",2,-54)
    art:SetPoint("BOTTOMRIGHT",-2,2)
    art:SetVertexColor(.75,.75,.75)
    local rank=Label(panel,"GameFontHighlightLarge","TOP",0,-92,680,"CENTER")
    local bar=private.BazSkin.CreateProgressBar(panel,560,{thin=true})
    bar:SetPoint("TOP",0,-132)
    private.Panels.Button(panel,"All professions",160,"BOTTOMRIGHT",-22,18,function() Choose(page,"overview") end)
    local unlearn=private.Panels.Button(panel,"Unlearn…",112,"BOTTOMLEFT",22,18,function() ConfirmUnlearn(page) end)
    panel.abilities={}
    for i=1,4 do
        local b=CreateFrame("Button",nil,panel)
        panel.abilities[i]=b
        b:SetSize(534,142)
        b.bg=b:CreateTexture(nil,"BACKGROUND")
        b.bg:SetAllPoints()
        b.bg:SetColorTexture(.05,.025,.01,.64)
        b.icon=Icon(b,58,20)
        b.name=Label(b,"GameFontNormalLarge","TOPLEFT",98,-24,416)
        b.desc=Label(b,"GameFontHighlight","TOPLEFT",98,-53,410)
        b.desc:SetWordWrap(true)
        b.desc:SetHeight(76)
        b.desc:SetJustifyV("TOP")
        b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        BindAbility(b)
    end
    function panel:Update(skill)
        UpdateArtwork(art,skill)
        title:SetText(skill.title)
        rank:SetText(skill.rank..(skill.bonus>0 and " |cff89ec70+"..skill.bonus.."|r" or "").." / "..skill.cap)
        bar:SetProgress(math.min(1,skill.rank/math.max(1,skill.cap)),nil,0,{r=.35,g=.7,b=.92})
        unlearn:SetShown(skill.primary)
        unlearn:SetEnabled(not InCombatLockdown())
        for i,b in ipairs(self.abilities) do
            b.slot=skill.offset and i<=skill.spells and skill.offset+i
            local entry=b.slot and C_SpellBook.GetSpellBookItemInfo(b.slot,Enum.SpellBookSpellBank.Player)
            b:SetShown(not not entry)
            b.actionKey=entry and not entry.isPassive and entry.spellID
            if entry then
                b:ClearAllPoints()
                local single=skill.spells==1 or (i==3 and skill.spells==3)
                b:SetPoint("TOP",single and 0 or (i%2==1 and -276 or 276),-200-math.floor((i-1)/2)*158)
                b.icon:SetTexture(entry.iconID or skill.icon)
                b.name:SetText(entry.name or skill.title)
                b.desc:SetText(entry.spellID and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(entry.spellID)
                    or entry.subName or "")
            end
        end
    end
    return panel
end

function host.BuildProfessionsPage(page)
    local left,right,divider = private.Panels.Split(page,448)
    page.view="learned"
    local home=BuildOverview(page)
    page.abilityPanel=AbilityPanel(page)
    page.overview=true
    local art=right:CreateTexture(nil,"BACKGROUND",nil,1)
    art:SetPoint("TOPLEFT",2,-54)
    art:SetPoint("BOTTOMRIGHT",-2,2)
    art:SetVertexColor(.78,.78,.78)
    page.professionArt=art
    page.rows,page.materials,page.pending,page.recipes = {},{},{},{}
    local title = Label(left,"GameFontNormalLarge","TOPLEFT",20,-10,270)
    local rank = Label(left,"GameFontHighlight","TOPRIGHT",-20,-12,135,"RIGHT")
    page.rankBar=private.BazSkin.CreateProgressBar(left,408,{thin=true})
    page.rankBar:SetPoint("TOPLEFT",left,"TOPLEFT",20,-31)
    page.rankBar:EnableMouse(true)
    page.rankBar:SetHitRectInsets(0,0,-4,-4)
    page.rankBar:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        GameTooltip:SetText(self.tooltipText)
        GameTooltip:Show()
    end)
    page.rankBar:SetScript("OnLeave",Leave)
    page.rankBar:SetScript("OnHide",Leave)
    local search = private.Panels.Search(left,163,"TOPLEFT",20,-67)
    page.search=search
    page.filters=private.Panels.Button(left,"Filters",98,"TOPLEFT",192,-67,function(b) Filters(page,b) end)
    local ready = CreateFrame("CheckButton",nil,left,"UICheckButtonTemplate")
    page.ready=ready
    ready:SetPoint("TOPLEFT",302,-66)
    ready:SetSize(26,26)
    Label(ready,"GameFontHighlight","LEFT",29,0,94):SetText("Craftable")
    page.listScroll,page.listBody = Scroll(left,LIST_WIDTH,107,48)
    page.total=Label(left,"GameFontHighlightSmall","BOTTOM",0,19,390,"CENTER")
    page.detailTitle=Label(right,"GameFontNormalLarge","TOP",0,-17,470,"CENTER")
    page.spellButtons={}
    for i=1,2 do
        local b=CreateFrame("Button",nil,right)
        page.spellButtons[i]=b
        b:SetPoint("TOPLEFT",14+(i-1)*44,-8)
        b:SetSize(38,38)
        b.icon=private.BazShared.ActionIcon(b,38)
        BindAbility(b)
    end
    page.message=Label(right,"GameFontHighlight","CENTER",0,0,490,"CENTER")
    page.message:SetWordWrap(true)
    page.favorite=private.Panels.Button(right,"Favorite",109,"TOPRIGHT",-16,-15,function()
        if InCombatLockdown() or not page.current then return end
        api.SetRecipeFavorite(page.selected,not page.current.favorite)
        page:Refresh()
    end)
    page.detailScroll,page.detailBody=Scroll(right,DETAIL_WIDTH,76,100)
    local body=page.detailBody
    local summary=CreateFrame("Button",nil,body)
    page.summary=summary
    summary:SetPoint("TOPLEFT",6,0)
    summary:SetSize(62,62)
    page.result=Icon(summary,54,4)
    summary:SetScript("OnEnter",function(self)
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        if self.item and self.item>0 then GameTooltip:SetItemByID(self.item)
        else GameTooltip:SetSpellByID(self.recipe.id) end
        GameTooltip:Show()
    end)
    summary:SetScript("OnLeave",Leave)
    summary:SetScript("OnClick",function(self)
        if not self.recipe or not IsModifiedClick("CHATLINK") then return end
        local link
        if self.item and self.item>0 then link=select(2,C_Item.GetItemInfo(self.item)) end
        link=link or api.GetRecipeLink(self.recipe.id)
        if link then ChatFrameUtil.InsertLink(link) end
    end)
    summary:SetScript("OnHide",Leave)
    page.meta=Label(body,"GameFontNormal","TOPLEFT",85,-6,580)
    page.yield=Label(body,"GameFontNormal","TOPLEFT",85,-30,595)
    page.description=Label(body,"GameFontHighlight","TOPLEFT",85,-56,595)
    page.description:SetWordWrap(true)
    page.requirements=Label(body,"GameFontNormal","TOPLEFT",0,0,675)
    page.requirements:ClearAllPoints()
    page.requirements:SetPoint("TOPLEFT",page.description,"BOTTOMLEFT",0,-10)
    page.requirements:SetWidth(595)
    page.requirements:SetWordWrap(true)
    local stripe=body:CreateTexture(nil,"BORDER")
    page.matLabel=Label(body,"GameFontNormalLarge","TOPLEFT",12,0,440)
    stripe:SetPoint("TOPLEFT",page.matLabel,"TOPLEFT",-12,8)
    stripe:SetSize(DETAIL_WIDTH,34)
    stripe:SetColorTexture(.11,.065,.028,.84)
    page.matCount=Label(body,"GameFontHighlightSmall","TOPRIGHT",-12,0,210,"RIGHT")
    page.matCount:SetText("In bags / Required")
    page.materialArea=CreateFrame("Frame",nil,body)
    page.materialArea:SetWidth(DETAIL_WIDTH)
    page.track=private.Panels.Button(right,"Track",102,"BOTTOMLEFT",21,59,function()
        if not page.selected or InCombatLockdown() then return end
        api.SetRecipeTracked(page.selected,not api.IsRecipeTracked(page.selected,false),false)
        page:Refresh()
    end)
    page.unlearn=private.Panels.Button(right,"Unlearn…",102,"BOTTOMLEFT",21,17,function() ConfirmUnlearn(page) end)
    local batch=CreateFrame("Frame",nil,right)
    page.batch=batch
    batch:SetPoint("BOTTOMLEFT",right,"BOTTOMLEFT",150,0)
    batch:SetPoint("BOTTOMRIGHT",right,"BOTTOMRIGHT",-200,0)
    batch:SetHeight(93)
    page.status=Label(batch,"GameFontHighlightSmall","TOP",0,-17,394,"CENTER")
    local quantity=CreateFrame("EditBox",nil,batch,"InputBoxTemplate")
    page.quantity=quantity
    quantity:SetSize(48,24)
    quantity:SetAutoFocus(false)
    quantity:SetMaxLetters(4)
    if quantity.SetNumeric then quantity:SetNumeric(true) end
    quantity:SetJustifyH("CENTER")
    quantity:SetPoint("BOTTOMLEFT",48,17)
    quantity:SetText("1")
    quantity:SetScript("OnEscapePressed",function(self) self:SetText("1"); self:ClearFocus() end)
    quantity:SetScript("OnEnterPressed",function(self) self:ClearFocus() end)
    quantity:SetScript("OnTextChanged",function()
        if not page.settingQuantity then UpdateBatch(page) end
    end)
    local function Step(delta)
        local n=math.max(1,math.min(9999,(tonumber(quantity:GetText()) or 0)+delta))
        quantity:SetText(tostring(n))
        quantity:ClearFocus()
    end
    local Button=private.Panels.Button
    page.minus=Button(batch,"-",32,"BOTTOMLEFT",4,17,function() Step(-1) end)
    page.plus=Button(batch,"+",32,"BOTTOMLEFT",108,17,function() Step(1) end)
    page.craft=Button(batch,"Craft",110,"BOTTOMLEFT",154,17,function() Craft(page,false) end)
    page.all=Button(batch,"Craft all",116,"BOTTOMLEFT",275,17,function() Craft(page,true) end)
    local action=Button(right,nil,158,"BOTTOMRIGHT",-22,17)
    page.action=action
    private.BindClick(action,function(b,mouse)
        if mouse=="LeftButton" and b.actionKey then
            return RequestList(page,page.skill,nil,true)
        end
    end)
    action:SetScript("OnClick",function()
        if InCombatLockdown() or not page.skill or page.loading then return end
        if not page.selected or page.current.cached then
            RequestList(page,nil,nil,true)
        else
            ReleaseBook(page,false)
            api.OpenRecipe(page.selected)
            host.Window:Hide()
        end
    end)
    ready:SetScript("OnClick",function(self)
        page.onlyReady=self:GetChecked()
        Render(page,true)
    end)
    search:HookScript("OnTextChanged",function() Render(page,true) end)
    function page:Refresh(reset)
        -- A trade skill event may run before the secure click has finished.
        if self.loading and self.loading.selecting then return end
        local skills = Skills(GetProfessions())
        local changed = not self.skills or #skills~=#self.skills
        local skill = skills[1]
        for i,s in ipairs(skills) do
            local old=self.skills and self.skills[i]
            if not old or old.line~=s.line or old.icon~=s.icon or old.title~=s.title then changed=true end
            if s.line==self.line then skill=s end
        end
        local previous=self.skill
        self.skills,self.skill=skills,skill
        if changed then
            local tabs={{id="overview",title="Profession overview",icon=TOOL}}
            for _,s in ipairs(skills) do tabs[#tabs+1]=s end
            self:SetSideTabs(tabs,Choose)
            for _,s in ipairs(skills) do
                local button=host.Window.sideStrip.buttons[self.sideTabIDs[s.id]]
                button.actionKey=s.canOpen and s.spellID
                button.professionID=s.id
                if not button.bazProfessionClick then
                    button.bazProfessionClick=true
                    -- Side tabs are frames and normally select on mouse-up.
                    private.BindClick(button,function(b,mouse)
                        if mouse=="LeftButton" then return ClickProfession(page,page.skills[tonumber(b.professionID)]) end
                    end,function(b,mouse)
                        if mouse=="LeftButton" then Choose(page,b.professionID) end
                    end)
                end
            end
            if host.Window.activeTab=="professions" then host.Window:UpdateSideTabs(self) end
        end
        if not skill then self.overview=true end
        if self.book and (self.overview or self.book.line~=skill.line) then ReleaseBook(self,true) end
        self.abilityPanel:Hide()
        home:SetShown(self.overview)
        left:SetShown(not self.overview)
        right:SetShown(not self.overview)
        divider:SetShown(not self.overview)
        if self.overview then
            local byPosition={}
            for _,s in ipairs(skills) do byPosition[s.position]=s end
            for i,card in ipairs(self.cards) do card:Update(byPosition[slots[i]]) end
            self:SetSideTabSelected("overview")
            self.selected,self.current=nil,nil
            art:Hide()
            ObserveOpenSkill()
            return
        end
        if not previous or self.line~=skill.line then self.selected=nil; self.category=nil; reset=true end
        if not previous or previous.line~=skill.line or not art:IsShown() then
            UpdateArtwork(art,skill)
        end
        self.line=skill and skill.line
        self:SetSideTabSelected(skill and skill.id or "")
        title:SetText(skill and skill.title or "Professions")
        for i,b in ipairs(self.spellButtons) do
            b.slot=skill and skill.offset and i<=skill.spells and skill.offset+i
            local e=b.slot and C_SpellBook.GetSpellBookItemInfo(b.slot,Enum.SpellBookSpellBank.Player)
            b.actionKey=e and not e.isPassive and e.spellID
            b:SetShown(not not e)
            if e then b.icon:SetTexture(e.iconID or skill.icon) end
        end
        local bonus=skill and skill.bonus>0 and " |cff89ec70+"..skill.bonus.."|r" or ""
        rank:SetText(skill and skill.rank..bonus.." / "..skill.cap or "")
        local fraction=skill and skill.cap>0 and math.min(1,skill.rank/skill.cap) or 0
        self.rankBar:SetShown(skill~=nil and skill.cap>0)
        self.rankBar:SetProgress(fraction,nil,0,{r=.35,g=.7,b=.92})
        self.rankBar.tooltipText=skill and ("%s   %d / %d   (%d%%)"):format(skill.title,skill.rank,skill.cap,math.floor(fraction*100+.5))
        if skill and GameTooltip:IsOwned(self.rankBar) then GameTooltip:SetText(self.rankBar.tooltipText) end
        local source,loaded=ObserveOpenSkill()
        if self.book and (not self.book.frame:IsShown() or source~=self.book.line or ExternalSource()) then
            ReleaseBook(self,false)
        end
        self.recipes=Recipes(skill,self.view)
        if self.loading and (self.loading.line~=skill.line or ExternalSource()) then FinishRequest(self) end
        local live=false
        for _,r in ipairs(self.recipes) do if not r.cached then live=true; break end end
        if self.loading and source==skill.line and loaded and live
            and (not self.loading.frame or self.loading.frame:IsShown()) then
            ParkBook(self,self.loading)
            FinishRequest(self)
        end
        if not skill.canOpen and #self.recipes==0 and skill.spells>0
            and (self.view=="all" or #Recipes(skill,"all")==0) then
            left:Hide()
            right:Hide()
            divider:Hide()
            self.selected,self.current=nil,nil
            self.abilityPanel:Show()
            self.abilityPanel:Update(skill)
            return
        end
        Render(self,reset)
    end
    page:SetScript("OnShow",function(self) self:Refresh() end)
    page:SetScript("OnHide",function(self)
        -- A fresh profession click is needed to start a new crafting session.
        if self.book or self.loading then self.overview=true end
        FinishRequest(self)
        ReleaseBook(self,true)
        search:ClearFocus()
        quantity:ClearFocus()
    end)
    local elapsed=0
    page:SetScript("OnUpdate",function(self,dt)
        if self.waiting and self.current then
            elapsed=elapsed+dt
            if elapsed>=1 then elapsed=0; UpdateBatch(self) end
        end
    end)
    for _,event in ipairs({"SKILL_LINES_CHANGED","NEW_RECIPE_LEARNED","TRADE_SKILL_FAVORITES_CHANGED","TRACKED_RECIPE_UPDATE","TRADE_SKILL_LIST_UPDATE",
        "TRADE_SKILL_SHOW","TRADE_SKILL_CLOSE","TRADE_SKILL_DATA_SOURCE_CHANGED","BAG_UPDATE_DELAYED","ITEM_DATA_LOAD_RESULT",
        "PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do page:RegisterEvent(event) end
    page:SetScript("OnEvent",function(self,event,id,ok)
        if event=="PLAYER_REGEN_ENABLED" and self.book and self.book.pending then ReleaseBook(self,self.book.close) end
        if event=="PLAYER_REGEN_DISABLED" then FinishRequest(self) end
        if not self:IsVisible() then return end
        if event=="ITEM_DATA_LOAD_RESULT" and (not ok or not self.pending[id]) then return end
        if self.queued then return end
        self.queued=true
        C_Timer.After(0,function()
            self.queued=nil
            if self:IsVisible() then self:Refresh() end
        end)
    end)
end
