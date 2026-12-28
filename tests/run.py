"""Compile and exercise the BazUI shell using shared WoW widget stubs."""
from pathlib import Path
from lupa.lua51 import LuaRuntime

root = Path(__file__).resolve().parents[1]
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute((root / "tests/stubs.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/mocks.lua").read_text(encoding="utf8"))
private = lua.table()
check_attunements = lua.compile((root / "tests/attunements.lua").read_text(encoding="utf8"), name="attunements.lua")(private)
for line in (root / "BazUI.toc").read_text(encoding="utf8").splitlines():
    if line and not line.startswith("#"):
        lua.compile((root / line.replace(chr(92), "/")).read_text(encoding="utf8"), name=line)("BazUI", private)
lua.execute((root / "tests/window.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/modes.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/spellbook.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/professions.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/quests.lua").read_text(encoding="utf8"))
check_attunements()
lua.execute((root / "tests/collections.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/guild.lua").read_text(encoding="utf8"))
lua.compile("""
    local cache=(...).GuildHistory
    local previous=BazUIGuildHistory
    -- Saved ring wraps at slot 4. A raw line and a repeated server ID
    -- collapse, while a second distinct ID for the same words survives.
    local function line(id)
        return {epoch=id and "10000000",position=id,author="Friend",text="Again",seconds=10}
    end
    BazUIGuildHistory={guild="test",first=4,limit=4,lines={line(1),line(1),line(2),line()}}
    local h=cache.Get("test")
    assert(#h.lines==2 and h.lines[1].position==1 and h.lines[2].position==2)
    -- Cross-source duplicates arrive with matching displayed minute but
    -- different wall-clock timestamps; distinct server IDs remain.
    BazUIGuildHistory={guild="test",first=1,limit=5000,lines={
        {author="Friend",text="Again",seconds=30,stamp="12:34"},
        {epoch="10000000",position=1,author="Friend-Realm",text="Again",seconds=10,stamp="12:34"},
        {epoch="11000000",position=2,author="Friend-Realm",text="Again",seconds=11,stamp="12:34"}
    }}
    local h=cache.Get("test")
    assert(#h.lines==2 and h.lines[1].position==1 and h.lines[2].position==2)
    BazUIGuildHistory=previous
""")(private)
lua.execute((root / "tests/social.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/legacy.lua").read_text(encoding="utf8"))
lua.execute((root / "tests/additions.lua").read_text(encoding="utf8"))
lua.compile((root / "tests/clicks.lua").read_text(encoding="utf8"))(private)
lua.execute("""
    local w = BazUI.Window
    assert(w.sideStrip.buttons["legacy:track"].pullArt.texture:match("TreasureChest04a$"))
    assert(w.sideStrip.buttons["social:ignored"].pullArt.texture:match("ConeOfSilence$"))
    local page=w.pages.spellbook
    local tab=w.sideStrip.buttons["spellbook:1"]
    local set=tab.pullArt.SetTexture
    tab.pullArt.SetTexture=function(self,icon)
        if icon=="missing" then return false end
        return set(self,icon)
    end
    page:SetSideTabs({{id="1",title="Test",icon="missing"}})
    assert(tab.pullArt.texture==134400)
    tab.pullArt.SetTexture=set
""")
lua.execute("""
    local w=BazUI.Window
    for _,id in ipairs({"quests","spellbook","professions","collections","guild","social","legacy","calendar","macros"}) do
        local page=w.pages[id]
        local _,top,_,x,y=page:GetPoint(1)
        assert(top==w.divider and x==3 and y==-4)
        local _,bottom,_,r,b=page:GetPoint(2)
        assert(bottom==w.frame and r==-5 and b==4)
    end
    local pages=w.pages
    for id,expected in pairs({quests=2,macros=2,professions=1,collections=1,guild=1,social=1,calendar=1}) do
        local count=0
        for _,child in ipairs({pages[id]:GetChildren()}) do
            if child.art and child.art.atlas=="common-framedivider" then
                local top,header,edge=child:GetPoint(1)
                local bottom,pane,base=child:GetPoint(2)
                assert(top=="TOP" and bottom=="BOTTOM" and header==pane.headerArt,id)
                assert(header:GetHeight()==54 and edge==base and (base=="BOTTOMLEFT" or base=="BOTTOMRIGHT"),id)
                count=count+1
            end
        end
        assert(count==expected,id)
    end
    for _,id in ipairs({"spellbook","professions","quests","collections","guild","social"}) do
        assert(pages[id].search:GetHeight()==24,id)
    end
    assert(pages.character.modes.search:GetHeight()==24)
    for _,b in ipairs({pages.character.modes.action,pages.professions.action,pages.quests.track,
        pages.collections.use,pages.collections.favorite,pages.collections.filter,pages.guild.filter,pages.social.whisper}) do
        assert(b:GetHeight()==24)
    end
    local book=pages.spellbook
    local function checkFilter(widget,neighbor)
        local point,parent,edge,x,y=widget:GetPoint()
        assert(point=="RIGHT" and parent==neighbor and edge=="LEFT" and y==0)
        assert(widget.hitRectInsets[2]-x==14)
    end
    checkFilter(book.ranks,book.passives)
    checkFilter(book.passives,book.search)
    print("Full panel anchors, search fields, buttons and spellbook filter spacing passed")
""")

lua.execute("""
    local w=BazUI.Window
    local called
    local function record(id) return function() called=id end end
    PlayerSpellsUtil={ToggleSpellBookFrame=function() error("Unsafe spellbook toggle") end,ToggleClassTalentOrSpecFrame=record("talents"),SpellBookCategories={Pet=1}}
    ToggleCharacter=function() error("Unsafe character toggle") end
    CharacterFrame.ToggleTokenFrame=ToggleCharacter
    ToggleProfessionsBook=record("professions")
    ToggleQuestLog=record("quests")
    SetCollectionsJournalShown=record("collections")
    ToggleGuildFrame=record("guild")
    ToggleLegacySystemUI=record("legacy")
    ToggleCalendar=record("calendar")
    ShowMacroFrame=record("macros")
    OpenFriendsFrame=record("social")
    for id,action in pairs(w.originalActions) do
        called=nil
        action(w.pages[id])
        if id=="character" or id=="guild" or id=="spellbook" then assert(not CharacterFrame:IsShown() and not called)
        else assert(called==id,id) end
    end
    print("Original panel routes passed for all built-in tabs")
""")

# Exercise the real BazQuest entry points against the same simulated session.
quest_root = root.parent / "BazQuest"
if (quest_root / "Libs/BazJournal.lua").is_file():
    lua.execute("BazQuest={OnInitialize=function() end,AddCommand=function(self,_,_,fn) self.command=fn end}")
    quest_private = lua.table()
    for module in ("Libs/BazJournal.lua","Modules/Journal.lua","Modules/JournalFrame.lua"):
        lua.compile((quest_root / module).read_text(encoding="utf8"), name=module)("BazQuest", quest_private)
    lua.execute("""
        BazQuest.Journal:OpenQuest(99)
        local w=BazUI.Window
        assert(w.frame:IsShown() and w.activeTab=="quests" and w.pages.quests.selected==99)
        BazQuest.Journal:Toggle()
        assert(not w.frame:IsShown())
        BazQuest.command()
        assert(w.frame:IsShown() and w.pages.quests.view=="all")
        assert(not BazQuest.Journal.UI.frame and not BazQuest.Journal.ready)
        print("BazQuest integration passed: tracker link, toggle, command, no duplicate journal")
    """)
