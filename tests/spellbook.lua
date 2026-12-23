local window = BazUI.Window
Enum.SpellBookSkillLineIndex = {General=1}
Enum.SpellBookSpellBank = {Player=0,Pet=1}
Enum.SpellBookItemType = {Spell=1,Flyout=2,FutureSpell=3}
local pets, count, picked = 0, 31, nil
function PetHasSpellbook() return pets>0 end
function GetPetIcon() return 456 end
C_SpellBook = {
    GetNumSpellBookSkillLines=function() return 3 end,
    GetClassSkillLineInfo=function() return {iconID=123} end,
    GetSpellBookSkillLineInfo=function(i)
        if i==1 then return {name="General",itemIndexOffset=0,numSpellBookItems=1} end
        if i==2 then return {shouldHide=true} end
        return {name="Frost",iconID=234,itemIndexOffset=5,numSpellBookItems=count}
    end,
    HasPetSpells=function() return pets end,
    GetSpellBookItemInfo=function(i,bank)
        if bank==1 then return {name="Bite",itemType=1} end
        if i==1 then return {name="Languages",isPassive=true,itemType=1} end
        if i==6 or i==7 then return {name="Frostbolt",subName="Rank "..(i-5),itemType=1} end
        return {name="Ice "..i,actionID=i,spellID=i+100,itemType=i==8 and 2 or i==9 and 3 or 1}
    end,
    IsSpellBookItemLowRank=function(i) return i==6 end,
    PickupSpellBookItem=function(i,bank) picked=bank*100+i end,
}
BazUI:OpenTab("spellbook")
local page = window.pages.spellbook
for col=0,3 do
    local bottom=0
    for row=1,7 do
        local cell=page.cells[col*7+row]
        local top=-select(5,cell:GetPoint())
        assert(top>=74 and top>=bottom)
        bottom=top+cell:GetHeight()
    end
    assert(bottom<635-54-16,"spell hits paging controls")
end
local function selectSchool(i)
    local button = window.sideStrip.buttons["spellbook:"..i]
    assert(button:IsVisible())
    button.scripts.OnMouseUp(button,"LeftButton",true)
end
local function search(q)
    page.search:SetText(q)
    page.search.scripts.OnTextChanged(page.search,true)
end
local function drag(i)
    local cell = page.cells[i]
    picked=nil
    cell.scripts.OnDragStart(cell)
    return picked
end
assert(#page.lines==2 and page.cells[1].entry.passive and not drag(1))
local first=page.cells[1]
local function checkHover(atlas)
    local original=GameTooltip.SetSpellBookItem
    GameTooltip.SetSpellBookItem=function() end
    first.scripts.OnEnter(first)
    assert(first.backplate:IsShown() and first.backplate.atlas=="spellbook-item-backplate")
    assert(first.iconHover:IsShown() and first.iconHover.atlas==atlas)
    first.scripts.OnLeave(first)
    assert(not first.backplate:IsShown() and not first.iconHover:IsShown())
    GameTooltip.SetSpellBookItem=original
end
checkHover("spellbook-item-iconframe-passive-hover")
assert(first.circle:IsShown() and first.ring:IsShown() and first.circle.mask.atlas=="talents-node-circle-mask")
assert(not first.square:IsShown() and not first.square.frame:IsShown())
assert(not first.square.slot or not first.square.slot:IsShown())
page.passives.GetChecked=function() return true end
page.passives.scripts.OnClick(page.passives)
assert(not page.cells[1]:IsShown())
TestCombat=false
search("Frostbolt")
assert(first.square:IsShown() and first.square.frame:IsShown() and not first.circle:IsShown() and not first.ring:IsShown())
checkHover("spellbook-item-iconframe-hover")
assert(not first.square.slot or first.square.slot:IsShown())
assert(page.cells[1].entry.rank=="Rank 2" and not page.cells[2].entry and drag(1)==7)
TestCombat=true
assert(not drag(1))
TestCombat=false
page.ranks.GetChecked=function() return true end
page.ranks.scripts.OnClick(page.ranks)
assert(drag(1)==6 and drag(2)==7)
local linked
function IsModifiedClick(kind) return kind=="CHATLINK" end
function C_SpellBook.GetSpellBookItemLink(i,bank) return bank..":"..i end
ChatFrameUtil={InsertLink=function(link) linked=link end}
page.cells[2].scripts.OnClick(page.cells[2])
assert(linked=="0:7")
search("[")
assert(not page.cells[1].entry)
selectSchool(2)
assert(page.cells[4].entry.future and not drag(4))
function GetFlyoutInfo() return "Ice",nil,1 end
function GetFlyoutSlotInfo() return 88,89,true end
C_Spell=C_Spell or {}
function C_Spell.GetSpellInfo(id) return {name="Ice child",iconID=1} end
function C_Spell.IsSpellPassive() return false end
function IsModifiedClick() return false end
page.cells[3].scripts.OnClick(page.cells[3],"LeftButton")
assert(page.cells[4].entry.child and select(2,page.cells[4]:ResolveClick("LeftButton"))==89)
page.cells[3].scripts.OnClick(page.cells[3],"LeftButton")
page:Turn(1)
assert(page.number==2 and drag(1)==34 and not page.cells[4].entry)
count=5
pets=1
TestFire("SPELLS_CHANGED")
assert(page.number==1 and #page.lines==3)
selectSchool(3)
assert(drag(1)==101)
local autocast=false
function C_SpellBook.GetSpellBookItemAutoCast() return true,autocast end
function C_SpellBook.ToggleSpellBookItemAutoCast(i,bank) assert(i==1 and bank==1); autocast=not autocast end
TestFire("PET_BAR_UPDATE")
page.cells[1].scripts.OnClick(page.cells[1],"RightButton")
assert(autocast)
pets=0
TestFire("SPELLS_CHANGED")
assert(page.line=="1" and not window.sideStrip.buttons["spellbook:3"]:IsShown())
pets=1
TestFire("SPELLS_CHANGED")
selectSchool(3)
BazUI:OpenTab("character")
assert(not window.sideStrip.buttons["spellbook:3"]:IsShown())
BazUI:OpenTab("spellbook")
assert(window.sideStrip.selected=="spellbook:3")
print("Spellbook passed: schools, ranks, filters, paging, pets, drag and combat guard")
