-- SPDX-License-Identifier: MIT
local _,private=...
local ui=private.Panels
local AUTO=134400
local function Read(id)
    local name,icon,body=GetMacroInfo(id)
    if not name then return end
    local selected=C_Macro and C_Macro.GetSelectedMacroIcon(id)
    return {id=id,title=name,body=body or "",icon=selected or icon or AUTO,rowIcon=icon or AUTO}
end
local function Matches(item)
    if InCombatLockdown() or not item or not item.id then return false end
    local live=Read(item.id)
    return live and live.title==item.title and live.body==item.body and live.icon==item.icon
end
local function Drag(item)
    if Matches(item) then PickupMacro(item.id) end
end

-- Build the index in small batches. Keep only one page of clickable tiles.
local function IconBrowser(page,panel)
    local search=ui.Search(panel,246)
    page.iconSearch=search
    ui.Label(panel,"GameFontNormalLarge","TOPLEFT",19,-17,136):SetText("Icons")
    local info=ui.Label(panel,"GameFontNormalSmall","BOTTOM",0,27,196,"CENTER")
    local empty=ui.Label(panel,"GameFontHighlight","CENTER",0,0,350,"CENTER")
    empty:SetText("No matching icons")
    local tiles,all,results,seen={},{},{},{}
    local names=private.MacroIconNames and private.MacroIconNames() or {}
    page.tiles=tiles
    local query,offset="",0
    local cols,count=8,80
    local function Draw()
        for i,b in ipairs(tiles) do
            local item=results[offset+i]
            b.item=item
            b:SetShown(item~=nil)
            if item then
                b.icon:SetTexture(item.id)
                b.glow:SetShown(item.id==page.icon)
            end
        end
        empty:SetShown(#results==0 and not page.scanning)
        info:SetText(("%d icons   •   %d / %d"):format(#results,offset/count+1,math.max(1,math.ceil(#results/count))))
        page.prev:SetEnabled(offset>0)
        page.next:SetEnabled(offset+count<#results)
    end
    page.drawIcons=Draw
    local function Turn(delta)
        offset=math.max(0,math.min(offset+delta*count,math.floor(math.max(0,#results-1)/count)*count))
        Draw()
    end
    page.prev=ui.Button(panel,"Previous",92,"BOTTOMLEFT",18,20,function() Turn(-1) end)
    page.next=ui.Button(panel,"Next",92,"BOTTOMRIGHT",-18,20,function() Turn(1) end)
    panel:EnableMouseWheel(true)
    panel:SetScript("OnMouseWheel",function(_,d) Turn(d>0 and -1 or 1) end)
    for i=1,count do
        local b=CreateFrame("Button",nil,panel)
        tiles[i]=b
        b:SetSize(44,44)
        b:SetPoint("TOP",panel,"TOP",((i-1)%cols-3.5)*49,-69-math.floor((i-1)/cols)*50)
        b.icon=private.BazShared.ActionIcon(b,40)
        b.glow=b:CreateTexture(nil,"BACKGROUND",nil,-1)
        b.glow:SetAllPoints(b)
        b.glow:SetColorTexture(1,.77,.1,1)
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square","ADD")
        if b.icon.mask then
            -- Match the action icon's chamfer at the larger selection size.
            local edge=b:CreateMaskTexture()
            edge:SetAtlas("UI-HUD-ActionBar-IconFrame-Mask",false,nil,nil,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
            local size=64*b:GetWidth()/45
            edge:SetSize(size,size)
            edge:SetPoint("CENTER",b,"CENTER")
            b.glow:AddMaskTexture(edge)
            b:GetHighlightTexture():AddMaskTexture(edge)
        end
        b:SetScript("OnEnter",function(self)
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText(self.item.label)
            if self.item.art and self.item.art~=self.item.label then
                GameTooltip:AddLine(self.item.art,.85,.78,.64)
            end
            GameTooltip:AddLine(tostring(self.item.id),.8,.8,.8)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave",function() GameTooltip:Hide() end)
        b:SetScript("OnClick",function(self)
            if not InCombatLockdown() and page.draft then
                page.icon=self.item.id
                page.preview.icon:SetTexture(page.icon)
                page:Changed()
                Draw()
            end
        end)
    end
    local function Filter()
        query=(search:GetText() or ""):lower():gsub("[_%-]"," "):match("^%s*(.-)%s*$")
        offset,results=0,{}
        for _,item in ipairs(all) do
            if item.key:find(query,1,true) then
                if query~="" and item.label:lower()==query then table.insert(results,1,item)
                else results[#results+1]=item end
            end
        end
        Draw()
    end
    search:HookScript("OnTextChanged",Filter)
    local function Add(id,name)
        if not id or id==0 then return end
        if type(id)=="string" and GetFileIDFromPath then
            local file=GetFileIDFromPath(id)
            if file and file>0 then id=file end
        end
        local found=seen[id]
        if found then
            if name and not found.named then found.label,found.named=name,true end
            if name and not found.key:find(name:lower(),1,true) then found.key=found.key.." "..name:lower() end
            return
        end
        local path=names[id] or type(id)=="string" and id or C_Texture and C_Texture.GetFilenameFromFileDataID
            and C_Texture.GetFilenameFromFileDataID(id) or ""
        local label=path:gsub("^.*[/\\]",""):gsub("%.[bB][lL][pP]$",""):gsub("[_%-]"," ")
        if label:lower():match("^filedata id %d+$") then label="" end
        local art=label:gsub("^Spell ",""):gsub("^Ability ",""):gsub("^Inv ","")
        local item={id=id,label=name or (art~="" and art or "Macro icon"),named=name~=nil,art=art~="" and art or nil,
            key=((name or "").." "..label.." "..id):lower()}
        seen[id]=item
        all[#all+1]=item
        if item.key:find(query,1,true) then results[#results+1]=item end
    end
    local provider,index,total,spellsAdded
    local function Batch()
        if InCombatLockdown() then return end
        local stop=math.min(total,index+399)
        for i=index,stop do Add(provider:GetIconByIndex(i)) end
        index=stop+1
        if index>total then
            panel:SetScript("OnUpdate",nil)
            provider:Release()
            provider=nil
            page.scanning=false
        end
        Draw()
    end
    function page:IndexIcons()
        if InCombatLockdown() then return end
        Add(AUTO,"Automatic (?)")
        local api=C_SpellBook
        if api and api.GetNumSpellBookSkillLines then
            for i=1,api.GetNumSpellBookSkillLines() or 0 do
                local line=api.GetSpellBookSkillLineInfo(i)
                if line then
                    for j=1,line.numSpellBookItems do
                        local e=api.GetSpellBookItemInfo(line.itemIndexOffset+j,Enum.SpellBookSpellBank.Player)
                        if e then Add(e.iconID,e.name) end
                    end
                end
            end
        end
        -- Resolve localized names across classes without scanning every spell ID.
        if not spellsAdded and C_Spell and C_Spell.GetSpellInfo then
            spellsAdded=true
            for _,spellID in ipairs(private.macroSpellIDs or {}) do
                local spell=C_Spell.GetSpellInfo(spellID)
                if spell and spell.name and spell.iconID then Add(spell.iconID,spell.name) end
            end
        end
        if not index and IconDataProviderMixin then
            provider=CreateAndInitFromMixin(IconDataProviderMixin,IconDataProviderExtraType.Spellbook)
            index,total=2,provider:GetNumIcons()
            page.scanning=true
            panel:SetScript("OnUpdate",Batch)
            Batch()
        end
        Filter()
    end
end

function BazUI.BuildMacrosPage(page)
    local left,center=ui.Split(page,326)
    local right=ui.Panel(page)
    right:SetPoint("TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    right:SetWidth(432)
    right:Show()
    center:ClearAllPoints()
    center:SetPoint("TOPLEFT",left,"TOPRIGHT")
    center:SetPoint("BOTTOMRIGHT",right,"BOTTOMLEFT")
    ui.Divider(page,right,"LEFT")
    local search=ui.Search(left,168)
    page.search=search
    ui.Label(left,"GameFontNormalLarge","TOPLEFT",16,-17,115):SetText("Macros")
    local list=ui.List(left,280,112,65)
    page.list=list
    local empty=ui.Label(left,"GameFontHighlight","CENTER",0,0,270,"CENTER")
    local title=ui.Label(center,"GameFontNormalLarge","TOP",0,-17,390,"CENTER")
    local preview=CreateFrame("Button",nil,center)
    page.preview=preview
    preview:SetSize(56,56)
    preview:SetPoint("TOPLEFT",25,-75)
    preview.icon=private.BazShared.ActionIcon(preview,52)
    preview:RegisterForDrag("LeftButton")
    preview:SetScript("OnDragStart",function() Drag(page.draft) end)
    preview:SetScript("OnClick",function() page.iconSearch:SetFocus() end)
    ui.Label(center,"GameFontNormal","TOPLEFT",100,-75,250):SetText("Macro name")
    local name=CreateFrame("EditBox",nil,center,"InputBoxTemplate")
    page.nameBox=name
    name:SetPoint("TOPLEFT",104,-98)
    name:SetSize(294,28)
    name:SetAutoFocus(false)
    name:SetMaxLetters(16)
    ui.Label(center,"GameFontNormal","TOPLEFT",26,-162,220):SetText("Macro commands")
    local bg=CreateFrame("Frame",nil,center)
    bg:SetPoint("TOPLEFT",17,-186)
    bg:SetPoint("BOTTOMRIGHT",-17,99)
    private.BazSkin.CreateBorder(bg,{chamfer=6,scale=.8,fill={.025,.016,.009},fillAlpha=.78})
    local counter=ui.Label(bg,"GameFontHighlightSmall","BOTTOMRIGHT",-12,10,130,"RIGHT")
    page.counter=counter
    local scroll,child=ui.Scroll(bg,377,6,32)
    local body=CreateFrame("EditBox",nil,child)
    page.body=body
    body:SetPoint("TOPLEFT",0,-8)
    body:SetWidth(366)
    body:SetAutoFocus(false)
    body:SetMultiLine(true)
    body:SetFontObject(GameFontHighlight)
    body:SetMaxLetters(255)
    if body.SetCountInvisibleLetters then body:SetCountInvisibleLetters(true) end
    child:EnableMouse(true)
    child:SetScript("OnMouseDown",function() body:SetFocus() end)
    body:SetScript("OnCursorChanged",function(_,x,y,w,h)
        local pos=scroll:GetVerticalScroll()
        if -y<pos then scroll:SetVerticalScroll(-y)
        elseif -y+h+15>pos+scroll:GetHeight() then scroll:SetVerticalScroll(-y+h+15-scroll:GetHeight()) end
    end)
    name:SetScript("OnEnterPressed",function() body:SetFocus() end)
    local function Blur()
        name:ClearFocus()
        body:ClearFocus()
        search:ClearFocus()
        page.iconSearch:ClearFocus()
    end
    name:SetScript("OnEscapePressed",Blur)
    body:SetScript("OnEscapePressed",Blur)
    local message=ui.Label(center,"GameFontNormalSmall","BOTTOM",0,61,410,"CENTER")
    message:SetWordWrap(true)
    IconBrowser(page,right)
    local function Counts()
        local a,c=GetNumMacros()
        local limits=Constants.MacroConsts
        return a,c,limits.MAX_ACCOUNT_MACROS,limits.MAX_CHARACTER_MACROS
    end
    local function Full()
        local a,c,ma,mc=Counts()
        return (page.character and c>=mc) or (not page.character and a>=ma)
    end
    function page:Changed()
        if self.loading then return end
        local d=self.draft
        local text=body:GetText() or ""
        counter:SetText((body.GetNumLetters and body:GetNumLetters() or #text).." / 255")
        child:SetHeight(math.max(scroll:GetHeight(),body:GetHeight()+20))
        self.dirty=d and (name:GetText()~=d.title or text~=d.body or self.icon~=d.icon)
        self.confirm=nil
        self.delete:SetText("Delete")
        local blocked=InCombatLockdown()
        message:SetText(blocked and "Macro editing is unavailable in combat." or self.dirty and "Unsaved changes" or "")
        self.save:SetEnabled(not blocked and not not self.dirty)
        self.cancel:SetEnabled(not blocked and d~=nil)
        self.delete:SetEnabled(not blocked and d and d.id~=nil or false)
        name:SetEnabled(not blocked and d~=nil)
        body:SetEnabled(not blocked and d~=nil)
    end
    local function Load(item)
        page.loading=true
        page.draft=item
        page.icon=item and item.icon or AUTO
        preview.icon:SetTexture(page.icon)
        name:SetText(item and item.title or "")
        body:SetText(item and item.body or "")
        body:SetCursorPosition(0)
        scroll:SetVerticalScroll(0)
        title:SetText(item and (item.id and "Edit macro" or "New macro") or "Macro editor")
        page.loading=false
        page:Changed()
        page.drawIcons()
    end
    local function CanSwitch()
        if InCombatLockdown() then return false end
        if page.dirty then message:SetText("Save or cancel your changes first."); return false end
        return true
    end
    local function Select(item)
        if not CanSwitch() or not Matches(item) then return end
        Load(item)
        page:Refresh()
        if InClickBindingMode and InClickBindingMode() and ClickBindingFrame:HasNewSlot() then
            ClickBindingFrame:AddNewAction(Enum.ClickBindingType.Macro,item.id)
        end
    end
    local function Scope(character)
        if not CanSwitch() then return end
        page.character=character
        page.draft=nil
        page:Refresh(true)
    end
    page.account=ui.Button(left,"Account",138,"TOPLEFT",18,-70,function() Scope(false) end)
    page.personal=ui.Button(left,"Character",138,"TOPRIGHT",-18,-70,function() Scope(true) end)
    page.new=ui.Button(left,"New macro",158,"BOTTOM",0,20,function()
        if not CanSwitch() or Full() then return end
        Load({title="",body="",icon=AUTO})
        page:Refresh()
        name:SetFocus()
    end)
    local function Reset(id)
        page.dirty=false
        page.draft=id and Read(id) or nil
        Blur()
        page:Refresh(true)
    end
    local conflict="This macro changed. Cancel to reload it."
    page.delete=ui.Button(center,"Delete",119,"BOTTOMLEFT",22,20,function()
        local d=page.draft
        if InCombatLockdown() or not d or not d.id then return end
        if not Matches(d) then message:SetText(conflict); return end
        if page.confirm~=d or GetTime()>page.untilTime then
            page.confirm,page.untilTime=d,GetTime()+5
            page.delete:SetText("Confirm")
            message:SetText("Delete “"..d.title.."”? Click Confirm within five seconds.")
            return
        end
        page.writing=true
        DeleteMacro(d.id)
        page.writing=false
        Reset()
    end)
    page.cancel=ui.Button(center,"Cancel",119,"BOTTOM",0,20,function()
        if not InCombatLockdown() then Reset(page.draft and page.draft.id) end
    end)
    page.save=ui.Button(center,"Save",119,"BOTTOMRIGHT",-22,20,function()
        local d=page.draft
        if InCombatLockdown() or not d or not page.dirty then return end
        local label=name:GetText():gsub('"',"")
        if not label:find("%S") then message:SetText("Enter a macro name."); return end
        if d.id and not Matches(d) then message:SetText(conflict); return end
        if not d.id and Full() then message:SetText("No free macro slots."); return end
        page.writing=true
        local id
        if d.id then
            local icon
            if page.icon~=d.icon then icon=page.icon end
            id=EditMacro(d.id,label,icon,body:GetText())
        else
            id=CreateMacro(label,page.icon,body:GetText(),not not page.character)
        end
        page.writing=false
        if not id or id<1 then message:SetText("Unable to save macro."); return end
        search:SetText("")
        Reset(id)
    end)
    function page:Refresh(reset)
        if self.writing then return end
        local items={}
        local blocked=InCombatLockdown()
        if not blocked then
            local a,c,ma,mc=Counts()
            self.account:SetText(("Account %d/%d"):format(a,ma))
            self.personal:SetText(("Character %d/%d"):format(c,mc))
            self.account:SetEnabled(not not self.character)
            self.personal:SetEnabled(not self.character)
            local q=(search:GetText() or ""):lower()
            local selected
            for i=1,self.character and c or a do
                local item=Read(self.character and ma+i or i)
                if item and (item.title:lower():find(q,1,true) or item.body:lower():find(q,1,true)) then
                    item.sub=(item.body:match("[^\r\n]+") or ""):gsub("|","||")
                    item.click=Select
                    items[#items+1]=item
                    if self.draft and self.draft.id==item.id then selected=item end
                end
            end
            if not self.dirty and (not self.draft or self.draft.id) then
                selected=selected or items[1]
                Load(selected)
            end
            if selected then selected.selected=true end
        end
        empty:SetText(blocked and "Unavailable in combat" or "No matching macros")
        empty:SetShown(#items==0)
        self.new:SetEnabled(not blocked and not Full())
        list:Set(items,reset)
        for i=1,#items do
            local row=list.rows[i]
            if not row.draggable then
                row.draggable=true
                row:RegisterForDrag("LeftButton")
                row:SetScript("OnDragStart",function(b) Drag(b.item) end)
            end
        end
        self:Changed()
    end
    name:SetScript("OnTextChanged",function() page:Changed() end)
    body:SetScript("OnTextChanged",function() page:Changed() end)
    search:HookScript("OnTextChanged",function() page:Refresh(true) end)
    page:SetScript("OnShow",function(self) self:IndexIcons(); self:Refresh() end)
    page:SetScript("OnHide",function(self) Blur(); self.confirm=nil end)
    page:SetScript("OnUpdate",function(self)
        if self.confirm and GetTime()>self.untilTime then self:Changed() end
    end)
    for _,e in ipairs({"UPDATE_MACROS","PLAYER_REGEN_ENABLED","PLAYER_REGEN_DISABLED","SPELLS_CHANGED"}) do page:RegisterEvent(e) end
    page:SetScript("OnEvent",function(self,event)
        if not self:IsVisible() or self.writing then return end
        if event=="SPELLS_CHANGED" or event=="PLAYER_REGEN_ENABLED" then self:IndexIcons() end
        if event~="SPELLS_CHANGED" then self:Refresh() end
    end)
end

function private.BuildClock(left)
    ui.Label(left,"GameFontNormalLarge","TOP",0,-17,410,"CENTER"):SetText("Time")
    local realm=ui.Label(left,"GameFontHighlightLarge","TOP",0,-100,420,"CENTER")
    local computer=ui.Label(left,"GameFontHighlight","TOP",0,-134,420,"CENTER")
    local alarm=ui.Button(left,"Clock & alarm",180,"TOP",-96,-204,function()
        if TimeManager_Toggle and not InCombatLockdown() then TimeManager_Toggle() end
    end)
    alarm:SetShown(TimeManager_Toggle~=nil)
    local status=ui.Label(left,"GameFontHighlight","TOP",0,-164,420,"CENTER")
    local enable=ui.Button(left,"Enable alarm",180,"TOP",96,-204,function()
        if not InCombatLockdown() then TimeManagerAlarmEnabledButton_OnClick(TimeManagerAlarmEnabledButton) end
    end)
    enable:SetShown(TimeManagerAlarmEnabledButton_OnClick~=nil)
    local heading=ui.Label(left,"GameFontNormalLarge","TOP",0,-272,400,"CENTER")
    local timer={elapsed=0}
    timer.display=ui.Label(left,"GameFontHighlightLarge","TOP",0,-340,420,"CENTER")
    function timer:Update()
        local t=C_DateAndTime.GetCurrentCalendarTime()
        realm:SetText(("Realm   %02d:%02d"):format(t.hour,t.minute))
        computer:SetText("Local   "..date("%H:%M:%S"))
        local s=math.floor(self.elapsed+(self.start and GetTime()-self.start or 0))
        if self.target then s=math.max(0,self.target-s) end
        heading:SetText(self.target and "Countdown" or "Stopwatch")
        if GetCVar and TimeManagerAlarmEnabledButton_OnClick then
            local m=tonumber(GetCVar("timeMgrAlarmTime")) or 0
            local on=GetCVar("timeMgrAlarmEnabled")=="1"
            status:SetText(("Alarm   %02d:%02d   (%s)"):format(math.floor(m/60),m%60,on and "On" or "Off"))
            enable:SetText(on and "Disable alarm" or "Enable alarm")
            enable:SetEnabled(not InCombatLockdown())
        end
        self.display:SetText(("%02d:%02d:%02d"):format(math.floor(s/3600),math.floor(s/60)%60,s%60))
        alarm:SetEnabled(not InCombatLockdown())
    end
    function timer:Start()
        self.start=GetTime()
        self.toggle:SetText("Pause")
        if not self.target then return end
        local token={}
        self.token=token
        C_Timer.After(math.max(0,self.target-self.elapsed),function()
            if self.token~=token then return end
            self.token,self.start,self.elapsed,self.target=nil,nil,0,nil
            self.toggle:SetText("Start")
            self:Update()
            if PlaySound and SOUNDKIT then PlaySound(SOUNDKIT.ALARM_CLOCK_WARNING_3) end
        end)
    end
    timer.toggle=ui.Button(left,"Start",120,"TOP",-68,-395,function(b)
        if timer.start then
            timer.elapsed=timer.elapsed+GetTime()-timer.start
            timer.start,timer.token=nil,nil
            b:SetText("Resume")
        else
            timer:Start()
        end
        timer:Update()
    end)
    timer.reset=ui.Button(left,"Reset",120,"TOP",68,-395,function()
        timer.start,timer.elapsed,timer.token,timer.target=nil,0,nil,nil
        timer.toggle:SetText("Start")
        timer:Update()
    end)
    ui.Label(left,"GameFontNormal","TOP",0,-466,400,"CENTER"):SetText("Countdown (minutes:seconds)")
    local duration=CreateFrame("EditBox",nil,left,"InputBoxTemplate")
    timer.duration=duration
    duration:SetSize(110,26)
    duration:SetPoint("TOP",-82,-496)
    duration:SetAutoFocus(false)
    duration:SetMaxLetters(7)
    duration:SetText("05:00")
    duration:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    timer.countdown=ui.Button(left,"Count down",140,"TOP",64,-496,function()
        local m,s=duration:GetText():match("^(%d+):(%d%d)$")
        if not m or tonumber(s)>59 or tonumber(m)>1439 or tonumber(m)+tonumber(s)==0 then
            duration:SetFocus()
            duration:HighlightText()
            return
        end
        duration:ClearFocus()
        timer.elapsed,timer.target=0,tonumber(m)*60+tonumber(s)
        timer:Start()
        timer:Update()
    end)
    return timer
end
