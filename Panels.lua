-- SPDX-License-Identifier: MIT
local host = BazUI
local _, private = ...

local function Label(parent,font,point,x,y,width,align)
    local text = host.Theme.FontString(parent,"OVERLAY",font)
    text:SetPoint(point,parent,point,x,y)
    text:SetWidth(width)
    text:SetJustifyH(align or "LEFT")
    text:SetWordWrap(false)
    return text
end

local function Header(parent)
    local stone = parent:CreateTexture(nil,"BORDER")
    stone:SetAtlas("UI-Character-Info-Stat-StoneBG3")
    stone:SetPoint("TOPLEFT")
    stone:SetPoint("TOPRIGHT")
    stone:SetHeight(54)
    return stone
end

local function Search(parent,width,point,x,y)
    local box = CreateFrame("EditBox",nil,parent,"SearchBoxTemplate")
    box:SetSize(width,24)
    box:SetPoint(point or "TOPRIGHT",x or -20,y or -15)
    box:SetAutoFocus(false)
    return box
end

local function Button(parent,text,width,point,x,y,callback)
    local button = host.Theme.CreateButton(parent,{
        text=text, width=width, height=24, onClick=callback,
    })
    button:SetPoint(point,x,y)
    return button
end

local function PaintRow(bg,index,selected)
    if selected then
        bg:SetColorTexture(.88,.56,.08,.35)
    elseif index then
        bg:SetColorTexture(.44,.30,.18,index%2==1 and .27 or .11)
    else
        -- Collection tiles have a solid backing instead of alternating rows.
        bg:SetColorTexture(.05,.03,.01,.46)
    end
end

local function Panel(page,anchor,frameless)
    local frame = CreateFrame("Frame",nil,page)
    if anchor then frame:SetAllPoints(anchor) end
    frame:Hide()
    local bg = frame:CreateTexture(nil,"BACKGROUND")
    bg:SetAtlas("UI-Character-Info-Stat-BG")
    bg:SetAllPoints(frame)
    frame.headerArt = Header(frame)
    if frameless then return frame end
    local rim = frame:CreateTexture(nil,"ARTWORK")
    rim:SetAtlas("common-insideframe")
    rim:SetPoint("TOPLEFT",frame.headerArt,"BOTTOMLEFT",2,0)
    rim:SetPoint("BOTTOMRIGHT",-2,2)
    return frame
end

local function Scroll(parent,width,top,bottom,gap)
    local scroll = CreateFrame("ScrollFrame",nil,parent)
    scroll:SetPoint("TOPLEFT",13,-top)
    scroll:SetPoint("BOTTOMLEFT",13,bottom)
    scroll:SetWidth(width)
    local child = CreateFrame("Frame",nil,scroll)
    child:SetSize(width,1)
    scroll:SetScrollChild(child)
    local bar=host:CreateScrollBar(parent,{scrollFrame=scroll,gap=gap or 5})
    return scroll,child,bar
end

-- The generic content area is padded. Full panels meet the same inner
-- edges as the Character artwork, underneath the header ornament.
local function Fit(page)
    page:ClearAllPoints()
    page:SetPoint("TOPLEFT",host.Window.divider,"TOPLEFT",3,-4)
    page:SetPoint("BOTTOMRIGHT",host.Window.frame,"BOTTOMRIGHT",-5,4)
end

local function PanelDivider(page,pane,side)
    local divider = host:CreateVerticalDivider(page,pane,side)
    divider:ClearAllPoints()
    divider:SetPoint("TOP",pane.headerArt,"BOTTOM"..side)
    divider:SetPoint("BOTTOM",pane,"BOTTOM"..side)
    divider:SetFrameLevel(page:GetFrameLevel()+5)
    return divider
end

local function Split(page,width)
    Fit(page)
    local left,right = Panel(page),Panel(page)
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMLEFT")
    left:SetWidth(width)
    right:SetPoint("TOPLEFT",left,"TOPRIGHT")
    right:SetPoint("BOTTOMRIGHT")
    left:Show()
    right:Show()
    local divider = PanelDivider(page,left,"RIGHT")
    return left,right,divider
end

-- Reuse two-line rows and keep selection callbacks tied to the current data.
local function List(parent,width,top,bottom)
    local scroll,body=Scroll(parent,width,top,bottom)
    local list={scroll=scroll,rows={}}
    function list:Set(items,reset)
        for i,item in ipairs(items) do
            local row=self.rows[i]
            if not row then
                row=CreateFrame("Button",nil,body)
                row:SetSize(width,46)
                row:SetPoint("TOPLEFT",0,-(i-1)*48)
                row.bg=row:CreateTexture(nil,"BACKGROUND")
                row.bg:SetAllPoints(row)
                row.title=Label(row,"GameFontHighlight","TOPLEFT",10,-6,width-20)
                row.sub=Label(row,"GameFontNormalSmall","TOPLEFT",10,-25,width-20)
                row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
                row:RegisterForClicks("LeftButtonUp","RightButtonUp")
                row:SetScript("OnClick",function(b,mouse)
                    if mouse=="RightButton" then
                        if b.item.menu then b.item.menu(b.item,b) end
                    elseif b.item.click then b.item.click(b.item) end
                end)
                self.rows[i]=row
            end
            row.item=item
            if item.rowIcon and not row.icon then
                row.icon=private.BazShared.ActionIcon(row,36)
                row.icon:ClearAllPoints()
                row.icon:SetPoint("LEFT",7,0)
                row.title:ClearAllPoints()
                row.sub:ClearAllPoints()
                row.title:SetPoint("TOPLEFT",52,-6)
                row.sub:SetPoint("TOPLEFT",52,-25)
                row.title:SetWidth(width-62)
                row.sub:SetWidth(width-62)
            end
            if row.icon then row.icon:SetTexture(item.rowIcon) end
            row.title:SetText(item.title)
            row.sub:SetText(item.sub or "")
            PaintRow(row.bg,i,item.selected)
            row:EnableMouse(item.click~=nil)
            row:Show()
        end
        for i=#items+1,#self.rows do self.rows[i]:Hide() end
        body:SetHeight(math.max(1,#items*48))
        if reset then scroll:SetVerticalScroll(0) end
    end
    return list
end

-- An in-pane text editor shared by guild notices, events and macros.
local function Editor(parent,width)
    local frame=Panel(parent,parent)
    frame:SetFrameLevel(parent:GetFrameLevel()+12)
    frame:EnableMouse(true)
    local black=frame:CreateTexture(nil,"BACKGROUND",nil,-8)
    black:SetAllPoints(frame)
    black:SetColorTexture(.045,.035,.028,1)
    local title=Label(frame,"GameFontNormalLarge","TOP",0,-17,width-48,"CENTER")
    local name=CreateFrame("EditBox",nil,frame,"InputBoxTemplate")
    frame.nameBox=name
    name:SetSize(width-64,26)
    name:SetPoint("TOP",0,-79)
    name:SetAutoFocus(false)
    local scroll,child=Scroll(frame,width-48,131,96)
    local input=CreateFrame("EditBox",nil,child)
    frame.input=input
    input:SetFontObject(GameFontHighlight)
    input:SetPoint("TOPLEFT",10,-6)
    input:SetWidth(width-68)
    input:SetMultiLine(true)
    input:SetAutoFocus(false)
    input:SetJustifyH("LEFT")
    input:SetScript("OnTextChanged",function()
        child:SetHeight(math.max(scroll:GetHeight(),input:GetHeight()+18))
    end)
    input:SetScript("OnCursorChanged",function(_,x,y,w,h)
        local offset=scroll:GetVerticalScroll()
        if -y<offset then scroll:SetVerticalScroll(-y)
        elseif -y+h+12>offset+scroll:GetHeight() then scroll:SetVerticalScroll(-y+h+12-scroll:GetHeight()) end
    end)
    child:EnableMouse(true)
    child:SetScript("OnMouseDown",function() input:SetFocus() end)
    local errorText=Label(frame,"GameFontHighlightSmall","BOTTOM",0,58,width-46,"CENTER")
    errorText:SetTextColor(1,.55,.38)
    errorText:SetWordWrap(true)
    frame.cancel=Button(frame,"Cancel",132,"BOTTOM",-73,18,function() frame:Hide() end)
    frame.save=Button(frame,"Save",132,"BOTTOM",73,18,function()
        if not frame.commit then return end
        if InCombatLockdown() then errorText:SetText("Wait until combat ends."); return end
        local why=frame.commit(input:GetText() or "",name:GetText() or "")
        if why then errorText:SetText(why) else frame:Hide() end
    end)
    local function Cancel() frame:Hide() end
    name:SetScript("OnEscapePressed",Cancel)
    input:SetScript("OnEscapePressed",Cancel)
    name:SetScript("OnEnterPressed",function() input:SetFocus() end)
    frame:SetScript("OnHide",function(self)
        input:ClearFocus()
        name:ClearFocus()
        self.commit=nil
    end)
    function frame:Edit(caption,body,limit,commit,initialName,nameLimit)
        if InCombatLockdown() then return end
        self.commit=commit
        title:SetText(caption)
        errorText:SetText("")
        name:SetShown(initialName~=nil)
        name:SetMaxLetters(nameLimit or 16)
        name:SetText(initialName or "")
        input:SetMaxLetters(limit)
        input:SetText(body)
        input:SetCursorPosition(0)
        scroll:ClearAllPoints()
        scroll:SetPoint("TOPLEFT",13,initialName and -127 or -73)
        scroll:SetPoint("BOTTOMLEFT",13,96)
        scroll:SetVerticalScroll(0)
        self:Show()
        if initialName then name:SetFocus() else input:SetFocus() end
    end
    return frame
end
local function TileGlow(button)
    local gold=CreateColor(1,.64,.12,.42)
    local clear=CreateColor(1,.64,.12,0)
    local function Edge(side,vertical,flip)
        local function Strip(depth)
            local strip=button:CreateTexture(nil,"HIGHLIGHT")
            -- Calendar cells resize to fit the number of weeks in the month.
            if vertical then
                strip:SetWidth(depth)
                strip:SetPoint("TOP"..side,button,"TOP"..side)
                strip:SetPoint("BOTTOM"..side,button,"BOTTOM"..side)
            else
                strip:SetHeight(depth)
                strip:SetPoint(side.."LEFT",button,side.."LEFT")
                strip:SetPoint(side.."RIGHT",button,side.."RIGHT")
            end
            strip:SetBlendMode("ADD")
            return strip
        end
        local halo=Strip(8)
        halo:SetColorTexture(1,1,1,1)
        halo:SetGradient(vertical and "HORIZONTAL" or "VERTICAL",flip and clear or gold,flip and gold or clear)
        Strip(1):SetColorTexture(1,.78,.3,.85)
    end
    Edge("LEFT",true,false)
    Edge("RIGHT",true,true)
    Edge("TOP",false,true)
    Edge("BOTTOM",false,false)
end

private.Panels = {
    TileGlow=TileGlow,
    Editor=Editor,
    List=List,
    Label=Label, Panel=Panel, Scroll=Scroll, Fit=Fit, Split=Split,
    Header=Header, Divider=PanelDivider, Search=Search, Button=Button, PaintRow=PaintRow,
}
