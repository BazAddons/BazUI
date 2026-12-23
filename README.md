# BazUI

A unified interface for WoW Forever, built with the shared BazLib window and tabs.

BazUI requires [QuestieDB](https://www.curseforge.com/wow/addons/questiedb). BazQuest and BazGPS are optional.

## Installation

Download the **BazUI** ZIP from [Releases](https://github.com/BazAddons/BazUI/releases/latest) and extract it into `_forever_/Interface/AddOns/`. Check that `BazUI/BazUI.toc` is directly inside that folder. Install QuestieDB alongside it and restart the game.

Open BazUI with `/bazui` or `/bui`. Drag the title bar to move the window. BazUI remembers your position and selected tab. Use the copper eye next to the close button to open the default panel.

## Character

Open `/bazui tab character` to see equipped items, the player model and the native scrollable stat list. Hold the left mouse button and drag to rotate the model. The camera stays at a fixed distance.

Under Character in BazUI settings, **Character background** selects the class scene. Automatic gives Druids a moonwell or a sunlit bluff based on race, with faction as a fallback. **Homeland** defaults to your race and lets each character choose a left banner from their faction. The right banner follows the player's faction. Choose None to hide both. Turn off Foreground mist to keep only the background layer, or turn off Animate mist for a static scene.

During calibration, use `/bazui banners` to toggle placement mode. Drag either banner and release to save its position for that background across characters. Use `/bazui banners next` or `/bazui banners prev` to preview backgrounds and `/bazui banners reset` to clear both positions on the current scene. Exit placement mode or reload to return to the configured background.

The three icons above the stats list switch between Stats, Equipment Manager and Titles. Each manager unlocks when available on your character. Close Blizzard’s Character window to use the managers inside BazUI. Leaving the Character page returns the sidebar to Stats.

Hover over a slot for its tooltip. Outside combat, left-click to pick up gear, drag it between slots and bags, or right-click to use an equipped item. A green plus indicates an enchantment. Uncommon and higher quality items have a matching colored outline. The footer shows equipped item level when available, combined durability, experience and rested experience.

The row below the equipment summary shows each item with durability. Hover over its icon for exact points. Fully repaired gear shows its normal colors. Green, yellow, orange and red indicate increasing wear.

### Character side tabs

Use the portrait on the right edge to return to equipment. The other five tabs keep the model and XP bar in place. Search the left list by name and select a row to see more on the right. The search covers visible entries. Expanding or collapsing a reputation, skill or currency group also changes the game's list.

| Tab | What you can do |
| --- | --- |
| Reputation | Track a faction, change its active status or toggle At War where allowed. |
| Skills | Check ranks, modifiers and skill descriptions. |
| PvP | Review seasonal progress, rank requirements and rewards. |
| Currency | Check balances and caps, and toggle backpack tracking for discovered currencies. |
| Statistics | Search categories and scroll through the recorded values for a category. |

## Spellbook

Open `/bazui tab spellbook`. Choose a school on the right or search all schools by spell name, school, or rank. Selecting a school clears the search. A pet tab appears when your pet has a spellbook.

Use the mouse wheel or footer arrows to turn pages. **All ranks** includes lower ranks and **Hide passives** removes passive abilities. Both filters apply to search results and leave the default spellbook settings alone.

Hover for the spell tooltip. Outside combat, drag a learned active spell onto an action bar. Shift-click to link a spell in chat with the default key bindings. Outside combat, click an active spell to cast it or a flyout to show its learned spells. Right-click an eligible pet spell to toggle autocast. Cooldown overlays show when spells will be ready.

## Professions

Open `/bazui tab professions` for an overview of both primary professions, Cooking, Fishing and First Aid. Each card uses the profession artwork from Forever and shows your rank, skill cap and any bonus points in green. Click a card to inspect a profession. Use the first side tab to return to the overview.

**Next Training** shows up to three offers for each primary profession and one for each secondary profession. Visit trainers to record visible offers and their prices for this character. The overview shows the last observed prices, which can change with discounts. Hover for level and prerequisite details. Green indicates a met skill requirement, red indicates an unmet requirement, and gold indicates a trainer restriction. When trainer data is missing, the next rank can appear with its source instead of a price. Book and quest milestones use the Forever data from BazGPS.

Click an ability to use it or drag its icon onto a bar. Crafting abilities on the overview open the recipe browser. Skills without crafting recipes have an ability view with spell descriptions. **Unlearn** opens the game's confirmation for a primary profession.

Choose a profession on the overview or side tabs to load recipes. BazUI remembers recipe IDs between sessions and checks learned status and materials live. If the list is missing, BazUI requests it from Forever with the original window temporarily transparent. After two seconds BazUI restores normal visibility even if loading stalls. If loading fails, use **Open Profession**. BazUI skips automatic requests during combat or while another profession window is open.

Click a category heading to collapse or expand it. Search by recipe name or category to reveal matches, including those in collapsed groups. Clear the search to restore the previous layout. **Filters** lets you view learned or unlearned recipes, narrow the list to favorites, tracked recipes or skill gains, and sort within categories by name, difficulty or craftable count.

Recipe colors show difficulty. Orange means optimal, yellow means medium, green means easy and gray means trivial. **Favorite** and **Track** use the game's lists. Shift-click a recipe, ability, result or material to link it in chat.

**Craftable** shows recipes with a positive craft count. You may still need a tool or workstation. Enter the number of crafts or use the minus and plus buttons to see the total yield and required materials. **Craft** submits that quantity. **Craft all** submits the maximum available regardless of the quantity field. Both check availability again when clicked. Use **Open Recipe** for targets, reagent choices and other complex recipes.

## Quests

Open `/bazui tab quests`. Choose **Active**, **All Quests**, **Uncompleted**, **Completed** or **Repeatable** on the right edge. Search by zone, quest title or exact quest ID. Select a zone and then a quest to read its details without opening a map.

Zone and world totals count one-time quests for your character. Repeatable quests, skipped alternatives and quests for other characters are excluded from progress. **Uncompleted** includes active and unfinished quests, even when their prerequisites are still outstanding. **All Quests** also shows locked entries. A quest ready for turn-in still counts as active.

Read objectives and the description on the parchment. Active quests show guaranteed rewards and choices separately above the action buttons. Hover over an item for its tooltip. Long reward lists scroll independently. Sharing requires a group and a shareable quest. The game asks for confirmation before abandonment. Click a linked quest to follow its chain, or click a blue start or turn-in location to set a waypoint using BazGPS or the game.

With BazQuest enabled, its journal shortcuts open this page. Shift-click a tracked quest to go directly to its details. Without BazQuest, the same journal is available through BazUI.

## Collections

Open `/bazui tab collections` to browse Mounts, Pets, Toys and Appearances. Heirlooms appear when the client enables them. Search by name, filter ownership and use the mouse wheel to turn pages. Some lists reflect filters already set in the game's journal.

Select a tile to preview it. Drag a model to rotate it. Use the controls below the preview to summon a mount or pet, use a toy or change favorites. Drag eligible entries onto an action bar. Uncollected mounts show acquisition instructions when available.

In **Appearances**, choose a class, select an equipment slot and filter by source. Weapon slots have a separate type menu. The footer shows progress for the selected category and across available categories when the client supplies totals.

## Guild

Open `/bazui tab guild` to see the roster. Search by character, class, rank or location. Switch between **All members** and **Online only**. Click a column heading to sort and click it again to reverse the order. Online members stay at the top.

Select a member to see their status, location and public note alongside the guild banner and message of the day. **Whisper** opens a chat draft for an online member. You send the message yourself.

With the appropriate permissions, use **Edit** on the roster for a public note or on Guild Information for the message of the day and guild description. If the text changes while you edit, reopen the editor to review the latest version.

Use the **Guild Information** side tab to read the guild description and see online and total counts by rank. Click a rank to see just its members. Clear the search box to return to the full roster.

Choose **Guild Chat** from the roster or the side tabs to read and send guild messages inside BazUI. Type your message and press Enter or click **Send**. Scroll up to read earlier messages. The game controls who can speak.

BazUI shows the latest 100 saved messages immediately. When the guild stream is available it fills in missing messages, including messages sent while you were offline that the server still provides. Scroll up for earlier messages in batches of 100 or click **Latest** to return to the conversation. You can still read saved messages when the stream is offline, subject to the game's chat restrictions.

**Settings → Guild chat** lets you keep 100 to 5,000 messages per character. The default is 5,000. BazUI records guild messages even when the window is closed. Officer chat is excluded. Changing guilds resets the history. Click **Clear history** and then **Confirm clear** within four seconds to erase your local copy and stop older messages from downloading again. This leaves the guild's server history intact.

**Guild Management** opens Blizzard’s Guild & Communities window for applications, permissions, logs, officer chat and Guild Finder. The roster, public notes, guild information and guild chat stay inside BazUI.

## Social

Open `/bazui tab social` or use `/bazui tab friends` for Friends and `/bazui tab groups` for Dungeon Finder.

Search WoW and Battle.net friends by name, character, class, realm, zone or friend note. The filter counts reflect your search. **Same zone** and **Within 5 levels** use online characters on your WoW version. Sharing a zone does not guarantee the same layer. **Favorites** uses your Battle.net favorites.

Select a friend to view their details. **Whisper** opens a draft. **Invite** uses the game's party controls and can change to **Request to Join** or **Suggest Invite**. Right-click a friend or use **More** for the game's contact menu. **Manage Friends** opens Blizzard's social controls and shows a pending request count when available. **Add Friend** uses Blizzard's behavior, which can add a friendly player you have targeted.

**Dungeon Finder** keeps your friends list on the left. On the right, **List** lets you choose roles, mark a listing as new-player friendly, choose a category and select activities. Choose a voice option for the listing. Click **Playstyle** to cycle through the choices. Leaders can update or remove an active listing. **Browse** filters by role and activity. Select a result to whisper its leader or invite an eligible solo player. **Who** searches for players by name, zone or level. Use **Filters** to narrow results by class, race and zone.

The arrow beside Close opens the original Blizzard panel for the current tab outside combat. In Dungeon Finder it follows List, Browse or Who. Use the original listing editor for protected comments and custom listings. Unsaved selections do not transfer. On Macros the arrow opens Blizzard’s macro editor.

**Raid** lists group members and lets leaders and assistants start a ready check. Leaders can convert a party to a raid. Use **Member options** for assistant and subgroup changes where permitted. **Chat Channels** lets you join a channel by name or leave the selected channel. **Quick Join** shows available activities and opens the relevant join prompt. The management buttons provide access to Blizzard's additional controls. The Raid and Chat Channels key bindings follow the panel keys setting. Forever may disable Raid or Quick Join.

## Calendar

Open `/bazui tab calendar` and select a date to view its agenda. The side tabs show invitations, holidays for the displayed month and current instance lockouts. **Today** returns to the current realm date. Choose **New event** to create a personal event using realm time. Right-click an invitation to respond or sign up where available. Select an event to open Blizzard's details. Use **Events & invitations** for advanced editing and guest management.

Hover over a day for its full agenda. Invitations appear in green, holidays in gold, and other events in blue. The gold line marks the selected date.

Choose **Clock & timers** on the right for realm and local time, alarm settings and a stopwatch. Enter minutes and seconds and select **Count down** to start a countdown. Timers keep running while the panel is closed until you pause, reset or reload. Use **Clock & alarm** to set the alarm time and message.

## Macros

Open `/bazui tab macros`. The older `/bazui tab utilities` command also works. **Account** and **Character** show the number of macros used and the limit for each. Search by name or command text.

Select a macro or choose **New macro**. Enter a name of up to 16 characters and up to 255 characters of commands. Search the icon grid by spell name, artwork name or numeric file ID. The picker includes other classes' trainer spells, so a mage can search for Sap. Shared icons can match several spell names. Artwork names come from the WoW community listfile and may differ from the name of a spell. Use the mouse wheel or page buttons to browse. Choose the question mark for automatic artwork.

**Save** writes the macro without executing it. **Cancel** discards your edits. A draft stays in memory while you change tabs, but a UI reload clears it. Drag a saved macro from the list or the large icon to an action bar. **Delete** requires a second click on **Confirm** within five seconds. Editing is disabled in combat.

## Legacy

Open `/bazui tab legacy`, use the Legacy key, or click the Legacy micro-menu button. The side tabs select Reward Track, Challenges and Legacy Tree.

Before unlock, each tab previews its purpose. The bar tracks character levels toward level 25. The game checks Legacy renown for access, so reaching 25 alone may leave the panel locked. Once Legacy unlocks, BazUI displays Blizzard's live pages and returns them to their original window when you leave the tab. Opening the live panel waits until combat ends.

## Panel shortcuts

Outside combat, your existing panel keys and supported micro-menu buttons open BazUI. Use the same shortcut again to close the current page. Character and Collections shortcuts select their corresponding subpages. The Group Finder key opens Social's Dungeon Finder. World Map, game settings and unfinished pages retain their normal controls.

Turn off key routing or micro-menu routing independently under **Options → AddOns → BazUI → Panel shortcuts**. BazUI uses temporary overrides and leaves saved key assignments unchanged.

## Extending BazUI

A compatible addon can declare `## OptionalDeps: BazUI` or `## Dependencies: BazUI` as appropriate and register a tab when BazUI is available.

```lua
BazUI:RegisterTab({
    id = "example-addon",
    name = "Example",
    icon = "Interface\\Icons\\INV_Misc_Book_09",
    order = 110,
    build = function(page, host)
        local label = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        label:SetPoint("CENTER")
        label:SetText("Example content")
    end,
})
```

Page builders run once when a tab is first selected. Tab IDs must be unique. Lower order values appear first, and additional tabs wrap as needed. `BazUI:OpenTab("example-addon")` opens a registered page.

A page builder can call `page:SetSideTabs({{id = "detail", title = "Details", icon = 134400}}, callback)` to register side tabs. The callback receives the page and side tab ID. Use `page:SetSideTabSelected(id)` and `page:SetSideTabEnabled(id, enabled, disabledTitle)` to synchronize an existing selector. Only the selected main page’s side tabs are visible.

BazLib is embedded through its shared sync script.

## Testing

Install Lupa with `python -m pip install lupa`, then run `python tests/run.py`. The suite uses Lua 5.1 and simulated game APIs. A compatible BazQuest checkout beside BazUI enables additional quest integration tests.
