-- SPDX-License-Identifier: MIT
---------------------------------------------------------------------------
-- BazSkin: the Baz look
--
-- Part of BazLib (github.com/BazAddons/BazLib). Edit it there, then run
-- sync.py to copy it into each addon; never edit an addon's copy.
--
-- A private copy per addon, like BazSettings. BazSkin is BazBars' default
-- look and it is fixed: nothing here edits it. An addon that wants its own
-- editable theme (BazBars does) builds that itself; this is what every
-- other addon draws with so they all match.
--
--   local Skin = private.BazSkin
--   Skin.colors.gold                      -- the palette
--   local border = Skin.CreateBorder(frame, { fillAlpha = 0.9 })
--   local edge = border:SetLook(scale, fillAlpha)  -- redraw; returns the
--                                           -- border's width at that scale
--   Skin.FontFile()                       -- the Doris font, if it loads
--   Skin.ApplyBarTexture(statusBar)       -- tint with SetStatusBarColor
--   local shape = Skin.CreateRounded(frame, 8)  -- a solid rounded box
--   shape:SetColor(r, g, b, a)
---------------------------------------------------------------------------
local addonName, private = ...

local Skin = { version = 1 }
private.BazSkin = Skin

---------------------------------------------------------------------------
-- Palette
---------------------------------------------------------------------------

Skin.colors = {
    gold      = { 1.00, 0.82, 0.00, 1.00 },  -- headings, selected state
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

    -- Readings that mean something: green is finished everywhere in the
    -- suite and amber always means running out.
    success   = { 0.45, 0.78, 0.48, 1.00 },
    caution   = { 0.95, 0.72, 0.20, 1.00 },
    warn      = { 0.95, 0.50, 0.15, 1.00 },
    danger    = { 0.85, 0.30, 0.30, 1.00 },
}

-- Use Blizzard's neutral shading for tinted fills. Older clients may
-- only have the green health bar, which needs desaturation first.
local function FindBarAtlas(name)
    local getAtlas = C_Texture and C_Texture.GetAtlasInfo
    if not getAtlas then return end
    if getAtlas(name .. "-c60") then return name .. "-c60" end
    if getAtlas(name) then return name end
end
local healthName = "UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health"
local neutralAtlas = FindBarAtlas(healthName .. "-Status")
local healthAtlas = neutralAtlas or FindBarAtlas(healthName)
Skin.STATUSBAR = healthAtlas or "Interface\\TargetingFrame\\UI-StatusBar"

function Skin.ApplyBarTexture(bar)
    bar:SetStatusBarTexture(Skin.STATUSBAR)
    if healthAtlas then bar:SetStatusBarDesaturated(not neutralAtlas) end
end

---------------------------------------------------------------------------
-- The border
--
-- Bands of solid color, no art: a dark line against the fill, one pixel
-- of gold, and two pixels of near-black outside it. The gold does all the
-- work and can only do it with dark on both sides. Innermost first. The
-- corners are cut at 45 degrees.
---------------------------------------------------------------------------

Skin.BORDER = {
    { thickness = 1, color = { 0.035, 0.04, 0.055, 1 } },
    { thickness = 1, color = { 0.55, 0.43, 0.25, 1 }, accent = true },
    { thickness = 2, color = { 0, 0, 0, 0.75 } },
}
Skin.FILL = { 0.04, 0.035, 0.03 }
-- The accent band's color, and brighter, for something lit up.
Skin.ACCENT, Skin.ACCENT_LIT = { 0.55, 0.43, 0.25 }, { 0.85, 0.66, 0.38 }

Skin.CHAMFER = 6

-- How far the border reaches in: where whatever it frames should start.
function Skin.BorderThickness(scale)
    local total = 0
    for _, band in ipairs(Skin.BORDER) do total = total + band.thickness end
    return total * (scale or 1)
end

-- The corners of an octagon inset d from a w x h frame, with corners cut by
-- c: clockwise from the top edge's left end, y measured downward.
local function OctagonPoints(w, h, d, c)
    return {
        { d + c, d }, { w - d - c, d }, { w - d, d + c }, { w - d, h - d - c },
        { w - d - c, h - d }, { d + c, h - d }, { d, h - d - c }, { d, d + c },
    }
end

-- A texture bent into any four-sided shape: placed over the points'
-- bounding box, then each corner nudged onto its point.
local function Quad(frame, tex, ul, ur, ll, lr, color, alpha)
    local minX = math.min(ul[1], ur[1], ll[1], lr[1])
    local maxX = math.max(ul[1], ur[1], ll[1], lr[1])
    local minY = math.min(ul[2], ur[2], ll[2], lr[2])
    local maxY = math.max(ul[2], ur[2], ll[2], lr[2])
    if maxX - minX < 0.01 or maxY - minY < 0.01 or not tex.SetVertexOffset then tex:Hide() return end
    tex:ClearAllPoints()
    tex:SetPoint("TOPLEFT", frame, "TOPLEFT", minX, -minY)
    tex:SetSize(maxX - minX, maxY - minY)
    -- Vertex 1 is the upper left, 2 lower left, 3 upper right, 4 lower right.
    tex:SetVertexOffset(1, ul[1] - minX, -(ul[2] - minY))
    tex:SetVertexOffset(2, ll[1] - minX, -(ll[2] - maxY))
    tex:SetVertexOffset(3, ur[1] - maxX, -(ur[2] - minY))
    tex:SetVertexOffset(4, lr[1] - maxX, -(lr[2] - maxY))
    tex:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1)
    tex:Show()
end

-- The fill: an octagon as a trapezoid top, a rectangle middle and a
-- trapezoid bottom.
local function Octagon(frame, parts, inset, cut, color, alpha, sublevel)
    local w, h = frame:GetWidth() - inset * 2, frame:GetHeight() - inset * 2
    cut = math.max(0, math.min(cut, w / 2, h / 2))
    for index = 1, 3 do
        local tex = parts[index]
        if not tex then
            tex = frame:CreateTexture(nil, "BACKGROUND", nil, sublevel)
            parts[index] = tex
        end
        local height = index == 2 and h - cut * 2 or cut
        if w <= 0 or height <= 0 or alpha <= 0 then
            tex:Hide()
        else
            local y = index == 1 and 0 or (index == 2 and cut or h - cut)
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, -inset - y)
            tex:SetSize(w, height)
            if tex.SetVertexOffset then
                tex:SetVertexOffset(1, index == 1 and cut or 0, 0)
                tex:SetVertexOffset(2, index == 3 and cut or 0, 0)
                tex:SetVertexOffset(3, index == 1 and -cut or 0, 0)
                tex:SetVertexOffset(4, index == 3 and -cut or 0, 0)
            end
            tex:SetColorTexture(color[1], color[2], color[3], alpha)
            tex:Show()
        end
    end
end

-- A frame wearing the Baz border, covering its parent. Each band is a ring
-- of eight pieces around the edge, so only the fill lies behind the middle
-- and a see-through background shows nothing stacked underneath it.
--   opts.scale      thickness multiplier (default 1)
--   opts.fillAlpha  how solid the fill is, 0 for none (default 0.97)
--   opts.fill       fill color (default Skin.FILL)
--   opts.chamfer    corner cut in pixels before scaling (default 6, 0 square)
--   opts.bands      the bands to draw, innermost first (default Skin.BORDER),
--                   e.g. { { thickness = 2, color = Skin.colors.gold } } for
--                   a plain chamfered ring
function Skin.CreateBorder(parent, opts)
    opts = opts or {}
    local border = CreateFrame("Frame", nil, parent)
    border:SetAllPoints()
    border:SetFrameLevel(parent:GetFrameLevel())
    border.rings, border.fillParts = {}, {}
    border.scale, border.fillAlpha = opts.scale or 1, opts.fillAlpha or 0.97
    border.fill, border.chamfer = opts.fill or Skin.FILL, opts.chamfer or Skin.CHAMFER
    border.bands = opts.bands or Skin.BORDER

    local function Texture(index, sublevel)
        local tex = border.rings[index]
        if not tex then
            tex = border:CreateTexture(nil, "BACKGROUND", nil, sublevel)
            border.rings[index] = tex
        end
        return tex
    end

    function border:Draw()
        local w, h = self:GetWidth(), self:GetHeight()
        local scale = self.scale
        local cut = self.chamfer * scale
        local slant = 2 - math.sqrt(2) -- keeps each band's corner parallel to the last
        local inset, slot = 0, 0
        -- Outermost band first, working in.
        local bands = self.bands
        for i = #bands, 1, -1 do
            local band = bands[i]
            local nextInset = inset + band.thickness * scale
            local outer = OctagonPoints(w, h, inset, math.max(0, cut - inset * slant))
            local inner = OctagonPoints(w, h, nextInset, math.max(0, cut - nextInset * slant))
            for k = 1, 8 do
                local k2 = k % 8 + 1
                slot = slot + 1
                Quad(self, Texture(slot, -8 + (#bands - i + 1)), outer[k], outer[k2], inner[k], inner[k2], band.color)
            end
            inset = nextInset
        end
        for index = slot + 1, #self.rings do self.rings[index]:Hide() end
        Octagon(self, self.fillParts, inset, math.max(0, cut - inset * slant), self.fill, self.fillAlpha, -3)
        return inset
    end

    -- Redraws with a new scale and fill opacity; returns the border's width.
    function border:SetLook(scale, fillAlpha)
        if scale then self.scale = scale end
        if fillAlpha then self.fillAlpha = fillAlpha end
        return self:Draw()
    end

    border:SetScript("OnSizeChanged", function(self) self:Draw() end)
    border:Draw()
    return border
end

---------------------------------------------------------------------------
-- Rounded box
--
-- A solid box with round corners, in any color: a round dot in each
-- corner and two bars between them, crossing in the middle. Nothing
-- overlaps where it shows, so a see-through color stays even.
---------------------------------------------------------------------------

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

function Skin.CreateRounded(parent, radius, layer)
    layer = layer or "BACKGROUND"
    local shape = { radius = radius or 8, parts = {} }
    local function Part(kind)
        local t = parent:CreateTexture(nil, layer)
        if kind == "corner" then t:SetTexture(CIRCLE) else t:SetTexture("Interface\\Buttons\\WHITE8X8") end
        shape.parts[#shape.parts + 1] = t
        return t
    end
    local r = shape.radius
    -- Each corner is the quarter of a circle that faces out.
    local CORNERS = {
        { "TOPLEFT", 0, 0.5, 0, 0.5 }, { "TOPRIGHT", 0.5, 1, 0, 0.5 },
        { "BOTTOMLEFT", 0, 0.5, 0.5, 1 }, { "BOTTOMRIGHT", 0.5, 1, 0.5, 1 },
    }
    for _, c in ipairs(CORNERS) do
        local t = Part("corner")
        t:SetSize(r, r)
        t:SetPoint(c[1], parent, c[1], 0, 0)
        t:SetTexCoord(c[2], c[3], c[4], c[5])
    end
    -- Top and bottom strips between the corners, then the full-width middle.
    local top = Part()
    top:SetPoint("TOPLEFT", parent, "TOPLEFT", r, 0)
    top:SetPoint("BOTTOMRIGHT", parent, "TOPRIGHT", -r, -r)
    local bottom = Part()
    bottom:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", r, r)
    bottom:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -r, 0)
    local middle = Part()
    middle:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -r)
    middle:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, r)

    function shape:SetColor(red, green, blue, alpha)
        for _, t in ipairs(self.parts) do t:SetVertexColor(red, green, blue, alpha or 1) end
    end
    function shape:SetShown(on)
        for _, t in ipairs(self.parts) do t:SetShown(on) end
    end
    return shape
end

---------------------------------------------------------------------------
-- Font
--
-- Doris, shipped in each addon's Skin\Assets folder by BazLib's sync.
---------------------------------------------------------------------------

Skin.FONT = "Interface\\AddOns\\" .. addonName .. "\\Skin\\Assets\\DORISBR.TTF"

local fontLoads
-- The Doris font's path, or nil when this addon's copy is missing.
function Skin.FontFile()
    if fontLoads == nil then
        local probe = CreateFont(addonName .. "BazSkinFontProbe")
        fontLoads = probe:SetFont(Skin.FONT, 12, "") and true or false
    end
    return fontLoads and Skin.FONT or nil
end

-- Fractions use 0..1. Extra progress (such as rested XP) follows the main fill.
function Skin.CreateProgressBar(parent,width,opts)
    opts = opts or {}
    local thin = opts.thin
    local height = opts.height or (thin and 12 or 30)
    local inset = thin and 3 or 5
    assert(width>2*inset and height>2*inset,"Progress bar too small")
    local track = width - 2 * inset
    local bar = CreateFrame("Frame", nil, parent)
    bar:SetSize(width, height)

    bar.border = Skin.CreateBorder(bar, {
        chamfer = 5, scale = thin and .55 or 1, fill = {.035,.02,.055}, fillAlpha = 1,
    })
    local function Segment(r,g,b)
        local tex = bar:CreateTexture(nil,"BORDER")
        if healthAtlas then
            tex:SetAtlas(healthAtlas)
            tex:SetDesaturated(not neutralAtlas)
        else
            tex:SetTexture(Skin.STATUSBAR)
        end
        tex:SetVertexColor(r,g,b)
        tex:SetHeight(height-2*inset)
        return tex
    end
    local trackArt = Segment(.14,.095,.19)
    trackArt:SetPoint("CENTER")
    trackArt:SetWidth(track)
    local rested = Segment(.18,.39,.68)
    local earned = Segment(.66,.24,1)
    earned:SetPoint("LEFT",inset,0)
    for i = 1,thin and 0 or 9 do
        local tick = bar:CreateTexture(nil,"ARTWORK")
        tick:SetColorTexture(.02,.01,.04,.52)
        tick:SetSize(1,5)
        tick:SetPoint("BOTTOM",bar,"BOTTOMLEFT",inset + i * track / 10,inset)
    end
    local spark = bar:CreateTexture(nil,"ARTWORK")
    spark:SetColorTexture(.92,.75,1,.85)
    spark:SetSize(1,height-2*inset)
    spark:SetPoint("RIGHT",earned,"RIGHT")
    local value
    if not thin then
        value = opts.fontFactory and opts.fontFactory(bar,"OVERLAY","GameFontHighlight")
            or bar:CreateFontString(nil,"OVERLAY","GameFontHighlight")
        value:SetPoint("CENTER")
        value:SetWidth(track)
        value:SetWordWrap(false)
        value:SetShadowColor(0,0,0,1)
        value:SetShadowOffset(1,-1)
    end
    function bar:SetProgress(fraction,caption,extra,color)
        if thin then
            track = math.max(1,self:GetWidth()-2*inset)
            trackArt:SetWidth(track)
        end
        fraction = math.max(0,math.min(1,fraction))
        extra = math.max(0,math.min(1-fraction,extra or 0))
        if color then earned:SetVertexColor(color.r,color.g,color.b) else earned:SetVertexColor(.66,.24,1) end
        earned:SetWidth(math.max(.01,track*fraction))
        earned:SetShown(fraction > 0)
        spark:SetShown(fraction > 0 and fraction < 1)
        rested:ClearAllPoints()
        rested:SetPoint("LEFT",bar,"LEFT",inset+track*fraction,0)
        rested:SetWidth(math.max(.01,track*extra))
        rested:SetShown(extra > 0)
        if value then value:SetText(caption or "") end
    end
    bar.earned,bar.rested,bar.value = earned,rested,value
    bar:SetProgress(0,"")
    return bar
end
