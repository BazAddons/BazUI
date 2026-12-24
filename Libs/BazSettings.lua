-- SPDX-License-Identifier: MIT
-- Part of BazLib (github.com/BazAddons/BazLib). Edit it there, then run
-- sync.py to copy it into each addon; never edit an addon's copy.
-- A private, versioned copy per addon: no global singleton or required addon.
local _, private = ...
local Library = { version = 7 }
if private then private.BazSettings = Library end

---------------------------------------------------------------------------
-- The collapse icon: one look for everything that folds, in every addon
--
-- The game's own round button, as its quest log headers use it. A client
-- without that art gets the old plus and minus instead.
--   Library.CreateCollapseIcon(parent, size, collapsed) -> texture
--   Library.SetCollapseIcon(texture, collapsed)
-- The icon lights up while the mouse is over parent, when parent is a
-- button.
---------------------------------------------------------------------------
local COLLAPSE_EXPANDED = "common-button-collapseexpand-up"
local COLLAPSE_COLLAPSED = "common-button-collapseexpand-down"
local COLLAPSE_HOVER = "common-button-collapseexpand-hover"

local function HasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

function Library.SetCollapseIcon(texture, collapsed)
    local atlas = collapsed and COLLAPSE_COLLAPSED or COLLAPSE_EXPANDED
    if HasAtlas(atlas) then
        texture:SetAtlas(atlas)
    else
        texture:SetTexture(collapsed and "Interface\\Buttons\\UI-PlusButton-Up" or "Interface\\Buttons\\UI-MinusButton-Up")
    end
end

function Library.CreateCollapseIcon(parent, size, collapsed)
    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(size or 16, size or 16)
    if HasAtlas(COLLAPSE_HOVER) then
        local glow = parent:CreateTexture(nil, "HIGHLIGHT")
        glow:SetAtlas(COLLAPSE_HOVER)
        glow:SetAllPoints(icon)
        glow:SetBlendMode("ADD")
        icon.glow = glow
    end
    Library.SetCollapseIcon(icon, collapsed)
    return icon
end
local function DefaultTheme(options)
local Theme = {}
-- The saved font choices: a table, or a function that returns one (for
-- saved variables that do not exist yet when the theme is made).
local function FontSettings()
    local settings = options.fontSettings
    if type(settings) == "function" then settings = settings() end
    return settings
end
local function ReadFontValue(fn, fallback)
    local ok, value = pcall(fn)
    if ok and not (issecretvalue and issecretvalue(value)) then return value end
    return fallback
end
Theme.colors = {
    gold      = { 1.00, 0.82, 0.00, 1.00 },  -- headings, selected state (the |cffffd700 gold)
    goldSoft  = { 1.00, 0.84, 0.50, 1.00 },  -- names and labels on artwork
    goldDim   = { 0.62, 0.48, 0.20, 1.00 },  -- frame edges
    divider   = { 0.55, 0.42, 0.18, 0.60 },
    edge      = { 0.42, 0.33, 0.14, 0.60 },  -- one-pixel borders inside a panel

    bg        = { 0.04, 0.035, 0.03, 0.92 }, -- panel and toast interiors
    bgRaised  = { 0.10, 0.09, 0.07, 0.88 },  -- cards and rows
    bgHover   = { 0.17, 0.14, 0.09, 0.94 },

    text      = { 1.00, 0.96, 0.88, 1.00 },
    textSoft  = { 0.82, 0.76, 0.62, 1.00 },
    textMuted = { 0.60, 0.55, 0.45, 1.00 },

    -- Readings that mean something. A bar or a number takes one of
    -- these rather than a color of its own, so green means finished
    -- everywhere in the suite and amber always means running out.
    success   = { 0.45, 0.78, 0.48, 1.00 },  -- done, earned, collected
    caution   = { 0.95, 0.72, 0.20, 1.00 },  -- a window closing
    warn      = { 0.95, 0.50, 0.15, 1.00 },
    danger    = { 0.85, 0.30, 0.30, 1.00 },

    -- What rank a unit is. Borrowed from item quality, because that is a
    -- reading every player already has: blue is rare, purple is rarer,
    -- and red is the one that kills you. Elite takes gold rather than a
    -- quality color, since a gold dragon is what elite has always looked
    -- like.
    rankRare      = { 0.40, 0.68, 1.00, 0.85 },
    rankElite     = { 1.00, 0.78, 0.25, 0.85 },
    rankRareElite = { 0.70, 0.40, 1.00, 0.85 },
    rankBoss      = { 1.00, 0.35, 0.30, 0.90 },
}

local SHIPPED_FONT = "Interface\\AddOns\\" .. options.addonName .. "\\Skin\\Assets\\DORISBR.TTF"

-- The face in use. A skin can point this somewhere else; it is read
-- rather than copied, so read it through Theme.FontFile() or fresh each
-- time rather than taking a copy at load.
Theme.FONT_FILE = SHIPPED_FONT

local fontProbe, fontLoadable
-- Whether the client speaks a language our face has letters for.
local localeDrawable
-- The faces this client can draw with, worked out once.
local faceList

-- Whether the client can actually read the file. Fixed for the session.
-- Whether the client has this file and will draw with it.
--
-- Whether this client has that file and will draw with it.
--
-- Two ways it can say no, and both have to be caught. A file that is
-- simply missing *raises* - "Invalid font asset ... file not found" -
-- rather than reporting failure, so the call is guarded: asking whether
-- something is there should never be able to throw, and the whole point
-- of the custom font folder is that most people will not have put
-- anything in it. A file that exists but cannot be read leaves the probe
-- wearing its old face instead, which is what reading the face back
-- catches.
local function Loadable(path)
    if type(path) ~= "string" or path == "" then return false end
    fontProbe = fontProbe or CreateFont(options.addonName .. "SettingsFontProbe")
    if not pcall(fontProbe.SetFont, fontProbe, path, 12, "") then
        return false
    end
    local applied = fontProbe:GetFont()
    return (applied and applied:lower() == path:lower()) or false
end

function Theme.IsFontLoadable()
    if fontLoadable == nil then
        fontLoadable = Loadable(Theme.FONT_FILE)
    end
    return fontLoadable
end

-- A skin may bring a face of its own. Whether the client could read the
-- last one says nothing about this one, so that answer is thrown away
-- and asked again.
function Theme.SetFontFile(path)
    if type(path) ~= "string" or path == "" then path = SHIPPED_FONT end
    if path == Theme.FONT_FILE then return end
    Theme.FONT_FILE = path
    fontLoadable = nil
    localeDrawable = nil
    faceList = nil
    Theme.RefreshFontObjects()
end

---------------------------------------------------------------------------
-- The faces the game itself ships
--
-- Every client has several, and which file is which changes with the
-- language. Friz Quadrata is FRIZQT__.TTF on an English client and
-- FRIZQT___CYR.TTF on a Russian one; a Korean client has neither and
-- uses 2002.TTF. Offering the wrong file would hand somebody a face that
-- draws their own language as boxes, which is the whole complaint this
-- is answering.
--
-- So each face names a file per alphabet, and a client is only offered
-- the ones it has a file for. The first three are roles rather than
-- files - whatever this client uses for body text, for a unit's name and
-- for damage numbers - which makes them right everywhere without this
-- list having to know how. Read through _G because they are the game's
-- names, not ours, and a client that lacks one should get nil rather
-- than a lint error.
--
-- Everything is checked against the client before it is offered, so a
-- file that has moved or gone simply does not appear in the list.
---------------------------------------------------------------------------

local CJK_LOCALES = { koKR = true, zhCN = true, zhTW = true }

local function Alphabet()
    local locale = (GetLocale and GetLocale()) or "enUS"
    if CJK_LOCALES[locale] then return "cjk" end
    if locale == "ruRU" then return "cyrillic" end
    return "roman"
end

-- Arial Narrow is one file for both alphabets: Blizzard uses it for the
-- roman and the russian member of the same font family, so it carries
-- both. Morpheus and Skurri have a separate Cyrillic cut, and neither
-- has anything for CJK - those clients are offered the roles only, which
-- is honest, because that is all the game has for them either.
-- A font the player put there themselves.
--
-- One fixed name rather than a setting to type a name into: the folder
-- has a note in it saying what to call the file, and a path that is
-- always the same is one less thing to get wrong in a language the
-- person asking cannot necessarily read.
--
-- It is only offered if the client loaded it, which also means it will
-- not appear until the game has been restarted - fonts are read at
-- startup and a reload does not go back for them. The note says so.
local CUSTOM_FONT = "Interface\\AddOns\\" .. options.addonName .. "\\Fonts\\Custom.ttf"

local FACES = {
    { key = "custom", label = "Your own font", file = CUSTOM_FONT },
    { key = "baz",    label = options.addonName,        ours = true },
    { key = "game",   label = "Game default", role = "STANDARD_TEXT_FONT" },
    { key = "name",   label = "Unit names",   role = "UNIT_NAME_FONT" },
    { key = "damage", label = "Damage",       role = "DAMAGE_TEXT_FONT" },
    { key = "narrow", label = "Narrow",
      roman = "Fonts\\ARIALN.TTF",   cyrillic = "Fonts\\ARIALN.TTF" },
    { key = "morpheus", label = "Morpheus",
      roman = "Fonts\\MORPHEUS.TTF", cyrillic = "Fonts\\MORPHEUS_CYR.TTF" },
    { key = "skurri", label = "Skurri",
      roman = "Fonts\\skurri.ttf",   cyrillic = "Fonts\\skurri_CYR.ttf" },
}

local function FacePath(face)
    -- Ours is only on the list where it can be read at all: a client
    -- whose language it has no letters for is not offered it, which is
    -- the whole of what the old "use the BazUI font" tick box had to say
    -- on a Russian client anyway.
    if face.ours then
        return Theme.IsLocaleDrawable() and Theme.FONT_FILE or nil
    end
    if face.file then return face.file end
    if face.role then return _G[face.role] end
    return face[Alphabet()]
end

-- Whether the player's own font is there and loaded, for the font check
-- panel and for the fallback below.
function Theme.CustomFontFile()
    return Loadable(CUSTOM_FONT) and CUSTOM_FONT or nil
end

-- The faces this client can actually draw with, in order.
--
-- A face whose file is the one a face above it already named is left
-- out: on most clients the unit-name face and the damage face are the
-- same file as the default, and three entries reading the same is a
-- choice that is not one.
function Theme.FontFaces()
    if faceList then return faceList end

    faceList = {}
    local seen = {}
    for index = 1, #FACES do
        local face = FACES[index]
        local file = FacePath(face)
        if type(file) == "string" and file ~= "" and not seen[file:lower()]
            and Loadable(file) then
            seen[file:lower()] = true
            faceList[#faceList + 1] = {
                key = face.key, label = face.label, path = file,
            }
        end
    end
    return faceList
end

-- The choices for a font drop-down: the game's own plus every face above
-- (DorisPP only where it has the letters).
--   opts.gameLabel    the game font's label (default "Game default")
--   opts.prefix       put before each face's key, e.g. "face:"
--   opts.sharedMedia  also list LibSharedMedia fonts, keyed "lsm:<name>"
function Theme.FontChoices(opts)
    opts = opts or {}
    local prefix = opts.prefix or ""
    local values = { game = opts.gameLabel or "Game default" }
    for _, face in ipairs(Theme.FontFaces()) do
        -- The game's face is the "game" choice above.
        if face.key ~= "game" then
            values[prefix .. face.key] = face.key == "baz" and "DorisPP" or face.label
        end
    end
    local media = opts.sharedMedia and LibStub and LibStub("LibSharedMedia-3.0", true)
    if media then
        for _, name in ipairs(media:List("font") or {}) do
            -- DorisPP is already listed, from this addon's own copy.
            if not name:lower():gsub("%s", ""):find("dorispp", 1, true) then values["lsm:" .. name] = name end
        end
    end
    return values
end

-- The game's font first, then the rest by name: a drop-down's sorting.
function Theme.FontOrder(opts)
    local values, keys = Theme.FontChoices(opts), {}
    for key in pairs(values) do if key ~= "game" then keys[#keys + 1] = key end end
    table.sort(keys, function(a, b) return values[a]:lower() < values[b]:lower() end)
    table.insert(keys, 1, "game")
    return keys
end

-- The file for a font choice, or nil for the game's own. Given the text
-- to draw, a face that lacks its letters falls back to one that has them.
function Theme.FontPath(key, text, opts)
    if type(key) ~= "string" or key == "game" then return nil end
    if key:sub(1, 4) == "lsm:" then
        local media = LibStub and LibStub("LibSharedMedia-3.0", true)
        return media and media:Fetch("font", key:sub(5), true)
    end
    local prefix = opts and opts.prefix or ""
    if prefix ~= "" and key:sub(1, #prefix) == prefix then key = key:sub(#prefix + 1) end
    for _, face in ipairs(Theme.FontFaces()) do
        if face.key == key then
            if text and not Theme.CanDraw(text) then return Theme.FaceFor(text) end
            return face.path
        end
    end
    return text and Theme.FaceFor(text) or nil
end

-- Which face is wanted, as a key into the list above.
--
-- Before the list there was a tick box, and unticking it meant the
-- game's font. That answer is still honored for anyone who set it, so
-- an existing profile opens on the face it has always had.
local function ChosenKey()
    local settings = FontSettings()
    if settings and settings.fontFace then return settings.fontFace end
    if settings and settings.useFont == false then return "game" end
    return "baz"
end

-- The face to force, or nil for "leave every string with the face it
-- came with".
--
-- Nil is what the game default means here, and it is not the same as
-- naming the standard font: a mirrored font object keeps whatever
-- Blizzard gave it, which for a chat object or a damage number is not
-- the body face. Saying "the game's" should hand those back untouched
-- rather than flatten them all to one file.
function Theme.FaceOverride()
    local key = ChosenKey()
    if key == "game" then return nil end

    local faces = Theme.FontFaces()
    for index = 1, #faces do
        if faces[index].key == key then return faces[index].path end
    end
    return nil
end

-- Whether the face in use is our own, for the places that only want to
-- know that much.
function Theme.IsFontEnabled()
    return Theme.FaceOverride() == Theme.FONT_FILE
end

---------------------------------------------------------------------------
-- A language our face cannot spell
--
-- The per-string fallback further down is the right shape for a name:
-- one Chinese guild member in an English client is one string drawn in
-- another face, with everything around it unchanged.
--
-- It is the wrong shape for a Russian client. There every word in the
-- interface is Cyrillic - our own labels included, since they come from
-- the game's translations - and our face can draw none of it. Swapping
-- string by string would mean swapping all of them, so the honest answer
-- is not to use our face at all on that client.
--
-- Asked of the game's own words rather than of a list of locales,
-- because the real question is whether this face covers this alphabet,
-- and the face changes with the skin. Several words, and one of them
-- failing is enough: guessing "use the game's font" costs some style,
-- guessing the other way costs the interface.
---------------------------------------------------------------------------

-- Short, always translated, and on every client BazUI ships to. Read
-- through _G because they are the game's strings rather than ours.
local LOCALE_WORDS = {
    "CHARACTER", "SPELLBOOK", "GAMEOPTIONS_MENU",
    "INVENTORY_TOOLTIP", "COMBAT", "LOOT",
}

function Theme.IsLocaleDrawable()
    if localeDrawable ~= nil then return localeDrawable end

    localeDrawable = true
    for index = 1, #LOCALE_WORDS do
        local word = _G[LOCALE_WORDS[index]]
        if type(word) == "string" and word ~= "" and not Theme.CanDraw(word) then
            localeDrawable = false
            break
        end
    end
    return localeDrawable
end

-- The face to draw a string we are making from scratch, where there is
-- no existing face to leave alone.
function Theme.FontFile()
    return Theme.FaceOverride() or Theme.FallbackFontFile()
end

---------------------------------------------------------------------------
-- Text our face cannot draw
--
-- DorisPP holds 472 characters: ASCII, Latin-1, most of Latin Extended-A,
-- and a handful of punctuation and maths symbols. Read straight out of
-- the file's cmap, so this is what it has rather than what it ought to
-- have. No Cyrillic, no Greek beyond pi, nothing CJK.
--
-- Which is why a Chinese guild member's name came out as a row of boxes
-- while Blizzard's own panels showed it perfectly: the client's faces are
-- .slug vector fonts carrying the whole of Unicode, and ours is a TTF
-- with a Latin alphabet in it.
--
-- There is no font fallback in the API - a FontString gets one face - so
-- the choice has to be made per string, before the text is set.
---------------------------------------------------------------------------

local COVERAGE = {
    { 0x0020, 0x007E }, { 0x00A0, 0x0192 }, { 0x02C6, 0x02DD },
    { 0x03C0, 0x03C0 }, { 0x2013, 0x2044 }, { 0x20A3, 0x20A3 },
    { 0x2122, 0x2126 }, { 0x2202, 0x222B }, { 0x2248, 0x2248 },
    { 0x2260, 0x2265 }, { 0x25CA, 0x25CA }, { 0xF000, 0xF002 },
}

-- A skin may bring a face of its own, and we have no idea what is in it.
-- Assuming the Latin runs above is the safe guess: it is what nearly
-- every decorative face carries, and guessing low only ever costs a
-- string the game's font instead of the skin's.
local function Covered(cp)
    for i = 1, #COVERAGE do
        local range = COVERAGE[i]
        if cp >= range[1] and cp <= range[2] then return true end
    end
    return false
end

-- UTF-8 by hand: this client's Lua has no utf8 library, and a decoder
-- that only has to answer "is this one in the font" is a few lines.
-- A four byte sequence is past everything the face has, so its value
-- never needs working out.
local function CodepointAt(text, i)
    local b = text:byte(i)
    if not b then return nil end
    if b < 0x80 then return b, i + 1 end
    if b < 0xE0 then
        return (b % 0x20) * 0x40 + (text:byte(i + 1) or 0) % 0x40, i + 2
    end
    if b < 0xF0 then
        return (b % 0x10) * 0x1000
            + ((text:byte(i + 1) or 0) % 0x40) * 0x40
            + (text:byte(i + 2) or 0) % 0x40, i + 3
    end
    return 0x10000, i + 4
end

-- Whether our face can draw every character in this text.
--
-- Nearly everything the interface draws is plain ASCII, and that is one
-- pattern match away - so it is the first question asked, and usually
-- the only one.
-- Answered inside a guarded read, because the string may be one the
-- client will not let us look at: a unit's name is a secret string when
-- identity is restricted, and comparing it, searching it or walking its
-- bytes are all reads that raise. Every caller of SetText below is a
-- place a name can arrive, so guarding here covers all of them at once.
--
-- A string we are not allowed to inspect is assumed to need the fallback
-- face, which is the game's own and can draw anything. The worst that
-- costs is one name in a slightly different face; guessing the other way
-- costs the name itself, drawn as boxes.
function Theme.CanDraw(text)
    return ReadFontValue(function()
        if type(text) ~= "string" or text == "" then return true end
        if not text:find("[\128-\255]") then return true end

        local i = 1
        while true do
            local cp, nextI = CodepointAt(text, i)
            if not cp then return true end
            if not Covered(cp) then return false end
            i = nextI
        end
    end, false)
end

-- The switch. On unless it is turned off, like the face itself.
function Theme.IsFontFallbackEnabled()
    local settings = FontSettings()
    return not settings or settings.fontFallback ~= false
end

---------------------------------------------------------------------------
-- Borrowing a face that can actually spell it
--
-- "Use the game's font" is not one answer, because the game has no one
-- font. FRIZQT__.TTF on an English client has no Cyrillic in it: a
-- Russian name in an English client draws as boxes in Blizzard's own
-- face, which is exactly what it does in ours. Falling back to the body
-- font therefore fixed nothing for the case the fallback exists for.
--
-- The client does ship faces that cover those alphabets - they are what
-- it uses when it is *in* that language - so the file is chosen by what
-- the text is written in. Each candidate is probed before it is used, so
-- a client that has not got one simply moves down the list.
--
-- Checked on Forever enUS with /baz fonts: the right hand column of that
-- panel is this decision, and it was boxes for Cyrillic, Greek, Hangul
-- and CJK before this existed.
---------------------------------------------------------------------------

local SCRIPT_FACES = {
    cyrillic = {
        "Fonts\\FRIZQT___CYR.TTF", "Fonts\\MORPHEUS_CYR.TTF",
        "Fonts\\skurri_CYR.ttf", "Fonts\\ARIALN.TTF",
    },
    -- Arial Narrow is the only face the client ships that carries
    -- Greek, and it may not on every build - if it does not, this
    -- draws the same boxes the body font did, which is no worse.
    greek = { "Fonts\\ARIALN.TTF" },

    -- Korean, then the two Chinese cuts: all of them carry the CJK
    -- ideographs, and Hangul only lives in the first.
    hangul = { "Fonts\\2002.TTF", "Fonts\\2002B.TTF" },
    cjk    = {
        "Fonts\\ARKai_T.ttf", "Fonts\\ARHei.ttf",
        "Fonts\\blei00d.TTF", "Fonts\\2002.TTF",
    },
}

-- Which alphabet a string is in, judged by the first character our own
-- face cannot draw - that being the character the fallback exists for.
local function ScriptOf(text)
    return ReadFontValue(function()
        if type(text) ~= "string" then return nil end
        local i = 1
        while true do
            local cp, nextI = CodepointAt(text, i)
            if not cp then return nil end
            if not Covered(cp) then
                if cp >= 0x0400 and cp <= 0x052F then return "cyrillic" end
                if cp >= 0x0370 and cp <= 0x03FF then return "greek" end
                if cp >= 0x1100 and cp <= 0x11FF then return "hangul" end
                if cp >= 0xAC00 and cp <= 0xD7AF then return "hangul" end
                if cp >= 0x3040 and cp <= 0x30FF then return "cjk" end
                if cp >= 0x3400 then return "cjk" end
                return nil
            end
            i = nextI
        end
    end, nil)
end

local scriptFaceCache = {}

-- The best face this client has for that alphabet, or nil to leave the
-- decision to the body font.
local function ScriptFace(script)
    if not script then return nil end
    local cached = scriptFaceCache[script]
    if cached ~= nil then return cached or nil end

    local found = false
    for _, file in ipairs(SCRIPT_FACES[script] or {}) do
        if Loadable(file) then found = file break end
    end
    scriptFaceCache[script] = found
    return found or nil
end

-- What this client would use for a string in that alphabet, or nil for
-- "nothing better than the body font". For the font check panel.
function Theme.ScriptFaceFor(text)
    return ScriptFace(ScriptOf(text))
end

-- The game's face to use where ours is not used: because the player
-- picked another, because our face cannot spell the string, or because
-- it cannot spell the language.
function Theme.FallbackFontFile()
    -- A game face already spells everything, so if that is what was
    -- chosen there is nothing to borrow and it answers for itself.
    local chosen = Theme.FaceOverride()
    if chosen and chosen ~= Theme.FONT_FILE then return chosen end
    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

-- The face to draw a particular string in.
function Theme.FaceFor(text)
    local ours = Theme.FontFile()
    if not Theme.IsFontFallbackEnabled() then return ours end
    if Theme.CanDraw(text) then return ours end

    -- Somebody who went to the trouble of supplying a font supplied it
    -- for the alphabet they read, so it is asked before the client's
    -- own - unless it is already the face in use, in which case it has
    -- just failed to draw this and there is no sense asking twice.
    local custom = Theme.CustomFontFile()
    if custom and custom ~= ours then return custom end

    return ScriptFace(ScriptOf(text)) or Theme.FallbackFontFile()
end

-- Set a string's text in a face that can draw it.
--
-- A drop-in for SetText: the size and flags come off whatever the string
-- is already wearing, so nothing about how it looks changes - except
-- that the characters appear.
--
-- The face it was wearing is remembered rather than assumed, so a string
-- goes back to exactly what it had once it holds something drawable
-- again. The one thing that cannot be put back is a font *object* link:
-- SetFont on a string overrides the object, and there is no way to ask
-- which object it was. A string that swapped once therefore stops
-- following later edits to that object, which is a smaller price than
-- drawing boxes.
-- Put the string in a face that can draw this text, and leave the text
-- itself alone.
--
-- Separate from SetText because some text is never handed over as a
-- string: a bar showing a secret health value formats it inside the
-- widget, and all we have to judge by is the format, which is where the
-- unit's name sits.
function Theme.EnsureFace(fontString, text)
    if not fontString or not fontString.GetFont then return end

    local have, size, flags = fontString:GetFont()
    if not have then return end

    if not Theme.CanDraw(text) and Theme.IsFontFallbackEnabled() then
        if not fontString._bazFaceBefore then
            fontString._bazFaceBefore = have
            fontString:SetFont(Theme.FaceFor(text), size, flags)
        end
    elseif fontString._bazFaceBefore then
        fontString:SetFont(fontString._bazFaceBefore, size, flags)
        fontString._bazFaceBefore = nil
    end
end

function Theme.SetText(fontString, text)
    if not fontString then return end
    text = text or ""
    Theme.EnsureFace(fontString, text)
    fontString:SetText(text)
end

-- Blizzard's font objects, mirrored in our face.
--
-- Code that calls SetFontObject(GameFontNormal) can't take a file the
-- way SetFont does, so ask for Theme.FontObject("GameFontNormal") and
-- get an object with the same size, flags, color and justification,
-- drawn in the suite's face. The object is shared and edited in place,
-- so every string using it follows when the switch changes: flipping
-- it calls RefreshFontObjects and the text redraws with no reload.
local fontObjects = {}
local fontRecipes = {}

-- Built once per recipe and edited in place from then on. The key is the
-- Blizzard name, plus the tint where there is one, so two buttons asking
-- for the same small white text share one object and a third asking for
-- it in red gets its own.
local function BuildFontObject(key, blizzardName, color)
    local base = _G[blizzardName]
    if not base then return nil end

    local obj = fontObjects[key]
    if not obj then
        obj = CreateFont(options.addonName .. "Settings" .. key:gsub("%W", ""))
        fontObjects[key] = obj
        fontRecipes[key] = { name = blizzardName, color = color }
    end

    local baseFace, size, flags = base:GetFont()
    local face = Theme.FaceOverride() or baseFace
    obj:SetFont(face, size or 12, flags or "")
    if color then
        obj:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    else
        obj:SetTextColor(base:GetTextColor())
    end
    obj:SetShadowColor(base:GetShadowColor())
    obj:SetShadowOffset(base:GetShadowOffset())
    local h, v = base:GetJustifyH(), base:GetJustifyV()
    if h then obj:SetJustifyH(h) end
    if v then obj:SetJustifyV(v) end
    return obj
end

function Theme.FontObject(blizzardName)
    return BuildFontObject(blizzardName, blizzardName, nil)
end

-- The same mirror in a color of its own. Text on a button cannot be
-- tinted with SetTextColor, because the button puts its font object back
-- whenever its state changes and takes the object's color with it - so a
-- button that wants red text needs a red font object, not a red string.
function Theme.TintedFontObject(blizzardName, color)
    if not color then return Theme.FontObject(blizzardName) end
    local key = ("%s:%02x%02x%02x"):format(blizzardName,
        math.floor((color[1] or 0) * 255 + 0.5),
        math.floor((color[2] or 0) * 255 + 0.5),
        math.floor((color[3] or 0) * 255 + 0.5))
    return BuildFontObject(key, blizzardName, color)
end

-- CreateFontString names a Blizzard font object to inherit from, which
-- can't be a mirror; this makes the string and points it at one.
function Theme.FontString(parent, layer, blizzardName, sublevel)
    local fs = parent:CreateFontString(nil, layer, nil, sublevel)
    local obj = Theme.FontObject(blizzardName)
    if obj then fs:SetFontObject(obj) end
    return fs
end

---------------------------------------------------------------------------
-- Text on a button
--
-- A button does not simply draw its font string: it holds a normal, a
-- highlight and a disabled font object and puts the right one back on
-- the string every time its state changes. UIPanelButtonTemplate's
-- normal font is GameFontNormalOutline - yellow, twelve point - so a
-- button fonted by reaching for GetFontString() and setting the object
-- there looks right until the first hover, and from then on wears
-- Blizzard's yellow and stays there.
--
-- So font the button, not the string. One face serves both resting and
-- hovered: the highlight texture already says the mouse is over it, and
-- text that changes size under the cursor reads as a fault.
---------------------------------------------------------------------------

Theme.BUTTON_FONT = "GameFontHighlightSmall"

-- The colors button text comes in. A style at the call site rather than
-- three numbers, so every destructive button in the suite is the same
-- red and changing that red is one edit.
Theme.BUTTON_STYLES = {
    danger  = { 1.00, 0.45, 0.45 },
    primary = Theme.colors.gold,
}

-- Font object names come in a Normal / Highlight / Disable set around a
-- shared prefix and suffix, so the gray sibling of a face can be worked
-- out rather than asked for.
local FONT_ROLES = { "Normal", "Highlight", "Disable" }

local function DisabledSibling(blizzardName)
    for _, role in ipairs(FONT_ROLES) do
        local prefix, suffix = blizzardName:match("^(.-)" .. role .. "(.*)$")
        if prefix then
            local sized = prefix .. "Disable" .. suffix
            if _G[sized] then return sized end
            local plain = prefix .. "Disable"
            if _G[plain] then return plain end
            return nil
        end
    end
end

function Theme.SetButtonFont(button, blizzardName, color)
    if not (button and button.SetNormalFontObject) then return end
    blizzardName = blizzardName or Theme.BUTTON_FONT

    local face = Theme.TintedFontObject(blizzardName, color)
    if not face then return end

    local grayName = DisabledSibling(blizzardName)
    local gray = grayName and Theme.FontObject(grayName) or face

    button:SetNormalFontObject(face)
    button:SetHighlightFontObject(face)
    button:SetDisabledFontObject(gray)

    -- Those are only read when the state changes, so put the resting one
    -- on the string now instead of waiting for the first hover.
    local fs = button:GetFontString()
    if fs then fs:SetFontObject(face) end
end

-- The one way to make a push button.
--
--   Theme.CreateButton(parent, { text = "Save", width = 80, height = 22 })
--   Theme.CreateButton(row, { text = "Remove", style = "danger" })
--
-- Size and anchors are left to the caller where it is easier to read
-- them beside the rest of the layout; what the factory guarantees is
-- that the text is in the suite's face and stays there.
function Theme.CreateButton(parent, opts)
    opts = opts or {}
    local button = CreateFrame("Button", opts.name, parent,
        opts.template or "UIPanelButtonTemplate")
    if opts.width and opts.height then button:SetSize(opts.width, opts.height) end
    if opts.text then button:SetText(opts.text) end
    Theme.SetButtonFont(button, opts.font or Theme.BUTTON_FONT,
        opts.color or (opts.style and Theme.BUTTON_STYLES[opts.style]))
    if opts.onClick then button:SetScript("OnClick", opts.onClick) end
    return button
end


function Theme.RefreshFontObjects()
    for key, recipe in pairs(fontRecipes) do BuildFontObject(key, recipe.name, recipe.color) end
end
local function SetColor(fn, c)
    fn(c[1], c[2], c[3], c[4] or 1)
end

---------------------------------------------------------------------------
-- Flat panel (the tooltip treatment)
--
-- A solid interior and a one-pixel gold edge: the quiet chrome the
-- tooltips wear (Theme.ApplyTooltipFrame below builds the same thing in
-- a child frame, which GameTooltip needs because it manages its own
-- regions). Panels of our own can take it directly. Any backdrop the
-- frame already has is cleared so the two treatments never stack.
---------------------------------------------------------------------------

function Theme.ApplyFlatPanel(frame, bgColor, edgeColor)
    if frame.GetBackdrop and frame:GetBackdrop() then frame:SetBackdrop(nil) end

    local art = frame._bazFlatPanel
    if not art then
        art = { edges = {} }
        art.bg = frame:CreateTexture(nil, "BACKGROUND", nil, -7)
        art.bg:SetAllPoints(frame)
        for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
            local edge = frame:CreateTexture(nil, "BORDER", nil, 7)
            if side == "TOP" or side == "BOTTOM" then
                edge:SetPoint(side .. "LEFT", frame, side .. "LEFT")
                edge:SetPoint(side .. "RIGHT", frame, side .. "RIGHT")
                edge:SetHeight(1)
            else
                edge:SetPoint("TOP" .. side, frame, "TOP" .. side, 0, -1)
                edge:SetPoint("BOTTOM" .. side, frame, "BOTTOM" .. side, 0, 1)
                edge:SetWidth(1)
            end
            art.edges[#art.edges + 1] = edge
        end
        frame._bazFlatPanel = art
    end

    art.bgColor   = bgColor or Theme.colors.bg
    art.edgeColor = edgeColor or Theme.colors.goldDim
    Theme.SetFlatPanelAlpha(frame)
    art.bg:Show()
    for _, edge in ipairs(art.edges) do edge:Show() end
end

-- Recolor a flat panel's interior without rebuilding it (hover states,
-- an opacity slider). Silently does nothing on a frame that never had
-- ApplyFlatPanel, so callers can stay simple.
function Theme.SetFlatPanelColor(frame, bgColor, alpha)
    local art = frame._bazFlatPanel
    if not art then return end
    local c = bgColor or Theme.colors.bg
    art.bgColor = { c[1], c[2], c[3], alpha or c[4] or 1 }
    Theme.SetFlatPanelAlpha(frame)
end

-- Fade the interior and the edge independently, keeping both colors.
-- Pass nothing to redraw at the colors' own alpha; the drawer tweens
-- these two as it fades in and out.
function Theme.SetFlatPanelAlpha(frame, bgAlpha, edgeAlpha)
    local art = frame._bazFlatPanel
    if not art then return end
    local b, e = art.bgColor or Theme.colors.bg, art.edgeColor or Theme.colors.goldDim
    art.bg:SetColorTexture(b[1], b[2], b[3], bgAlpha or b[4] or 1)
    for _, edge in ipairs(art.edges) do
        edge:SetColorTexture(e[1], e[2], e[3], edgeAlpha or e[4] or 0.8)
    end
end

---------------------------------------------------------------------------
-- Insets
--
-- The sunken marble panel the game puts inside a window - the bag, the
-- bank, the quest log, the talents. InsetFrameTemplate where the client
-- has it, the flat panel where it does not, so a window built on this
-- is made of the client's own parts wherever they exist. The marble is
-- tinted down so what sits on it reads; opts.tint says how far.
---------------------------------------------------------------------------

local INSET_TINT = 0.55

function Theme.AutoFadeScrollBar(bar, scrollFrame, opts)
    if not bar then return end
    opts = opts or {}
    local hold    = opts.hold or 1.1     -- seconds at full alpha after activity
    local fadeOut = opts.fade or 0.45    -- seconds to fade away
    local fadeIn  = opts.fadeIn or 0.12

    local awakeUntil = 0
    local function Wake()
        awakeUntil = GetTime() + hold
    end
    bar.Wake = Wake

    if scrollFrame then
        scrollFrame:HookScript("OnMouseWheel", Wake)
        scrollFrame:HookScript("OnVerticalScroll", Wake)
        scrollFrame:HookScript("OnScrollRangeChanged", Wake)
    end
    bar:HookScript("OnMouseWheel", Wake)
    bar:HookScript("OnMouseDown", Wake)
    bar:HookScript("OnShow", Wake)

    -- The tween lives on a frame of its own rather than on the bar's own
    -- OnUpdate, which belongs to Blizzard's scroll bar template.
    local driver = CreateFrame("Frame", nil, bar)
    driver:SetScript("OnUpdate", function(_, elapsed)
        local scrollable = true
        if scrollFrame and scrollFrame.GetVerticalScrollRange then
            scrollable = (scrollFrame:GetVerticalScrollRange() or 0) > 1
        end

        local target = 0
        if scrollable then
            -- The cursor resting on the bar counts as still scrolling.
            if bar:IsMouseOver() then Wake() end
            if GetTime() < awakeUntil then target = 1 end
        end

        local alpha = bar:GetAlpha() or 0
        if target > alpha then
            bar:SetAlpha(math.min(target, alpha + elapsed / fadeIn))
        elseif target < alpha then
            bar:SetAlpha(math.max(target, alpha - elapsed / fadeOut))
        end
    end)
    bar._bazFadeDriver = driver

    bar:SetAlpha(0)
    return bar
end
function Theme.SetDropdownText(button, text)
    if not button then return end
    text = text or ""
    if button.SetDefaultText then button:SetDefaultText(text) end
    if button.OverrideText  then button:OverrideText(text)  end
end
return Theme
end

-- A theme of the addon's own, to build on: BazBars adds its rings, round
-- buttons and bar chrome to one, then hands it back to Install.
--   options.addonName, options.fontSettings (table or function)
function Library.NewTheme(options) return DefaultTheme(options) end

-- Check once at drag start. Releasing Shift before mouse-up must still
-- finish and save the move. Pass a title frame only when its whole body
-- receives drags. Dedicated handles and titleless objects need no bounds.
function Library.CanMoveWindow(locked, titleFrame)
    if not locked then return true end
    if not IsShiftKeyDown or not IsShiftKeyDown() then return false end
    if not titleFrame then return true end
    local top = titleFrame:GetTop()
    if not top then return false end
    local _, y = GetCursorPosition()
    local offset = top - y / titleFrame:GetEffectiveScale()
    return offset >= 0 and offset <= 25
end

function Library:Install(host, options)
    assert(host and options and options.addonName, "BazSettings requires an addon host and name")
    if host._bazSettingsVersion then return host end
    host._bazSettingsVersion = self.version
    local BazUI = host
    host.CanMoveWindow = Library.CanMoveWindow
    host.Skin = host.Skin or {}
    host.Skin.Theme = options.theme or DefaultTheme(options)

if not host.SetArrowTexture then
local ARROW_FILE = "Interface\\Buttons\\ActionBarFlyoutButton"

-- The arrow's corner of the sheet, pointing up.
local AL, AR = 0.625, 0.984375
local AT, AB = 0.7421875, 0.828125

local ARROW_COORDS = {
    UP    = { AL, AT, AL, AB, AR, AT, AR, AB },
    DOWN  = { AL, AB, AL, AT, AR, AB, AR, AT },
    LEFT  = { AR, AT, AL, AT, AR, AB, AL, AB },
    RIGHT = { AL, AB, AR, AB, AL, AT, AR, AT },
}

-- Twice as wide as it is deep, which is the shape the art is drawn in.
BazUI.ARROW_LENGTH = 26

-- Point a texture, and size it to match. Hands back the width and height
-- it took, for a caller that has to make room for it.
function BazUI.SetArrowTexture(tex, direction, length)
    if not tex then return 0, 0 end

    -- Named in any case the caller likes. A direction that does not
    -- match falls back to up, which used to happen silently and drew two
    -- up arrows where an up and a down were wanted.
    direction = type(direction) == "string" and direction:upper() or "UP"
    direction = ARROW_COORDS[direction] and direction or "UP"
    length = length or BazUI.ARROW_LENGTH
    local depth = length / 2

    local sideways = (direction == "LEFT" or direction == "RIGHT")
    local w, h = length, depth
    if sideways then w, h = depth, length end

    tex:SetTexture(ARROW_FILE)
    tex:SetTexCoord(unpack(ARROW_COORDS[direction]))
    -- The art is already the color it should be; tinting it only ever
    -- made it darker, since a texture's color multiplies its vertex
    -- color and gray art cannot be brightened into gold.
    tex:SetVertexColor(1, 1, 1)
    tex:SetSize(w, h)
    return w, h
end


end

do -- Core/TabStrip.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI: TabStrip
--
-- Every row of tabs in the addon. One API, the same one Blizzard's
-- TabSystemTemplate exposes, which Classic-family clients ship in source
-- but do not load; code written against either works against this:
--
--   strip:AddTab(label) -> tabID          strip.tabs[tabID]
--   strip:SetTab(tabID, isUserAction)     strip.selectedTabID
--   strip:SetTabSelectedCallback(fn)      fn(tabID, isUserAction)
--   strip:SetTabVisuallySelected(tabID)   strip:MarkDirty()
--   strip:ClearTabs()                     strip:GetTab(tabID)
--   strip.minTabWidth / strip.maxTabWidth
--   tab:Init(tabID, text)  tab:SetTabSelected(bool)  tab.isSelected
--   tab:GetTabID()         tab.layoutIndex  tab.ignoreInLayout
--
-- Layout follows HorizontalLayoutFrame rules: every shown child with a
-- layoutIndex is placed in that order (so a drag placeholder frame slots
-- in like a tab), children flagged ignoreInLayout are skipped, and the
-- strip sizes itself to its content.
--
-- Three looks, chosen with opts.style:
--
--   "panel"      A square plate with a gold accent along its top
--                along the top of the selected tab. Tabs that sit above
--                a page: the options canvas, the chat dock.
--   "underline"  Text alone, the selected one bright over a gold rule.
--
--   "raised"     The talents window's own tabs: a full plate, and the
--                chosen one lit gold with dark text rather than capped
--                with a line. For two or three tabs that ARE the page.
--                Tabs inside a panel: the notification center.
--
-- Colors come from the shared theme, so a tab reads like everything
-- else in the suite.
---------------------------------------------------------------------------

local Theme = BazUI.Skin.Theme

local DEFAULT_SPACING = 2
local UNDERLINE_PAD   = 16
local UNDERLINE_H     = 2

local function HasTemplate(name)
    return C_XMLUtil and C_XMLUtil.GetTemplateInfo and C_XMLUtil.GetTemplateInfo(name) ~= nil
end

local function SetTexColor(tex, c)
    tex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
end

---------------------------------------------------------------------------
-- The "panel" look
--
-- A square plate with the accent line capping it. Blizzard's own tab
-- art is rounded at the top corners, so a straight line across it left
-- a notch at each end; drawing the plate ourselves means the line meets
-- the corners and the tab matches the flat chrome everywhere else.
-- The plate also gives a hit target that reads over the game world,
-- which is why the chat dock uses this rather than the underline.
---------------------------------------------------------------------------

local PANEL_TEXT_PAD = 24
local PANEL_ACCENT_H = 2

local Panel = {}

function Panel.Create(strip)
    local tab = CreateFrame("Button", nil, strip)
    tab:SetHeight(strip.tabHeight or 26)

    tab.bg = tab:CreateTexture(nil, "BACKGROUND", nil, -2)
    tab.bg:SetAllPoints()

    tab.accent = tab:CreateTexture(nil, "BACKGROUND", nil, -1)
    tab.accent:SetHeight(PANEL_ACCENT_H)
    tab.accent:SetPoint("TOPLEFT")
    tab.accent:SetPoint("TOPRIGHT")

    tab.Text = Theme.FontString(tab, "OVERLAY", strip.tabFont or "GameFontNormal")
    tab.Text:SetPoint("CENTER", 0, -1)
    -- A label longer than its plate is cut short, not let run into the
    -- next plate: "Empty Reagent Slo" over "Empty Keyring Slots" was
    -- what it looked like when the plate was clamped and the text not.
    tab.Text:SetWordWrap(false)

    tab:HookScript("OnEnter", function(self)
        if not self.isSelected then self.Text:SetTextColor(unpack(Theme.colors.gold)) end
    end)
    tab:HookScript("OnLeave", function(self)
        Panel.SetSelected(self, self.isSelected)
    end)
    return tab
end

function Panel.Init(tab, text, strip)
    tab.Text:SetWidth(0)
    tab.Text:SetText(text or "")
    local pad = strip.textPad or PANEL_TEXT_PAD
    local w = (tab.Text:GetStringWidth() or 0) + pad
    local width = math.max(strip.minTabWidth or 60, math.min(strip.maxTabWidth or 120, w))
    tab:SetWidth(width)
    tab:SetHeight(strip.tabHeight or 26)
    tab.Text:SetWidth(width - math.min(pad, 12))
end

function Panel.SetSelected(tab, selected)
    SetTexColor(tab.bg, selected and Theme.colors.bgRaised or Theme.colors.bg)
    SetTexColor(tab.accent, selected and Theme.colors.gold or Theme.colors.divider)
    tab.Text:SetTextColor(unpack(selected and Theme.colors.text or Theme.colors.textMuted))
end

---------------------------------------------------------------------------
-- The "raised" look
--
-- The tab the talents window wears above its tree: a full plate, and the
-- chosen one lit rather than merely capped. Where "panel" says which is
-- selected with a line along the top, this says it with the whole tab -
-- which is what you want when the tabs ARE the page rather than a filter
-- on it, and there are only two or three of them.
--
-- The lit tab takes dark text, because gold on gold is not text.
---------------------------------------------------------------------------

local RAISED_TEXT_PAD = 30

local Raised = {}

-- The selected tab wears the color of whatever it is a tab OF, which
-- the strip is told with opts.tabFill. Left alone it takes the panel
-- color, which is right for most things.
local function RaisedFill(strip, selected)
    if not selected then return Theme.colors.bg end
    return strip.tabFill or Theme.colors.bgRaised
end

function Raised.Create(strip)
    local tab = CreateFrame("Button", nil, strip)
    tab:SetHeight(strip.tabHeight or 28)

    tab.bg = tab:CreateTexture(nil, "BACKGROUND", nil, -3)
    tab.bg:SetAllPoints()

    -- Four edges kept apart rather than a ring, because the bottom one
    -- is the whole point: the selected tab loses it and runs into the
    -- panel below, so the two read as one shape. With the bottom edge
    -- left on, every tab is a button sitting on a list.
    tab.edgeTop = tab:CreateTexture(nil, "BACKGROUND", nil, -2)
    tab.edgeTop:SetHeight(1)
    tab.edgeTop:SetPoint("TOPLEFT")
    tab.edgeTop:SetPoint("TOPRIGHT")

    tab.edgeBottom = tab:CreateTexture(nil, "BACKGROUND", nil, -2)
    tab.edgeBottom:SetHeight(1)
    tab.edgeBottom:SetPoint("BOTTOMLEFT")
    tab.edgeBottom:SetPoint("BOTTOMRIGHT")

    tab.edgeLeft = tab:CreateTexture(nil, "BACKGROUND", nil, -2)
    tab.edgeLeft:SetWidth(1)
    tab.edgeLeft:SetPoint("TOPLEFT")
    tab.edgeLeft:SetPoint("BOTTOMLEFT")

    tab.edgeRight = tab:CreateTexture(nil, "BACKGROUND", nil, -2)
    tab.edgeRight:SetWidth(1)
    tab.edgeRight:SetPoint("TOPRIGHT")
    tab.edgeRight:SetPoint("BOTTOMRIGHT")

    -- The gold cap, which is what says "this one" now that the fill is
    -- doing the joining rather than the shouting.
    tab.accent = tab:CreateTexture(nil, "BACKGROUND", nil, -1)
    tab.accent:SetHeight(2)
    tab.accent:SetPoint("TOPLEFT")
    tab.accent:SetPoint("TOPRIGHT")

    tab.Text = Theme.FontString(tab, "OVERLAY", strip.tabFont or "GameFontNormal")
    tab.Text:SetPoint("CENTER", 0, 0)
    tab.Text:SetWordWrap(false)

    tab:HookScript("OnEnter", function(self)
        if not self.isSelected then
            self.Text:SetTextColor(unpack(Theme.colors.gold))
        end
    end)
    tab:HookScript("OnLeave", function(self)
        Raised.SetSelected(self, self.isSelected)
    end)
    return tab
end

function Raised.Init(tab, text, strip)
    tab.strip = strip
    tab.Text:SetWidth(0)
    tab.Text:SetText(text or "")
    local pad = strip.textPad or RAISED_TEXT_PAD
    local w = (tab.Text:GetStringWidth() or 0) + pad
    local width = math.max(strip.minTabWidth or 80,
        math.min(strip.maxTabWidth or 200, w))
    tab:SetWidth(width)
    tab:SetHeight(strip.tabHeight or 28)
    tab.Text:SetWidth(width - math.min(pad, 14))
end

function Raised.SetSelected(tab, selected)
    local strip = tab.strip or tab:GetParent()
    SetTexColor(tab.bg, RaisedFill(strip, selected))

    local edge = selected and Theme.colors.gold or Theme.colors.divider
    SetTexColor(tab.edgeTop, edge)
    SetTexColor(tab.edgeLeft, edge)
    SetTexColor(tab.edgeRight, edge)

    -- The join. A selected tab has no floor; an unselected one does, and
    -- sits behind the panel rather than on it.
    tab.edgeBottom:SetShown(not selected)
    if not selected then SetTexColor(tab.edgeBottom, Theme.colors.divider) end

    SetTexColor(tab.accent, selected and Theme.colors.gold or Theme.colors.divider)
    tab.accent:SetShown(selected)

    tab.Text:SetTextColor(unpack(selected
        and Theme.colors.text or Theme.colors.textMuted))
end

---------------------------------------------------------------------------
-- The "underline" look
---------------------------------------------------------------------------

local Underline = {}

function Underline.Create(strip)
    local tab = CreateFrame("Button", nil, strip)
    tab:SetHeight(strip.tabHeight or 24)

    tab.Text = Theme.FontString(tab, "OVERLAY", strip.tabFont or "GameFontNormal")
    tab.Text:SetAllPoints()
    -- A label too long even for the cap is cut short rather than folded.
    -- A tab strip is one row of words; a label that wraps does not just
    -- look wrong, it doubles the strip's height and pushes everything
    -- below it down.
    tab.Text:SetWordWrap(false)

    tab.underline = tab:CreateTexture(nil, "ARTWORK")
    tab.underline:SetHeight(UNDERLINE_H)
    tab.underline:SetPoint("BOTTOMLEFT")
    tab.underline:SetPoint("BOTTOMRIGHT")
    SetTexColor(tab.underline, Theme.colors.gold)
    tab.underline:Hide()

    -- Hover previews the selected color without moving the rule.
    tab:HookScript("OnEnter", function(self)
        if not self.isSelected then self.Text:SetTextColor(unpack(Theme.colors.gold)) end
    end)
    tab:HookScript("OnLeave", function(self)
        Underline.SetSelected(self, self.isSelected)
    end)
    return tab
end

function Underline.Init(tab, text, strip)
    tab.Text:SetText(text or "")
    local w = (tab.Text:GetStringWidth() or 0) + (strip.textPad or UNDERLINE_PAD)
    tab:SetWidth(math.max(strip.minTabWidth or 1, math.min(strip.maxTabWidth or 400, w)))
    tab:SetHeight(strip.tabHeight or 24)
end

function Underline.SetSelected(tab, selected)
    tab.Text:SetTextColor(unpack(selected and Theme.colors.text or Theme.colors.textMuted))
    tab.underline:SetShown(selected and true or false)
end

local STYLES = { panel = Panel, underline = Underline, raised = Raised }

-- How wide a tab of each style may be before it is clamped.
--
-- Only the ceiling differs. A plate tab is one of a row of matching
-- plates, and a cap keeps a long word from making one plate twice its
-- neighbours; an underline tab is a word with a rule under it, where the
-- cap has nothing to protect and only wraps the word. The floor is the
-- same for both, because a tab too narrow to click is no better looking
-- than a wide one.
local STYLE_WIDTHS = {
    panel     = { min = 60, max = 120 },
    underline = { min = 60, max = 400 },
}

---------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------

local TabMixin = {}

function TabMixin:Init(tabID, text)
    self.tabID = tabID
    local strip = self:GetParent()
    self._bazStyle.Init(self, text, strip)
    if strip and strip.MarkDirty then strip:MarkDirty() end
end

function TabMixin:GetTabID()
    return self.tabID
end

function TabMixin:SetTabSelected(selected)
    selected = selected and true or false
    self.isSelected = selected
    self._bazStyle.SetSelected(self, selected)
end

local function CreateTab(strip)
    local style = STYLES[strip.tabStyle] or Panel
    local tab = style.Create(strip)
    tab._bazStyle = style
    Mixin(tab, TabMixin)
    -- Left click selects. Right click is left to OnMouseUp hooks (Chat
    -- opens its tab menu there), so it must not change the selection.
    tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tab:SetScript("OnClick", function(self, button)
        if button == "RightButton" then return end
        local s = self:GetParent()
        if s and s.SetTab then s:SetTab(self.tabID, true) end
    end)
    return tab
end

---------------------------------------------------------------------------
-- Strip
---------------------------------------------------------------------------

local StripMixin = {}

function StripMixin:SetTabSelectedCallback(fn)
    self.tabSelectedCallback = fn
end

function StripMixin:AddTab(label)
    local tabID = #self.tabs + 1
    local tab = table.remove(self._pool) or CreateTab(self)
    self.tabs[tabID] = tab
    tab.layoutIndex = tabID
    tab:Init(tabID, label)
    tab:SetTabSelected(false)
    tab:Show()
    self:MarkDirty()
    return tabID
end

-- Empty the strip, keeping the tab frames for the next build. Frames
-- can't be destroyed, so a strip that rebuilds often (the options
-- canvas, once per module) reuses them instead of leaking one set per
-- rebuild.
function StripMixin:ClearTabs()
    for _, tab in ipairs(self.tabs) do
        tab:Hide()
        tab.layoutIndex = nil
        tab.isSelected = false
        self._pool[#self._pool + 1] = tab
    end
    self.tabs = {}
    self.selectedTabID = nil
    self:MarkDirty()
end

function StripMixin:SetTabVisuallySelected(tabID)
    for id, tab in ipairs(self.tabs) do
        tab:SetTabSelected(id == tabID)
    end
end

function StripMixin:SetTab(tabID, isUserAction)
    if not self.tabs[tabID] then return end
    self.selectedTabID = tabID
    self:SetTabVisuallySelected(tabID)
    if self.tabSelectedCallback then
        self.tabSelectedCallback(tabID, isUserAction and true or false)
    end
    if isUserAction and self.tabSelectSound then
        PlaySound(self.tabSelectSound)
    end
end

function StripMixin:GetTab(tabID)
    return self.tabs[tabID]
end

function StripMixin:MarkDirty()
    self._dirty = true
end

function StripMixin:Layout()
    self._dirty = false
    local items = {}
    for _, child in ipairs({ self:GetChildren() }) do
        if child.layoutIndex and not child.ignoreInLayout and child:IsShown() then
            items[#items + 1] = child
        end
    end
    table.sort(items, function(a, b)
        if a.layoutIndex == b.layoutIndex then
            return tostring(a) < tostring(b)
        end
        return a.layoutIndex < b.layoutIndex
    end)

    local inset = self.tabInset or 0

    -- Wrapping strips fill left to right and drop to a new row when the
    -- next tab would run past the width they were given. A strip with
    -- tabs the user can add to (bag categories, say) has no fixed count,
    -- so the row has to be able to become two rather than run off the
    -- edge of the panel. These lay out downward from the top, since the
    -- strip's height is what changes.
    if self.wrapWidth and self.wrapWidth > 0 then
        local x, y, rowHeight, widest = inset, 0, 0, 0
        for _, child in ipairs(items) do
            local w = child:GetWidth() or 0
            if x > inset and (x + w) > self.wrapWidth then
                y = y + rowHeight + (self.rowSpacing or 4)
                x, rowHeight = inset, 0
            end
            child:ClearAllPoints()
            child:SetPoint("TOPLEFT", self, "TOPLEFT", x, -y)
            x = x + w + self.tabSpacing
            rowHeight = math.max(rowHeight, child:GetHeight() or 0)
            widest = math.max(widest, x - self.tabSpacing)
        end
        self:SetSize(math.max(math.min(widest, self.wrapWidth), 1),
            math.max(y + rowHeight, 1))
        return
    end

    -- One row. Reversed, it fills from the other end: the first tab sits
    -- against the right edge and the rest run leftward from it, which is
    -- what a strip hung off the right-hand side of a window wants. The
    -- strip's own size is the same either way - only which end the tabs
    -- are measured from changes.
    local reverse = self.reverseFlow
    local x, maxH = inset, 0
    for i, child in ipairs(items) do
        child:ClearAllPoints()
        if reverse then
            child:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -x, 0)
        else
            child:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", x, 0)
        end
        x = x + (child:GetWidth() or 0) + (i < #items and self.tabSpacing or 0)
        maxH = math.max(maxH, child:GetHeight() or 0)
    end
    self:SetSize(math.max(x, 1), math.max(maxH, 1))
end

-- Which way the tabs run. Nothing else about the strip changes: whoever
-- owns it decides which edge it hangs from and where the add button
-- goes, because only they know what it is sitting next to.
function StripMixin:SetReverseFlow(on)
    on = on and true or false
    if self.reverseFlow == on then return end
    self.reverseFlow = on
    self:MarkDirty()
end

function StripMixin:IsReverseFlow()
    return self.reverseFlow and true or false
end

-- Give a strip a width to wrap inside. Pass nothing to go back to one
-- row that grows as wide as it likes.
function StripMixin:SetWrapWidth(width)
    self.wrapWidth = width
    self:MarkDirty()
end

---------------------------------------------------------------------------
-- Factory
---------------------------------------------------------------------------

-- BazUI.CreateTabStrip(name, parent, opts)
--   opts.style           "panel" (default), "underline" or "raised"
--   opts.tabFill         "raised" only: the color of the thing the tabs
--                        belong to, so the selected one joins it
--   opts.minTabWidth     clamp tab widths (default 60 / 120)
--   opts.maxTabWidth
--   opts.tabHeight       height of each tab (default 26 panel / 24 underline)
--   opts.tabFont         font object name for the label (default GameFontNormal)
--   opts.textPad         padding either side of the label
--   opts.reverseFlow     lay the tabs out from the right instead
--   opts.spacing         gap between tabs (default 2)
--   opts.inset           gap before the first tab (default 0)
--   opts.wrapWidth       wrap onto more rows inside this width; also
--                        settable later with strip:SetWrapWidth(w)
--   opts.rowSpacing      gap between wrapped rows (default 4)
--   opts.dividerParent   frame to span with a rule under the tabs; the
--                        strip only spans its own tabs, so a full-width
--                        rule has to hang off the container
--   opts.tabSelectSound  SOUNDKIT id played on user clicks
function BazUI.CreateTabStrip(name, parent, opts)
    opts = opts or {}
    local strip = CreateFrame("Frame", name, parent or UIParent)
    Mixin(strip, StripMixin)
    strip.tabs           = {}
    strip._pool          = {}
    strip.tabStyle       = opts.style or "panel"
    -- What the selected tab should be the color of. Only the "raised"
    -- look uses it; see RaisedFill.
    strip.tabFill        = opts.tabFill
    -- Per style: see STYLE_WIDTHS. One pair of numbers served both until
    -- now, which capped every underline tab at the plate width, so
    -- "Draggable Windows" was clamped to 120 pixels, wrapped onto a
    -- second line and stood the whole strip up to two rows.
    local limits = STYLE_WIDTHS[strip.tabStyle] or STYLE_WIDTHS.panel
    strip.minTabWidth    = opts.minTabWidth or limits.min
    strip.maxTabWidth    = opts.maxTabWidth or limits.max
    strip.tabHeight      = opts.tabHeight
    -- A tab shrinks in three ways and all three have to move together:
    -- the plate's height, the face it is lettered in, and the padding
    -- either side of the word. Setting only the height leaves the text
    -- the size it was, filling the smaller plate.
    strip.tabFont        = opts.tabFont
    strip.textPad        = opts.textPad
    strip.reverseFlow    = opts.reverseFlow and true or false
    strip.tabSpacing     = opts.spacing or DEFAULT_SPACING
    strip.tabInset       = opts.inset or 0
    strip.wrapWidth      = opts.wrapWidth
    strip.rowSpacing     = opts.rowSpacing or 4
    strip.tabSelectSound = opts.tabSelectSound
    strip:SetSize(1, 1)

    -- A rule along the bottom of the row, which the underline look sits
    -- on. Anchored to the container rather than the strip, which is only
    -- as wide as its tabs.
    if opts.dividerParent then
        local rule = opts.dividerParent:CreateTexture(nil, "ARTWORK")
        rule:SetHeight(1)
        rule:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", 0, 0)
        rule:SetPoint("BOTTOMRIGHT", opts.dividerParent, "BOTTOMRIGHT", 0, 0)
        SetTexColor(rule, Theme.colors.divider)
        strip.divider = rule
        -- It lives on the container, so it has to follow the strip by hand.
        strip:HookScript("OnShow", function(self) self.divider:Show() end)
        strip:HookScript("OnHide", function(self) self.divider:Hide() end)
        rule:SetShown(strip:IsShown())
    end
    strip:SetScript("OnUpdate", function(self)
        if self._dirty then self:Layout() end
    end)
    return strip
end

-- True when the client loads Blizzard's own TabSystem, in which case
-- callers may prefer it.
function BazUI.HasBlizzardTabSystem()
    return HasTemplate("TabSystemTemplate")
end

end

do -- Core/Options/Constants.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: Constants & Shared Helpers
-- Layout dimensions, fonts, colors, backdrops, and utility functions
-- used across all Options modules.
---------------------------------------------------------------------------

BazUI._Options = BazUI._Options or {}
local O = BazUI._Options

---------------------------------------------------------------------------
-- Layout Dimensions
---------------------------------------------------------------------------

O.PAD            = 8
O.WIDGET_HEIGHT  = 28
O.HEADER_HEIGHT  = 24
O.SPACING        = 2
O.LIST_ITEM_HEIGHT = 28

-- The form language (WidgetFactories / LayoutEngine / ListDetail).
-- Sized for the Options panel's canvas: ~665 px wide at the default
-- window size, so one column with controls at fixed widths.
O.CONTENT_MAX    = 640   -- content never stretches wider than this
O.ROW_H          = 28    -- a control row
O.ROW_DESC_H     = 44    -- a control row with a description line
O.ROW_PAD        = 6     -- inset of label and control from the row edges
O.ROW_GAP        = 14    -- minimum gap between label and control
O.SECTION_GAP    = 10    -- extra air above a section header
O.CHECK_W        = 24
O.CTRL_W         = 180   -- dropdowns and sliders (slider includes its value box)
O.CTRL_MAX_W     = 240   -- a dropdown may widen to this for long values
O.INPUT_W        = 200
O.VALUE_W        = 44    -- slider value box
O.BUTTON_MIN_W   = 90
O.BUTTON_MAX_W   = 200
O.PICKER_H       = 34    -- the "pick an item" row above an item's form

---------------------------------------------------------------------------
-- Fonts
---------------------------------------------------------------------------

O.LABEL_FONT     = "GameFontHighlight"
O.DESC_FONT      = "GameFontHighlightSmall"
O.HEADER_FONT    = "GameFontNormal"
O.LIST_FONT      = "GameFontHighlight"
O.SMALL_FONT     = "GameFontHighlight"

---------------------------------------------------------------------------
-- Colors
---------------------------------------------------------------------------

O.GOLD           = { 1, 0.82, 0 }
O.WHITE          = { 1, 1, 1 }
O.DIM            = { 0.6, 0.6, 0.6 }
O.TEXT_NORMAL    = { 0.9, 0.9, 0.9 }
O.TEXT_DESC      = { 0.62, 0.58, 0.50 }
O.TEXT_DISABLED  = { 0.42, 0.40, 0.36 }
O.PANEL_BG       = { 0.04, 0.04, 0.06, 0.7 }
O.PANEL_BORDER   = { 0.25, 0.25, 0.3, 0.6 }
O.LIST_BG        = { 0.03, 0.03, 0.05, 0.6 }
O.HEADER_LINE    = { 0.62, 0.48, 0.20, 0.55 }

-- Floating-dialog colors (Popup, CopyDialog, IconPicker). Brighter
-- and more opaque than the inline PANEL_* tones so a popup floating
-- over arbitrary game content (the world, a Blizzard frame, etc.)
-- stays clearly delineated. Inline panels keep PANEL_BG / PANEL_BORDER
-- since they sit on the already-textured Options window backdrop.
O.DIALOG_BG      = { 0.04, 0.04, 0.06, 0.95 }
O.DIALOG_BORDER  = { 0.4,  0.35, 0.2,  0.95 }

---------------------------------------------------------------------------
-- Backdrops
---------------------------------------------------------------------------



---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

-- Sort args table by order field, returns array
function O.SortedArgs(args)
    if not args then return {} end
    local sorted = {}
    for key, opt in pairs(args) do
        opt._key = key
        sorted[#sorted + 1] = opt
    end
    table.sort(sorted, function(a, b)
        return (a.order or 100) < (b.order or 100)
    end)
    return sorted
end

-- Check if an option is disabled (supports function or boolean)
function O.IsDisabled(opt)
    if type(opt.disabled) == "function" then return opt.disabled() end
    return opt.disabled or false
end

-- A row's state, applied now and whenever it is shown again.
--
-- Every widget factory reads its value and its disabled state in one
-- function and hung that function on OnShow. OnShow does not fire when
-- a frame is created into a parent that is already visible and shown in
-- the same breath, which is exactly what re-rendering a page does - so
-- a row rebuilt by a refresh kept whatever state it was built with, and
-- `disabled` did nothing at all until something else made the page
-- appear. A setting that grays out on one render and not the next is
-- worse than one that never grays out, because you cannot tell which
-- you are looking at.
--
-- So the sync runs once at creation too. It is the same function either
-- way, and running it twice only reads the same values twice.
--
-- Kept on the frame as well, so a page whose rows are all still the right
-- rows can be brought up to date by running them again rather than by
-- being built over from nothing. See SyncPage in Registration.lua.
function O.SyncRow(frame, fn)
    frame._bazSync = fn
    frame:SetScript("OnShow", fn)
    fn(frame)
end

function O.IsHidden(opt)
    if type(opt.hidden) == "function" then return opt.hidden() end
    return opt.hidden or false
end

---------------------------------------------------------------------------
-- Selection highlight (Blizzard-style gold gradient)
--
-- Returns a {textures...} group that the caller toggles via Show()/Hide()
-- when the row's selection state changes. Mirrors the highlight used by
-- Traveler's Log + Quest tracker dialogues - two horizontal bands
-- fading inward to a center crest, plus thin gold lines at top + bottom
-- that fade to transparent at each edge.
--
-- Used by both the User Manual tree (Options/UserGuide.lua) and the
-- list/detail panel (Options/ListDetail.lua) so selection visuals stay
-- cohesive across every page that uses one of those layouts.
---------------------------------------------------------------------------

function O.BuildSelectionHighlight(row, rowH)
    -- Two-anchor placement (corner + center) so each half always
    -- spans LEFT-edge-to-center or center-to-RIGHT-edge regardless of
    -- the row's current width. Earlier versions used SetSize(halfW)
    -- captured at construction time, which left a black gap in the
    -- middle when the row grew during a later layout pass.
    rowH = rowH or row:GetHeight() or 26

    local function MakeBand(layer, side, fadeFromCenter)
        local tex = row:CreateTexture(nil, layer)
        tex:SetColorTexture(1, 1, 1, 1)
        tex:SetHeight(rowH)
        if side == "LEFT" then
            tex:SetPoint("TOPLEFT",     row, "TOPLEFT",     0, 0)
            tex:SetPoint("BOTTOMRIGHT", row, "BOTTOM",      0, 0)
        else  -- RIGHT
            tex:SetPoint("TOPLEFT",     row, "TOP",         0, 0)
            tex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
        end
        if fadeFromCenter then
            tex:SetGradient("HORIZONTAL",
                CreateColor(1, 0.82, 0, 0.45),
                CreateColor(1, 0.82, 0, 0))
        else
            tex:SetGradient("HORIZONTAL",
                CreateColor(1, 0.82, 0, 0),
                CreateColor(1, 0.82, 0, 0.45))
        end
        return tex
    end

    local function MakeRule(corner, fadeFromCenter)
        local tex = row:CreateTexture(nil, "OVERLAY")
        tex:SetColorTexture(1, 1, 1, 1)
        tex:SetHeight(1)
        if corner == "TOPLEFT" then
            tex:SetPoint("TOPLEFT",     row, "TOPLEFT",   0, 0)
            tex:SetPoint("BOTTOMRIGHT", row, "TOP",       0, -1)
        elseif corner == "TOPRIGHT" then
            tex:SetPoint("TOPLEFT",     row, "TOP",       0, 0)
            tex:SetPoint("BOTTOMRIGHT", row, "TOPRIGHT",  0, -1)
        elseif corner == "BOTTOMLEFT" then
            tex:SetPoint("TOPLEFT",     row, "BOTTOMLEFT", 0, 1)
            tex:SetPoint("BOTTOMRIGHT", row, "BOTTOM",     0, 0)
        else  -- BOTTOMRIGHT
            tex:SetPoint("TOPLEFT",     row, "BOTTOM",      0, 1)
            tex:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 0)
        end
        if fadeFromCenter then
            tex:SetGradient("HORIZONTAL",
                CreateColor(1, 0.82, 0, 0.85),
                CreateColor(1, 0.82, 0, 0))
        else
            tex:SetGradient("HORIZONTAL",
                CreateColor(1, 0.82, 0, 0),
                CreateColor(1, 0.82, 0, 0.85))
        end
        return tex
    end

    local bandL = MakeBand("BACKGROUND", "LEFT",  false)
    local bandR = MakeBand("BACKGROUND", "RIGHT", true)
    local topL  = MakeRule("TOPLEFT",     false)
    local topR  = MakeRule("TOPRIGHT",    true)
    local botL  = MakeRule("BOTTOMLEFT",  false)
    local botR  = MakeRule("BOTTOMRIGHT", true)

    return { bandL, bandR, topL, topR, botL, botR }
end

function O.ShowHighlightGroup(group, show)
    for _, t in ipairs(group or {}) do
        if show then t:Show() else t:Hide() end
    end
end

---------------------------------------------------------------------------
-- Section header chrome - the chapter-divider look used by source-
-- grouped lists in the picker AND by expandable parent
-- rows in the User Manual tree. Keeping the styling here so both
-- renderers stay in lockstep when the look changes.
--
-- Adds three textures to a header button frame:
--   * Warm-toned dark backdrop fill (BACKGROUND layer)
--   * Thick gold accent bar on the left edge (ARTWORK layer)
--   * Thin gold rule along the bottom, full width (ARTWORK layer)
--
-- The gold rule is anchored at x=0 (no inset on either side) so it
-- meets the accent bar at the bottom-left corner cleanly and reaches
-- the right edge of the backdrop without leaving a gap.
---------------------------------------------------------------------------

function O.BuildSectionHeaderChrome(button)
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.12, 0.09, 0.04, 0.65)

    local accent = button:CreateTexture(nil, "ARTWORK")
    accent:SetWidth(3)
    accent:SetPoint("TOPLEFT", 0, 0)
    accent:SetPoint("BOTTOMLEFT", 0, 0)
    accent:SetColorTexture(1.00, 0.82, 0.00, 0.95)

    local rule = button:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", 0, 0)
    rule:SetPoint("BOTTOMRIGHT", 0, 0)
    rule:SetColorTexture(1.00, 0.82, 0.00, 0.55)

    return { bg = bg, accent = accent, rule = rule }
end

-- Section-header height is slightly taller than item rows so the
-- chapter-divider backdrop has room to breathe.
O.SECTION_HEADER_HEIGHT = (O.LIST_ITEM_HEIGHT or 28) + 4

---------------------------------------------------------------------------
-- O.RenderListRows — one shared row builder for every list/sidebar in
-- the suite. Pages converted their domain-specific data (tree nodes,
-- option-table groups, top-level sub-categories) into a flat array of
-- row specs and hand it off here, which means visuals + behavior stay
-- in lockstep across:
--   * The standalone window's left sidebar (Registration.lua)
--   * The User Manual tree (UserGuide.lua)
--   * The list/detail panel (ListDetail.lua)
--
-- Each row spec is a table:
--   {
--     key        = unique string,
--     label      = display text,
--     count      = optional number (rendered as "  (N)" suffix in gray),
--     isParent   = true for chapter-divider headers (BG + accent +
--                  bottom rule + +/- chevron). Default false.
--     expanded   = parent rows: true shows minus, false shows plus.
--                  Ignored for non-parent rows.
--     isSelected = true to draw the gold-gradient highlight + white
--                  text. Parent rows skip the gradient (chapter chrome
--                  is enough) but still get the white text color.
--     depth      = optional indentation level (0 = flush left).
--     indent     = optional extra pixels of indent on top of depth.
--     onClick    = function() called on left-click.
--     moveUp     = optional function() - when set, paints a small up
--                  arrow button at the right edge of the row. Pass nil
--                  on the topmost row so the arrow renders disabled.
--     moveDown   = optional function() - mirror of moveUp; nil on the
--                  bottommost row to render disabled.
--   }
--
-- opts:
--   width = list-content width in pixels (required).
--
-- Selection styling for parent rows is intentionally NOT optional.
-- Both lists feed the same renderer the same shape of data; if a
-- caller wants the parent to look "selected" it sets isSelected on
-- that row spec. Source headers in the list/detail panel use this
-- the same way User Manual tree parents do, so the two lists always
-- read as one cohesive widget.
---------------------------------------------------------------------------

function O.RenderListRows(listContent, rows, opts)
    opts = opts or {}
    local width = opts.width
    if not width then return end

    local frames = {}
    local y = 0

    for i, spec in ipairs(rows) do
        local isParent   = spec.isParent and true or false
        local rowH       = isParent and O.SECTION_HEADER_HEIGHT or O.LIST_ITEM_HEIGHT
        local isSelected = spec.isSelected and true or false

        local row = CreateFrame("Button", nil, listContent)
        row:SetSize(width, rowH)
        row:SetPoint("TOPLEFT", 0, -y)
        row:RegisterForClicks("LeftButtonUp")

        if isParent then
            O.BuildSectionHeaderChrome(row)
        end

        -- Subtle hover background (only when not selected).
        local hover = row:CreateTexture(nil, "BACKGROUND", nil, 1)
        hover:SetAllPoints()
        if isParent then
            hover:SetColorTexture(1, 0.82, 0, 0.10)
        else
            hover:SetColorTexture(1, 1, 1, 0.05)
        end
        hover:Hide()
        row.hover = hover

        -- Gold-gradient selection highlight. Skipped on parent rows
        -- because the chapter chrome already gives them their visual
        -- identity; layering the gradient + top/bottom rules would
        -- double-paint the accent + bottom rule.
        local hlGroup
        if not isParent then
            hlGroup = O.BuildSelectionHighlight(row, rowH)
            O.ShowHighlightGroup(hlGroup, isSelected)
        end
        row.hlGroup = hlGroup

        local depth   = spec.depth or 0
        local indent  = 8 + depth * 16 + (spec.indent or 0)

        -- Plus/minus chevron for parent rows. Positioned a hair left
        -- of the text so it doesn't visually float away from the row.
        if isParent then
            local arrow = Library.CreateCollapseIcon(row, 14, not spec.expanded)
            arrow:SetPoint("LEFT", indent - 2, 0)
            indent = indent + 16
        end

        -- Move-up / move-down arrows on the right edge. Rendered as
        -- child Buttons so clicking an arrow doesn't trigger the row's
        -- OnClick. A nil callback on either side draws the arrow
        -- disabled (grayed out, non-clickable) so the user still sees
        -- the affordance but understands they're at a list boundary.
        -- Only emitted when the spec sets either callback - rows
        -- without ordering (User Manual tree, source headers) skip
        -- the arrows entirely so the right edge stays clean.
        --
        -- Style: the same arrow every other arrow in BazUI uses, through
        -- BazUI.SetArrowTexture. These rows used to draw a set of custom
        -- PNGs under Textures/Sort_Arrows/ that were never made, so the
        -- reorder buttons on every list - bag categories, drawer widgets,
        -- minimap buttons - were invisible while still being clickable.
        -- One arrow for the whole addon also means a skin that changes it
        -- changes it everywhere rather than in three places out of four.
        local rightInset = 4
        if spec.moveUp ~= nil or spec.moveDown ~= nil then
            local function MakeArrow(direction, callback, anchorRight)
                local btn = CreateFrame("Button", nil, row)
                btn:SetSize(22, 22)
                btn:SetPoint("RIGHT", -anchorRight, 0)

                local tex = btn:CreateTexture(nil, "ARTWORK")
                tex:SetPoint("CENTER")
                BazUI.SetArrowTexture(tex, direction, 14)
                btn.tex = tex

                if callback then
                    btn:RegisterForClicks("LeftButtonUp")
                    btn:SetScript("OnClick", function() callback() end)
                    btn:SetScript("OnEnter", function(self)
                        self.tex:SetVertexColor(unpack(O.GOLD))
                    end)
                    btn:SetScript("OnLeave", function(self)
                        self.tex:SetVertexColor(1, 1, 1)
                        self.tex:SetPoint("CENTER", 0, 0)
                    end)
                    btn:SetScript("OnMouseDown", function(self)
                        self.tex:SetPoint("CENTER", 0, -1)
                    end)
                    btn:SetScript("OnMouseUp", function(self)
                        self.tex:SetPoint("CENTER", 0, 0)
                    end)
                else
                    -- At the end of the list: still drawn, so the row
                    -- keeps its shape, and plainly not for pressing.
                    btn:EnableMouse(false)
                    tex:SetVertexColor(0.4, 0.4, 0.4, 0.55)
                end
                return btn
            end
            -- Down arrow flush to the right; up arrow to its left.
            MakeArrow("Down", spec.moveDown, 6)
            MakeArrow("Up",   spec.moveUp,   32)
            rightInset = 60  -- reserve room so label doesn't overlap arrows
        end

        local labelText = spec.label or ""
        if spec.count then
            labelText = labelText .. "  |cff888888(" .. spec.count .. ")|r"
        end
        local text = row:CreateFontString(nil, "OVERLAY", O.LIST_FONT)
        text:SetPoint("LEFT", indent, 0)
        text:SetPoint("RIGHT", -rightInset, 0)
        text:SetJustifyH("LEFT")
        text:SetText(labelText)
        if isSelected then
            text:SetTextColor(1, 1, 1)
            text:SetAlpha(1.0)
        else
            text:SetTextColor(unpack(O.GOLD))
            text:SetAlpha(0.75)
        end
        row.text = text

        local capturedClick = spec.onClick
        row:SetScript("OnClick", function()
            if capturedClick then capturedClick() end
        end)
        row:SetScript("OnEnter", function(self)
            if not isSelected then
                self.hover:Show()
                self.text:SetAlpha(1.0)
            end
        end)
        row:SetScript("OnLeave", function(self)
            if not isSelected then
                self.hover:Hide()
                self.text:SetAlpha(0.75)
            end
        end)

        frames[i] = row
        y = y + rowH
    end

    return frames, y
end

---------------------------------------------------------------------------
-- BuildTitleBar - shared header used by both the User Manual page and
-- the standard list/detail page. Includes the addon icon (if available),
-- gold title text, optional version line, and a horizontal rule
-- underneath. Returns (frame, height) so the caller can advance its
-- y-cursor past it.
--
-- opts = {
--   title         = string,         -- displayed as gold large text
--   addonName     = string,          -- used to look up icon + version
--   version       = string,          -- optional override; otherwise
--                                    -- read from the addon's .toc
--   contentWidth  = number,          -- frame width to set
-- }
---------------------------------------------------------------------------

function O.BuildTitleBar(parent, opts)
    opts = opts or {}
    local frame = CreateFrame("Frame", nil, parent)
    local headerHeight = 44
    local titleXOffset = O.PAD

    local addonConfig = opts.addonName and BazUI.addons
        and BazUI.addons[opts.addonName] or nil
    local iconTex = addonConfig and (addonConfig.icon or (addonConfig.minimap and addonConfig.minimap.icon))
    if not iconTex and opts.addonName and C_AddOns and C_AddOns.GetAddOnMetadata then
        iconTex = C_AddOns.GetAddOnMetadata(opts.addonName, "IconTexture")
    end
    if iconTex then
        local addonIcon = frame:CreateTexture(nil, "ARTWORK")
        addonIcon:SetSize(32, 32)
        addonIcon:SetPoint("TOPLEFT", O.PAD, -6)
        addonIcon:SetTexture(iconTex)
        titleXOffset = O.PAD + 40
    end

    local titleText = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    titleText:SetPoint("TOPLEFT", titleXOffset, -6)
    titleText:SetText(opts.title or opts.addonName or "")
    titleText:SetTextColor(unpack(O.GOLD))

    -- Version, license and copyright on one dim line under the title.
    -- All three are read from the addon's own .toc, so what the panel
    -- shows is the notice that shipped rather than a second copy of it
    -- written out here and left to drift. An addon whose .toc says
    -- nothing simply gets a shorter line.
    local function Meta(field)
        if not (opts.addonName and C_AddOns and C_AddOns.GetAddOnMetadata) then return nil end
        local value = C_AddOns.GetAddOnMetadata(opts.addonName, field)
        if value == "" then return nil end
        return value
    end

    local addonVersion = opts.version
        or (addonConfig and addonConfig.version)
        or Meta("Version")

    local credits = {}
    if addonVersion then credits[#credits + 1] = "v" .. addonVersion end
    local license = Meta("X-License")
    if license then credits[#credits + 1] = license end
    local copyright = Meta("X-Copyright")
    if copyright then credits[#credits + 1] = copyright end

    if #credits > 0 then
        local versionText = frame:CreateFontString(nil, "OVERLAY", O.SMALL_FONT)
        versionText:SetPoint("TOPLEFT", titleText, "BOTTOMLEFT", 0, -2)
        versionText:SetText(table.concat(credits, "  -  "))
        versionText:SetTextColor(unpack(O.DIM))
        headerHeight = headerHeight + 6
    end

    local titleLine = frame:CreateTexture(nil, "ARTWORK")
    titleLine:SetHeight(1)
    titleLine:SetPoint("BOTTOMLEFT", O.PAD, 0)
    titleLine:SetPoint("BOTTOMRIGHT", -O.PAD, 0)
    titleLine:SetColorTexture(unpack(O.HEADER_LINE))

    if opts.contentWidth then
        frame:SetSize(opts.contentWidth, headerHeight)
    else
        frame:SetHeight(headerHeight)
    end
    return frame, headerHeight
end

-- Remove all children from a frame (for re-rendering)
function O.ClearChildren(parent)
    for _, child in ipairs({ parent:GetChildren() }) do
        child:Hide()
        child:SetParent(nil)
    end
    for _, region in ipairs({ parent:GetRegions() }) do
        region:Hide()
        region:SetParent(nil)
    end
end

---------------------------------------------------------------------------
-- List/detail layout dimensions - shared so the User Manual tree and
-- the standard list/detail panel resolve to the same widths regardless
-- of the container size. ListDetail used to clamp at 22 % / 180-320 px;
-- the User Manual at 28 % / 200-320. Settling on the User Manual's
-- numbers (it's the reference for visual style across the suite).
---------------------------------------------------------------------------

O.PAGE_LIST_PCT = 0.28
O.PAGE_LIST_MIN = 200
O.PAGE_LIST_MAX = 320
O.PAGE_LIST_GAP = 14

function O.ResolveListWidth(containerWidth)
    local w = math.floor((containerWidth or 600) * O.PAGE_LIST_PCT)
    if w < O.PAGE_LIST_MIN then w = O.PAGE_LIST_MIN end
    if w > O.PAGE_LIST_MAX then w = O.PAGE_LIST_MAX end
    return w
end


-- Auto-hide a scroll bar when the content fits without scrolling.
-- Tracks size changes on both the scroll frame *and* its scroll child:
-- the child height changes whenever a page re-renders (User Guide
-- navigation, dynamic option pages, etc.), and the frame's
-- OnSizeChanged alone can't catch that — leaving the bar stuck on its
-- previous show/hide state from when the panel was first laid out.
function O.AutoHideScrollbar(scrollFrame, scrollBar)
    if not scrollFrame or not scrollBar then return end

    local function Update()
        local child = scrollFrame:GetScrollChild()
        if not child then
            scrollBar:Hide()
            return
        end
        local contentH = child:GetHeight() or 0
        local frameH = scrollFrame:GetHeight() or 0
        if contentH > frameH + 1 then
            scrollBar:Show()
        else
            scrollBar:Hide()
        end
    end

    scrollFrame:HookScript("OnSizeChanged", Update)
    scrollFrame:HookScript("OnScrollRangeChanged", Update)

    -- The scroll child may not exist yet when we're called, and may also
    -- be replaced later via SetScrollChild — so re-attach an
    -- OnSizeChanged hook each time we see a new child.
    local hookedChild = nil
    local function HookChild()
        local child = scrollFrame:GetScrollChild()
        if child and child ~= hookedChild then
            child:HookScript("OnSizeChanged", Update)
            hookedChild = child
            Update()
        end
    end
    if scrollFrame.SetScrollChild then
        hooksecurefunc(scrollFrame, "SetScrollChild", HookChild)
    end

    -- Poll briefly after creation so content has settled, and pick up
    -- the initial scroll child if it's already been assigned.
    C_Timer.After(0, function() HookChild() Update() end)
    C_Timer.After(0.1, function() HookChild() Update() end)
end

-- The same slim rail and native thumb as the quest tracker. With a scroll
-- frame supplied, use the game's scroll synchronization and hide when it fits.
-- Other callers (such as the tracker) can supply their own scroll behavior.
function BazUI:CreateScrollBar(parent, opts)
    opts = opts or {}
    local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    bar:Hide()
    local back, forward, track = bar:GetBackStepper(), bar:GetForwardStepper(), bar:GetTrack()
    if back then back:Hide() end
    if forward then forward:Hide() end
    if track then
        track:ClearAllPoints()
        track:SetAllPoints(bar)
    end
    bar:EnableMouseWheel(true)

    local scroll = opts.scrollFrame
    if scroll then
        local gap = opts.gap or 4
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", gap, 0)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", gap, 0)
        scroll:EnableMouseWheel(true)
        ScrollUtil.InitScrollFrameWithScrollBar(scroll, bar)
        bar:SetScript("OnMouseWheel", function(_, delta) bar:ScrollStepInDirection(-delta) end)
        O.AutoHideScrollbar(scroll, bar)
        if opts.fade then BazUI.Skin.Theme.AutoFadeScrollBar(bar, scroll) end
    end
    return bar
end

end

do -- Core/Options/WidgetFactories.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: Widget Factories
--
-- One form language for every settings page, sized for the Options
-- panel's canvas (about 665 px wide at the default window size):
--
--   Label                                     [control]
--   description in small muted text
--
-- Every control row is `contentWidth` wide, O.ROW_H tall (O.ROW_DESC_H
-- with a description), label on the left, control right-aligned at a
-- fixed width from O.CTRL_W / O.INPUT_W / O.VALUE_W. Section headers
-- are a gold title with a rule. Each factory returns (frame, height).
---------------------------------------------------------------------------

local O = BazUI._Options

local function Color(fs, c) fs:SetTextColor(c[1], c[2], c[3], c[4] or 1) end

-- Row scaffold: label (and optional description) on the left, a control
-- anchor on the right. Returns frame, label, height, controlWidth.
local function BuildRow(parent, opt, contentWidth, ctrlWidth)
    local frame = CreateFrame("Frame", nil, parent)
    local labelW = contentWidth - ctrlWidth - O.ROW_GAP - O.ROW_PAD * 2

    local label = frame:CreateFontString(nil, "OVERLAY", O.LABEL_FONT)
    label:SetPoint("TOPLEFT", O.ROW_PAD, -((O.ROW_H - 14) / 2))
    label:SetWidth(labelW)
    label:SetJustifyH("LEFT")
    label:SetWordWrap(false)
    label:SetText(opt.name or "")
    Color(label, O.TEXT_NORMAL)
    frame.label = label

    local h = O.ROW_H
    if opt.desc and opt.desc ~= "" then
        local desc = frame:CreateFontString(nil, "OVERLAY", O.DESC_FONT)
        desc:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -1)
        desc:SetWidth(labelW)
        desc:SetJustifyH("LEFT")
        desc:SetWordWrap(true)
        desc:SetText(opt.desc)
        Color(desc, O.TEXT_DESC)
        frame.desc = desc
        h = math.max(O.ROW_DESC_H, O.ROW_H - 4 + (desc:GetStringHeight() or 12) + 6)
    end
    frame:SetSize(contentWidth, h)

    frame.SetRowDisabled = function(self, disabled)
        Color(self.label, disabled and O.TEXT_DISABLED or O.TEXT_NORMAL)
        if self.desc then Color(self.desc, disabled and O.TEXT_DISABLED or O.TEXT_DESC) end
    end
    return frame, h
end

-- Control anchor: vertically centered on the first line of the row.
local function AnchorControl(frame, control, width, height)
    control:SetSize(width, height)
    control:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -O.ROW_PAD, -((O.ROW_H - height) / 2))
end

-- The scaffolding, for a page that needs a control this file does not
-- have. A widget built with these is the same row as every other one, so
-- it lines up with them rather than nearly lining up.
O.BuildRow       = BuildRow
O.AnchorControl  = AnchorControl

---------------------------------------------------------------------------
-- Text blocks
---------------------------------------------------------------------------

local function CreateDescriptionWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent)
    local fs = frame:CreateFontString(nil, "OVERLAY", O.DESC_FONT)
    fs:SetPoint("TOPLEFT", O.ROW_PAD, -2)
    fs:SetWidth(contentWidth - O.ROW_PAD * 2)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    fs:SetText(opt.name or opt.text or "")
    Color(fs, O.TEXT_DESC)
    local h = (fs:GetStringHeight() or 12) + 6
    frame:SetSize(contentWidth, h)
    return frame, h
end

-- Section title: small gold caps with a rule running to the right edge.
local function CreateHeaderWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetSize(contentWidth, O.HEADER_HEIGHT)
    local text = frame:CreateFontString(nil, "OVERLAY", O.HEADER_FONT)
    text:SetPoint("BOTTOMLEFT", O.ROW_PAD, 5)
    text:SetText(opt.name or "")
    Color(text, O.GOLD)
    if opt.name and opt.name ~= "" then
        local line = frame:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("LEFT", text, "RIGHT", 10, 0)
        line:SetPoint("RIGHT", frame, "RIGHT", -O.ROW_PAD, 0)
        line:SetPoint("BOTTOM", frame, "BOTTOM", 0, 8)
        line:SetColorTexture(unpack(O.HEADER_LINE))
    end
    frame.isHeader = true
    return frame, O.HEADER_HEIGHT
end

---------------------------------------------------------------------------
-- Toggle
---------------------------------------------------------------------------

local function CreateToggleWidget(parent, opt, contentWidth)
    local frame, h = BuildRow(parent, opt, contentWidth, O.CHECK_W)
    local cb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
    AnchorControl(frame, cb, O.CHECK_W, O.CHECK_W)
    cb:SetChecked(opt.get and opt.get() or false)
    cb:SetScript("OnClick", function(self)
        if opt.set then opt.set(nil, self:GetChecked() and true or false) end
    end)
    -- Clicking the label toggles too.
    local hit = CreateFrame("Button", nil, frame)
    hit:SetPoint("TOPLEFT", 0, 0)
    hit:SetPoint("BOTTOMRIGHT", cb, "BOTTOMLEFT", 0, 0)
    hit:SetScript("OnClick", function()
        if cb:IsEnabled() then cb:Click() end
    end)
    O.SyncRow(frame, function(self)
        local disabled = O.IsDisabled(opt)
        cb:SetEnabled(not disabled)
        cb:SetChecked(opt.get and opt.get() or false)
        self:SetRowDisabled(disabled)
    end)
    return frame, h
end

---------------------------------------------------------------------------
-- Range (slider + value box)
---------------------------------------------------------------------------

local function CreateRangeWidget(parent, opt, contentWidth)
    local frame, h = BuildRow(parent, opt, contentWidth, O.CTRL_W)
    local minVal, maxVal, step = opt.min or 0, opt.max or 100, opt.step or 1

    local function FormatValue(val)
        val = val or 0
        if opt.isPercent then return math.floor(val * 100 + 0.5) .. "%" end
        if type(opt.format) == "function" then return opt.format(val) end
        if opt.format == "percent" then return math.floor(val * 100 + 0.5) .. "%" end
        if type(opt.format) == "string" then return string.format(opt.format, val) end
        if step < 1 then return string.format("%.1f", val) end
        return tostring(math.floor(val + 0.5))
    end

    local valueBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    valueBox:SetSize(O.VALUE_W, 20)
    valueBox:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -O.ROW_PAD, -((O.ROW_H - 20) / 2))
    valueBox:SetAutoFocus(false)
    valueBox:SetJustifyH("CENTER")
    valueBox:SetFontObject("GameFontHighlightSmall")

    local sliderW = O.CTRL_W - O.VALUE_W - 10
    local slider = CreateFrame("Frame", nil, frame, "MinimalSliderWithSteppersTemplate")
    slider:SetSize(sliderW, 20)
    slider:SetPoint("RIGHT", valueBox, "LEFT", -10, 0)

    local val = opt.get and opt.get() or minVal
    slider.Slider:SetMinMaxValues(minVal, maxVal)
    slider.Slider:SetValueStep(step)
    slider.Slider:SetObeyStepOnDrag(true)
    slider.Slider:SetValue(val)
    valueBox:SetText(FormatValue(val))

    -- Click anywhere on the track to jump there and keep dragging; the
    -- template only drags when the thumb itself is hit.
    local overlay = CreateFrame("Button", nil, slider.Slider)
    overlay:SetAllPoints()
    overlay:RegisterForClicks("LeftButtonDown", "LeftButtonUp")
    local dragging = false
    local function ValueAtCursor()
        local cx = GetCursorPosition() / overlay:GetEffectiveScale()
        local frac = (cx - (overlay:GetLeft() or 0)) / math.max(overlay:GetWidth() or 1, 1)
        frac = math.max(0, math.min(1, frac))
        return minVal + frac * (maxVal - minVal)
    end
    overlay:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or not slider.Slider:IsEnabled() then return end
        dragging = true
        slider.Slider:SetValue(ValueAtCursor())
        self:SetScript("OnUpdate", function() if dragging then slider.Slider:SetValue(ValueAtCursor()) end end)
    end)
    overlay:SetScript("OnMouseUp", function(self)
        if not dragging then return end
        dragging = false
        self:SetScript("OnUpdate", nil)
        if opt.set then
            opt.set(nil, math.floor(slider.Slider:GetValue() / step + 0.5) * step)
        end
    end)
    overlay:SetScript("OnHide", function(self) dragging = false; self:SetScript("OnUpdate", nil) end)

    local typed = false
    slider.Slider:SetScript("OnValueChanged", function(_, value)
        if typed then return end
        value = math.floor(value / step + 0.5) * step
        valueBox:SetText(FormatValue(value))
        if (not dragging or opt.live) and opt.set then opt.set(nil, value) end
    end)

    -- A typed number is taken as it is, clamped to the ends but not
    -- rounded to the step. The step is there so dragging feels like
    -- something; typing is how you say a number the drag cannot reach,
    -- and snapping it back would be answering a different question.
    valueBox:SetScript("OnEnterPressed", function(self)
        local n = tonumber(((self:GetText() or ""):gsub("[^%-%d%.]", "")))
        if n then
            if opt.isPercent or opt.format == "percent" then n = n / 100 end
            n = math.max(minVal, math.min(maxVal, n))
            -- Past OnValueChanged, which rounds what the slider lands on:
            -- it cannot tell a drag from a typed number, so it is told.
            typed = true
            slider.Slider:SetValue(n)
            typed = false
            self:SetText(FormatValue(n))
            if opt.set then opt.set(nil, n) end
        else
            self:SetText(FormatValue(slider.Slider:GetValue()))
        end
        self:ClearFocus()
    end)
    valueBox:SetScript("OnEscapePressed", function(self)
        self:SetText(FormatValue(slider.Slider:GetValue()))
        self:ClearFocus()
    end)

    O.SyncRow(frame, function(self)
        local disabled = O.IsDisabled(opt)
        slider.Slider:SetEnabled(not disabled)
        if slider.Back then slider.Back:SetEnabled(not disabled) end
        if slider.Forward then slider.Forward:SetEnabled(not disabled) end
        valueBox:SetEnabled(not disabled)
        self:SetRowDisabled(disabled)
        local v = opt.get and opt.get() or minVal
        slider.Slider:SetValue(v)
        valueBox:SetText(FormatValue(v))
    end)
    return frame, h
end

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------

local function CreateInputWidget(parent, opt, contentWidth)
    local frame, h = BuildRow(parent, opt, contentWidth, O.INPUT_W)
    local editBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
    AnchorControl(frame, editBox, O.INPUT_W - 8, 20)
    editBox:SetAutoFocus(false)
    editBox:SetFontObject("GameFontHighlightSmall")
    editBox:SetText(opt.get and opt.get() or "")
    editBox:SetScript("OnEnterPressed", function(self)
        if opt.set then opt.set(nil, self:GetText()) end
        self:ClearFocus()
    end)
    editBox:SetScript("OnEscapePressed", function(self)
        self:SetText(opt.get and opt.get() or "")
        self:ClearFocus()
    end)
    editBox:SetScript("OnEditFocusLost", function(self)
        if opt.commitOnFocusLost ~= false and opt.set then opt.set(nil, self:GetText()) end
    end)
    O.SyncRow(frame, function(self)
        local disabled = O.IsDisabled(opt)
        editBox:SetEnabled(not disabled)
        editBox:SetText(opt.get and opt.get() or "")
        self:SetRowDisabled(disabled)
    end)
    return frame, h
end

---------------------------------------------------------------------------
-- Execute (button)
---------------------------------------------------------------------------

local function CreateExecuteWidget(parent, opt, contentWidth)
    -- The label doubles as the button text when there's no separate
    -- description, so the row doesn't say the same thing twice.
    local rowOpt = { name = opt.desc and opt.name or "", desc = opt.desc }
    local btnText = opt.name or "Run"

    -- A destructive action says so in red. The name sometimes arrives
    -- with the color already written into it, and the button wears its
    -- color itself, so the escape comes back out of the text.
    local danger = opt.style == "danger" or opt.confirmStyle == "destructive"
        or (btnText:find("|cffff4444", 1, true) and true or false)
    if danger then
        btnText = btnText:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    end

    local probe = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    probe:SetText(btnText)
    local btnW = math.max(O.BUTTON_MIN_W, math.min(O.BUTTON_MAX_W, (probe:GetStringWidth() or 60) + 28))
    probe:Hide()

    local frame, h = BuildRow(parent, rowOpt, contentWidth, btnW)
    if rowOpt.name == "" then frame.label:SetText("") end
    local btn = BazUI.Skin.Theme.CreateButton(frame, { style = danger and "danger" or nil })
    AnchorControl(frame, btn, btnW, 22)
    btn:SetText(btnText)
    -- Left-align the button when the row has no label of its own, so a
    -- lone action reads as part of the form rather than floating right.
    if rowOpt.name == "" and not opt.alignRight then
        btn:ClearAllPoints()
        btn:SetPoint("TOPLEFT", frame, "TOPLEFT", O.ROW_PAD, -((O.ROW_H - 22) / 2))
    end

    btn:SetScript("OnClick", function()
        if opt.confirm then
            if BazUI.Confirm then
                BazUI:Confirm({
                    title       = opt.confirmTitle or "Confirm",
                    body        = opt.confirmText  or "Are you sure?",
                    acceptLabel = opt.confirmAcceptLabel or "Yes",
                    cancelLabel = opt.confirmCancelLabel or "No",
                    acceptStyle = opt.confirmStyle or "primary",
                    onAccept    = function() if opt.func then opt.func() end end,
                })
            elseif opt.func then
                opt.func()
            end
        elseif opt.func then
            opt.func()
        end
    end)
    if opt.desc and rowOpt.name == "" then
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(opt.desc, nil, nil, nil, nil, true)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    O.SyncRow(frame, function(self)
        local disabled = O.IsDisabled(opt)
        btn:SetEnabled(not disabled)
        self:SetRowDisabled(disabled)
    end)
    return frame, h
end

---------------------------------------------------------------------------
-- Select (dropdown)
---------------------------------------------------------------------------

local function GetValues(opt)
    local v = opt.values
    if type(v) == "function" then v = v() end
    return v or {}
end

-- Values render sorted by label unless the table carries `sorting`
-- (an array of keys) the way AceConfig allows.
--
-- A function is allowed there for the same reason it is allowed for
-- `values`: a list worked out at draw time needs an order worked out at
-- draw time as well, or the two disagree and the order is quietly
-- dropped. Which is what happened to the font picker, whose faces depend
-- on what the client has.
local function OrderedKeys(opt, values)
    local sorting = opt.sorting
    if type(sorting) == "function" then sorting = sorting() end
    if type(sorting) == "table" then return sorting end
    local keys = {}
    for k in pairs(values) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(values[a]) < tostring(values[b]) end)
    return keys
end

local function CreateSelectWidget(parent, opt, contentWidth)
    local values = GetValues(opt)
    -- Fixed 180, widening to 240 only when a value needs it.
    local probe = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    local longest = 0
    for _, v in pairs(values) do
        probe:SetText(tostring(v))
        longest = math.max(longest, probe:GetStringWidth() or 0)
    end
    probe:Hide()
    local ddW = math.max(O.CTRL_W, math.min(O.CTRL_MAX_W, longest + 40))

    local frame, h = BuildRow(parent, opt, contentWidth, ddW)
    local btn = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
    AnchorControl(frame, btn, ddW, 22)

    -- The label comes from opt.get and nowhere else, so a value changed
    -- by another control shows here too. See Theme.SetDropdownText for
    -- why setting the default text alone is not enough.
    local function UpdateLabel()
        local vals = GetValues(opt)
        local val = opt.get and opt.get()
        BazUI.Skin.Theme.SetDropdownText(btn,
            vals[val] or (val ~= nil and tostring(val)) or "Select...")
    end
    btn:SetupMenu(function(_, rootDescription)
        local vals = GetValues(opt)
        local current = opt.get and opt.get()
        for _, k in ipairs(OrderedKeys(opt, vals)) do
            local key = k
            rootDescription:CreateRadio(tostring(vals[key]),
                function() return current == key end,
                function()
                    if opt.set then opt.set(nil, key) end
                    UpdateLabel()
                end)
        end
    end)
    UpdateLabel()
    O.SyncRow(frame, function(self)
        UpdateLabel()
        local disabled = O.IsDisabled(opt)
        if disabled then btn:Disable() else btn:Enable() end
        self:SetRowDisabled(disabled)
    end)
    return frame, h
end

---------------------------------------------------------------------------
-- Registry

---------------------------------------------------------------------------
-- Flags: one row, several small labeled checkboxes
--
-- For a setting that is not one yes-or-no but a handful of independent
-- ones that belong together, where splitting them into a row each would
-- bury the thing they describe. Notifications uses it to say where an
-- event goes: the panel, a toast, the chat box, any combination.
--
--   opt.flags = { { label = "Toast", get = fn, set = fn }, ... }
---------------------------------------------------------------------------

local FLAG_GAP = 10

local function CreateFlagsWidget(parent, opt, contentWidth)
    local flags = opt.flags or {}

    -- Measure the labels so the row reserves what it actually needs.
    local probe = parent:CreateFontString(nil, "OVERLAY", O.DESC_FONT)
    local widths, total = {}, 0
    for i, flag in ipairs(flags) do
        probe:SetText(flag.label or "")
        local w = math.ceil(probe:GetStringWidth() or 0)
        widths[i] = w
        total = total + w + O.CHECK_W + 2 + FLAG_GAP
    end
    probe:Hide()
    total = math.max(total - FLAG_GAP, O.CHECK_W)

    local frame, h = BuildRow(parent, opt, contentWidth, total)
    frame.checks = {}

    local x = -O.ROW_PAD
    for i = #flags, 1, -1 do
        local flag = flags[i]

        local cb = CreateFrame("CheckButton", nil, frame, "UICheckButtonTemplate")
        cb:SetSize(O.CHECK_W, O.CHECK_W)
        cb:SetPoint("TOPRIGHT", frame, "TOPRIGHT", x, -((O.ROW_H - O.CHECK_W) / 2))
        cb:SetScript("OnClick", function(self)
            if flag.set then flag.set(nil, self:GetChecked() and true or false) end
        end)

        local text = frame:CreateFontString(nil, "OVERLAY", O.DESC_FONT)
        text:SetPoint("RIGHT", cb, "LEFT", -2, 0)
        text:SetText(flag.label or "")
        Color(text, O.TEXT_DESC)

        cb._label = text
        cb._flag  = flag
        -- Set now as well as in OnShow: a row built into an already
        -- visible page never receives an OnShow, and would sit there
        -- reading unchecked whatever the setting says.
        cb:SetChecked(flag.get and flag.get() or false)
        frame.checks[#frame.checks + 1] = cb

        x = x - (O.CHECK_W + 2 + widths[i] + FLAG_GAP)
    end

    O.SyncRow(frame, function(self)
        local disabled = O.IsDisabled(opt)
        for _, cb in ipairs(self.checks) do
            cb:SetEnabled(not disabled)
            cb:SetChecked(cb._flag.get and cb._flag.get() or false)
            Color(cb._label, disabled and O.TEXT_DISABLED or O.TEXT_DESC)
        end
        self:SetRowDisabled(disabled)
    end)
    return frame, h
end

---------------------------------------------------------------------------
-- Color
--
-- A swatch with its hex beside it, opening the game's own color picker.
--
-- get() answers four numbers and set() is handed four, rather than a
-- table: every color in this addon is already { r, g, b, a } and a widget
-- that traded in tables would have to guess whether it had been given one
-- of those or one of the game's { r = , g = , b = }. Both are accepted
-- coming back from get(), since a caller handing over one of its own
-- tables is the obvious thing to do.
--
-- The swatch and the picker are separate from the row, because the Skin
-- tab needs both inside a row of its own making.
---------------------------------------------------------------------------

local SWATCH_W = 44
local SWATCH_H = 16
local HEX_W    = 60

-- A button showing a color, over a light half and a dark half so a low
-- alpha reads as see-through rather than as a darker color.
function O.CreateSwatch(parent, width, height)
    local swatch = CreateFrame("Button", nil, parent)
    swatch:SetSize(width or SWATCH_W, height or SWATCH_H)

    local border = swatch:CreateTexture(nil, "BACKGROUND")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(unpack(O.HEADER_LINE))

    local light = swatch:CreateTexture(nil, "BACKGROUND", nil, 1)
    light:SetPoint("TOPLEFT")
    light:SetPoint("BOTTOMRIGHT", swatch, "BOTTOM", 0, 0)
    light:SetColorTexture(0.65, 0.65, 0.65, 1)

    local dark = swatch:CreateTexture(nil, "BACKGROUND", nil, 1)
    dark:SetPoint("TOPLEFT", swatch, "TOP", 0, 0)
    dark:SetPoint("BOTTOMRIGHT")
    dark:SetColorTexture(0.15, 0.15, 0.15, 1)

    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetAllPoints()
    swatch.fill = fill

    function swatch:SetColor(r, g, b, a)
        fill:SetColorTexture(r or 1, g or 1, b or 1, a or 1)
    end

    return swatch
end

-- One place that knows how to drive the game's color picker: it reports a
-- new color as it is dragged and the original if it is canceled, so a
-- caller only has to say what to do with a color.
function O.OpenColorPicker(r, g, b, a, hasAlpha, onChange)
    if not (ColorPickerFrame and ColorPickerFrame.SetupColorPickerAndShow) then return end
    local wasR, wasG, wasB, wasA = r or 1, g or 1, b or 1, a or 1

    local function Commit()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        local na = wasA
        if hasAlpha then
            -- The picker calls it opacity and counts the other way.
            local opacity = ColorPickerFrame.GetColorAlpha
                and ColorPickerFrame:GetColorAlpha() or 0
            na = 1 - opacity
        end
        onChange(nr, ng, nb, na)
    end

    ColorPickerFrame:SetupColorPickerAndShow({
        r = wasR, g = wasG, b = wasB,
        opacity     = 1 - wasA,
        hasOpacity  = hasAlpha and true or false,
        swatchFunc  = Commit,
        opacityFunc = Commit,
        cancelFunc  = function() onChange(wasR, wasG, wasB, wasA) end,
    })
end

local function CreateColorWidget(parent, opt, contentWidth)
    local ctrlWidth = HEX_W + 6 + SWATCH_W
    local frame, h = BuildRow(parent, opt, contentWidth, ctrlWidth)

    local box = CreateFrame("Frame", nil, frame)
    AnchorControl(frame, box, ctrlWidth, SWATCH_H)

    local hex = box:CreateFontString(nil, "OVERLAY", O.DESC_FONT)
    hex:SetPoint("LEFT", box, "LEFT", 0, 0)
    hex:SetWidth(HEX_W)
    hex:SetJustifyH("RIGHT")
    Color(hex, O.TEXT_DESC)

    local swatch = O.CreateSwatch(box, SWATCH_W, SWATCH_H)
    swatch:SetPoint("RIGHT", box, "RIGHT", 0, 0)

    local function Read()
        if not opt.get then return 1, 1, 1, 1 end
        local r, g, b, a = opt.get(opt)
        if type(r) == "table" then
            local c = r
            r, g, b, a = c[1] or c.r, c[2] or c.g, c[3] or c.b, c[4] or c.a
        end
        return r or 1, g or 1, b or 1, a or 1
    end

    local function Refresh()
        local r, g, b, a = Read()
        swatch:SetColor(r, g, b, a)
        hex:SetText(("#%02X%02X%02X"):format(r * 255, g * 255, b * 255))
    end

    swatch:SetScript("OnClick", function()
        local r, g, b, a = Read()
        O.OpenColorPicker(r, g, b, a, opt.hasAlpha, function(nr, ng, nb, na)
            if opt.set then opt.set(opt, nr, ng, nb, na) end
            Refresh()
        end)
    end)

    O.SyncRow(frame, function(self)
        local disabled = O.IsDisabled(opt)
        swatch:SetEnabled(not disabled)
        swatch:SetAlpha(disabled and 0.4 or 1)
        self:SetRowDisabled(disabled)
        Refresh()
    end)
    Refresh()

    return frame, h
end

---------------------------------------------------------------------------

O.widgetFactories = {
    description = CreateDescriptionWidget,
    header      = CreateHeaderWidget,
    toggle      = CreateToggleWidget,
    range       = CreateRangeWidget,
    slider      = CreateRangeWidget,
    input       = CreateInputWidget,
    execute     = CreateExecuteWidget,
    select      = CreateSelectWidget,
    flags       = CreateFlagsWidget,
    color       = CreateColorWidget,
}

end

do -- Core/Options/LayoutEngine.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: Layout Engine
--
-- One column. Every widget is rendered at the content width and stacked
-- with O.SPACING between rows; a section header gets O.SECTION_GAP of
-- air above it so sections read as groups. Groups are skipped here
-- (the page renderer handles them). Legacy hints such as
-- width = "half" or columns = 2 are ignored: the canvas is not wide
-- enough for two columns to help.
---------------------------------------------------------------------------

local O = BazUI._Options

-- Renders sorted args into `parent` from `startY` downward. Returns the
-- y offset below the last widget.
function O.RenderWidgets(parent, args, contentWidth, _, startY)
    local sorted = O.SortedArgs(args)
    local y = startY or -O.PAD
    contentWidth = math.min(contentWidth, O.CONTENT_MAX)
    local first = true

    for _, opt in ipairs(sorted) do
        if opt.type ~= "group" then
            if O.IsHidden(opt) then
                -- skip
            else
                local factory = O.widgetFactories[opt.type]
                if factory then
                    if opt.type == "header" and not first then
                        y = y - O.SECTION_GAP
                    end
                    -- Air above a block of prose, by what the block is.
                    -- Nothing is listed for a toggle or a range, so a
                    -- settings page keeps the tight stack it wants.
                    y = y - O.MarginTop(opt, first)
                    local widget, h = factory(parent, opt, contentWidth)
                    widget:SetPoint("TOPLEFT", parent, "TOPLEFT", O.PAD, y)
                    widget:Show()
                    y = y - h - O.SPACING
                    first = false
                end
            end
        end
    end
    return y
end

end

do -- Core/Options/ListDetail.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: Picker + form
--
-- Replaces the side list / detail split. A collection of editable items
-- (bars, drawers, widgets, bag categories, chat tabs, notification
-- sources) renders as one row at the top of the page:
--
--   Bar   [ Main bar               ▼ ]   [Up] [Down]   [New bar] [Reset]
--
-- with the selected item's form beneath it. It fits the Options canvas
-- at any width and scrolls with the rest of the page. The selection is
-- remembered per page on the long-lived content frame, so editing a
-- value (which re-renders the page) keeps the same item open.
--
-- Input shape is unchanged from the old list/detail: a group whose
-- args are one sub-group per item (optionally tagged with `source` for
-- grouped menus, with `_lazyDetailBuild` for deferred detail args), and
-- an optional list of execute options rendered as buttons on the row.
-- An item may carry `toggle = { name, get, set }`: an on/off switch for
-- the item itself, drawn on the picker row next to the dropdown. The
-- group may carry `itemActions`, a list of execute-shaped entries whose
-- `func` receives the selected item (Duplicate, Delete ...); they render
-- as buttons after the page's own actions. `confirmText` and
-- `disabled` may be functions of the item. `pickerSelect` returns the
-- args key of an item to open - what a New button uses to leave its new
-- item in front of the player - and is read without being consumed;
-- `pickerSelectTaken` is called once the item has actually been found
-- and opened, so a request outlives any render that cannot yet meet it.
---------------------------------------------------------------------------

local O = BazUI._Options

local function ItemLabel(child)
    return child.name or child._key or "?"
end

function O.RenderPickerGroup(container, groupOpt, contentWidth, yOffset, executeArgs, stateHost)
    contentWidth = math.min(contentWidth, O.CONTENT_MAX)
    stateHost = stateHost or container:GetParent() or container
    local stateKey = "_bazPicker_" .. tostring(groupOpt._key or groupOpt.name or "items")
    local state = stateHost[stateKey]
    if type(state) ~= "table" then
        state = {}
        stateHost[stateKey] = state
    end

    local children = {}
    for _, child in ipairs(O.SortedArgs(groupOpt.args)) do
        if child.type == "group" then children[#children + 1] = child end
    end

    local hasSources = false
    for _, c in ipairs(children) do
        if c.source then hasSources = true break end
    end

    -- Selection is remembered by the item's args key, so renaming an
    -- item keeps it selected.
    local function ItemKey(child) return child._key or ItemLabel(child) end
    local function FindByKey(key)
        for _, c in ipairs(children) do
            if ItemKey(c) == key then return c end
        end
    end
    -- A page may ask for a particular item to be open: the one it has
    -- just made. Without this a New button added something and left the
    -- form showing whatever was already open, so the thing that had just
    -- appeared had to be found in the dropdown before it could be named
    -- or filled in.
    --
    -- The request stands until it can be met, which is the whole point
    -- of asking rather than setting. A page can be drawn more than once
    -- for one click, and a pass that does not yet know about the new
    -- item would otherwise swallow the request and then fall back to the
    -- first item in the list - leaving the thing just made sitting in
    -- the dropdown, unselected, exactly as if nothing had been asked.
    --
    -- So it is read without being taken, and only acknowledged once the
    -- item is really there to open.
    if groupOpt.pickerSelect then
        local wanted = groupOpt.pickerSelect()
        if wanted and FindByKey(wanted) then
            state.selected = wanted
            if groupOpt.pickerSelectTaken then groupOpt.pickerSelectTaken() end
        end
    end

    local selected = FindByKey(state.selected) or children[1]
    state.selected = selected and ItemKey(selected) or nil

    ------------------------------------------------------------------
    -- Picker row
    ------------------------------------------------------------------
    local row = CreateFrame("Frame", nil, container)
    row:SetSize(contentWidth, O.PICKER_H)
    row:SetPoint("TOPLEFT", container, "TOPLEFT", O.PAD, yOffset)

    local label = row:CreateFontString(nil, "OVERLAY", O.LABEL_FONT)
    label:SetPoint("LEFT", O.ROW_PAD, 0)
    label:SetText(groupOpt.pickerLabel or "Select")
    label:SetTextColor(unpack(O.TEXT_DESC))

    -- Buttons on the right: move arrows (when the page supports
    -- ordering) then the page's own actions (Create, Reset ...).
    local rightEdge = row
    local rightX = -O.ROW_PAD
    local function AddButton(text, width, onClick, danger)
        local btn = BazUI.Skin.Theme.CreateButton(row, { style = danger and "danger" or nil })
        btn:SetSize(width, 22)
        btn:SetPoint("RIGHT", rightEdge, rightEdge == row and "RIGHT" or "LEFT", rightX, 0)
        btn:SetText(text)
        btn:SetScript("OnClick", onClick)
        rightEdge, rightX = btn, -6
        return btn
    end

    -- Page actions (Create, Reset ...) then the group's item actions,
    -- which act on the selected item.
    local actions = {}
    for _, exec in ipairs(executeArgs or {}) do actions[#actions + 1] = { exec = exec } end
    for _, act in ipairs(groupOpt.itemActions or {}) do actions[#actions + 1] = { exec = act, item = true } end
    -- Rightmost button first, so actions read left to right in order.
    for i = #actions, 1, -1 do
        local exec, forItem = actions[i].exec, actions[i].item
        local probe = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        probe:SetText(exec.name or "")
        local w = math.max(70, math.min(160, (probe:GetStringWidth() or 60) + 24))
        probe:Hide()
        local danger = exec.style == "danger" or exec.confirmStyle == "destructive"
        local function Run()
            if not exec.func then return end
            if forItem then
                if selected then exec.func(selected) end
            else
                exec.func()
            end
        end
        local btn = AddButton((exec.name or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""), w, function()
            if exec.confirm and BazUI.Confirm then
                local body = exec.confirmText
                if type(body) == "function" then body = body(selected) end
                BazUI:Confirm({
                    title = exec.confirmTitle or "Confirm", body = body or "Are you sure?",
                    acceptLabel = exec.confirmAcceptLabel or "Yes", cancelLabel = exec.confirmCancelLabel or "No",
                    acceptStyle = exec.confirmStyle or "primary",
                    onAccept = Run,
                })
            else
                Run()
            end
        end, danger)
        if forItem then
            local off = not selected
            if not off and type(exec.disabled) == "function" then off = exec.disabled(selected) and true or false end
            if off then btn:Disable() end
        end
    end

    if selected and (groupOpt.onMoveUp or groupOpt.onMoveDown) then
        local idx
        for i, c in ipairs(children) do if c == selected then idx = i end end
        local down = AddButton("Down", 54, function() if groupOpt.onMoveDown then groupOpt.onMoveDown(selected) end end)
        local up   = AddButton("Up", 44, function() if groupOpt.onMoveUp then groupOpt.onMoveUp(selected) end end)
        if not idx or idx == 1 then up:Disable() end
        if not idx or idx == #children then down:Disable() end
    end

    -- The selected item's own on/off switch, if it has one.
    if selected and type(selected.toggle) == "table" then
        local tg = selected.toggle
        local cb = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
        cb:SetSize(O.CHECK_W, O.CHECK_W)
        cb:SetPoint("RIGHT", rightEdge, rightEdge == row and "RIGHT" or "LEFT", rightEdge == row and -O.ROW_PAD or -8, 0)
        cb:SetChecked(tg.get and tg.get() or false)
        cb:SetScript("OnClick", function(self)
            if tg.set then tg.set(nil, self:GetChecked() and true or false) end
        end)
        local tl = row:CreateFontString(nil, "OVERLAY", O.LABEL_FONT)
        tl:SetPoint("RIGHT", cb, "LEFT", -4, 0)
        tl:SetText(tg.name or "Enabled")
        rightEdge, rightX = tl, -12
    end

    -- The dropdown fills the space between the label and the buttons.
    local dd = CreateFrame("DropdownButton", nil, row, "WowStyle1DropdownTemplate")
    dd:SetHeight(22)
    dd:SetPoint("LEFT", label, "RIGHT", 10, 0)
    dd:SetPoint("RIGHT", rightEdge, rightEdge == row and "RIGHT" or "LEFT", rightEdge == row and -O.ROW_PAD or -12, 0)
    BazUI.Skin.Theme.SetDropdownText(dd,
        selected and ItemLabel(selected) or "Nothing to show")

    local function Select(child)
        state.selected = ItemKey(child)
        -- Re-render the whole page so the form below reflects the pick.
        if stateHost._bazRefresh then stateHost._bazRefresh() end
    end

    dd:SetupMenu(function(_, root)
        if hasSources then
            local order, bySource = {}, {}
            for _, c in ipairs(children) do
                local src = c.source or "Other"
                if not bySource[src] then bySource[src] = {}; order[#order + 1] = src end
                table.insert(bySource[src], c)
            end
            for _, src in ipairs(order) do
                root:CreateTitle(src)
                for _, c in ipairs(bySource[src]) do
                    local child = c
                    root:CreateRadio(ItemLabel(child), function() return child == selected end, function() Select(child) end)
                end
            end
        else
            for _, c in ipairs(children) do
                local child = c
                root:CreateRadio(ItemLabel(child), function() return child == selected end, function() Select(child) end)
            end
        end
    end)
    if #children == 0 then dd:Disable() end

    local rule = row:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", O.ROW_PAD, 0)
    rule:SetPoint("BOTTOMRIGHT", -O.ROW_PAD, 0)
    rule:SetColorTexture(unpack(O.HEADER_LINE))
    row:Show()
    yOffset = yOffset - O.PICKER_H - O.SPACING

    ------------------------------------------------------------------
    -- Form for the selected item
    ------------------------------------------------------------------
    if selected then
        if not selected.args and selected._lazyDetailBuild then
            selected.args = selected._lazyDetailBuild()
            selected._lazyDetailBuild = nil
        end
        if selected.args then
            -- Managed lists prepend an h1 with the item's name; the picker
            -- already shows it, so that heading is redundant here.
            for key, opt in pairs(selected.args) do
                if type(opt) == "table" and (opt.type == "h1" or opt.type == "h2") and opt.text == ItemLabel(selected) then
                    selected.args[key] = nil
                end
            end
            yOffset = O.RenderWidgets(container, selected.args, contentWidth, nil, yOffset)
        end
    elseif groupOpt.emptyText then
        local fs = container:CreateFontString(nil, "OVERLAY", O.DESC_FONT)
        fs:SetPoint("TOPLEFT", container, "TOPLEFT", O.PAD + O.ROW_PAD, yOffset)
        fs:SetWidth(contentWidth - O.ROW_PAD * 2)
        fs:SetJustifyH("LEFT")
        fs:SetText(groupOpt.emptyText)
        fs:SetTextColor(unpack(O.TEXT_DESC))
        yOffset = yOffset - (fs:GetStringHeight() or 12) - O.SPACING
    end
    return yOffset
end

end

do -- Core/Options/PageBuilders.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: Page Builders
--
-- One generator: a page of editable items. The landing, modules and
-- global-options generators went when those pages did.
---------------------------------------------------------------------------


---------------------------------------------------------------------------
-- CreateManagedListPage
--
-- Standardized "list of editable items" page. Used wherever the user
-- has a collection of things (categories, drawers, bars, profiles...)
-- and needs to:
--   * Optionally Create new items via a button at the top of the list
--   * Optionally Reset to defaults
--   * Click each item to view / edit its details on the right
--
-- Visual design is intentionally cohesive with the User Manual page:
--   * Same title bar (O.BuildTitleBar) - addon icon, gold title, version
--   * Same list/detail chrome - gold-gradient selection highlight,
--     shared list width (O.ResolveListWidth), shared backdrops
--   * Detail panel auto-prepends an h1 with the item name, mirroring
--     the User Manual's `{ type="h1", text=page.title }` convention
--     (set `detailTitle = false` to opt out)
--   * Detail content uses the same rich content blocks (paragraph, h3,
--     note, divider, list, table, ...) interleaved with form widgets
--     (input, range, toggle, execute) so each page reads like docs
--     that happen to be editable.
--
-- Returns a FUNCTION (not a table) so each Refresh re-reads getItems
-- - items can be added/removed/reordered between renders without
-- re-registering the page. Pass the function directly to
-- BazUI:RegisterOptionsTable.
--
-- Internally produces the wrapper-group shape that the picker
-- expects: top-level intro blocks + create/reset executes + a single
-- `items` group whose `args` are one sub-group per item. Addons just
-- supply data + callbacks; layout is fully owned by BazUI.
--
-- config = {
--   pageName,            -- string, shown in title bar
--
--   intro,               -- optional string, rendered as a single `lead`
--                        -- block above the list/detail. Mutually exclusive
--                        -- with `introBlocks` - pass one or the other.
--   introBlocks,         -- optional array of content-block opt tables for
--                        -- richer intros (lead + note + list, etc.).
--                        -- Mirrors the User Manual page `blocks` field.
--
--   getItems,            -- () -> array. Each entry: { key, name, [order], [source], ... }
--                        --   key:    unique stable id; used for the args key + selection
--                        --           persistence.
--                        --   name:   shown in the left list AND as the detail
--                        --           panel's auto-h1 (unless detailTitle = false).
--                        --   order:  optional sort order. Defaults to position * 10
--                        --           when omitted.
--                        --   source: optional grouping label. When ANY item supplies
--                        --           one, the list switches to BazWidgetDrawers-style
--                        --           collapsible sections, one per source value.
--                        -- The function is called fresh on each render so the page
--                        -- always reflects current state.
--
--   buildDetail,         -- (item) -> array of opt tables for the detail pane.
--                        -- Pass widgets/blocks in display order; each opt is a
--                        -- standard widget definition (see ContentFactories /
--                        -- WidgetFactories for valid `type` values). Order is
--                        -- assigned automatically from array position.
--
--   detailTitle,         -- optional. Default true. When truthy, an h1 with
--                        -- item.name is auto-prepended to the detail panel
--                        -- (matches User Manual page-content style). Pass
--                        --   false      to suppress the auto-header
--                        --   "h1"/"h2"/"h3"  to use a smaller heading
--
--   onCreate,            -- optional () -> ()
--                        --   When set, adds a "Create New" execute at the top of
--                        --   the list. Called when clicked. Caller is responsible
--                        --   for calling BazUI:RefreshOptions(...) afterward
--                        --   so the new item appears.
--   createButtonText,    -- optional, defaults to "Create New".
--
--   onReset,             -- optional () -> ()
--                        --   Same pattern as onCreate; surfaces a Reset button
--                        --   below Create.
--   resetButtonText,     -- optional, defaults to "Reset to Defaults".
--
--   onMoveUp,            -- optional (item) -> ()
--   onMoveDown,          -- optional (item) -> ()
--                        --   When set, every row in the left list gets up /
--                        --   down arrow buttons on its right edge. Topmost
--                        --   and bottommost rows render their boundary arrow
--                        --   grayed out so the affordance is still visible.
--                        --   The callback receives the same `item` object
--                        --   getItems returned, so the caller can swap order
--                        --   with the adjacent neighbour and refresh. Replaces
--                        --   the "Order" range slider pattern - much less
--                        --   convoluted than asking users to type values
--                        --   between two existing orders.
-- }
---------------------------------------------------------------------------

function BazUI:CreateManagedListPage(addonName, config)
    return function()
        local args = {}

        -- Intro blocks render above the list/detail split. Either a
        -- single string (-> one lead block) or a full array of content
        -- blocks. introBlocks wins if both are passed.
        local introList = config.introBlocks
        if (not introList or #introList == 0) and config.intro then
            introList = { { type = "lead", text = config.intro } }
        end
        if introList then
            for i, block in ipairs(introList) do
                -- Negative orders so intro renders before create/reset.
                block.order = -100 + i
                args["intro_" .. i] = block
            end
        end

        -- Top-level execute buttons. CreateTwoPanelLayout collects any
        -- non-group execute that appears BEFORE a group (sorted by
        -- order) into executeArgs and renders them at the top of the
        -- LEFT list inside the picker.
        if config.onCreate then
            args.createBtn = {
                order = 0,
                type  = "execute",
                name  = config.createButtonText or "Create New",
                func  = config.onCreate,
            }
        end
        if config.onReset then
            args.resetBtn = {
                order = 1,
                type  = "execute",
                name  = config.resetButtonText or "Reset to Defaults",
                func  = config.onReset,
            }
        end

        -- Resolve the auto-h1 detail title behavior up front.
        --   nil / true  -> "h1" (default - matches User Manual)
        --   false       -> no auto-title
        --   "h2"/"h3"   -> use that heading level
        local detailTitleType
        if config.detailTitle == false then
            detailTitleType = nil
        elseif type(config.detailTitle) == "string" then
            detailTitleType = config.detailTitle
        else
            detailTitleType = "h1"
        end

        -- Build the wrapper group whose `.args` contain one sub-group
        -- per item. the picker scans the wrapper, treats
        -- each sub-group as a list row (clicking selects it), and
        -- renders the selected sub-group's args in the detail pane via
        -- O.RenderWidgets.
        --
        -- Detail-arg construction (the buildDetail call + block
        -- enumeration) is DEFERRED into a closure stored on each
        -- item's `_lazyDetailBuild`. the picker evaluates
        -- this on first selection - so a page with N items only ever
        -- builds N=1's worth of detail tables initially, instead of
        -- doing N x buildDetail upfront on every render. That used to
        -- be one of BazUI's biggest transient allocators on first
        -- page open (multiple MB of intermediate Lua tables /
        -- closures captured by buildDetail bodies).
        local items = (config.getItems and config.getItems()) or {}
        local itemArgs = {}
        for i, item in ipairs(items) do
            local itemName = item.name or item.label or tostring(item.key or i)
            local capturedItem = item
            local capturedName = itemName

            local function BuildDetailArgs()
                local detailArgs = {}
                local idx = 0

                -- Auto-h1 page title - matches the User Manual's
                -- RenderPageContent which prepends
                -- `{ type="h1", text=page.title }` to every page's blocks.
                if detailTitleType then
                    idx = idx + 1
                    detailArgs["b_" .. idx] = {
                        order = idx,
                        type  = detailTitleType,
                        text  = capturedName,
                    }
                end

                -- buildDetail provides the per-item content blocks.
                -- Order is overwritten by array position so
                -- caller-supplied orders never collide with the auto-h1.
                local userBlocks = (config.buildDetail and config.buildDetail(capturedItem)) or {}
                for _, block in ipairs(userBlocks) do
                    idx = idx + 1
                    block.order = idx
                    detailArgs["b_" .. idx] = block
                end

                return detailArgs
            end

            local itemKey = tostring(item.key or i)
            itemArgs["item_" .. itemKey] = {
                order            = item.order or (i * 10),
                type             = "group",
                name             = itemName,
                source           = item.source,
                args             = nil,                -- lazy - filled on first selection
                _lazyDetailBuild = BuildDetailArgs,
                -- Stash the original item so the row's move handlers
                -- can hand it back to config.onMoveUp/onMoveDown - the
                -- inner group is what the picker sees, not
                -- the original getItems() entry.
                _item  = item,
            }
        end

        -- Wrap the caller's per-item onMove* hooks so they always
        -- receive the original `item` object, not the inner wrapper
        -- group the picker passes around. Keeps the public
        -- API symmetric with buildDetail (also gets the item).
        local wrappedMoveUp = config.onMoveUp and function(childGroup)
            if childGroup and childGroup._item then
                config.onMoveUp(childGroup._item)
            end
        end or nil
        local wrappedMoveDown = config.onMoveDown and function(childGroup)
            if childGroup and childGroup._item then
                config.onMoveDown(childGroup._item)
            end
        end or nil

        args.items = {
            order      = 10,
            type       = "group",
            name       = "",      -- empty so no header renders above the list/detail
            args       = itemArgs,
            onMoveUp   = wrappedMoveUp,
            onMoveDown = wrappedMoveDown,
        }

        return {
            name = config.pageName or addonName,
            type = "group",
            args = args,
        }
    end
end

end

do -- Core/Options/ContentFactories.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: Content Block Factories
--
-- Extends O.widgetFactories with rich content block types used by the
-- User Manual and any settings page that wants documentation-style
-- content. All blocks share the same factory contract:
--
--     factory(parent, opt, contentWidth) -> (frame, height)
--
-- Block types added here:
--   Text presets:  h1, h2, h3, h4, paragraph, lead, caption, quote
--   Lists:         list  (ordered/unordered, nestable, custom markers)
--   Layout:        collapsible, divider, spacer
--   Media:         image
--   Callouts:      note  (tip / info / warning)
--   Code:          code  (monospace box)
--   Tabular:       table (header row + data rows)
---------------------------------------------------------------------------

local O = BazUI._Options

---------------------------------------------------------------------------
-- Style constants for content blocks
---------------------------------------------------------------------------

O.NOTE_BG = {
    tip     = { 0.10, 0.30, 0.10, 0.55 },  -- soft green
    info    = { 0.10, 0.20, 0.35, 0.55 },  -- soft blue
    warning = { 0.40, 0.20, 0.05, 0.55 },  -- amber/orange
    danger  = { 0.40, 0.10, 0.10, 0.55 },  -- red
}
O.NOTE_BORDER = {
    tip     = { 0.40, 0.85, 0.40, 0.85 },
    info    = { 0.45, 0.65, 1.00, 0.85 },
    warning = { 1.00, 0.75, 0.20, 0.85 },
    danger  = { 1.00, 0.30, 0.30, 0.85 },
}
O.NOTE_LABEL = {
    tip     = "TIP",
    info    = "NOTE",
    warning = "WARNING",
    danger  = "DANGER",
}

O.CODE_BG     = { 0.04, 0.04, 0.06, 0.85 }
O.CODE_BORDER = { 0.20, 0.20, 0.25, 0.85 }
O.CODE_TEXT   = { 0.85, 1.00, 0.65 }      -- soft green-yellow

O.QUOTE_BAR     = { 1.00, 0.82, 0.00, 0.7 }
O.TABLE_HEADER_BG = { 0.10, 0.10, 0.14, 0.85 }
O.TABLE_ROW_ALT   = { 0.06, 0.06, 0.09, 0.45 }
O.DIVIDER_COLOR   = { 0.40, 0.35, 0.20, 0.6 }

---------------------------------------------------------------------------
-- Text preset registry
---------------------------------------------------------------------------

-- The space between one line of a paragraph and the next.
--
-- The game's font strings set this to nought, which is right for a
-- button's label and wrong for anything somebody reads a sentence of.
-- Every wrapped block here - paragraphs, notes, list items, table cells -
-- takes it, because a page where only some of the text breathes reads
-- worse than one where none of it does.
O.TEXT_LEADING = 4

O.TEXT_PRESETS = {
    h1        = { font = "GameFontNormalLarge",     color = O.GOLD,     marginBot = 8,  accent = "underline" },
    h2        = { font = "GameFontHighlightMedium", color = O.GOLD,     marginBot = 4,  accent = "underline" },
    h3        = { font = "GameFontHighlight",       color = O.GOLD,     marginBot = 3 },
    h4        = { font = "GameFontHighlightSmall",  color = O.GOLD,     marginBot = 2 },
    paragraph = { font = "GameFontHighlight",       color = O.TEXT_NORMAL, marginBot = 4, wrap = true, lead = true },
    lead      = { font = "GameFontHighlight",       color = O.WHITE,    marginBot = 6, wrap = true, lead = true },
    caption   = { font = "GameFontHighlightSmall",  color = O.DIM,      marginBot = 4, wrap = true, lead = true, justify = "CENTER" },
    quote     = { font = "GameFontHighlight",       color = O.DIM,      marginBot = 6, wrap = true, lead = true, indent = 14, leftBar = true },
}

-- Air above a block, decided by what the block is.
--
-- Blocks used to stack with the same two pixels between every pair of
-- them, which is the gap a settings page wants between two rows of
-- controls and nothing like the gap a page of prose wants before a
-- heading. Reading works on grouping: a heading belongs to what comes
-- after it, so the space above it has to be clearly larger than the
-- space below it, or the eye cannot tell which paragraph the heading
-- is introducing.
--
-- Nothing is added above the first block on a page, which already has
-- the page's own top padding.
O.BLOCK_MARGIN_TOP = {
    h1        = 24,
    h2        = 20,
    h3        = 16,
    h4        = 12,
    paragraph = 8,
    lead      = 8,
    caption   = 4,
    quote     = 12,
    list      = 10,
    note      = 14,
    code      = 12,
    table     = 14,
    image     = 14,
    imageRow  = 14,
    collapsible = 14,
}

-- The air above a block, asked for rather than worked out again.
--
-- Three different loops stack widgets - the page renderer, the widget
-- renderer under it, and the nested-block renderer - and the margins
-- went into the third one alone, which draws nothing a reader sees on
-- its own. Twice. This is the only place that answers the question now,
-- and all three ask it.
function O.MarginTop(opt, first)
    if first or type(opt) ~= "table" then return 0 end
    return O.BLOCK_MARGIN_TOP[opt.type] or 0
end

local function CreateTextWidget(presetName)
    return function(parent, opt, contentWidth)
        local preset = O.TEXT_PRESETS[presetName]
        local frame = CreateFrame("Frame", nil, parent)

        local indent = preset.indent or 0
        local fs = frame:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(preset.font)
        fs:SetPoint("TOPLEFT", indent, 0)
        fs:SetWidth(contentWidth - indent)
        fs:SetJustifyH(preset.justify or "LEFT")
        fs:SetText(opt.text or opt.name or "")
        fs:SetTextColor(unpack(preset.color))
        if preset.wrap then fs:SetWordWrap(true) end
        if preset.lead then fs:SetSpacing(O.TEXT_LEADING) end

        local textH = fs:GetStringHeight()
        local totalH = textH + (preset.marginBot or 0)

        -- Underline accent for h1/h2
        if preset.accent == "underline" then
            local line = frame:CreateTexture(nil, "ARTWORK")
            line:SetHeight(1)
            line:SetPoint("TOPLEFT", fs, "BOTTOMLEFT", 0, -3)
            line:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, -textH - 3)
            line:SetColorTexture(unpack(O.HEADER_LINE))
            totalH = totalH + 4
        end

        -- Left vertical bar accent (for quotes)
        if preset.leftBar then
            local bar = frame:CreateTexture(nil, "ARTWORK")
            bar:SetWidth(2)
            bar:SetPoint("TOPLEFT", 4, 0)
            bar:SetPoint("BOTTOMLEFT", 4, -textH)
            bar:SetColorTexture(unpack(O.QUOTE_BAR))
        end

        frame:SetSize(contentWidth, totalH)
        return frame, totalH
    end
end

---------------------------------------------------------------------------
-- List block (bulleted/numbered, nestable)
---------------------------------------------------------------------------

local DEFAULT_MARKERS = { "*", "-", ">" }

local function GetOrderedLabel(index, depth)
    -- depth 0: 1. 2. 3.    depth 1: a. b. c.    depth 2: i. ii. iii.
    if depth == 0 then
        return index .. "."
    elseif depth == 1 then
        local letter = string.char(string.byte("a") + ((index - 1) % 26))
        return letter .. "."
    else
        -- Crude roman numerals up to ~10
        local roman = { "i", "ii", "iii", "iv", "v", "vi", "vii", "viii", "ix", "x" }
        return (roman[index] or tostring(index)) .. "."
    end
end

local function RenderListItems(parent, items, opts, depth, contentWidth, startY)
    depth = depth or 0
    local y = startY or 0
    local ordered = opts.ordered
    local marker = opts.marker
    local indentPerLevel = 18
    local indent = depth * indentPerLevel
    local markerWidth = 18
    -- Between one item and the next, which has to beat the space between
    -- two lines inside an item or a wrapped item reads as two items.
    local lineSpacing = 9

    for i, item in ipairs(items or {}) do
        local isNestedList = (type(item) == "table" and item.items)

        if isNestedList then
            -- Nested list: recurse with deeper depth
            local nestedOpts = {
                ordered = item.ordered ~= nil and item.ordered or ordered,
                marker  = item.marker  or marker,
            }
            y = RenderListItems(parent, item.items, nestedOpts, depth + 1, contentWidth, y)
        else
            local text = (type(item) == "table") and (item.text or "") or tostring(item)

            -- Marker label (text or atlas/texture)
            local markerStr
            if ordered then
                markerStr = GetOrderedLabel(i, depth)
            elseif type(marker) == "string" then
                markerStr = marker
            else
                markerStr = DEFAULT_MARKERS[(depth % #DEFAULT_MARKERS) + 1]
            end

            local row = CreateFrame("Frame", nil, parent)
            row:SetPoint("TOPLEFT", indent, y)
            row:SetWidth(contentWidth - indent)

            local markerFs = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            markerFs:SetPoint("TOPLEFT", 0, 0)
            markerFs:SetWidth(markerWidth)
            markerFs:SetJustifyH("LEFT")
            markerFs:SetText(markerStr)
            markerFs:SetTextColor(unpack(O.GOLD))

            local body = row:CreateFontString(nil, "OVERLAY")
            body:SetFontObject("GameFontHighlight")
            body:SetPoint("TOPLEFT", markerWidth + 4, 0)
            body:SetWidth(contentWidth - indent - markerWidth - 4)
            body:SetJustifyH("LEFT")
            body:SetText(text)
            body:SetTextColor(unpack(O.TEXT_NORMAL))
            body:SetWordWrap(true)
            body:SetSpacing(O.TEXT_LEADING)

            local h = math.max(body:GetStringHeight(), markerFs:GetStringHeight())
            row:SetHeight(h)
            y = y - h - lineSpacing
        end
    end

    return y
end

local function CreateListWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent)
    local endY = RenderListItems(frame, opt.items, opt, 0, contentWidth, 0)
    local h = math.abs(endY) + 2
    frame:SetSize(contentWidth, h)
    return frame, h
end

---------------------------------------------------------------------------
-- Image block
-- Supports: texture (file path), atlas (Blizzard atlas name), fileID (number)
---------------------------------------------------------------------------

local function CreateImageWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent)

    local desiredW = opt.width or contentWidth
    if desiredW > contentWidth then desiredW = contentWidth end
    local desiredH = opt.height  -- may be nil

    local tex = frame:CreateTexture(nil, "ARTWORK")
    if opt.atlas then
        tex:SetAtlas(opt.atlas)
        if not desiredH then
            -- Atlas knows its own native size; query via GetAtlasInfo if available
            local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(opt.atlas)
            if info and info.width and info.height and info.width > 0 then
                desiredH = math.floor(desiredW * (info.height / info.width))
            else
                desiredH = math.floor(desiredW * 0.5)
            end
        end
    elseif opt.fileID then
        tex:SetTexture(opt.fileID)
        desiredH = desiredH or math.floor(desiredW * 0.5)
    elseif opt.texture then
        tex:SetTexture(opt.texture)
        desiredH = desiredH or math.floor(desiredW * 0.5)
    end

    tex:SetSize(desiredW, desiredH or 100)
    -- Alignment
    local align = opt.align or "center"
    if align == "left" then
        tex:SetPoint("TOPLEFT", 0, 0)
    elseif align == "right" then
        tex:SetPoint("TOPRIGHT", 0, 0)
    else
        tex:SetPoint("TOP", 0, 0)
    end

    local totalH = (desiredH or 100)

    if opt.caption and opt.caption ~= "" then
        local cap = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cap:SetPoint("TOP", tex, "BOTTOM", 0, -4)
        cap:SetWidth(contentWidth)
        cap:SetJustifyH("CENTER")
        cap:SetWordWrap(true)
        cap:SetText(opt.caption)
        cap:SetTextColor(unpack(O.DIM))
        -- Measure the UNWRAPPED string width via a separate hidden
        -- FontString with no width constraint. cap:GetStringWidth() on a
        -- wrapped FontString returns the longest *wrapped* line, not the
        -- full string, so dividing by contentWidth always yields 1 line.
        local measure = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        measure:Hide()
        measure:SetText(opt.caption)
        local unwrappedW = measure:GetStringWidth() or 0
        measure:SetText("")
        local _, fontH = cap:GetFont()
        fontH = fontH or 12
        local numLines = math.max(1, math.ceil(unwrappedW / contentWidth))
        local capH = math.max(cap:GetStringHeight() or 0, numLines * fontH * 1.2)
        totalH = totalH + capH + 16
    end

    frame:SetSize(contentWidth, totalH)
    return frame, totalH
end

---------------------------------------------------------------------------
-- ImageRow block - image on one side, content blocks on the other
--
-- Reserves a fixed-width column for the image (with optional caption
-- underneath, same shape as the standalone image block) and renders
-- arbitrary content blocks alongside in the remaining width. Total
-- row height is whichever column is taller.
--
-- Use when:
--   * the image and a short paragraph / list / heading naturally
--     belong together visually
--   * you want to break up a wall of full-width screenshots with
--     a tighter shoulder-to-shoulder layout
--
-- Don't use when:
--   * the descriptive text is so long the image would feel orphaned
--     at the top - a centered full-width image + caption + body
--     reads better in that case
--   * the image deserves a "wow factor" full-width showing
--
-- Options:
--   texture | atlas | fileID  - image source (same precedence as
--                               the image block: atlas > fileID > texture)
--   imageWidth, imageHeight   - size of the image column. A value
--                               > 1 is treated as absolute pixels;
--                               a value between 0 and 1 is treated
--                               as a fraction of contentWidth (so
--                               imageWidth = 0.5 gives a half-width
--                               image column without the caller
--                               having to know the panel's pixel
--                               width). imageHeight defaults to 16:9
--                               of the resolved imageWidth.
--   imageSide                 - "left" (default) or "right"
--   caption                   - optional caption rendered below the
--                               image, sized to imageWidth
--   blocks                    - array of standard content blocks for
--                               the text column; rendered via the
--                               same RenderBlockList that drives
--                               regular page rendering, so anything
--                               nests freely (lists, notes, code,
--                               other images, even another imageRow)
---------------------------------------------------------------------------

local function CreateImageRowWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent)

    -- Resolve imageWidth: < 1 means "fraction of contentWidth", >= 1
    -- means absolute pixels. Same rule for imageHeight (against the
    -- resolved imageWidth-based 16:9 fallback if imageHeight is nil).
    local imageW = opt.imageWidth or 280
    if imageW > 0 and imageW < 1 then imageW = math.floor(contentWidth * imageW) end
    local imageH = opt.imageHeight or math.floor(imageW * 9 / 16)
    if imageH > 0 and imageH < 1 then imageH = math.floor(imageW * imageH) end
    local gap = O.PAD or 16
    local textW = contentWidth - imageW - gap
    if textW < 100 then
        -- Pathological case: content area too narrow to host both
        -- columns at the requested image size. Shrink image to leave
        -- the text at least 100 px so the renderer doesn't choke.
        imageW = math.max(80, contentWidth - 100 - gap)
        imageH = math.floor(imageW * (opt.imageHeight and (opt.imageHeight / (opt.imageWidth or imageW)) or (9 / 16)))
        textW = contentWidth - imageW - gap
    end
    local imageSide = opt.imageSide or "left"

    -- Image column container (image + optional caption stacked)
    local imageFrame = CreateFrame("Frame", nil, frame)
    imageFrame:SetSize(imageW, imageH)

    local tex = imageFrame:CreateTexture(nil, "ARTWORK")
    -- Fixed size + TOPLEFT anchor so the texture holds its aspect
    -- ratio when imageFrame grows to fit the caption underneath.
    -- (SetAllPoints would stretch the texture vertically with the
    -- frame, squishing the image and dragging the caption anchor
    -- below the row's bounds.)
    tex:SetSize(imageW, imageH)
    tex:SetPoint("TOPLEFT", imageFrame, "TOPLEFT", 0, 0)
    if opt.atlas then
        tex:SetAtlas(opt.atlas)
    elseif opt.fileID then
        tex:SetTexture(opt.fileID)
    elseif opt.texture then
        tex:SetTexture(opt.texture)
    end

    local imageColH = imageH
    if opt.caption and opt.caption ~= "" then
        local cap = imageFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        cap:SetPoint("TOP", tex, "BOTTOM", 0, -4)
        cap:SetWidth(imageW)
        cap:SetJustifyH("CENTER")
        cap:SetWordWrap(true)
        cap:SetText(opt.caption)
        cap:SetTextColor(unpack(O.DIM))
        -- Measure unwrapped string width via a hidden, unconstrained
        -- FontString (cap:GetStringWidth() on a wrapped FontString
        -- returns the longest wrapped line, not the full unwrapped text).
        local measure = imageFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        measure:Hide()
        measure:SetText(opt.caption)
        local unwrappedW = measure:GetStringWidth() or 0
        measure:SetText("")
        local _, fontH = cap:GetFont()
        fontH = fontH or 12
        local numLines = math.max(1, math.ceil(unwrappedW / imageW))
        local capH = math.max(cap:GetStringHeight() or 0, numLines * fontH * 1.2)
        imageColH = imageH + capH + 16
    end
    imageFrame:SetHeight(imageColH)

    -- Text column - render arbitrary content blocks via RenderBlockList
    local textFrame = CreateFrame("Frame", nil, frame)
    textFrame:SetWidth(textW)

    local textBottom = O.RenderBlockList(textFrame, opt.blocks, textW, 0) or 0
    local textColH = -textBottom
    if textColH < 0 then textColH = 0 end
    -- RenderBlockList tacks an O.SPACING after the last block; trim
    -- it so the row's bottom edge sits flush with the last block.
    if textColH > (O.SPACING or 0) then
        textColH = textColH - (O.SPACING or 0)
    end
    textFrame:SetHeight(textColH > 0 and textColH or 1)

    -- Position columns
    if imageSide == "right" then
        textFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        imageFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", textW + gap, 0)
    else
        imageFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
        textFrame:SetPoint("TOPLEFT", frame, "TOPLEFT", imageW + gap, 0)
    end

    local totalH = math.max(imageColH, textColH)
    if totalH < 1 then totalH = imageColH end
    frame:SetSize(contentWidth, totalH)
    return frame, totalH
end

---------------------------------------------------------------------------
-- Note (callout) block
---------------------------------------------------------------------------

-- The gap between the box edge and its text, on every side.
local NOTE_INSET = 14

local function CreateNoteWidget(parent, opt, contentWidth)
    local style = opt.style or "info"
    local bgColor = O.NOTE_BG[style] or O.NOTE_BG.info
    local borderColor = O.NOTE_BORDER[style] or O.NOTE_BORDER.info
    local label = opt.label or O.NOTE_LABEL[style] or "NOTE"

    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetWidth(contentWidth)
    BazUI.Skin.Theme.ApplyFlatPanel(frame, bgColor, borderColor)

    -- Left accent strip in border color
    local strip = frame:CreateTexture(nil, "ARTWORK")
    strip:SetWidth(3)
    strip:SetPoint("TOPLEFT", 4, -4)
    strip:SetPoint("BOTTOMLEFT", 4, 4)
    strip:SetColorTexture(borderColor[1], borderColor[2], borderColor[3], 1)

    -- Label (e.g. "TIP", "WARNING")
    local labelFs = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    labelFs:SetPoint("TOPLEFT", NOTE_INSET, -9)
    labelFs:SetText(label)
    labelFs:SetTextColor(borderColor[1], borderColor[2], borderColor[3], 1)

    -- Body text
    --
    -- The inset is the same on both sides. It used to be 14 on the left
    -- and whatever was left over on the right, which came to 8, and a
    -- box with uneven margins reads as a box whose text is falling out
    -- of it.
    local body = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    body:SetPoint("TOPLEFT", labelFs, "BOTTOMLEFT", 0, -4)
    body:SetWidth(contentWidth - NOTE_INSET * 2)
    body:SetJustifyH("LEFT")
    body:SetText(opt.text or "")
    body:SetTextColor(unpack(O.TEXT_NORMAL))
    body:SetWordWrap(true)
    body:SetSpacing(O.TEXT_LEADING)

    local h = labelFs:GetStringHeight() + body:GetStringHeight() + 24
    frame:SetHeight(h)
    return frame, h
end

---------------------------------------------------------------------------
-- Code block
---------------------------------------------------------------------------

local function CreateCodeWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetWidth(contentWidth)
    BazUI.Skin.Theme.ApplyFlatPanel(frame, O.CODE_BG, O.CODE_BORDER)

    local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("TOPLEFT", 12, -10)
    fs:SetWidth(contentWidth - 24)
    fs:SetJustifyH("LEFT")
    fs:SetText(opt.text or "")
    fs:SetTextColor(unpack(O.CODE_TEXT))
    fs:SetWordWrap(true)
    fs:SetSpacing(O.TEXT_LEADING - 1)

    local h = fs:GetStringHeight() + 20
    frame:SetHeight(h)
    return frame, h
end

---------------------------------------------------------------------------
-- Divider block
---------------------------------------------------------------------------

local function CreateDividerWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent)
    local h = (opt.height or 1) + 8
    frame:SetSize(contentWidth, h)
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetHeight(opt.height or 1)
    line:SetPoint("LEFT", 0, 0)
    line:SetPoint("RIGHT", 0, 0)
    line:SetColorTexture(unpack(opt.color or O.DIVIDER_COLOR))
    return frame, h
end

---------------------------------------------------------------------------
-- Spacer block
---------------------------------------------------------------------------

local function CreateSpacerWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent)
    local h = opt.height or 12
    frame:SetSize(contentWidth, h)
    return frame, h
end

---------------------------------------------------------------------------
-- Preview block
--
-- A live picture of what the page changes: nameplates, a bar, a window.
-- The page gives the box; the addon draws in it.
--
--   height  - how tall the box is
--   draw    - function(box, width), called when the box is built and
--             again whenever the page is brought up to date (a setting
--             changed). Keep the frames you draw and hand them back to
--             each new box rather than making new ones every time: a
--             page is built afresh whenever it opens.
--
-- Pin it (pinned = true in a spec) and it stays at the top of the page
-- while the settings scroll under it, so a slider far down the page can
-- still be watched as it moves.
---------------------------------------------------------------------------

O.PREVIEW_BG     = { 0.03, 0.03, 0.04, 0.90 }
O.PREVIEW_BORDER = { 0.40, 0.35, 0.20, 0.80 }

local function CreatePreviewWidget(parent, opt, contentWidth)
    local h = opt.height or 120
    local frame = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    frame:SetSize(contentWidth, h)
    BazUI.Skin.Theme.ApplyFlatPanel(frame, O.PREVIEW_BG, O.PREVIEW_BORDER)
    frame:SetClipsChildren(true)
    if type(opt.draw) == "function" then
        O.SyncRow(frame, function(self)
            local ok, err = pcall(opt.draw, self, contentWidth)
            if not ok and geterrorhandler then geterrorhandler()(err) end
        end)
    end
    return frame, h
end

---------------------------------------------------------------------------
-- Table block
---------------------------------------------------------------------------

-- Cells wrap, and each row is as tall as its tallest cell, so long
-- descriptions read in full instead of being cut off with an ellipsis.
-- Column widths: opt.columnWidths as fractions of the content width;
-- otherwise a two-column table gives the first (label) column 38% and
-- wider tables split evenly.
local MIN_ROW_H = 26
local CELL_PAD  = 9
-- How far a cell's text sits in from the left of its column, and the gap
-- kept clear on its right so a wrapped line never runs into the next
-- column's first letter.
local CELL_INSET = 10
local CELL_GUTTER = 12

local function ColumnWidths(opt, nCols, contentWidth)
    local fractions = opt.columnWidths
    if not fractions then
        if nCols == 2 then
            fractions = { 0.38, 0.62 }
        else
            fractions = {}
            for i = 1, nCols do fractions[i] = 1 / nCols end
        end
    end
    local widths, x = {}, {}
    local left = 0
    for i = 1, nCols do
        x[i] = left
        widths[i] = math.floor(contentWidth * (fractions[i] or (1 / nCols)))
        left = left + widths[i]
    end
    return widths, x
end

local function CreateTableWidget(parent, opt, contentWidth)
    local frame = CreateFrame("Frame", nil, parent)
    local cols = opt.columns or {}
    local rows = opt.rows or {}
    local nCols = math.max(#cols, 1)
    for _, row in ipairs(rows) do
        if #row > nCols then nCols = #row end
    end
    local colW, colX = ColumnWidths(opt, nCols, contentWidth)
    local headerH = 26

    -- Header row
    if #cols > 0 then
        local hdrBg = frame:CreateTexture(nil, "BACKGROUND")
        hdrBg:SetHeight(headerH)
        hdrBg:SetPoint("TOPLEFT", 0, 0)
        hdrBg:SetPoint("TOPRIGHT", 0, 0)
        hdrBg:SetColorTexture(unpack(O.TABLE_HEADER_BG))

        for i, col in ipairs(cols) do
            local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            fs:SetPoint("TOPLEFT", colX[i] + CELL_INSET, -7)
            fs:SetWidth(colW[i] - CELL_INSET - CELL_GUTTER)
            fs:SetJustifyH("LEFT")
            fs:SetText(col)
            fs:SetTextColor(unpack(O.GOLD))
        end
    end

    local y = #cols > 0 and -(headerH + 2) or 0
    for r, row in ipairs(rows) do
        local cells, rowH = {}, MIN_ROW_H
        for c, cell in ipairs(row) do
            local fs = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            fs:SetPoint("TOPLEFT", colX[c] + CELL_INSET, y - CELL_PAD)
            fs:SetWidth(colW[c] - CELL_INSET - CELL_GUTTER)
            fs:SetJustifyH("LEFT")
            fs:SetJustifyV("TOP")
            fs:SetWordWrap(true)
            fs:SetNonSpaceWrap(true)
            fs:SetSpacing(O.TEXT_LEADING)
            fs:SetText(tostring(cell or ""))
            fs:SetTextColor(unpack(O.TEXT_NORMAL))
            cells[c] = fs
            rowH = math.max(rowH, math.ceil(fs:GetStringHeight() or 0) + CELL_PAD * 2)
        end
        for _, fs in ipairs(cells) do
            fs:SetHeight(rowH - CELL_PAD * 2)
        end
        if r % 2 == 0 then
            local bg = frame:CreateTexture(nil, "BACKGROUND")
            bg:SetHeight(rowH)
            bg:SetPoint("TOPLEFT", 0, y)
            bg:SetPoint("TOPRIGHT", 0, y)
            bg:SetColorTexture(unpack(O.TABLE_ROW_ALT))
        end
        y = y - rowH
    end

    local h = math.abs(y) + 4
    frame:SetSize(contentWidth, h)
    return frame, h
end

---------------------------------------------------------------------------
-- Collapsible block - animated expand/collapse with persistent state
---------------------------------------------------------------------------

-- Saved state lives in BazUIDB.collapsibles. The DB is created by
-- the BazUI loader; we lazy-init the sub-table on first use.
local function GetCollapsibleState(key, defaultCollapsed)
    if not key then return defaultCollapsed end
    BazUIDB = BazUIDB or {}
    BazUIDB.collapsibles = BazUIDB.collapsibles or {}
    if BazUIDB.collapsibles[key] == nil then
        return defaultCollapsed
    end
    return BazUIDB.collapsibles[key]
end

local function SaveCollapsibleState(key, collapsed)
    if not key then return end
    BazUIDB = BazUIDB or {}
    BazUIDB.collapsibles = BazUIDB.collapsibles or {}
    BazUIDB.collapsibles[key] = collapsed
end

-- Smooth height + alpha animation using OnUpdate
local function AnimateCollapse(frame, fromH, toH, fromA, toA, duration, onComplete)
    local elapsed = 0
    frame:SetScript("OnUpdate", function(self, dt)
        elapsed = elapsed + dt
        local t = math.min(elapsed / duration, 1)
        -- Ease out cubic for natural feel
        local eased = 1 - (1 - t) * (1 - t) * (1 - t)
        local h = fromH + (toH - fromH) * eased
        local a = fromA + (toA - fromA) * eased
        self:SetHeight(math.max(h, 0.001))
        self:SetAlpha(a)
        if t >= 1 then
            self:SetScript("OnUpdate", nil)
            if onComplete then onComplete() end
        end
    end)
end

-- Recursively render a list of blocks into a parent, returning total height.
-- Each block anchors to the previous block's BOTTOMLEFT so height changes
-- propagate naturally. Returns the bottom Y offset (negative).
local function RenderBlockList(parent, blocks, contentWidth, startY)
    local y = startY or 0
    local first = true
    for _, block in ipairs(blocks or {}) do
        local factory = O.widgetFactories[block.type]
        if factory then
            y = y - O.MarginTop(block, first)
            local widget, h = factory(parent, block, contentWidth)
            widget:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y)
            widget:Show()
            y = y - h - O.SPACING
            first = false
        end
    end
    return y
end

O.RenderBlockList = RenderBlockList

local function CreateCollapsibleWidget(parent, opt, contentWidth)
    local titleStyle = opt.style or "h3"
    local preset = O.TEXT_PRESETS[titleStyle] or O.TEXT_PRESETS.h3

    -- Auto-derive a key if none provided so persistent state still works
    local key = opt.key or ("auto:" .. tostring(opt.title or "?"))
    local startCollapsed = opt.collapsed
    if startCollapsed == nil then startCollapsed = true end
    local isCollapsed = GetCollapsibleState(key, startCollapsed)

    local outer = CreateFrame("Frame", nil, parent)
    outer:SetWidth(contentWidth)

    -- Header row (clickable)
    local header = CreateFrame("Button", nil, outer)
    header:SetPoint("TOPLEFT", 0, 0)
    header:SetPoint("TOPRIGHT", 0, 0)
    header:SetHeight(26)
    header:RegisterForClicks("LeftButtonUp")

    -- Hover background
    local hoverBg = header:CreateTexture(nil, "BACKGROUND")
    hoverBg:SetAllPoints()
    hoverBg:SetColorTexture(1, 1, 1, 0.04)
    hoverBg:Hide()

    -- [+]/[-] icon
    local icon = Library.CreateCollapseIcon(header, 14, isCollapsed)
    icon:SetPoint("LEFT", 2, 0)

    -- Title text
    local title = header:CreateFontString(nil, "OVERLAY")
    title:SetFontObject(preset.font)
    title:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    title:SetPoint("RIGHT", -4, 0)
    title:SetJustifyH("LEFT")
    title:SetText(opt.title or "")
    title:SetTextColor(unpack(preset.color))

    -- Optional underline accent below header (for h2/h1 styles)
    if preset.accent == "underline" then
        local line = header:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("BOTTOMLEFT", title, "BOTTOMLEFT", 0, -2)
        line:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -4, 1)
        line:SetColorTexture(unpack(O.HEADER_LINE))
    end

    -- Children container (rendered once, shown/hidden + height-animated)
    local body = CreateFrame("Frame", nil, outer)
    body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 12, -4)
    body:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -4)
    body:SetClipsChildren(true)

    local innerWidth = contentWidth - 12
    local bottomY = O.RenderBlockList(body, opt.blocks, innerWidth, 0)
    local bodyContentH = math.abs(bottomY)
    body:SetHeight(bodyContentH)

    if isCollapsed then
        body:SetHeight(0.001)
        body:SetAlpha(0)
    else
        body:SetAlpha(1)
    end

    local function UpdateOuterHeight()
        local h = header:GetHeight() + 4 + body:GetHeight()
        outer:SetHeight(h)
        -- If the outer frame is in a chain of relative-anchored siblings,
        -- height changes propagate automatically. If it lives in a parent
        -- using absolute positioning, we fire a callback so the parent
        -- can re-flow if it cares.
        if outer._onHeightChanged then outer._onHeightChanged() end
    end

    UpdateOuterHeight()

    header:SetScript("OnEnter", function() hoverBg:Show() end)
    header:SetScript("OnLeave", function() hoverBg:Hide() end)
    header:SetScript("OnClick", function()
        isCollapsed = not isCollapsed
        SaveCollapsibleState(key, isCollapsed)
        if isCollapsed then
            Library.SetCollapseIcon(icon, true)
            AnimateCollapse(body, body:GetHeight(), 0.001, body:GetAlpha(), 0, 0.18, function()
                UpdateOuterHeight()
            end)
            -- Also update outer height progressively during the animation
            local tickElapsed = 0
            outer:SetScript("OnUpdate", function(self, dt)
                tickElapsed = tickElapsed + dt
                UpdateOuterHeight()
                if tickElapsed > 0.3 then self:SetScript("OnUpdate", nil) end
            end)
        else
            Library.SetCollapseIcon(icon, false)
            AnimateCollapse(body, body:GetHeight(), bodyContentH, body:GetAlpha(), 1, 0.20, function()
                UpdateOuterHeight()
            end)
            local tickElapsed = 0
            outer:SetScript("OnUpdate", function(self, dt)
                tickElapsed = tickElapsed + dt
                UpdateOuterHeight()
                if tickElapsed > 0.3 then self:SetScript("OnUpdate", nil) end
            end)
        end
    end)

    return outer, outer:GetHeight()
end

---------------------------------------------------------------------------
-- Register all factories
---------------------------------------------------------------------------

O.widgetFactories.h1          = CreateTextWidget("h1")
O.widgetFactories.h2          = CreateTextWidget("h2")
O.widgetFactories.h3          = CreateTextWidget("h3")
O.widgetFactories.h4          = CreateTextWidget("h4")
O.widgetFactories.paragraph   = CreateTextWidget("paragraph")
O.widgetFactories.lead        = CreateTextWidget("lead")
O.widgetFactories.caption     = CreateTextWidget("caption")
O.widgetFactories.quote       = CreateTextWidget("quote")
O.widgetFactories.list        = CreateListWidget
O.widgetFactories.image       = CreateImageWidget
O.widgetFactories.imageRow    = CreateImageRowWidget
O.widgetFactories.note        = CreateNoteWidget
O.widgetFactories.code        = CreateCodeWidget
O.widgetFactories.divider     = CreateDividerWidget
O.widgetFactories.spacer      = CreateSpacerWidget
O.widgetFactories.preview     = CreatePreviewWidget
O.widgetFactories.table       = CreateTableWidget
O.widgetFactories.collapsible = CreateCollapsibleWidget

end

do -- Core/Options/Registration.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: Registration & Blizzard Settings integration
--
-- Options live in the standard Options > AddOns panel:
--   * "BazUI" is the addon's category. Its canvas shows BazUI's own pages
--     (General, Skin, Profiles) as tabs across the top.
--   * Every module is a subcategory under BazUI, and so is the User
--     Manual, which is a module's worth of pages without a module. Each
--     canvas shows its pages the same way: Blizzard's panel nests two
--     levels deep, so pages become tabs rather than a third level.
--
-- Modules register exactly as before:
--   BazUI:RegisterOptionsTable(key, tableOrFunc)
--   BazUI:AddToSettings(key, label, parentKey)
-- A key with no parentKey is a module (its own subcategory); a key with a
-- parentKey is a page (a tab) inside that module's canvas. Pages render
-- through the same widget factories as always; the panel only supplies
-- the frame they render into.
---------------------------------------------------------------------------

local O = BazUI._Options
local optionsTables = BazUI._optionsTables or {}
BazUI._optionsTables = optionsTables

local ROOT_KEY         = options.addonName
-- Air between a pinned header and the page that scrolls under it, and
-- between the controls sitting side by side in it.
local PINNED_GAP       = 10
local PINNED_ROW_GAP   = 16
local TAB_GAP          = 16
local TAB_INSET        = 4
local TAB_HEIGHT       = 24

local rootCategory      -- Blizzard category object for BazUI
local categories = {}   -- [moduleKey] = Blizzard category (root or subcategory)
local canvases   = {}   -- [moduleKey] = canvas frame registered with the panel

---------------------------------------------------------------------------
-- Page ordering
---------------------------------------------------------------------------

-- Returns the ordered pages of one module's canvas. The module's own
-- entry is included only when it has no pages, so a module normally
-- opens straight onto its first page.
local function GetPagesFor(parentName)
    local parentEntry = optionsTables[parentName]
    local children = {}
    for name, entry in pairs(optionsTables) do
        if entry.parent == parentName and entry.displayName then
            children[#children + 1] = { key = name, label = entry.displayName, order = entry.order }
        end
    end
    -- Sort order: General first, the module's own pages next (by the
    -- order given to AddToSettings, else alphabetical), then Global
    -- Settings, Profiles, and the User Manual last so docs sit at the
    -- end of every tab strip. Old labels ("User Guide", "Settings",
    -- "Global Options") map to the same slots.
    local function Rank(label, order)
        if order then return 100 + order end
        if label == "General" or label == "General Settings" or label == "Settings"
            then return 1 end
        if label == "Global Settings" or label == "Global Options"
            then return 600 end
        if label == "Profiles"
            then return 800 end
        if label == "User Manual" or label == "User Guide"
            then return 900 end
        return 500
    end
    table.sort(children, function(a, b)
        local ra, rb = Rank(a.label, a.order), Rank(b.label, b.order)
        if ra ~= rb then return ra < rb end
        return a.label < b.label
    end)

    local list = {}
    -- A module with pages opens straight onto the first one; its own
    -- entry renders only when it has no pages to show instead.
    if parentEntry and #children == 0 then
        list[#list + 1] = {
            key = parentName,
            label = parentEntry.displayName or parentName,
            isRoot = true,
        }
    end
    for _, c in ipairs(children) do list[#list + 1] = c end
    return list
end

---------------------------------------------------------------------------
-- Content rendering (shared with the list/detail pattern)
---------------------------------------------------------------------------

-- Renders one options table into `content` (the scroll child): a single
-- column of widgets, sections as headers, inline groups as a header plus
-- their args, and every non-inline group collected into one picker
-- (dropdown + the selected item's form). Executes that come before the
-- first group become buttons on the picker row.
local function RenderPageContent(content, optionsTable, width, stateHost)
    local contentWidth = math.min(width - O.PAD * 2, O.CONTENT_MAX)
    local args = optionsTable.args or {}
    local sorted = O.SortedArgs(args)
    -- Executes ahead of the first non-inline group become buttons on
    -- the picker row; pages without such a group keep them inline.
    local hasPickers = false
    for _, opt in ipairs(sorted) do
        if opt.type == "group" and not opt.inline and opt.args then hasPickers = true break end
    end
    local y = -O.PAD
    local pickerGroups, pickerButtons = {}, {}
    local seenGroup, first = false, true

    -- `opt` is optional: a header placed for a group has no block of
    -- its own to be spaced against, and takes O.SECTION_GAP above
    -- instead, which its caller has already applied.
    local function Place(widget, h, opt)
        y = y - O.MarginTop(opt, first)
        widget:SetPoint("TOPLEFT", content, "TOPLEFT", O.PAD, y)
        widget:Show()
        y = y - h - O.SPACING
        first = false
    end

    for _, opt in ipairs(sorted) do
        if opt.type == "group" and opt.inline then
            if opt.name and opt.name ~= "" then
                if not first then y = y - O.SECTION_GAP end
                Place(O.widgetFactories.header(content, opt, contentWidth))
            end
            if opt.args then
                y = O.RenderWidgets(content, opt.args, contentWidth, nil, y)
                first = false
            end
        elseif opt.type == "group" and opt.args then
            pickerGroups[#pickerGroups + 1] = opt
            seenGroup = true
        elseif opt.type == "execute" and hasPickers and not seenGroup then
            pickerButtons[#pickerButtons + 1] = opt
        elseif not O.IsHidden(opt) then
            local factory = O.widgetFactories[opt.type]
            if factory then
                if opt.type == "header" and not first then y = y - O.SECTION_GAP end
                local widget, h = factory(content, opt, contentWidth)
                Place(widget, h, opt)
            end
        end
    end

    if #pickerGroups == 1 then
        local g = pickerGroups[1]
        if g.name and g.name ~= "" then
            if not first then y = y - O.SECTION_GAP end
            Place(O.widgetFactories.header(content, g, contentWidth))
        end
        y = O.RenderPickerGroup(content, g, contentWidth, y, pickerButtons, stateHost)
    elseif #pickerGroups > 1 then
        local host = { args = {}, _key = optionsTable.name or "items", pickerLabel = optionsTable.pickerLabel }
        for i, g in ipairs(pickerGroups) do
            host.args[g._key or g.name or ("group_" .. i)] = g
        end
        if not first then y = y - O.SECTION_GAP end
        y = O.RenderPickerGroup(content, host, contentWidth, y, pickerButtons, stateHost)
    end

    content:SetHeight(math.abs(y) + O.PAD)
end

-- A pinned header: the controls that act on the whole page rather than
-- on one row of it.
--
-- A page of twenty switches puts "turn them all on" and "forget every
-- position" at the bottom, where they are the two things you have to
-- scroll past everything else to reach - and they are the two that have
-- nothing to do with any particular row. Pinned, they sit above the list
-- and stay there while it scrolls.
--
-- Rendered by the same widget factories as everything else, into a frame
-- of its own, so a pinned toggle is the same toggle it would be further
-- down the page.
--
-- Across rather than down. A header is a strip, and a strip that stacks
-- is a header eating the list it is meant to sit above - two controls
-- with a line of description each came to four lines of chrome before
-- the first switch. Side by side they come to one. Which means a pinned
-- control wants a label that says the whole thing, because there is no
-- room under it for a second line explaining the first.
local function RenderPinned(pinned, args, width)
    O.ClearChildren(pinned)

    local row = {}
    for _, opt in ipairs(O.SortedArgs(args)) do
        if not O.IsHidden(opt) and O.widgetFactories[opt.type] then
            row[#row + 1] = opt
        end
    end

    local total = math.min(width - O.PAD * 2, O.CONTENT_MAX)
    local count = math.max(#row, 1)
    local each  = math.floor((total - PINNED_ROW_GAP * (count - 1)) / count)

    local h, x = 0, O.PAD
    for _, opt in ipairs(row) do
        local widget, wh = O.widgetFactories[opt.type](pinned, opt, each)
        widget:SetPoint("TOPLEFT", pinned, "TOPLEFT", x, -O.PAD)
        widget:Show()
        if (wh or 0) > h then h = wh end
        x = x + each + PINNED_ROW_GAP
    end
    pinned:SetHeight(h + O.PAD * 2)

    -- The rule that says the list starts below here. Drawn after the
    -- clear rather than once when the frame was made, because
    -- ClearChildren takes a frame's own regions with it.
    local rule = pinned:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", O.PAD, 0)
    rule:SetPoint("BOTTOMRIGHT", -O.PAD, 0)
    rule:SetColorTexture(unpack(O.DIVIDER_COLOR))
end

local function RenderIntoCanvas(container, optionsTable)
    -- Where the reader had got to. A render builds a new scroll frame, so
    -- without this, changing one setting three quarters of the way down a
    -- page throws you back to the top of it - and the setting you just
    -- changed is the one thing you wanted to still be looking at.
    local keepOffset = container._scrollFrame
        and container._scrollFrame:GetVerticalScroll() or 0

    -- Fresh scroll frame and content every render: reusing a frame whose
    -- parent was cleared is the blank-page bug of old.
    if container._scrollFrame then
        container._scrollFrame:Hide()
        container._scrollFrame:SetParent(nil)
        container._scrollFrame = nil
    end
    if container._renderTarget then
        container._renderTarget:Hide()
        container._renderTarget:SetParent(nil)
        container._renderTarget = nil
    end
    if container._pinned then
        container._pinned:Hide()
        container._pinned:SetParent(nil)
        container._pinned = nil
    end
    -- Pickers call this to re-render after a selection change; the
    -- container outlives each render, so selection state lives on it.
    container._bazRefresh = function() RenderIntoCanvas(container, optionsTable) end

    local pinnedArgs = optionsTable.pinned
    if pinnedArgs and not next(pinnedArgs) then pinnedArgs = nil end

    local pinned
    if pinnedArgs then
        pinned = CreateFrame("Frame", nil, container)
        pinned:SetPoint("TOPLEFT", 0, 0)
        pinned:SetPoint("TOPRIGHT", -18, 0)
        -- Something to sit on until the first layout measures it.
        pinned:SetHeight(1)
        container._pinned = pinned
    end

    local scroll = CreateFrame("ScrollFrame", nil, container)
    if pinned then
        scroll:SetPoint("TOPLEFT", pinned, "BOTTOMLEFT", 0, -PINNED_GAP)
    else
        scroll:SetPoint("TOPLEFT", 0, 0)
    end
    scroll:SetPoint("BOTTOMRIGHT", -18, 0)
    scroll:EnableMouseWheel(true)
    container._scrollFrame = scroll

    local scrollBar = BazUI:CreateScrollBar(container, { scrollFrame = scroll, fade = true })

    local content = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(content)
    container._renderTarget = content

    -- Put the reader back where they were, once the content is tall
    -- enough for the offset to mean anything. Through the scroll bar as
    -- well as the frame, so the thumb agrees with what is on screen.
    local function RestoreScroll(offset)
        if not offset or offset <= 0 then return end
        local range = (content:GetHeight() or 0) - (scroll:GetHeight() or 0)
        if range <= 0 then return end
        local clamped = math.min(offset, range)
        scroll:SetVerticalScroll(clamped)
        if scrollBar.SetScrollPercentage then
            scrollBar:SetScrollPercentage(clamped / range)
        end
    end

    local function Layout(width)
        if not width or width <= 0 then return end
        -- The header first: the scroll frame hangs off its bottom edge,
        -- so its height has to be right before the page below is
        -- measured against what is left.
        if pinned then RenderPinned(pinned, pinnedArgs, width) end
        content:SetWidth(width)
        O.ClearChildren(content)
        RenderPageContent(content, optionsTable, width, container)
        scroll._lastRenderedWidth = width

        -- Only the first layout after a rebuild, and a frame later: the
        -- scroll frame has not worked out its range until then.
        if keepOffset and keepOffset > 0 then
            local offset = keepOffset
            keepOffset = nil
            C_Timer.After(0, function()
                if content:GetParent() then RestoreScroll(offset) end
            end)
        end
    end

    local function ResolveWidth()
        local w = scroll:GetWidth() or 0
        if w <= 0 then w = (container:GetWidth() or 0) - 18 end
        return w
    end

    -- Render once the scroll frame has a real width; rendering at zero
    -- width has produced blank pages before.
    local attempts = 0
    local function TryRender()
        attempts = attempts + 1
        if not content:GetParent() then return end
        if attempts > 20 then
            Layout(ResolveWidth())
            return
        end
        local w = ResolveWidth()
        if scroll:GetLeft() ~= nil and w > 0 then
            Layout(w)
            return
        end
        C_Timer.After(0.05, TryRender)
    end
    C_Timer.After(0, TryRender)

    scroll:SetScript("OnSizeChanged", function(_, w)
        if not w or w <= 0 then return end
        content:SetWidth(w)
        if not scroll._lastRenderedWidth or math.abs(w - scroll._lastRenderedWidth) > 1 then
            Layout(w)
        end
    end)
end

---------------------------------------------------------------------------
-- Canvases: one frame per module, pages as tabs across the top
---------------------------------------------------------------------------

-- Whether a page is being drawn right now. See RefreshOptions.
local rendering = false

---------------------------------------------------------------------------
-- What a page looks like, as opposed to what it is set to
--
-- Which rows it has, in what order, under what words and with what to
-- choose from. Two renders of the same shape differ only in values and in
-- what is grayed out, and every row can bring those up to date by itself.
--
-- That matters because a full render builds every row again, and WoW
-- never frees a frame: ticking one box on a page of forty rows made forty
-- rows' worth of new frames, stalled the whole interface for a moment
-- while it did, and left the old ones behind. Anything here that differs
-- - a row appearing, a label that reads differently - and the page is
-- built again exactly as before, so the cheap path can only ever be taken
-- when it gives the same page.
---------------------------------------------------------------------------

local function Resolved(value)
    if type(value) == "function" then
        local ok, result = pcall(value)
        return ok and result or "?"
    end
    return value
end

local function AddShape(args, out)
    for _, opt in ipairs(O.SortedArgs(args)) do
        if not O.IsHidden(opt) then
            out[#out + 1] = table.concat({
                tostring(opt._key), tostring(opt.type),
                tostring(Resolved(opt.name)), tostring(Resolved(opt.desc)),
                tostring(Resolved(opt.text)), tostring(opt.inline),
            }, "\031")
            local values = Resolved(opt.values)
            if type(values) == "table" then
                local keys = {}
                for k, v in pairs(values) do keys[#keys + 1] = tostring(k) .. "=" .. tostring(v) end
                table.sort(keys)
                out[#out + 1] = table.concat(keys, ",")
            end
            if type(opt.args) == "table" then AddShape(opt.args, out) end
        end
    end
end

local function PageShape(tbl)
    local out = {}
    AddShape(tbl.args, out)
    if type(tbl.pinned) == "table" then
        out[#out + 1] = "|pinned|"
        AddShape(tbl.pinned, out)
    end
    return table.concat(out, "\030")
end

-- Every row under a frame, run again where it knows how.
local function SyncRows(frame, depth)
    if depth > 12 then return end
    for _, child in ipairs({ frame:GetChildren() }) do
        if child._bazSync then child._bazSync(child) end
        SyncRows(child, depth + 1)
    end
end

-- The page on screen, brought up to date in place if its shape has not
-- changed. False when it has, or when it cannot be told - a page drawn by
-- its own customRender, say - and the caller renders it in full.
local function SyncPage(canvas, key)
    local entry = key and optionsTables[key]
    if not entry or entry.customRender or not canvas._bazShape then return false end
    local tbl = entry.func
    if type(tbl) == "function" then tbl = tbl() end
    if not tbl or PageShape(tbl) ~= canvas._bazShape then return false end
    SyncRows(canvas.content, 0)
    return true
end

local function RenderPage(canvas, key)
    if not key then return end
    local entry = optionsTables[key]
    if not entry then return end
    canvas.activeKey = key
    canvas._bazShape = nil
    rendering = true

    local tabID = canvas.tabIDs and canvas.tabIDs[key]
    if tabID and canvas.tabStrip.selectedTabID ~= tabID then
        canvas.tabStrip:SetTabVisuallySelected(tabID)
        canvas.tabStrip.selectedTabID = tabID
    end

    O.ClearChildren(canvas.content)

    -- A customRender takes the whole content area (the User Manual's
    -- tree layout does this).
    if type(entry.customRender) == "function" then
        entry.customRender(canvas.content)
        rendering = false
        return
    end

    local tbl = entry.func
    if type(tbl) == "function" then tbl = tbl() end
    if tbl then
        RenderIntoCanvas(canvas.content, tbl)
        canvas._bazShape = PageShape(tbl)
    end
    rendering = false
end

local function RebuildTabs(canvas)
    local pages = GetPagesFor(canvas.moduleKey)
    local strip = canvas.tabStrip
    strip:ClearTabs()
    canvas.tabIDs  = {}
    canvas.tabKeys = {}

    if #pages <= 1 then
        -- Nothing to switch between: give the page the whole canvas.
        strip:Hide()
        canvas.content:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0, 0)
    else
        strip:Show()
        for _, page in ipairs(pages) do
            local tabID = strip:AddTab(page.label)
            canvas.tabIDs[page.key] = tabID
            canvas.tabKeys[tabID]   = page.key
        end

        -- Wrap rather than run off the right edge. The User Manual has a
        -- tab per module, which is more than fits on one row, and a tab
        -- you cannot see is a page you cannot reach.
        local width = (canvas:GetWidth() or 0) - TAB_INSET * 2
        strip:SetWrapWidth(width > 0 and width or nil)
        strip:Layout()

        -- Below however many rows that came to, rather than below one.
        canvas.content:SetPoint("TOPLEFT", canvas, "TOPLEFT", 0,
            -((strip:GetHeight() or TAB_HEIGHT) + 12))
    end

    -- Keep a valid active page; default to the first.
    local valid = false
    for _, page in ipairs(pages) do
        if page.key == canvas.activeKey then valid = true end
    end
    if not valid then
        canvas.activeKey = pages[1] and pages[1].key or canvas.moduleKey
    end
    return pages
end

local function CreateCanvas(moduleKey)
    -- The panel parents and anchors this frame itself when the category is
    -- selected, and un-parents it when another category takes over.
    local canvas = CreateFrame("Frame")
    canvas:Hide()
    canvas.moduleKey = moduleKey
    canvas.tabIDs    = {}
    canvas.tabKeys   = {}

    -- The suite's tab strip (Core/TabStrip.lua) in the same underline
    -- look the notification center wears: these sit on a solid panel, so
    -- they need no plate of their own. It sizes itself to its tabs, so
    -- only the anchor is set.
    local strip = BazUI.CreateTabStrip(nil, canvas, {
        style = "underline",
        inset = TAB_INSET,
        spacing = TAB_GAP,
        tabHeight = TAB_HEIGHT,
        dividerParent = canvas,
        tabSelectSound = SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB,
    })
    strip:SetPoint("TOPLEFT", TAB_INSET, -2)
    strip:SetTabSelectedCallback(function(tabID, isUserAction)
        local key = canvas.tabKeys and canvas.tabKeys[tabID]
        if key and isUserAction then RenderPage(canvas, key) end
    end)
    canvas.tabStrip = strip

    local content = CreateFrame("Frame", nil, canvas)
    content:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -6)
    content:SetPoint("BOTTOMRIGHT", 0, 0)
    canvas.content = content

    canvas:SetScript("OnShow", function(self)
        RebuildTabs(self)
        RenderPage(self, self.pendingKey or self.activeKey)
        self.pendingKey = nil
    end)
    canvas:SetScript("OnHide", function(self)
        O.ClearChildren(self.content)
    end)

    -- Hooks the Settings panel calls on canvas frames. Our settings apply
    -- as they change, so Okay / Defaults have nothing to do; a refresh
    -- re-renders the visible page so it shows current values.
    function canvas:OnRefresh()
        if self:IsShown() and self.activeKey then
            RenderPage(self, self.activeKey)
        end
    end
    function canvas:OnCommit() end
    function canvas:OnDefault() end

    return canvas
end

local function SortModuleCategories()
    if not rootCategory then return end
    -- Blizzard otherwise preserves registration order for subcategories.
    -- Keep our own order so the manual stays below the alphabetical modules.
    table.sort(rootCategory:GetSubcategories(), function(a, b)
        local manual = categories.UserManual
        if a == manual then return false end
        if b == manual then return true end
        local aName, bName = string.lower(a:GetName()), string.lower(b:GetName())
        if aName == bName then return a:GetID() < b:GetID() end
        return aName < bName
    end)
end

local function EnsureRoot()
    if rootCategory then return rootCategory end
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then
        return nil
    end
    local canvas = CreateCanvas(ROOT_KEY)
    canvases[ROOT_KEY] = canvas
    rootCategory = Settings.RegisterCanvasLayoutCategory(canvas, options.title or ROOT_KEY)
    rootCategory:SetShouldSortAlphabetically(false)
    categories[ROOT_KEY] = rootCategory
    Settings.RegisterAddOnCategory(rootCategory)
    return rootCategory
end

local function EnsureModule(moduleKey)
    if moduleKey == ROOT_KEY then return EnsureRoot() end
    if categories[moduleKey] then return categories[moduleKey] end
    local root = EnsureRoot()
    if not root or not Settings.RegisterCanvasLayoutSubcategory then return nil end
    -- A module's user guide registers at file load, before the module's
    -- own landing page does at login, so the category can be created
    -- before a display name exists. Fall back to the module's title
    -- rather than its key ("Micro Menu", not "MicroMenu").
    local entry = optionsTables[moduleKey]
    local mod = BazUI.GetModule and BazUI:GetModule(moduleKey)
    local label = (entry and entry.displayName) or (mod and mod.config and mod.config.title) or moduleKey
    local canvas = CreateCanvas(moduleKey)
    canvases[moduleKey] = canvas
    local sub = Settings.RegisterCanvasLayoutSubcategory(root, canvas, label)
    categories[moduleKey] = sub
    SortModuleCategories()
    return sub
end

---------------------------------------------------------------------------
-- Public API
---------------------------------------------------------------------------

function BazUI:RegisterOptionsTable(key, optionsTableOrFunc)
    optionsTables[key] = optionsTables[key] or {}
    optionsTables[key].func = optionsTableOrFunc
end

-- AddToSettings(key, displayName, parentKey, order)
--   key         = unique key (used with RegisterOptionsTable)
--   displayName = subcategory name (modules) or tab label (pages)
--   parentKey   = optional; when given, key is a page of that module
--   order       = optional; places the page among the module's own
--                 pages (after General, before the User Manual)
function BazUI:AddToSettings(key, displayName, parentKey, order)
    local entry = optionsTables[key]
    if not entry then return end
    entry.displayName = displayName or key
    entry.parent = parentKey
    entry.order = order

    local moduleKey = parentKey or key

    -- A module that is switched off adds no pages. Settings for
    -- something that is not running are settings that do nothing, and
    -- the switch that brings it back lives on the General page rather
    -- than inside the module it turns off.
    if BazUI.addons and BazUI.addons[moduleKey]
        and BazUI.IsModuleEnabled and not BazUI:IsModuleEnabled(moduleKey) then
        return
    end

    EnsureModule(moduleKey)

    if not parentKey and categories[moduleKey] then
        categories[moduleKey]:SetName(entry.displayName)
        SortModuleCategories()
    end

    local canvas = canvases[moduleKey]
    if canvas and canvas:IsShown() then
        RebuildTabs(canvas)
        RenderPage(canvas, canvas.activeKey)
    end
end

-- Opt in only on an addon's own portrait windows. Keep secondary
-- actions and their help together while settings always use right-click.
function BazUI:AttachSettingsPortrait(frame, actions)
    if frame.portraitButton then return frame.portraitButton end
    local portrait = (frame.GetPortrait and frame:GetPortrait())
        or (type(frame.PortraitContainer) == "table" and frame.PortraitContainer.portrait) or frame.portrait
    local button = CreateFrame("Button", nil, frame)
    frame.portraitButton = button
    if portrait then
        button:SetAllPoints(portrait)
    else
        button:SetSize(44, 44)
        button:SetPoint("TOPLEFT", -6, 6)
    end
    button:SetFrameLevel(frame:GetFrameLevel() + 10)
    button:RegisterForClicks("RightButtonUp", "LeftButtonUp", "MiddleButtonUp")
    if actions and actions.drag then
        button:RegisterForDrag("LeftButton")
        button:SetScript("OnDragStart", actions.drag)
        button:SetScript("OnDragStop", actions.stopDrag)
    end
    local function dismiss(owner)
        if GameTooltip:IsOwned(owner) then GameTooltip:Hide() end
    end
    button:SetScript("OnEnter", function(owner)
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.title or ROOT_KEY, 1, 0.82, 0)
        if actions and actions.tooltip then actions.tooltip(GameTooltip) end
        GameTooltip:AddLine("Right-click for settings", 1, 1, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", dismiss)
    button:SetScript("OnHide", dismiss)
    button:SetScript("OnClick", function(owner, mouse)
        if mouse == "RightButton" then
            dismiss(owner)
            if self.ShowOptions then return self:ShowOptions() end
            return self:OpenOptionsPanel(ROOT_KEY)
        elseif actions and actions.click then
            actions.click(mouse)
        end
    end)
    return button
end

-- Small opt-in reference panel. Callers anchor the button and may move
-- the panel to a common toolbar edge so it fits a narrow window.
function BazUI:CreateQuickHelp(parent, spec)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(28, 28)
    local bubble = button:CreateTexture(nil, "ARTWORK")
    bubble:SetAllPoints()
    bubble:SetTexture(137083) -- TutorialFrame-QuestionMark
    bubble:SetTexCoord(.10, .90, .10, .90)
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    local title = spec.title or ((self.title or ROOT_KEY) .. " Help")
    local rows = spec.rows and #spec.rows or 0
    for _, tab in ipairs(spec.tabs or {}) do rows = math.max(rows, #tab.rows) end
    local panel = self:CreateWindow({ parent = parent, title = title, tabs = spec.tabs, close = true,
        movable = false, width = spec.width or 320, height = 46 + rows * 22,
        strata = parent:GetFrameStrata(), opacity = .97 })
    button.panel = panel
    panel:ClearAllPoints()
    panel:SetPoint("TOPRIGHT", button, "BOTTOMRIGHT", 0, -6)
    panel:SetFrameLevel(parent:GetFrameLevel() + 16)
    panel:SetToplevel(false)
    local function fill(page, list)
        for i, row in ipairs(list) do
            local key = page:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            local action = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            key:SetPoint("TOPLEFT", panel, "TOPLEFT", 14, -15 - i * 22)
            action:SetPoint("TOPLEFT", panel, "TOPLEFT", spec.column or 132, -15 - i * 22)
            key:SetText(row[1])
            action:SetText(row[2])
        end
    end
    if panel.tabPages then
        for _, tab in ipairs(spec.tabs) do fill(panel.tabPages[tab.id], tab.rows) end
    else
        fill(panel.content, spec.rows)
    end
    local function dismiss()
        if GameTooltip:IsOwned(button) then GameTooltip:Hide() end
    end
    button:SetScript("OnEnter", function()
        if panel:IsShown() then return end
        GameTooltip:SetOwner(button, "ANCHOR_BOTTOM")
        GameTooltip:SetText(title)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", dismiss)
    button:SetScript("OnHide", function() dismiss(); panel:Hide() end)
    button:SetScript("OnClick", function()
        dismiss()
        if panel:IsShown() then panel:Hide(); return end
        if spec.beforeShow then spec.beforeShow() end
        panel:Show()
    end)
    return button
end

-- The combined bag's picture is 36 units at (-4, 1). The native small
-- metal corner starts at (-13, 16), with its ring centered at (14, -17).
local function PortraitPicture(holder)
    local function circle(texture, width, x, y)
        local mask = holder:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetSize(width, width)
        mask:SetPoint("CENTER", holder, "CENTER", x, y)
        texture:AddMaskTexture(mask)
    end
    local backing = holder:CreateTexture(nil, "BACKGROUND")
    backing:SetSize(34, 34)
    backing:SetPoint("CENTER")
    backing:SetColorTexture(0, 0, 0, 1)
    circle(backing, 34, 0, 0)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetSize(36, 36)
    icon:SetPoint("CENTER")
    circle(icon, 32, 0, 2)
    holder.portrait = icon
end

-- A free-standing round portrait. Use the client's corner and mask away
-- both straight edges. The holder supplies an independent 40-unit anchor.
function BazUI:CreateWindowPortrait(parent, asset, size)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(40, 40)
    if size then holder:SetScale(size / 40) end
    PortraitPicture(holder)
    holder.portrait:SetTexture(asset)
    local rim = holder:CreateTexture(nil, "OVERLAY")
    rim:SetAtlas("ui-frame-portraitmetal-cornertopleftsmall", true)
    rim:SetPoint("TOPLEFT", holder, "CENTER", -27, 33)
    local mask = holder:CreateMaskTexture()
    mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(holder)
    rim:AddMaskTexture(mask)
    holder.rim = rim
    return holder
end

function BazUI:AttachWindowIcon(parent, asset, actions)
    local holder = parent.bazIcon
    if not asset then
        if holder then holder:Hide() end
        return
    end
    if not holder then
        if parent.bazBagLayout then
            -- The nine-slice itself draws the ring above this picture.
            holder = CreateFrame("Frame", nil, parent)
            holder:SetSize(40, 40)
            PortraitPicture(holder)
            holder:SetFrameLevel(parent:GetFrameLevel() + 3)
        else
            holder = self:CreateWindowPortrait(parent, asset)
            holder:SetFrameLevel(parent:GetFrameLevel() + 4)
        end
        holder:SetPoint("CENTER", parent, "TOPLEFT", 14, -17)
        local hit = self:AttachSettingsPortrait(holder, actions)
        hit:ClearAllPoints()
        hit:SetAllPoints(holder)
        parent.bazIcon = holder
    end
    holder.portrait:SetTexture(asset)
    holder:Show()
    return holder.portraitButton
end

-- The target owns resize bounds. A separate parent can hide the grip in fullscreen.
function BazUI:CreateWindowResizeGrip(target, opts)
    opts = opts or {}
    local parent = opts.parent or target
    local grip = CreateFrame("Frame", nil, parent)
    grip:SetSize(28, 28)
    grip:SetFrameLevel((opts.above or parent):GetFrameLevel() + 4)
    grip:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -5, 5)
    grip:EnableMouse(true)
    local strokes = {}
    for i = 1, 3 do
        for j = 0, 1 do
            local bar = grip:CreateTexture(nil, "ARTWORK", nil, j)
            bar:SetSize(7 * i, 2)
            strokes[#strokes + 1] = { bar, 3 + 3 * i, 3 + 3 * i + j }
            if j == 0 then bar:SetColorTexture(.09, .05, .02, 1)
            else bar:SetColorTexture(1, .81, .47, 1) end
        end
    end
    function grip:SetResizeFromLeft(left)
        self.fromLeft = left
        local sign = left and -1 or 1
        for _, stroke in ipairs(strokes) do
            stroke[1]:ClearAllPoints()
            stroke[1]:SetPoint("CENTER", self, left and "BOTTOMLEFT" or "BOTTOMRIGHT", -sign * stroke[2], stroke[3])
            stroke[1]:SetRotation(sign * math.pi / 4)
        end
    end
    grip:SetResizeFromLeft(false)
    -- Measure from the cursor's actual starting point inside the grip.
    -- Starting native sizing at an inset grip can move the window edge
    -- immediately, even while the cursor is stationary.
    local sizing
    local function Resize()
        if not sizing then return end
        local x, y = GetCursorPosition()
        if x == sizing.lastX and y == sizing.lastY then return end
        sizing.lastX, sizing.lastY = x, y
        local dx = grip.fromLeft and sizing.x - x or x - sizing.x
        local width = math.max(sizing.minW, math.min(sizing.maxW, sizing.width + dx / sizing.scale))
        local height = math.max(sizing.minH, math.min(sizing.maxH, sizing.height - (y - sizing.y) / sizing.scale))
        if opts.snapSize then
            width, height = opts.snapSize(target, width, height)
            width = math.max(sizing.minW, math.min(sizing.maxW, width))
            height = math.max(sizing.minH, math.min(sizing.maxH, height))
        end
        if width == target:GetWidth() and height == target:GetHeight() then return end

        -- Keep the opposite corner fixed, regardless of the original anchor.
        -- Do not touch the anchors or geometry until the first real resize.
        if not sizing.anchored then
            sizing.anchored = true
            target:ClearAllPoints()
            if grip.fromLeft then
                target:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", sizing.left + sizing.width, sizing.top)
            else
                target:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", sizing.left, sizing.top)
            end
        end
        target:SetSize(width, height)
    end

    function grip:FinishSizing()
        if not sizing then return end
        sizing = nil
        self:SetScript("OnUpdate", nil)
        if opts.onFinish then opts.onFinish(target) end
    end
    grip:SetAlpha(.8)
    grip:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" or sizing or (opts.canStart and not opts.canStart(target)) then return end
        local cx, cy = target:GetCenter()
        if not cx or not cy then return end
        local w, h = target:GetWidth(), target:GetHeight()
        local x, y = GetCursorPosition()
        local minW, minH, maxW, maxH
        if target.GetResizeBounds then minW, minH, maxW, maxH = target:GetResizeBounds() end
        sizing = {
            x = x, y = y, lastX = x, lastY = y, width = w, height = h,
            left = cx - w / 2, top = cy + h / 2, scale = target:GetEffectiveScale(),
            minW = minW and minW > 0 and minW or 1,
            minH = minH and minH > 0 and minH or 1,
            maxW = maxW and maxW > 0 and maxW or math.huge,
            maxH = maxH and maxH > 0 and maxH or math.huge,
        }
        if opts.onStart then opts.onStart(target) end
        GameTooltip:Hide()
        self:SetScript("OnUpdate", function(g)
            if IsMouseButtonDown and not IsMouseButtonDown("LeftButton") then
                g:FinishSizing()
            else
                Resize()
            end
        end)
    end)
    grip:SetScript("OnMouseUp", function(self, button)
        if button == "LeftButton" then
            Resize()
            self:FinishSizing()
        end
    end)
    grip:SetScript("OnEnter", function(self)
        self:SetAlpha(1)
        if sizing then return end
        local tip = opts.tooltip
        if type(tip) == "function" then tip = tip(target) end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tip or "Drag to resize")
        GameTooltip:Show()
    end)
    local function leave(self)
        self:SetAlpha(.8)
        if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
    end
    grip:SetScript("OnLeave", leave)
    grip:SetScript("OnHide", function(self) self:FinishSizing(); leave(self) end)
    return grip
end

function BazUI:AttachWindowClose(parent, callback)
    local close = parent.bazClose or (type(parent.CloseButton) == "table" and parent.CloseButton)
        or (type(parent.ClosePanelButton) == "table" and parent.ClosePanelButton)
    if not close then
        close = CreateFrame("Button", nil, parent, "UIPanelCloseButtonDefaultAnchors")
        close:SetFrameLevel(parent:GetFrameLevel() + 5)
        close:SetScript("OnClick", function() parent:Hide() end)
    end
    parent.bazClose = close
    if callback then close:SetScript("OnClick", function() callback(parent) end) end
    close:Show()
    return close
end

-- Where the bar under the title sits in each top-edge art, as a share of
-- the art's height, plus its height on screen:
--   Camelot's gold art: sheet rows 203-393 of 512; the bar is rows 274-290
--   the game's gray art: sheet rows 1-151 of 256; the bar is rows 66-86
-- The game reports the edge's rows either within the whole sheet or, for
-- an edge that tiles, as 0 to 1 within the piece itself. Within the
-- sheet, the art is known by how much of it the edge covers; within the
-- piece, by its file.
local DIVIDER_CUTS = {
    { file = 8069118, share = 190 / 512, from = 71 / 190, to = 87 / 190, height = 8 },
    { file = 2406987, share = 150 / 256, from = 65 / 150, to = 85 / 150, height = 10 },
}

local function CutDivider(texture, edge)
    local _, top, bottom, cut
    if edge then _, top, _, bottom = edge:GetTexCoord() end
    local atlas = edge and edge.GetAtlas and edge:GetAtlas()
    local file = edge and (edge.GetTextureFileID and edge:GetTextureFileID() or edge:GetTexture())
    if top and bottom then
        local whole = math.abs((bottom - top) - 1) < 0.001
        for _, c in ipairs(DIVIDER_CUTS) do
            if (whole and file == c.file) or (not whole and math.abs((bottom - top) - c.share) < 0.02) then cut = c end
        end
    end
    if not cut or not (atlas or file) then
        texture:SetColorTexture(.55, .43, .25, 0.8)
        texture:SetHeight(2)
        return
    end
    if atlas then texture:SetAtlas(atlas) else texture:SetTexture(file) end
    -- The edge tiles across, so only its rows are taken; the art spans its
    -- sheet's full width.
    texture:SetTexCoord(0, 1, top + (bottom - top) * cut.from, top + (bottom - top) * cut.to)
    texture:SetHeight(cut.height)
end

-- The title strip occupies the native top edge and corners. For a
-- titleless Game frame, mirror the actual lower trim into those three
-- pieces. The bottom edge and both sides keep the same native art.
local function MirrorGameFramePiece(top, bottom, shadow)
    top:SetAtlas(bottom:GetAtlas(), true)
    local ulx, uly, llx, lly, urx, ury, lrx, lry = bottom:GetTexCoord()
    -- Omit the lower drop shadow when flipping the trim. Shorten the
    -- destination by the same amount to preserve the bevel's scale.
    local height = bottom:GetHeight()
    local cut = shadow / height
    top:SetTexCoord(llx, lly + (uly - lly) * cut, ulx, uly,
        lrx, lry + (ury - lry) * cut, urx, ury)
    top:SetHeight(height - shadow)
end

-- The flipped drop shadow also runs along the 45-degree bevel. Split
-- off a short trapezoid so only the outside wedge is clipped. Match
-- vertex and UV offsets to leave the metal at its original scale.
local function ClipTopBevel(game, top, outside, right)
    local cut = outside + 3
    local width, height = top:GetWidth(), top:GetHeight()
    if not top.SetVertexOffset or cut <= 0 or cut >= width or cut >= height then return end
    local cap = top.bazBevel
    if not cap then
        cap = game:CreateTexture(nil, "OVERLAY")
        cap:SetPoint("TOPLEFT", top, "TOPLEFT")
        top.bazBevel = cap
    end
    cap:SetAtlas(top:GetAtlas())
    cap:SetSize(width, cut)
    local ax, ay, bx, by, cx, cy, dx, dy = top:GetTexCoord()
    local u, v = cut / width, cut / height
    local lx, ly = ax + (bx-ax)*v, ay + (by-ay)*v
    local rx, ry = cx + (dx-cx)*v, cy + (dy-cy)*v
    if right then
        cap:SetVertexOffset(3, -cut, 0)
        cx, cy = cx + (ax-cx)*u, cy + (ay-cy)*u
    else
        cap:SetVertexOffset(1, cut, 0)
        ax, ay = ax + (cx-ax)*u, ay + (cy-ay)*u
    end
    cap:SetTexCoord(ax, ay, lx, ly, cx, cy, rx, ry)
    cap:Show()
    -- Keep the native anchors and dimensions for the adjoining edges
    -- and for compact unit frames that shorten the straight rail.
    top:SetVertexOffset(1, 0, -cut)
    top:SetVertexOffset(3, 0, -cut)
    top:SetTexCoord(lx, ly, bx, by, rx, ry, dx, dy)
end

local function RestoreTopBevel(top)
    if not top.bazBevel then return end
    top.bazBevel:Hide()
    top:SetVertexOffset(1, 0, 0)
    top:SetVertexOffset(3, 0, 0)
end

local function SetGameFrameTitleBar(game, titled)
    if game.bazTitleBar == titled then return end
    NineSliceUtil.ApplyLayoutByName(game, "ButtonFrameTemplateNoPortrait")
    if not titled then
        local _, _, _, left, bottom = game.BottomLeftCorner:GetPoint()
        local shadow = math.max(0, -(bottom or 0))
        MirrorGameFramePiece(game.TopLeftCorner, game.BottomLeftCorner, shadow)
        MirrorGameFramePiece(game.TopRightCorner, game.BottomRightCorner, shadow)
        MirrorGameFramePiece(game.TopEdge, game.BottomEdge, shadow)
        game.TopLeftCorner:ClearAllPoints()
        game.TopLeftCorner:SetPoint("TOPLEFT", game, "TOPLEFT", left or 0, 0)
        local _, _, _, right = game.BottomRightCorner:GetPoint()
        game.TopRightCorner:ClearAllPoints()
        game.TopRightCorner:SetPoint("TOPRIGHT", game, "TOPRIGHT", right or 0, 0)
        ClipTopBevel(game, game.TopLeftCorner, -(left or 0), false)
        ClipTopBevel(game, game.TopRightCorner, right or 0, true)
    else
        RestoreTopBevel(game.TopLeftCorner)
        RestoreTopBevel(game.TopRightCorner)
    end
    game.bazTitleBar = titled
end

-- The Game frame can dress an existing window without reparenting its
-- widgets. Passing false for titleBar uses the same metal, without the
-- title strip.
function BazUI:AttachGameFrame(parent, opacity, titleBar)
    local game = parent.bazGame
    if not game then
        game = CreateFrame("Frame", nil, parent, "NineSlicePanelTemplate")
        game:SetAllPoints(parent)
        game:SetFrameLevel(parent:GetFrameLevel())
        game.bg = game:CreateTexture(nil, "BACKGROUND", nil, -6)
        game.bg:SetPoint("TOPLEFT", 4, -4)
        game.bg:SetPoint("BOTTOMRIGHT", -4, 4)
        game.bg:SetColorTexture(.06, .06, .07, 1)
        parent.bazGame = game
    end
    SetGameFrameTitleBar(game, titleBar ~= false)
    game.bg:SetAlpha(opacity or 1)
    game:Show()
    return game
end

-- Use the very same strip under the header for a footer or section break.
-- Use the client's context menu so checks, submenus and separators match
-- the menus on native chat tabs and other in-game windows.
function BazUI:OpenContextMenu(owner, generator)
    if not (MenuUtil and MenuUtil.CreateContextMenu) then return false end
    -- Keep the success flag and expose the menu for per-addon styling.
    local menu = MenuUtil.CreateContextMenu(owner, generator)
    return true, menu
end

function BazUI:CreateWindowDivider(parent, edge)
    local frame = parent.bazGame or parent.NineSlice
    edge = edge or (type(frame) == "table" and frame.TopEdge)
    local texture = parent:CreateTexture(nil, "ARTWORK")
    CutDivider(texture, type(edge) == "table" and edge or nil)
    return texture
end

-- Anchor the center of the native divider to a pane's edge.
function BazUI:CreateVerticalDivider(parent, pane, side)
    pane, side = pane or parent, side or "LEFT"
    local divider = CreateFrame("Frame", nil, parent)
    divider:SetWidth(11)
    divider:SetPoint("TOP", pane, "TOP" .. side)
    divider:SetPoint("BOTTOM", pane, "BOTTOM" .. side)
    local art = divider:CreateTexture(nil, "OVERLAY")
    art:SetAtlas("common-framedivider", true)
    art:SetAllPoints(divider)
    divider.art = art
    return divider
end

function BazUI:CreateWindowTabBar(parent)
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetPoint("TOPLEFT", 0, 0)
    bar:SetPoint("TOPRIGHT", 0, 0)
    bar:SetHeight(24)
    return bar
end

-- Chat uses these buttons with its own drag targets and unread state.
function BazUI:CreateWindowTab(bar, id)
    local b = CreateFrame("Button", nil, bar)
    b.id = id
    b:SetHeight(24)
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.label:SetPoint("CENTER", 0, 1)
    b.label:SetWordWrap(false)
    b:SetFontString(b.label)
    b.line = b:CreateTexture(nil, "ARTWORK")
    b.line:SetHeight(2)
    b.line:SetPoint("BOTTOMLEFT", 4, 2)
    b.line:SetPoint("BOTTOMRIGHT", -4, 2)
    b.line:SetColorTexture(1, .82, 0, .9)
    function b:SetTabState(name, selected, unread)
        self:SetText(name)
        self.label:SetText(name)
        if selected then self.label:SetTextColor(1, .82, 0)
        elseif unread then self.label:SetTextColor(1, 1, 1)
        else self.label:SetTextColor(.62, .58, .5) end
        self.line:SetShown(selected)
        self.w = math.ceil(self.label:GetStringWidth()) + 16
        self:SetWidth(self.w)
        return self.w
    end
    return b
end

local function WindowTabs(host, f, opts)
    local bar = host:CreateWindowTabBar(f)
    local tabs, buttons, pages = opts.tabs, {}, {}
    f.tabBar, f.tabButtons, f.tabPages = bar, buttons, pages
    function f:LayoutTabs()
        local x = self.bazIcon and self.bazIcon:IsShown() and 42 or 8
        local right = 8 + (opts.tabInset or 0)
        if self.bazClose and self.bazClose:IsShown() then right = right + 28 end
        if self.bazHelp then right = right + 28 end
        local available = math.max(0, self:GetWidth() - x - right)
        local total = 0
        for _, tab in ipairs(tabs) do
            local b = buttons[tab.id]
            b.label:SetWidth(0)
            total = total + b:SetTabState(tab.name, self.selectedTab == tab.id)
        end
        local scale = math.min(1, available / total)
        for _, tab in ipairs(tabs) do
            local b = buttons[tab.id]
            local w = b.w * scale
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", bar, "TOPLEFT", x, 0)
            b:SetWidth(w)
            b.label:SetWidth(math.max(1, w - 6))
            x = x + w
        end
    end
    function f:SelectTab(id)
        if not pages[id] then return false end
        if self.selectedTab == id then return true end
        local previous = self.selectedTab
        self.selectedTab = id
        for key, page in pairs(pages) do page:SetShown(key == id) end
        self:LayoutTabs()
        if previous and opts.onTabChanged then opts.onTabChanged(self, id, pages[id]) end
        return true
    end
    for _, tab in ipairs(tabs) do
        local id = tab.id
        assert(id and not buttons[id] and tab.name, "Each tab needs a unique id and a name")
        local b = host:CreateWindowTab(bar, id)
        buttons[id] = b
        b:SetScript("OnClick", function() f:SelectTab(id) end)
        local page = CreateFrame("Frame", nil, f.content)
        page:SetAllPoints(f.content)
        pages[id] = page
    end
    f:SelectTab(pages[opts.selectedTab] and opts.selectedTab or tabs[1].id)
    f:HookScript("OnSizeChanged", function() f:LayoutTabs() end)
end

local function SideTabFace(tab, asset)
    local width, height = tab.pullArt:GetWidth(), tab.pullArt:GetHeight()
    local cut = 4.5
    local face = {}
    for i = 0, 9 do
        local x = i * cut / 9
        local band = tab:CreateTexture(nil, "ARTWORK")
        band:SetPoint("LEFT", tab.pullArt, "LEFT", x, 0)
        band:SetSize(i == 9 and width - cut or cut / 9, height - 2 * (cut - x))
        if asset then
            -- Sample each strip at its original position in the inset icon.
            local dx, dy = .9375 / width, .9375 / height
            local top = .03125 + (cut - x) * dy
            band:SetTexture(asset)
            band:SetTexCoord(.03125 + x * dx, .03125 + (x + band:GetWidth()) * dx, top, 1 - top)
        end
        face[#face + 1] = band
    end
    return face
end

local function WindowSideTab(window, spec, rightSide)
    local tab = CreateFrame("Frame", spec.name, window, "LargeSideTabButtonTemplate")
    tab.tooltipText = spec.title
    -- The game's native shell faces right. Mirror its art only for left tabs.
    if not rightSide then
        for _, region in ipairs({ tab.Background, tab.HighlightTexture, tab.SelectedTexture, tab.TabGlow }) do
            local a, b, c, d, e, f, g, h = region:GetTexCoord()
            region:SetTexCoord(e, f, g, h, a, b, c, d)
        end
        local x, y = tab:GetIconAnchorOffsetsForTabArt()
        tab.GetIconAnchorOffsetsForTabArt = function() return -x, y end
        tab:InitializeIconAnchoring()
        tab.Icon:Hide()
    end
    local art = rightSide and tab.Icon or tab:CreateTexture(nil, "ARTWORK")
    local size = math.min(46, tab:GetWidth() - 14, tab:GetHeight() - 12)
    tab.Icon:SetSize(size, size)
    art:SetSize(size, size)
    if not rightSide then art:SetPoint("CENTER", tab.Icon, "CENTER") end
    art:SetTexCoord(.03125, .96875, .03125, .96875)
    art:SetVertexColor(1, 1, 1)
    art:SetAlpha(1)
    local asset = spec.icon
    if not asset or not art:SetTexture(asset) then
        asset = spec.fallback
        art:SetTexture(asset)
    end
    tab.pullArt = art
    if spec.chamfer and not rightSide then
        tab.face = SideTabFace(tab, asset)
        art:Hide()
    else
        art:Show()
    end
    tab:SetChecked(false)
    -- Offset is drawer travel in parent units. Only the Options border
    -- has a recessed left edge. Follow the drawer when it moves out.
    function tab:SetSlideOffset(offset)
        local inset = rightSide and 0 or (window.bazLeftInset or 0)
        local x = math.max(inset - offset, 0) - offset
        if rightSide then x = -x end
        if self.offset == offset and self.topOffset == self.restY and self.anchorX == x then return end
        self.offset, self.topOffset, self.anchorX = offset, self.restY, x
        self:ClearAllPoints()
        self:SetPoint(rightSide and "TOPLEFT" or "TOPRIGHT", window,
            rightSide and "TOPRIGHT" or "TOPLEFT", x / self:GetScale(), -self.restY / self:GetScale())
    end
    return tab
end

-- Attach a column of native side tabs to an existing window. The addon
-- can add or show groups of tabs as its pages change.
function BazUI:AttachWindowSideTabs(window, specs, onSelect, opts)
    if window.bazSideTabs then return window.bazSideTabs end
    opts = opts or {}
    local rightSide = opts.side == "right"
    local strip = { buttons = {}, order = {} }
    window.bazSideTabs = strip
    function strip:SetSelected(id)
        self.selected = id
        for key, tab in pairs(self.buttons) do tab:SetChecked(key == id) end
    end
    function strip:SetVisible(ids)
        local visible = {}
        for _, id in ipairs(ids) do visible[id] = true end
        for id, tab in pairs(self.buttons) do tab:SetShown(visible[id] or false) end
        if not visible[self.selected] then self:SetSelected(nil) end
        self:Layout()
    end
    function strip:SetEnabled(id, enabled, disabledTitle)
        local tab = self.buttons[id]
        tab.bazDisabled = not enabled
        tab.tooltipText = enabled and tab.bazTitle or disabledTitle or tab.bazTitle
        tab.pullArt:SetDesaturated(not enabled)
        tab.pullArt:SetAlpha(enabled and 1 or .55)
        for _, piece in ipairs(tab.face or {}) do
            piece:SetDesaturated(not enabled)
            piece:SetAlpha(enabled and 1 or .55)
        end
    end
    function strip:Layout()
        local count = 0
        for _, tab in ipairs(self.order) do
            if tab:IsShown() then count = count + 1 end
        end
        local first = self.order[1]
        if not first then return 0 end
        local step = first:GetHeight() + 2
        local height = math.max(1, window:GetHeight())
        local reserved = math.max(0,math.min(self.topInset or 0,height-1))
        local scale = math.min(1, (height-reserved) / (math.max(1, count) * step))
        step = step * scale
        local top = self.topInset and reserved or math.min(47, math.max(0, height - count * step))
        for _, tab in ipairs(self.order) do
            if tab:GetScale() ~= scale then
                tab:SetScale(scale)
                tab.anchorX = nil
            end
            tab.restY = top
            tab:SetSlideOffset(tab.offset or 0)
            if tab:IsShown() then top = top + step end
        end
        self.width = count > 0 and first:GetWidth() * scale or 0
        window:SetClampRectInsets(rightSide and 0 or -self.width, rightSide and self.width or 0, 0, 0)
        return self.width
    end
    function strip:AddTab(spec)
        local id = spec.id or #self.order + 1
        assert(not self.buttons[id], "Duplicate side tab")
        local tab = WindowSideTab(window, spec, rightSide)
        tab.bazTitle = spec.title
        self.buttons[id] = tab
        self.order[#self.order + 1] = tab
        tab:SetCustomOnMouseUpHandler(function(_, button, inside)
            if button ~= "LeftButton" or not inside or tab.bazDisabled then return end
            local previous = self.selected
            self:SetSelected(id)
            if onSelect and onSelect(window, id, previous) == false then self:SetSelected(previous) end
        end)
        return tab
    end
    for _, spec in ipairs(specs) do strip:AddTab(spec) end
    window:HookScript("OnSizeChanged", function() strip:Layout() end)
    strip:Layout()
    return strip
end

function BazUI:CreateWindow(opts)
    opts = opts or {}
    local tabbed = opts.tabs and #opts.tabs > 0
    local thin = opts.style == "thin" and not tabbed
    local titled = opts.titleBar
    if titled == nil then titled = not thin or opts.title ~= nil end
    -- Standard titleless windows use the same gold trim as titled windows.
    local gameStyle = tabbed or opts.style == "game" or (not thin and not titled)
    local parent = opts.parent or UIParent
    local f = CreateFrame("Frame", opts.name, parent)
    f:Hide()
    f:SetSize(opts.width or 420, opts.height or 300)
    f:SetPoint("CENTER", parent, "CENTER")
    -- WoW raises the top-level ancestor of a clicked control, but only
    -- within its own strata. Keep standalone windows alongside BazMap.
    local standalone = parent == UIParent
    f:SetFrameStrata(opts.strata or (standalone and "DIALOG" or parent:GetFrameStrata()))
    f:SetToplevel(standalone)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    if opts.name and opts.escape ~= false then
        table.insert(UISpecialFrames, opts.name)
    end
    if opts.movable ~= false then
        f:SetMovable(true)
        f:RegisterForDrag("LeftButton")
        local dragging
        f:SetScript("OnDragStart", function() dragging = true; f:StartMoving() end)
        local function finish()
            if not dragging then return end
            dragging = nil
            f:StopMovingOrSizing()
            if opts.onMove then opts.onMove(f) end
        end
        f:SetScript("OnDragStop", finish)
        f:HookScript("OnHide", finish)
    end

    local border
    if gameStyle then
        border = self:AttachGameFrame(f, opts.opacity, tabbed or titled)
        f.NineSlice, f.bg = border, border.bg
    elseif thin then
        -- The tooltip and toast renderer owns both the edge and the clipped fill.
        border = private.BazSkin.CreateBorder(f, { scale = opts.borderScale, fillAlpha = opts.opacity })
        f.bazBorder = border
    else
        border = CreateFrame("Frame", nil, f)
        border:SetAllPoints(f)
        border.layoutTextureLayer = "BORDER"
        f.bazBagLayout = not not opts.icon
        if f.bazBagLayout then border:SetFrameLevel(f:GetFrameLevel() + 4) end
        NineSliceUtil.ApplyLayoutByName(border, f.bazBagLayout and "HeldBagLayout" or "ButtonFrameTemplateNoPortrait")
        f.NineSlice = border
        f.bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        f.bg:SetColorTexture(.07, .07, .08, 1)
        f.bg:SetPoint("TOPLEFT", f.bazBagLayout and 2 or 7, -18)
        f.bg:SetPoint("BOTTOMRIGHT", -3, 3)
        f.bg:SetAlpha(opts.opacity or 1)
    end
    if titled and not tabbed then
        local text = border:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        text:SetPoint("TOP", 0, thin and -10 or -5)
        text:SetPoint("LEFT", 60, 0)
        text:SetPoint("RIGHT", -60, 0)
        text:SetJustifyH("CENTER")
        text:SetWordWrap(false)
        text:SetText(opts.title or self.title or ROOT_KEY)
        f.TitleText = text
        function f:SetTitle(value) self.TitleText:SetText(value) end
    end
    f.content = CreateFrame("Frame", nil, f)
    f.content:SetPoint("TOPLEFT", 12, (titled or tabbed) and -32 or -10)
    local footer = opts.footerHeight or 0
    if footer > 0 then
        f.divider = self:CreateWindowDivider(border, border.TopEdge)
        f.divider:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, footer)
        f.divider:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, footer)
        f.footer = CreateFrame("Frame", nil, f)
        f.footer:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 10, footer)
        f.footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 5)
        footer = footer + f.divider:GetHeight()
    end
    f.content:SetPoint("BOTTOMRIGHT", -12, 10 + footer)
    local host = self
    function f:SetWindowIcon(asset)
        if titled and not thin and not gameStyle and self.bazBagLayout ~= (not not asset) then
            self.bazBagLayout = not not asset
            border:SetFrameLevel(self:GetFrameLevel() + (asset and 4 or 1))
            NineSliceUtil.ApplyLayoutByName(border, asset and "HeldBagLayout" or "ButtonFrameTemplateNoPortrait")
            self.bg:SetPoint("TOPLEFT", asset and 2 or 7, -18)
            self.bazLeftInset = asset and 0 or 5
            if self.bazSideTabs then self.bazSideTabs:Layout() end
        end
        local button = host:AttachWindowIcon(self, asset, opts.portraitActions)
        if self.tabBar then self:LayoutTabs() end
        return button
    end
    function f:SetCloseShown(show)
        if show and not self.bazClose then
            self.bazClose = host:AttachWindowClose(self, opts.onClose)
        end
        if self.bazClose then self.bazClose:SetShown(show) end
        if self.tabBar then self:LayoutTabs() end
        if self.bazHelp then
            self.bazHelp:ClearAllPoints()
            self.bazHelp:SetPoint("TOPRIGHT", self, "TOPRIGHT", show and -29 or -4, 2)
        end
    end
    if opts.help then
        f.bazHelp = self:CreateQuickHelp(f, opts.help)
        f.bazHelp:SetFrameLevel(f:GetFrameLevel() + 5)
    end
    f.bazLeftInset = (tabbed or (titled and not thin and not f.bazBagLayout)) and 5 or 0
    f:SetWindowIcon(opts.icon)
    f:SetCloseShown(opts.close == true or (opts.close == nil and titled))
    if tabbed then WindowTabs(host, f, opts) end
    if opts.sideTabs then host:AttachWindowSideTabs(f, opts.sideTabs, opts.onSideTabChanged) end
    return f
end

-- The shared error viewer can load before the first settings host.
if private and private.BazShared and not private.BazShared.windowHost then
    private.BazShared.windowHost = host
end

-- Open the Settings panel on a module, or on one page of a module.
function BazUI:OpenOptionsPanel(key)
    key = key or ROOT_KEY
    local entry = optionsTables[key]
    local moduleKey = (entry and entry.parent) or key
    local category = categories[moduleKey] or EnsureModule(moduleKey) or rootCategory
    if not category or not (Settings and Settings.OpenToCategory) then return self:ShowSettingsFallback(key) end

    local canvas = canvases[moduleKey]
    local wantsPage = entry and entry.parent and canvas
    if wantsPage then canvas.pendingKey = key end

    Settings.OpenToCategory(category:GetID())

    -- Already showing this canvas: OnShow won't fire, switch the tab now.
    if wantsPage and canvas:IsShown() then
        canvas.pendingKey = nil
        RenderPage(canvas, key)
    end
end

-- Re-render whatever page is on screen, whichever it is.
--
-- A page is a readout of current values, and one setting can change
-- another: the chat window's unified fade mode sets the background and
-- tab modes along with itself. Without this the two dropdowns beside it
-- went on showing what they used to say until the window was closed and
-- opened again.
--
-- Whatever is shown, rather than a named page, because the setting that
-- changed does not know which page is displaying it - the same spec
-- feeds the options window and the Edit Mode popup.
--
-- Deferred, and only once however many settings changed. This runs from
-- inside a widget's own set handler, and rendering replaces that widget:
-- a dropdown would be pulled out from under the menu callback that is
-- still running.
local repaintQueued

function BazUI:RefreshVisibleOptions()
    if repaintQueued then return end
    repaintQueued = true
    C_Timer.After(0, function()
        repaintQueued = false
        for _, canvas in pairs(canvases) do
            if canvas:IsShown() and canvas.activeKey
                and not SyncPage(canvas, canvas.activeKey) then
                RenderPage(canvas, canvas.activeKey)
            end
        end
    end)
end

-- Re-render a page if it is the one currently on screen.
-- Draw this page again, once whatever is drawing has finished.
--
-- A button's own handler asking for a redraw is a redraw inside the
-- render that drew the button. Done there and then, the new page is
-- built and placed - and then the outer render carries on from where it
-- was interrupted, finishing its pass with the frames and the options
-- table it captured before the click. The stale pass is the one left on
-- screen, and everything the handler just did appears not to have
-- happened: a new drawer is made, the page redrawn around it, and then
-- painted over by the page as it was a moment earlier.
--
-- So a refresh asked for mid-render waits a frame. By then the outer
-- pass has finished and there is nothing left to overwrite it.
function BazUI:RefreshOptions(key)
    local entry = optionsTables[key]
    if not entry then return end
    local canvas = canvases[entry.parent or key]
    if not (canvas and canvas:IsShown() and canvas.activeKey == key) then return end

    if rendering then
        C_Timer.After(0, function() BazUI:RefreshOptions(key) end)
        return
    end
    RenderPage(canvas, key)
end

-- SPDX-License-Identifier: MIT
-- Included in Registration's scope by the shared-library exporter.
-- The fallback uses the same canvas/tabs and manual, without Blizzard Settings.
function BazUI:GetSettingsCanvas(moduleKey)
    return canvases[moduleKey or ROOT_KEY]
end

function BazUI:ShowSettingsFallback(key)
    local entry = optionsTables[key]
    local moduleKey = entry and entry.parent or key or ROOT_KEY
    if not self.settingsWindow then
        local window = self:CreateWindow({
            name = options.addonName .. "Options", title = options.title or ROOT_KEY,
            width = 740, height = 600, strata = "DIALOG",
        })
        local manual = self.Skin.Theme.CreateButton(window, { text = "User Manual", width = 130, height = 24 })
        manual:SetPoint("BOTTOMRIGHT", -16, 12)
        manual:SetScript("OnClick", function()
            self:ShowSettingsFallback(window.moduleKey == "UserManual" and ROOT_KEY or "UserManual")
        end)
        window.manual = manual
        self.settingsWindow = window
    end
    local window = self.settingsWindow
    if window.canvas then window.canvas:Hide() end
    local canvas = canvases[moduleKey] or CreateCanvas(moduleKey)
    canvases[moduleKey] = canvas
    canvas:SetParent(window)
    canvas:ClearAllPoints()
    canvas:SetPoint("TOPLEFT", 16, -38)
    canvas:SetPoint("BOTTOMRIGHT", -16, 46)
    if entry and entry.parent then canvas.pendingKey = key end
    window.canvas, window.moduleKey = canvas, moduleKey
    window.manual:SetText(moduleKey == "UserManual" and "Settings" or "User Manual")
    window:Show()
    canvas:Show()
end

end

do -- Core/Options/SettingsSpec.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: SettingsSpec
--
-- A unified settings-spec format that lets each Baz Suite addon define
-- its settings ONCE and have BazUI generate both:
--   * an Options page (via Options/Registration.lua)
--   * an Edit Mode panel (via EditMode.lua)
--
-- Without this, each addon hand-writes the same settings twice (once
-- per surface) and the two surfaces drift apart over time. The spec
-- format is deliberately minimal: a list of sections + a list of
-- entries, with each entry tagged with which surfaces it appears in.
--
-- Public API (BazUI:):
--   :RegisterSettingsSpec(addonName, spec)
--   :GetSettingsSpec(addonName)             -- returns the registered spec
--   :BuildOptionsTableFromSpec(addonName, opts)
--                                            -- -> { name, args = {...} }
--   :BuildEditModeArrayFromSpec(addonName)
--                                            -- -> array of EditMode setting defs
--
-- The Build* functions return tables ready to feed straight into the
-- existing RegisterOptionsTable / RegisterEditModeFrame APIs - so an
-- addon's wiring becomes a thin "pass spec to BazUI, hand result to
-- the existing register call."
--
-- Spec format:
--   {
--       sections = {
--           appearance = { label = "Appearance", order = 10 },
--           behavior   = { label = "Behavior",   order = 20 },
--           timestamps = { label = "Timestamps", order = 30 },
--       },
--       entries = {
--           { key, label, desc, type, section, order, surfaces, ... },
--           ...
--       },
--   }
--
-- Entry fields:
--   key        - unique within the addon (used as the args[] key)
--   label      - display name in the panel
--   desc       - optional help text
--   type       - canonical type: slider | toggle | select | input
--                | header | note | nudge | execute
--   section    - section key (matches a sections[] entry)
--   order      - within-section ordering (defaults to insertion order)
--   surfaces   - { options = true|false, editMode = true|false }
--                (default: { options = true } - explicit opt-in for editMode)
--
-- Type-specific fields:
--   slider:    min, max, step, format (string|function)
--   toggle:    -
--   select:    values = { key = "Label", ... }
--   input:     -
--   note:      style = "info"|"tip"|"warn", text = "..."
--   preview:   height, draw = function(box, width) - a live picture of
--              what the page changes; usually pinned (Options page only)
--   execute:   func, confirm, confirmText, width
--   header:    -
--   nudge:     - (editMode-only)
--
-- Common fields:
--   get        - function() -> current value
--   set        - function(_, value) -- save the new value
--   disabled   - function() -> bool (live gray-out check)
--   hidden     - bool or function() -> bool (Options page only)
--   pinned     - true to sit in the page's fixed header rather than in
--                the part that scrolls (Options page only). For the
--                controls that act on the whole page.
--   disabledLabel - string shown in editMode dropdowns when disabled
--
-- Format helpers:
--   format = "percent"  -> "0%" .. "100%" (assumes 0..1 range)
--   format = "seconds"  -> "Ns"
--   format = "px"       -> "Npx"
--   format = function(v) -> custom string
--   format = nil        -> raw number
---------------------------------------------------------------------------

BazUI = BazUI or {}

local specs = BazUI._SettingsSpecs or {}
BazUI._SettingsSpecs = specs

---------------------------------------------------------------------------
-- Format helpers
---------------------------------------------------------------------------

-- Format presets exist in TWO shapes because the Options page's range
-- widget calls string.format(opt.format, val) (printf-string semantics)
-- while the EditMode slider calls opt.format(val) (function semantics).
-- Same preset name, different output type per surface.
local FORMAT_PRESETS_FN = {
    percent = function(v) return math.floor((v or 0) * 100 + 0.5) .. "%" end,
    seconds = function(v) return string.format("%.1fs", v or 0) end,
    px      = function(v) return math.floor((v or 0) + 0.5) .. " px" end,
    integer = function(v) return tostring(math.floor((v or 0) + 0.5)) end,
}

-- printf-style format strings for the Options page's string.format()
-- code path. `percent` is omitted because Options has its own
-- isPercent=true flag for that case.
local FORMAT_PRESETS_PRINTF = {
    seconds = "%.1fs",
    px      = "%d px",
    integer = "%d",
}

local function ResolveFormatFn(fmt)
    if type(fmt) == "function" then return fmt end
    if type(fmt) == "string"   then return FORMAT_PRESETS_FN[fmt] end
    return nil
end

local function ResolveFormatPrintf(fmt)
    if type(fmt) == "string" then return FORMAT_PRESETS_PRINTF[fmt] end
    -- Function-format custom strings can't be expressed as printf;
    -- the Options widget falls back to default formatting in that case.
    return nil
end

---------------------------------------------------------------------------
-- :RegisterSettingsSpec — store a spec for later building
---------------------------------------------------------------------------

function BazUI:RegisterSettingsSpec(addonName, spec)
    if type(addonName) ~= "string" or type(spec) ~= "table" then return end
    specs[addonName] = spec
end

function BazUI:GetSettingsSpec(addonName)
    return specs[addonName]
end

---------------------------------------------------------------------------
-- Internal: spec validation / iteration
---------------------------------------------------------------------------

-- Returns sections in order. Falls back to a single "Default" section
-- if the spec has no sections defined.
local function GetSortedSections(spec)
    if type(spec.sections) ~= "table" or next(spec.sections) == nil then
        return { { key = "_default", label = "" } }
    end
    local out = {}
    for key, s in pairs(spec.sections) do
        out[#out + 1] = {
            key   = key,
            label = s.label or key,
            order = s.order or 100,
        }
    end
    table.sort(out, function(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return tostring(a.label) < tostring(b.label)
    end)
    return out
end

-- Returns the entries that belong to a given section + surface, sorted
-- by their `order` field (with insertion order as the tiebreaker).
local function GetEntriesFor(spec, sectionKey, surface)
    local out = {}
    for i, e in ipairs(spec.entries or {}) do
        if (e.section or "_default") == sectionKey then
            local surfaces = e.surfaces
            -- Default: options-only. Editmode is opt-in.
            local include
            if surfaces == nil then
                include = (surface == "options")
            else
                include = surfaces[surface] == true
            end
            if include then
                out[#out + 1] = { entry = e, _idx = i }
            end
        end
    end
    table.sort(out, function(a, b)
        local ao = a.entry.order or a._idx
        local bo = b.entry.order or b._idx
        return ao < bo
    end)
    local stripped = {}
    for i, w in ipairs(out) do stripped[i] = w.entry end
    return stripped
end

---------------------------------------------------------------------------
-- :BuildOptionsTableFromSpec
--
-- Translates the spec into the AceConfig-shaped table that
-- RegisterOptionsTable consumes:
--
--   {
--       name = ..., type = "group",
--       args = {
--           hdr_appearance     = { type = "header", name = "Appearance", order = 10 },
--           alpha              = { type = "range",  name = "Text opacity", ... },
--           ...
--       },
--   }
--
-- opts (optional): { name = "...", intro = "..." }
---------------------------------------------------------------------------

-- Changing one setting can change another, and can change whether
-- another applies at all - the chat window's unified fade mode does
-- both. The page is a readout, so it is repainted after every change
-- rather than each spec entry having to remember to ask.
--
-- Sliders are left alone. A live one fires this on every step of a drag,
-- and rebuilding the page would take the slider out from under the
-- cursor. Nothing yet drives another setting from a slider; when
-- something does, it can ask for the repaint itself.
local function Repainting(set, kind)
    if type(set) ~= "function" or kind == "slider" then return set end
    return function(info, value)
        set(info, value)
        if BazUI.RefreshVisibleOptions then BazUI:RefreshVisibleOptions() end
    end
end

local function BuildOptionsArgsForEntry(e)
    local out = {
        name = e.label,
        desc = e.desc,
        get  = e.get,
        set  = Repainting(e.set, e.type),
        disabled = e.disabled,
        hidden   = e.hidden,
    }
    if e.type == "slider" then
        out.type   = "range"
        out.min    = e.min
        out.max    = e.max
        out.step   = e.step
        -- Live sliders apply while dragging instead of on release.
        out.live   = e.live
        if e.format == "percent" then
            out.isPercent = true
        else
            -- Options' range widget consumes opt.format as a printf
            -- string via string.format(). Function-style formats can't
            -- be passed directly here; the widget falls back to its
            -- step-based default ("%.1f" for sub-1 steps, integer
            -- otherwise) which is good enough for custom-format cases.
            local fmt = ResolveFormatPrintf(e.format)
            if fmt then out.format = fmt end
        end
    elseif e.type == "toggle" then
        out.type  = "toggle"
        out.width = e.width or "full"
    elseif e.type == "select" then
        out.type   = "select"
        out.values = e.values
        out.sorting = e.sorting
    elseif e.type == "input" then
        out.type = "input"
    elseif e.type == "header" then
        out.type = "header"
    elseif e.type == "preview" then
        out.type   = "preview"
        out.height = e.height
        out.draw   = e.draw
    elseif e.type == "note" then
        -- Closest Options analog is the description widget; we lose the
        -- style differentiation but keep the text inline.
        out.type = "description"
        out.name = e.text or e.label
    elseif e.type == "execute" then
        out.type        = "execute"
        out.func        = e.func
        out.confirm     = e.confirm
        out.confirmText = e.confirmText
        out.width       = e.width
        -- A button with no description of its own is drawn at the left of
        -- its row, where a lone action reads as part of the form. In a
        -- pinned strip it is one of several across the page instead, and
        -- wants the right edge of its share.
        out.alignRight  = e.alignRight
    else
        return nil  -- unknown type; skip
    end
    return out
end

function BazUI:BuildOptionsTableFromSpec(addonName, opts)
    local spec = specs[addonName]
    if not spec then return nil end
    opts = opts or {}

    local args = {}
    -- Entries that asked to be pinned, kept apart from the rest. They are
    -- still ordered against the page as a whole, so a pinned entry with a
    -- low order comes first in the header the same way it would have come
    -- first in the list.
    local pinnedArgs = {}
    local order = 1
    local intro = opts.intro or spec.intro

    if intro then
        args["_intro"] = { type = "lead", name = intro, order = 0 }
        order = order + 1
    end

    -- `opts.only` and `opts.skip` choose which sections a page carries,
    -- so one spec can feed more than one page.
    --
    -- A section that has grown big enough to deserve a tab of its own
    -- should not force the module to be split into two specs to get one.
    -- The spec stays the whole truth about what a module can be set to,
    -- and a page is a view of it - which also means a setting cannot go
    -- missing by being left out of both views, because the audit and the
    -- Edit Mode panel still read the spec entire.
    --
    -- `opts.headers = false` drops the section headings, for a page
    -- carrying one section whose name the tab is already wearing.
    local only, skip = opts.only, opts.skip

    local sections = GetSortedSections(spec)
    for _, sec in ipairs(sections) do
        local wanted = (only == nil or only[sec.key])
            and not (skip and skip[sec.key])
        local entries = wanted and GetEntriesFor(spec, sec.key, "options") or {}
        if #entries > 0 then
            -- Section header (skip when section has no label - "_default")
            if opts.headers ~= false and sec.label and sec.label ~= "" then
                args["_hdr_" .. sec.key] = {
                    type = "header", name = sec.label, order = order,
                }
                order = order + 1
            end
            for _, e in ipairs(entries) do
                local widget = BuildOptionsArgsForEntry(e)
                if widget then
                    widget.order = order
                    if e.pinned then
                        pinnedArgs[e.key] = widget
                    else
                        args[e.key] = widget
                    end
                    order = order + 1
                end
            end
        end
    end

    return {
        name = opts.name or addonName,
        type = "group",
        args = args,
        pinned = next(pinnedArgs) and pinnedArgs or nil,
    }
end

---------------------------------------------------------------------------
-- :BuildEditModeArrayFromSpec
--
-- Translates the spec into the array EditMode.lua's RegisterEditModeFrame
-- expects in its `settings = {...}` config field:
--
--   {
--       { type = "slider",   key = "alpha", label = "Text opacity",
--         section = "Appearance", min = 0, max = 1, step = 0.05,
--         format = function(v) ... end,
--         get = ..., set = ..., disabled = ..., disabledLabel = ... },
--       ...
--   }
--
-- Edit Mode reads the section field as a string (not key); we use the
-- section's display label so the popup renders cleanly grouped.
---------------------------------------------------------------------------

local function ValuesMapToArray(values)
    -- Edit Mode's dropdown widget wants an array of {label, value} pairs.
    -- The spec's `values` is a {key = label, ...} map. Translate.
    if type(values) ~= "table" then return {} end
    local out = {}
    for value, label in pairs(values) do
        out[#out + 1] = { label = label, value = value }
    end
    -- Stable ordering: alphabetical by label so the popup is consistent.
    table.sort(out, function(a, b) return tostring(a.label) < tostring(b.label) end)
    return out
end

local function BuildEditModeWidgetForEntry(e, sectionLabel)
    local out = {
        key      = e.key,
        label    = e.label,
        section  = sectionLabel,
        get      = e.get,
        set      = e.set and function(v) e.set(nil, v) end,
        disabled = e.disabled,
        disabledLabel = e.disabledLabel,
    }
    if e.type == "slider" then
        out.type   = "slider"
        out.min    = e.min
        out.max    = e.max
        out.step   = e.step
        out.format = ResolveFormatFn(e.format)
    elseif e.type == "toggle" then
        out.type = "checkbox"
    elseif e.type == "select" then
        out.type    = "dropdown"
        out.options = ValuesMapToArray(e.values)
    elseif e.type == "input" then
        out.type = "input"
    elseif e.type == "nudge" then
        out.type = "nudge"
        out.key  = nil   -- nudge has no key
    else
        return nil  -- unknown / not-edit-mode type
    end
    return out
end

function BazUI:BuildEditModeArrayFromSpec(addonName)
    local spec = specs[addonName]
    if not spec then return {} end

    local out = {}
    local sections = GetSortedSections(spec)
    for _, sec in ipairs(sections) do
        local entries = GetEntriesFor(spec, sec.key, "editMode")
        for _, e in ipairs(entries) do
            local w = BuildEditModeWidgetForEntry(e, sec.label or "")
            if w then out[#out + 1] = w end
        end
    end
    return out
end

end

do -- Core/Options/UserGuide.lua
-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazUI Options: User Manual
--
-- One User Manual for the whole addon, sitting at the foot of the module
-- list with a tab per module across the top of it. Any BazUI-compatible
-- addon can add to it with BazUI:RegisterUserGuide(addonName, guide), and
-- gets a tab of its own.
--
-- A guide is one scrolling page, built from the same blocks and drawn by
-- the same code as every other page in the options window: headings,
-- paragraphs, lists, notes, tables.
--
-- It used to be a tree of pages with a list of links down the left, which
-- made the manual the one part of the settings that neither looked nor
-- behaved like the settings - and made finding a sentence a matter of
-- clicking through twenty links to see which page held it. Scrolling one
-- page and reading the headings is quicker, and it is what the reader is
-- already doing everywhere else in this window.
--
-- Guide format:
--
--   {
--       title = "Bags",                   -- optional; defaults to the name
--       intro = "One line about it.",     -- optional; opens the page
--       pages = {
--           {
--               title  = "Display Modes", -- becomes a heading
--               blocks = {
--                   { type = "paragraph", text = "..." },
--                   { type = "list", items = { "...", "..." } },
--                   { type = "note", text = "..." },
--               },
--               children = { { title = "...", blocks = { ... } } },
--           },
--       },
--   }
--
-- A page's title becomes a heading sized by how deep it sits: h1 for a
-- top-level page, h2 for its children, h3 below that. That is the whole
-- navigation, and it is why a page is worth a title even when it holds
-- two sentences.
--
-- Guides written the old way still work. A page carrying `text` or
-- `sections` instead of `blocks` is converted, and a block list that
-- nests a collapsible is flattened into a heading and what was inside it -
-- a page you scroll has no use for things that fold.
--
-- Text supports WoW escape codes (|cffxxxxxx...|r for colors), and two
-- shorthands: **words** in gold, {setting:key} for a setting's name and
-- {default:key} for its starting value (see "Manual text markup" below).
---------------------------------------------------------------------------

local guides = {}      -- [addonName] = guide table

---------------------------------------------------------------------------
-- A guide, flattened into one page of blocks
---------------------------------------------------------------------------

-- A page's content, whichever way it was written.
local function PageToBlocks(page)
    if not page then return {} end
    if page.blocks then return page.blocks end

    local blocks = {}
    if page.text and page.text ~= "" then
        blocks[#blocks + 1] = { type = "paragraph", text = page.text }
    end
    for _, section in ipairs(page.sections or {}) do
        if section.heading and section.heading ~= "" then
            blocks[#blocks + 1] = { type = "h3", text = section.heading }
        end
        if section.text and section.text ~= "" then
            blocks[#blocks + 1] = { type = "paragraph", text = section.text }
        end
    end
    return blocks
end

-- How far down a title sits decides how big it is drawn. Anything deeper
-- than the smallest heading stays at the smallest heading: a manual that
-- needs five levels needs rewriting, not a fifth size.
local HEADINGS = { "h1", "h2", "h3", "h4" }

local function Heading(depth)
    return HEADINGS[math.min(depth + 1, #HEADINGS)]
end

local AppendBlocks

function AppendBlocks(out, blocks, depth)
    for _, block in ipairs(blocks or {}) do
        if block.type == "collapsible" then
            if block.title and block.title ~= "" then
                out[#out + 1] = { type = block.style or Heading(depth), text = block.title }
            end
            AppendBlocks(out, block.blocks, depth + 1)
        else
            out[#out + 1] = block
        end
    end
end

local AppendPages

function AppendPages(out, pages, depth)
    for _, page in ipairs(pages or {}) do
        if page.title and page.title ~= "" then
            out[#out + 1] = { type = Heading(depth), text = page.title }
        end
        AppendBlocks(out, PageToBlocks(page), depth + 1)
        AppendPages(out, page.children, depth + 1)
    end
end

-- A guide written as a flat list of sections, read as pages.
local function NormalizeGuide(guide)
    if guide.pages and #guide.pages > 0 then return guide end
    if not (guide.sections and #guide.sections > 0) then return guide end

    local pages = {}
    for _, section in ipairs(guide.sections) do
        pages[#pages + 1] = { title = section.heading, text = section.text }
    end
    -- A copy: the caller's table is theirs.
    return { title = guide.title, intro = guide.intro, pages = pages }
end

---------------------------------------------------------------------------
-- Manual text markup
--
-- Two shorthands any manual text can use (paragraphs, list items, table
-- cells, notes), so manuals don't carry color codes by hand:
--
--   **Shift-click**        a key, command or name, in gold
--   {setting:fontSize}     a setting's name, read from the addon's own
--                          settings (so the manual can't call it by a
--                          name it no longer has), in gold
--   {setting:petPlates|Pets}  the same, for a setting only some game
--                          versions have: "Pets" where it's missing
--   {default:fontSize}     a setting's starting value: On or Off, the
--                          choice's name, a percent or the number
--
-- A {setting:...} that names no setting (and has no fallback) shows in
-- red with a "?", and
-- :UserGuideProblems(addonName) lists them, so a test can catch it.
---------------------------------------------------------------------------

local HIGHLIGHT = "|cffffd700"

local function FindEntry(spec, key)
    for _, entry in ipairs(spec and spec.entries or {}) do
        if entry.key == key then return entry end
    end
end

-- A setting's entry: the guide's own addon first, then any other.
local function SettingEntry(addonName, key)
    local entry = FindEntry(BazUI.GetSettingsSpec and BazUI:GetSettingsSpec(addonName), key)
    if entry then return entry end
    for _, spec in pairs(BazUI._SettingsSpecs or {}) do
        entry = FindEntry(spec, key)
        if entry then return entry end
    end
end

-- A setting's starting value, as a player reads it: On or Off, the name
-- of a choice, a percent, or the number.
local function DefaultText(addonName, key)
    local value = BazUI.defaults and BazUI.defaults[key]
    if value == nil then return end
    local entry = SettingEntry(addonName, key)
    if type(value) == "boolean" then return value and "On" or "Off" end
    if entry and entry.values then
        local values = entry.values
        if type(values) == "function" then values = values() end
        if type(values) == "table" and values[value] ~= nil then return tostring(values[value]) end
    end
    if type(value) == "number" and entry and entry.format == "percent" then
        return string.format("%d%%", value * 100 + 0.5)
    end
    if type(value) == "number" or type(value) == "string" then return tostring(value) end
end

-- A setting's label.
local function SettingLabel(addonName, key)
    local entry = SettingEntry(addonName, key)
    local label = entry and entry.label
    if type(label) == "function" then label = label() end
    return label
end

local function Markup(addonName, text, problems)
    text = text:gsub("{setting:([%w_]+)|?([^}]*)}", function(key, fallback)
        local label = SettingLabel(addonName, key)
        if not label and fallback ~= "" then return HIGHLIGHT .. fallback .. "|r" end
        if not label then
            if problems then problems[#problems + 1] = key end
            return "|cffff4040" .. key .. "?|r"
        end
        return HIGHLIGHT .. label .. "|r"
    end)
    text = text:gsub("{default:([%w_]+)}", function(key)
        local shown = DefaultText(addonName, key)
        if not shown then
            if problems then problems[#problems + 1] = key end
            return "|cffff4040" .. key .. "?|r"
        end
        return shown
    end)
    text = text:gsub("%*%*(.-)%*%*", HIGHLIGHT .. "%1|r")
    return text
end

-- A copy of a block with its text marked up, however deep the text sits
-- (list items, table rows).
local function Marked(addonName, value, problems)
    if type(value) == "string" then
        if value:find("**", 1, true) or value:find("{setting:", 1, true) or value:find("{default:", 1, true) then
            return Markup(addonName, value, problems)
        end
        return value
    end
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = Marked(addonName, item, problems) end
    return copy
end

-- The options table the page is drawn from.
--
-- Blocks are copied rather than handed straight over, because the
-- renderer writes a sort key onto every entry it is given and these
-- tables belong to whoever wrote the guide. The copy is where the
-- markup above is applied.
local function GuideOptions(addonName, problems)
    local guide = NormalizeGuide(guides[addonName] or {})

    local blocks = {}
    if guide.intro and guide.intro ~= "" then
        blocks[#blocks + 1] = { type = "lead", text = guide.intro }
    end
    AppendPages(blocks, guide.pages, 0)

    local args = {}
    for index, block in ipairs(blocks) do
        local copy = Marked(addonName, block, problems)
        copy.order = index
        args["block" .. index] = copy
    end

    return { name = guide.title or addonName, type = "group", args = args }
end

---------------------------------------------------------------------------
-- One manual, a tab per module
--
-- Every guide used to hang off the module it described, which put a User
-- Manual tab on eleven different pages and no single place to go and
-- read. They are collected into one entry of their own at the foot of the
-- list instead, with the modules as tabs across the top of it.
--
-- The entry is made after login rather than as guides register, and this
-- is the whole reason: the settings panel lists categories in the order
-- they were created, and guides are registered when their file loads -
-- long before the modules make their own. Made then, the manual would sit
-- at the top of the list. Made a frame after login, when every module has
-- had its turn, it sits at the bottom where it was asked for.
---------------------------------------------------------------------------

local MANUAL_KEY = "UserManual"
local registered, guideOrder, manualBuilt = {}, {}, false

-- What to call a module in the tab strip: what the settings call it, so
-- it reads "Micro Menu" rather than "MicroMenu".
local function GuideLabel(addonName)
    local config = BazUI.addons and BazUI.addons[addonName]
    if config and config.title then return config.title end
    local guide = guides[addonName]
    if guide and guide.title then return guide.title end
    return addonName
end

local function AddGuidePage(addonName)
    -- A module switched off in this profile has no settings showing, and
    -- a manual for something that is not running is the same noise.
    if BazUI.addons and BazUI.addons[addonName]
        and BazUI.IsModuleEnabled and not BazUI:IsModuleEnabled(addonName) then
        return
    end
    -- BazUI's own first; the rest fall through to alphabetical.
    local order = addonName == options.addonName and 1 or nil
    BazUI:AddToSettings("UserGuide_" .. addonName, GuideLabel(addonName), MANUAL_KEY, order)
end

function BazUI:RegisterUserGuide(addonName, guide)
    if type(addonName) ~= "string" or addonName == "" then return end
    if type(guide) ~= "table" then return end

    guides[addonName] = guide

    local key = "UserGuide_" .. addonName
    local entry = BazUI._optionsTables[key] or {}
    entry.func = function() return GuideOptions(addonName) end
    entry.customRender = nil
    BazUI._optionsTables[key] = entry

    if not registered[addonName] then
        registered[addonName] = true
        guideOrder[#guideOrder + 1] = addonName
    end

    -- One that arrives after the manual has been built - another addon's,
    -- or a module loading late - takes its place straight away.
    if manualBuilt then
        AddGuidePage(addonName)
        if BazUI.RefreshOptions then BazUI:RefreshOptions(key) end
    end
end

BazUI:QueueForLogin(function()
    -- A frame after login: see above, this is what puts it last.
    C_Timer.After(0, function()
        if manualBuilt then return end

        BazUI:RegisterOptionsTable(MANUAL_KEY, function()
            return { name = "User Manual", type = "group", args = {} }
        end)
        BazUI:AddToSettings(MANUAL_KEY, "User Manual")
        manualBuilt = true

        for _, addonName in ipairs(guideOrder) do AddGuidePage(addonName) end
    end)
end)

BazUI._userGuides = guides

-- The {setting:...} names in a manual that match no setting, for tests.
function BazUI:UserGuideProblems(addonName)
    local problems = {}
    GuideOptions(addonName, problems)
    return problems
end

---------------------------------------------------------------------------
-- BazUI's own built-in user guide
---------------------------------------------------------------------------


end
return host
end
return Library
