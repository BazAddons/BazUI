-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazLib: the Quest Journal's data
--
-- Every quest the game has, from the QuestieDB addon, against what this
-- character has handed in, from the game itself. QuestieDB is read while
-- it is installed; none of its data is copied into an addon.
--
-- A quest is one of:
--   done        handed in
--   log         in the quest log now
--   open        not done yet and can still be done
--   skipped     can no longer be done: the other choice of a pair was
--               done, or the breadcrumb's destination quest was reached
--   other       for another race, class or profession
--   repeatable  dailies and other repeatable quests, never marked done
-- The counts only include quests that are done, in the log or open.
---------------------------------------------------------------------------
local addonName, private = ...
local database
local function QuestieDB()
    if not database and type(GetLibQuestieDB) == "function" then
        local ok, lib = pcall(GetLibQuestieDB, 6, addonName)
        if ok and lib and lib.Quest then database = lib end
    end
    return database
end

local Journal = { zones = {}, quests = {}, ready = false }
private.BazJournal = Journal
Journal.QuestieDB = QuestieDB

function Journal:Available() return Journal.QuestieDB() ~= nil end

---------------------------------------------------------------------------
-- Masks. Forever's race masks go past 32 bits, so no bit library here.
---------------------------------------------------------------------------

local function HasBit(mask, bit)
    return math.floor(mask / bit) % 2 == 1
end

local function Player()
    local raceID = select(3, UnitRace("player"))
    local classID = select(3, UnitClass("player"))
    local lib = Journal.QuestieDB()
    local raceMasks = lib and lib.Enum and lib.Enum.raceMaskById or {}
    local skills = {}
    if GetProfessions and GetProfessionInfo then
        for _, index in pairs({ GetProfessions() }) do
            local skillLine = select(7, GetProfessionInfo(index))
            if skillLine then skills[skillLine] = true end
        end
    end
    return {
        race = raceID and raceMasks[raceID],
        class = classID and 2 ^ (classID - 1),
        skills = skills,
        knowsSkills = next(skills) ~= nil or not GetProfessions,
    }
end

---------------------------------------------------------------------------
-- Zones: QuestieDB's support tables say which areas are subzones of
-- which, which are dungeons and which world map each sits on. The game's
-- map tree then names the continent.
---------------------------------------------------------------------------

-- QuestieDB keeps some of these as text ("return { [6170] = 12, ... }").
-- They're plain number pairs, so they're read as text, never run as code.
local function Table(value)
    if type(value) == "table" then return value end
    local result = {}
    if type(value) == "string" then
        for key, number in value:gmatch("%[%s*(%-?%d+)%s*%]%s*=%s*(%-?%d+)") do
            result[tonumber(key)] = tonumber(number)
        end
    end
    return result
end

local function Merge(into, ...)
    for i = 1, select("#", ...) do
        for k, v in pairs(Table((select(i, ...)))) do into[k] = v end
    end
    return into
end

local areas
local function Areas()
    if areas then return areas end
    areas = { parent = {}, uiMap = {}, dungeon = {}, alias = {} }
    local lib = Journal.QuestieDB()
    local support = lib and lib.Support and lib.Support.Get and lib.Support.Get("ZoneDB")
    if not support then return areas end
    local p = support.private or {}
    Merge(areas.parent, p.subZoneToParentZone, p.subZoneToParentZoneOverride)
    Merge(areas.uiMap, p.areaIdToUiMapId, p.areaIdToUiMapIdOverride)
    -- Dungeon quests can sit on one of the dungeon's other areas.
    for id, entry in pairs(type(p.dungeons) == "table" and p.dungeons or {}) do
        areas.dungeon[id] = true
        if type(entry) == "table" and type(entry[2]) == "table" then
            for _, alt in ipairs(entry[2]) do areas.alias[alt] = id end
        end
    end
    return areas
end

local function ZoneOf(zoneOrSort)
    if not zoneOrSort or zoneOrSort == 0 then return 0 end
    if zoneOrSort < 0 then return zoneOrSort end
    local a = Areas()
    local id = a.alias[zoneOrSort] or zoneOrSort
    for _ = 1, 6 do
        if a.dungeon[id] then break end
        local up = a.parent[id]
        if not up or up == id or up == 0 then break end
        id = a.alias[up] or up
    end
    return id
end
Journal.ZoneOf = ZoneOf

-- Quest categories that aren't places. The game has no call that names
-- them, so the common ones are spelled out; classes use the game's names.
local SORTS = {
    [-1] = "Epic", [-22] = "Seasonal", [-21] = "Hallow's End", [-23] = "Undercity",
    [-24] = "Herbalism", [-25] = "Battlegrounds", [-41] = "Day of the Dead",
    [-101] = "Fishing", [-121] = "Blacksmithing", [-181] = "Alchemy", [-182] = "Leatherworking",
    [-201] = "Engineering", [-221] = "Treasure Map", [-241] = "Tournament", [-264] = "Tailoring",
    [-284] = "Special", [-304] = "Cooking", [-324] = "First Aid", [-344] = "Legendary",
    [-364] = "Darkmoon Faire", [-365] = "Ahn'Qiraj War", [-366] = "Lunar Festival",
    [-367] = "Reputation", [-368] = "Invasion", [-369] = "Midsummer", [-370] = "Brewfest",
    [-373] = "Jewelcrafting", [-374] = "Noblegarden", [-375] = "Pilgrim's Bounty",
    [-376] = "Love is in the Air", [-378] = "Children's Week", [-398] = "Riding",
    [-402] = "Harvest Festival", [-404] = "Winter Veil", [-660] = "The High Order",
    [-666] = "Camping", [-676] = "Night Elf", [-1000] = "Special",
}
local CLASS_SORTS = {
    [-81] = "WARRIOR", [-82] = "SHAMAN", [-61] = "WARLOCK", [-141] = "PALADIN",
    [-161] = "MAGE", [-162] = "ROGUE", [-261] = "HUNTER", [-262] = "PRIEST",
    [-263] = "DRUID", [-372] = "DEATHKNIGHT", [-395] = "MONK",
}
local PROFESSION_SORTS = {
    [-24] = true, [-101] = true, [-121] = true, [-181] = true, [-182] = true, [-201] = true,
    [-264] = true, [-304] = true, [-324] = true, [-373] = true, [-398] = true,
}
local EVENT_SORTS = {
    [-21] = true, [-22] = true, [-41] = true, [-364] = true, [-365] = true, [-366] = true,
    [-368] = true, [-369] = true, [-370] = true, [-374] = true, [-375] = true, [-376] = true,
    [-378] = true, [-402] = true, [-404] = true,
}

-- Group order in the zone list.
Journal.GROUPS = {
    { key = "Eastern Kingdoms" }, { key = "Kalimdor" }, { key = "elsewhere", label = "Other lands" },
    { key = "dungeons", label = "Dungeons and raids" }, { key = "classes", label = "Class quests" },
    { key = "professions", label = "Professions" }, { key = "events", label = "World events" },
    { key = "other", label = "Other quests" },
}

local continentOf = {}
local function Continent(uiMapID)
    if not (uiMapID and uiMapID > 0 and C_Map and C_Map.GetMapInfo) then return nil end
    if continentOf[uiMapID] ~= nil then return continentOf[uiMapID] or nil end
    local id, name = uiMapID, false
    for _ = 1, 8 do
        local info = C_Map.GetMapInfo(id)
        if not info then break end
        if Enum and Enum.UIMapType and info.mapType == Enum.UIMapType.Continent then name = info.name; break end
        if not info.parentMapID or info.parentMapID == 0 then break end
        id = info.parentMapID
    end
    continentOf[uiMapID] = name
    return name or nil
end

local function ZoneInfo(zone)
    if zone < 0 then
        local class = CLASS_SORTS[zone]
        if class then
            local names = LOCALIZED_CLASS_NAMES_MALE or {}
            return names[class] or (class:sub(1, 1) .. class:sub(2):lower()), "classes", class
        end
        if PROFESSION_SORTS[zone] then return SORTS[zone], "professions" end
        if EVENT_SORTS[zone] then return SORTS[zone], "events" end
        return SORTS[zone] or "Other", "other"
    end
    if zone == 0 then return "Other", "other" end
    local name = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(zone)
    if not name or name == "" then name = "Area " .. zone end
    local a = Areas()
    if a.dungeon[zone] then return name, "dungeons" end
    local continent = Continent(a.uiMap[zone])
    if continent == "Eastern Kingdoms" or continent == "Kalimdor" then return name, continent end
    return name, "elsewhere"
end

---------------------------------------------------------------------------
-- Building the list. Reading thousands of quests takes a moment, so it
-- runs a slice per frame; onProgress(done, total) reports along the way.
---------------------------------------------------------------------------

local REPEATS = 4096 + 32768 + 65536 -- daily, weekly, monthly
local function Junk(name)
    return name:find("^%[") or name:find("^<") or name:find("UNUSED") or name:find("DEPRECATED")
end

local function Read(lib, id, player)
    local Q = lib.Quest
    local name = Q.name(id)
    if type(name) ~= "string" or name == "" or Junk(name) then return nil end
    local races, classes = Q.requiredRaces(id), Q.requiredClasses(id)
    local flags, special = Q.questFlags(id) or 0, Q.specialFlags(id) or 0
    local skill = Q.requiredSkill(id)
    local other = (races and races > 0 and player.race and not HasBit(races, player.race))
        or (classes and classes > 0 and player.class and not HasBit(classes, player.class))
        or (type(skill) == "table" and skill[1] and player.knowsSkills and not player.skills[skill[1]])
    return {
        id = id, name = name,
        level = Q.questLevel(id) or 0, requiredLevel = Q.requiredLevel(id) or 0,
        zone = ZoneOf(Q.zoneOrSort(id)),
        other = other and true or nil,
        repeatable = (special % 2 == 1 or math.floor(flags / 4096) % 2 == 1
            or math.floor(flags / 32768) % 2 == 1 or math.floor(flags / 65536) % 2 == 1) or nil,
        exclusive = Q.exclusiveTo(id),
        breadcrumbFor = Q.breadcrumbForQuestId(id),
        untilDone = Q.availableUntilCompleted(id),
    }
end
Journal.Read = Read

-- Keep links in both directions. Some records only name their prerequisite,
-- while others only name the follow-up. Build the index in the existing slices.
local function Link(before, after, from, to)
    if not from or not to or from <= 0 or to <= 0 or from == to then return end
    before[to] = before[to] or {}
    after[from] = after[from] or {}
    before[to][from], after[from][to] = true, true
end

local function IndexLinks(Q, id, before, after)
    if Q.nextQuestInChain then Link(before, after, id, Q.nextQuestInChain(id)) end
    for _, parent in ipairs(Q.preQuestSingle and Q.preQuestSingle(id) or {}) do
        Link(before, after, parent, id)
    end
    for _, parent in ipairs(Q.preQuestGroup and Q.preQuestGroup(id) or {}) do
        Link(before, after, parent, id)
    end
    for _, child in ipairs(Q.childQuests and Q.childQuests(id) or {}) do
        Link(before, after, id, child)
    end
end

-- Follow a single path in each direction. At a fork, offer the immediate
-- links together so parallel quests never look like consecutive steps.
function Journal:Chain(quest)
    local seen = { [quest.id] = true }
    local chain = { quest }
    local function Walk(edges, backwards)
        local current = quest
        while edges and edges[current.id] do
            local choices = {}
            for id in pairs(edges[current.id]) do
                if self.byID[id] and not seen[id] then
                    choices[#choices + 1] = self.byID[id]
                    seen[id] = true
                end
            end
            if #choices == 0 then return end
            if #choices > 1 then
                table.sort(choices, function(a, b) return a.id < b.id end)
                return choices
            end
            current = choices[1]
            if backwards then table.insert(chain, 1, current)
            else chain[#chain + 1] = current end
        end
    end
    local earlier = Walk(self.before, true)
    local later = Walk(self.after, false)
    return chain, earlier, later
end

function Journal:Build(onProgress, onDone)
    local lib = Journal.QuestieDB()
    if not lib then return false end
    if self.building then
        self.onProgress, self.onDone = onProgress, onDone
        return true
    end
    if self.ready then
        if onDone then onDone() end
        return true
    end
    self.building, self.onProgress, self.onDone = true, onProgress, onDone
    local ids = lib.Quest.GetAllIds()
    local player = Player()
    local quests, zones, byID = {}, {}, {}
    local before, after = {}, {}
    local index, total, SLICE = 0, #ids, 300

    local function Step()
        local last = math.min(index + SLICE, total)
        for i = index + 1, last do
            local ok, quest = pcall(Read, lib, ids[i], player)
            if ok and quest then
                quests[#quests + 1] = quest
                byID[quest.id] = quest
                pcall(IndexLinks, lib.Quest, quest.id, before, after)
                local zone = zones[quest.zone]
                if not zone then
                    local name, group, class = ZoneInfo(quest.zone)
                    zone = { id = quest.zone, name = name, group = group, class = class, quests = {} }
                    zones[quest.zone] = zone
                end
                zone.quests[#zone.quests + 1] = quest
            end
        end
        index = last
        if self.onProgress then self.onProgress(index, total) end
        if index < total then
            C_Timer.After(0, Step)
            return
        end
        for _, zone in pairs(zones) do
            table.sort(zone.quests, function(a, b)
                if a.level ~= b.level then return a.level < b.level end
                return a.name < b.name
            end)
        end
        self.quests, self.zones, self.byID = quests, zones, byID
        self.before, self.after = before, after
        self.building, self.ready = false, true
        self:Refresh()
        local done = self.onDone
        self.onProgress, self.onDone = nil, nil
        if done then done() end
    end
    Step()
    return true
end

---------------------------------------------------------------------------
-- Status: asked of the game each time, which is quick.
---------------------------------------------------------------------------

local function Done(id)
    return id and C_QuestLog.IsQuestFlaggedCompleted(id) and true or false
end

local function AnyDone(list)
    if type(list) ~= "table" then return false end
    for _, id in ipairs(list) do if Done(id) then return true end end
    return false
end

function Journal:Status(quest)
    if quest.repeatable then
        return C_QuestLog.GetLogIndexForQuestID(quest.id) and "log" or "repeatable"
    end
    if Done(quest.id) then return "done" end
    if C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(quest.id) then return "log" end
    if quest.other then return "other" end
    if AnyDone(quest.exclusive) or Done(quest.breadcrumbFor) or Done(quest.untilDone) then return "skipped" end
    return "open"
end

local COUNTED = { done = true, log = true, open = true }
Journal.COUNTED = COUNTED

-- Fills in each quest's status and each zone's done and total counts.
function Journal:Refresh()
    if not self.ready then return end
    local done, total = 0, 0
    for _, zone in pairs(self.zones) do
        zone.done, zone.total = 0, 0
        for _, quest in ipairs(zone.quests) do
            local status = self:Status(quest)
            quest.status = status
            if COUNTED[status] and not quest.repeatable then
                zone.total = zone.total + 1
                if status == "done" then zone.done = zone.done + 1 end
            end
        end
        done, total = done + zone.done, total + zone.total
    end
    self.done, self.total = done, total
end

---------------------------------------------------------------------------
-- Look up the requested end of a quest.
---------------------------------------------------------------------------

function Journal:Starter(quest, turnIn)
    local lib = Journal.QuestieDB()
    if not lib then return nil end
    local ok, startedBy = pcall(lib.Quest[turnIn and "finishedBy" or "startedBy"], quest.id)
    if not ok or type(startedBy) ~= "table" then return nil end
    local a = Areas()
    for kind, entity in ipairs({ lib.Npc, lib.Object }) do
        for _, id in ipairs(type(startedBy[kind]) == "table" and startedBy[kind] or {}) do
            local name = entity and entity.name and entity.name(id)
            local spawns = entity and entity.spawns and entity.spawns(id)
            local best
            for area, points in pairs(type(spawns) == "table" and spawns or {}) do
                local point = type(points) == "table" and points[1]
                if point and point[1] and point[1] >= 0 and a.uiMap[area] and a.uiMap[area] > 0 then
                    local spot = { name = name, area = area, uiMap = a.uiMap[area], x = point[1] / 100, y = point[2] / 100 }
                    if ZoneOf(area) == quest.zone then return spot end
                    best = best or spot
                end
            end
            if best then return best end
            if name then return { name = name } end
        end
    end
    return nil
end

-- Points BazGPS's arrow at the selected location, or sets the game's own map
-- pin when BazGPS isn't there. Returns the spot, or nil and why not.
function Journal:Navigate(quest, spot)
    if not (spot and spot.uiMap) then return nil, spot and spot.name end
    local title = ("%s (%s)"):format(spot.name or quest.name, quest.name)
    if BazGPS and BazGPS.AddWaypoint and BazGPS:AddWaypoint(spot.uiMap, spot.x, spot.y, title) then
        return spot
    end
    if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(spot.uiMap) then return nil, spot.name end
    if UiMapPoint and C_Map.SetUserWaypoint then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.uiMap, spot.x, spot.y))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        return spot
    end
    return nil, spot.name
end

---------------------------------------------------------------------------
-- Keeping counts current while the window is open.
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("QUEST_TURNED_IN")
events:RegisterEvent("QUEST_ACCEPTED")
events:RegisterEvent("QUEST_REMOVED")
events:SetScript("OnEvent", function()
    if not Journal.ready or Journal.pending then return end
    Journal.pending = true
    -- The game marks a quest done a moment after the event.
    C_Timer.After(0.5, function()
        Journal.pending = false
        Journal:Refresh()
        if Journal.OnChanged then Journal:OnChanged() end
    end)
end)
