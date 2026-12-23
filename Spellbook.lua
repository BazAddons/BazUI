-- SPDX-License-Identifier: MIT
local _, private = ...
local host = BazUI
local ROWS, PER_PAGE = 7, 28
local GRID_TOP, ROW_STEP = 74, 69
local BOOK = "Interface\\Icons\\INV_Misc_Book_09"

local function ReadBook()
    local lines, spells = {}, {}
    local api = C_SpellBook
    if not api then return lines, spells end
    local function AddLine(name, icon, bank, offset, count)
        local id = tostring(#lines + 1)
        lines[#lines+1] = {id=id, title=name, icon=icon or BOOK, bank=bank}
        for slot = offset+1, offset+count do
            local item = api.GetSpellBookItemInfo(slot, bank)
            if item and item.name then
                local flyout=item.itemType==Enum.SpellBookItemType.Flyout
                local rank = item.subName or ""
                spells[#spells+1] = {
                    line=id, school=name, slot=slot, bank=bank, name=item.name,
                    icon=item.iconID, passive=item.isPassive and not flyout, rank=rank,
                    spell=item.spellID,flyout=flyout and item.actionID,
                    future=item.itemType == Enum.SpellBookItemType.FutureSpell,
                    low=api.IsSpellBookItemLowRank(slot,bank),
                    match=string.lower(item.name.." "..rank.." "..name),
                }
            end
        end
    end
    for index=1,api.GetNumSpellBookSkillLines() or 0 do
        local line = api.GetSpellBookSkillLineInfo(index)
        if line and not line.shouldHide then
            local icon = line.iconID
            if index == Enum.SpellBookSkillLineIndex.General then
                local class = api.GetClassSkillLineInfo()
                icon = class and class.iconID or icon
            end
            AddLine(line.name, icon, Enum.SpellBookSpellBank.Player, line.itemIndexOffset or 0, line.numSpellBookItems or 0)
        end
    end
    local pets = api.HasPetSpells() or 0
    if pets > 0 and PetHasSpellbook() then
        AddLine(PET or "Pet", GetPetIcon(), Enum.SpellBookSpellBank.Pet, 0, pets)
    end
    return lines, spells
end

local function Label(parent, font, width, alignment)
    local text = host.Theme.FontString(parent,"OVERLAY",font)
    text:SetWidth(width)
    text:SetJustifyH(alignment or "CENTER")
    text:SetWordWrap(false)
    return text
end

local function Expand(results,e)
    local _,_,count=GetFlyoutInfo(e.flyout)
    for i=1,count or 0 do
        local base,override,known=GetFlyoutSlotInfo(e.flyout,i)
        local id=override or base
        local info=known and id and C_Spell.GetSpellInfo(id)
        if info then
            results[#results+1]={child=true,spell=id,school=e.name,rank="",name=info.name,
                icon=info.iconID,passive=C_Spell.IsSpellPassive(id)}
        end
    end
end

local function Leave(button)
    button.backplate:Hide()
    button.iconHover:Hide()
    if GameTooltip and GameTooltip:IsOwned(button) then GameTooltip:Hide() end
end

local function Entry(parent,index)
    local button = CreateFrame("Button",nil,parent)
    local column, row = math.floor(index/ROWS), index%ROWS
    button:SetSize(262,61)
    button:SetPoint("TOPLEFT",parent,"TOP",column < 2 and -553+column*265 or 31+(column-2)*265,-GRID_TOP-row*ROW_STEP)
    local icon = private.BazShared.ActionIcon(button,44)
    icon:ClearAllPoints()
    icon:SetPoint("LEFT",6,0)
    -- Keep the native spellbook circle independent of the action bar mask.
    local passive = button:CreateTexture(nil,"ARTWORK")
    passive:SetAllPoints(icon)
    local mask = button:CreateMaskTexture()
    mask:SetAtlas("talents-node-circle-mask",false,nil,nil,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    passive:AddMaskTexture(mask)
    local ring = button:CreateTexture(nil,"OVERLAY")
    ring:SetAllPoints(icon)
    ring:SetAtlas("talents-node-circle-gray")
    button.square,button.circle,button.ring = icon,passive,ring
    button.backplate=button:CreateTexture(nil,"BACKGROUND",nil,-1)
    button.backplate:SetAtlas("spellbook-item-backplate")
    button.backplate:SetAllPoints(button)
    button.backplate:Hide()
    button.iconHover=button:CreateTexture(nil,"OVERLAY",nil,2)
    button.iconHover:SetAllPoints(icon)
    button.iconHover:SetBlendMode("ADD")
    button.iconHover:SetAlpha(.35)
    button.iconHover:Hide()
    local cd=CreateFrame("Cooldown",nil,button,"CooldownFrameTemplate")
    cd:SetAllPoints(icon)
    cd:EnableMouse(false)
    button.cooldown=cd
    function button:UpdateCooldown()
        cd:Clear()
        local e=self.entry
        if not e or e.future or e.passive or e.flyout then return end
        if cd.SetCooldownFromDurationObject and C_SpellBook.GetSpellBookItemCooldownDuration then
            local duration
            if e.child then duration=C_Spell.GetSpellCooldownDuration(e.spell)
            else duration=C_SpellBook.GetSpellBookItemCooldownDuration(e.slot,e.bank) end
            if duration then cd:SetCooldownFromDurationObject(duration) end
        elseif not e.child and C_SpellBook.GetSpellBookItemCooldown then
            local v=C_SpellBook.GetSpellBookItemCooldown(e.slot,e.bank)
            if v then cd:SetCooldown(v.startTime,v.duration,v.modRate) end
        end
    end
    local title = Label(button,"GameFontNormal",196,"LEFT")
    title:SetPoint("LEFT",61,9)
    title:SetShadowOffset(0,0)
    local subtitle = Label(button,"GameFontHighlightSmall",196,"LEFT")
    subtitle:SetPoint("LEFT",61,-9)
    subtitle:SetTextColor(.34,.18,.08)
    subtitle:SetShadowOffset(0,0)
    button:RegisterForDrag("LeftButton")
    button:SetScript("OnEnter",function(self)
        local e = self.entry
        if not e then return end
        self.backplate:Show()
        self.iconHover:SetAtlas(e.passive and "spellbook-item-iconframe-passive-hover" or "spellbook-item-iconframe-hover")
        self.iconHover:Show()
        GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
        if e.child then GameTooltip:SetSpellByID(e.spell)
        else GameTooltip:SetSpellBookItem(e.slot,e.bank) end
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave",Leave)
    button:SetScript("OnHide",Leave)
    button:SetScript("OnDragStart",function(self)
        local e = self.entry
        if e and not e.passive and not e.future and not InCombatLockdown() then
            if e.child then C_Spell.PickupSpell(e.spell)
            else C_SpellBook.PickupSpellBookItem(e.slot,e.bank) end
        end
    end)
    button:RegisterForClicks("LeftButtonUp","RightButtonUp")
    button:SetScript("OnClick",function(self,mouse)
        local e = self.entry
        if e and IsModifiedClick("CHATLINK") then
            local link
            if e.child then link=C_Spell.GetSpellLink(e.spell)
            else link=C_SpellBook.GetSpellBookItemLink(e.slot,e.bank) end
            if link then ChatFrameUtil.InsertLink(link) end
        elseif e and e.flyout then
            if parent.expanded==e.flyout then parent.expanded=nil else parent.expanded=e.flyout end
            parent:Render()
        elseif e and mouse=="RightButton" and e.autoAllowed and not InCombatLockdown() then
            C_SpellBook.ToggleSpellBookItemAutoCast(e.slot,e.bank)
            self:Display(e)
        end
    end)
    private.BindClick(button,function(self,mouse)
        local e=self.entry
        if not e or e.future or e.passive or e.flyout or IsModifiedClick("CHATLINK") then return end
        if mouse=="RightButton" and e.bank==Enum.SpellBookSpellBank.Pet then return end
        if e.spell then return "spell",e.spell end
    end)
    function button:Display(e)
        if self.entry ~= e then Leave(self) end
        self.entry = e
        self.actionKey=e and not e.passive and not e.future and e.spell
        self:UpdateCooldown()
        self:SetShown(e ~= nil)
        if not e then return end
        icon:SetShown(not e.passive)
        icon.frame:SetShown(not e.passive)
        if icon.slot then icon.slot:SetShown(not e.passive) end
        passive:SetShown(not not e.passive)
        ring:SetShown(not not e.passive)
        local art = e.passive and passive or icon
        art:SetTexture(e.icon or BOOK)
        art:SetDesaturated(e.future)
        title:SetTextColor(e.future and .45 or .15,.10,.05)
        title:SetText(e.flyout and ((parent.expanded==e.flyout and "−  " or "+  ")..e.name) or e.name)
        local note = e.future and "Not learned" or e.passive and "Passive" or e.school
        if e.bank==Enum.SpellBookSpellBank.Pet and C_SpellBook.GetSpellBookItemAutoCast then
            local allowed,on=C_SpellBook.GetSpellBookItemAutoCast(e.slot,e.bank)
            e.autoAllowed=allowed
            if allowed then note=on and "Autocast on" or "Autocast off" end
        end
        local distinct = e.rank ~= "" and e.rank ~= note and e.rank:sub(-#note-1) ~= " "..note
        subtitle:SetText(distinct and e.rank.."  •  "..note or e.rank ~= "" and e.rank or note)
    end
    return button
end

local function SelectLine(page,id)
    page.line, page.number = id, 1
    page.search:SetText("")
    page.search:ClearFocus()
    page:Render()
end

function host.BuildSpellbookPage(page)
    private.Panels.Fit(page)
    page.line, page.number, page.cells = "1", 1, {}
    page.lines, page.spells = {}, {}
    for _,side in ipairs({"Left","Right"}) do
        local sheet = page:CreateTexture(nil,"BACKGROUND")
        sheet:SetAtlas("spellbook-Page-"..side.."-C60")
        -- The native page art includes a second, empty school-tab strip.
        -- Crop within the atlas tile so the bottom binding stays intact.
        local a,b,c,d,e,f,g,h=sheet:GetTexCoord()
        local crop=.08
        sheet:SetTexCoord(a+(c-a)*crop,b+(d-b)*crop,c,d,e+(g-e)*crop,f+(h-f)*crop,g,h)
        sheet:SetPoint("TOPLEFT",page,side=="Left" and "TOPLEFT" or "TOP",0,-54)
        sheet:SetPoint("BOTTOMRIGHT",page,side=="Left" and "BOTTOM" or "BOTTOMRIGHT")
    end
    private.Panels.Header(page)
    local title = Label(page,"GameFontNormalLarge",320,"LEFT")
    title:SetPoint("TOPLEFT",20,-17)
    local search = private.Panels.Search(page,275)
    page.search = search
    local function Filter(key,name,width,nextControl)
        local box = CreateFrame("CheckButton",nil,page,"UICheckButtonTemplate")
        box:SetSize(26,26)
        local labelSpace = width+2
        box:SetPoint("RIGHT",nextControl,"LEFT",-labelSpace-14,0)
        box:SetHitRectInsets(0,-labelSpace,0,0)
        local label = Label(box,"GameFontHighlight",width,"LEFT")
        label:SetPoint("LEFT",box,"RIGHT",2,0)
        label:SetText(name)
        box:SetScript("OnClick",function(self)
            page[key] = self:GetChecked()
            page.number = 1
            page:Render()
        end)
        return box
    end
    page.passives = Filter("hidePassive","Hide passives",88,search)
    page.ranks = Filter("allRanks","All ranks",60,page.passives)
    for i=1,PER_PAGE do page.cells[i] = Entry(page,i-1) end
    local empty = Label(page,"GameFontNormalLarge",440)
    empty:SetPoint("CENTER",-285,0)
    empty:SetTextColor(.25,.12,.06)
    empty:SetShadowOffset(0,0)
    -- Put the controls directly on the right leaf, clear of the binding.
    local counter = Label(page,"GameFontHighlight",106)
    counter:SetPoint("CENTER",page,"BOTTOMRIGHT",-161,54)
    counter:SetTextColor(.18,.09,.035)
    counter:SetShadowOffset(0,0)
    local function Arrow(delta,template)
        local b = CreateFrame("Button",nil,page,template)
        b:SetSize(32,32)
        b:SetPoint("CENTER",counter,"CENTER",delta*71,0)
        b:SetScript("OnClick",function() page:Turn(delta) end)
        return b
    end
    local prev = Arrow(-1,"PagingControlsPrevPageButtonTemplate")
    local nextPage = Arrow(1,"PagingControlsNextPageButtonTemplate")
    function page:Turn(delta)
        self.number = self.number+delta
        self:Render()
    end
    function page:Render()
        local query = string.lower(search:GetText() or ""):match("^%s*(.-)%s*$")
        local results = {}
        for _,e in ipairs(self.spells) do
            if ((query=="" and e.line==self.line) or (query~="" and e.match:find(query,1,true)))
                and (self.allRanks or not e.low) and not (self.hidePassive and e.passive) then
                results[#results+1] = e
                if e.flyout and self.expanded==e.flyout then Expand(results,e) end
            end
        end
        local line = self.lines[tonumber(self.line)]
        local name = query~="" and "Search results" or line and line.title or "Spellbook"
        title:SetText(name.."  ("..#results..")")
        local pages = math.max(1,math.ceil(#results/PER_PAGE))
        self.number = math.max(1,math.min(pages,self.number))
        for i,cell in ipairs(self.cells) do cell:Display(results[(self.number-1)*PER_PAGE+i]) end
        empty:SetShown(#results==0)
        empty:SetText(query~="" and "No matching spells" or "No spells to display")
        counter:SetText("Page "..self.number.." / "..pages)
        prev:SetEnabled(self.number>1)
        nextPage:SetEnabled(self.number<pages)
        self:SetSideTabSelected(query=="" and self.line or "")
    end
    function page:Refresh()
        local lines, spells = ReadBook()
        local changed = not self.sideTabKeys or #lines ~= #self.lines
        for i,line in ipairs(lines) do
            local old = self.lines[i]
            if not old or old.title~=line.title or old.icon~=line.icon then changed=true end
        end
        self.lines, self.spells = lines, spells
        if changed then
            self:SetSideTabs(lines,SelectLine)
            if not lines[tonumber(self.line)] then self.line,self.number="1",1 end
            if host.Window.activeTab=="spellbook" then host.Window:UpdateSideTabs(self) end
        end
        self:Render()
    end
    search:HookScript("OnTextChanged",function() page.number=1; page:Render() end)
    page:EnableMouseWheel(true)
    page:SetScript("OnMouseWheel",function(_,delta) page:Turn(delta>0 and -1 or 1) end)
    page:SetScript("OnHide",function() search:ClearFocus() end)
    page:SetScript("OnShow",page.Refresh)
    page:RegisterEvent("SPELLS_CHANGED")
    page:RegisterEvent("PLAYER_ENTERING_WORLD")
    page:RegisterUnitEvent("UNIT_PET","player")
    page:RegisterEvent("SPELL_UPDATE_COOLDOWN")
    page:RegisterEvent("PET_BAR_UPDATE")
    page:SetScript("OnEvent",function(self,event)
        if event=="SPELL_UPDATE_COOLDOWN" then
            if self:IsVisible() then for _,cell in ipairs(self.cells) do cell:UpdateCooldown() end end
            return
        end
        if self:IsVisible() then self:Refresh() end
    end)
end
