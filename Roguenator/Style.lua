-- Style: every colour, size and font in one place (design §4.2,
-- Ellesmere-style: flat, dark, thin, class-colour accent).

local _, ns = ...

local Style = {}

Style.FLAT = "Interface\\Buttons\\WHITE8x8"
-- Arial Narrow ships with every client: a clean sans-serif, no licence issue.
Style.FONT = "Fonts\\ARIALN.TTF"
Style.FONT_FLAGS = "OUTLINE"

Style.colors = {
    accent      = { 1.00, 0.96, 0.41 },       -- rogue #FFF468
    background  = { 0, 0, 0, 0.55 },
    border      = { 0, 0, 0, 1 },
    pipEmpty    = { 0.26, 0.26, 0.26, 1 },
    pipBorder   = { 0, 0, 0, 1 },
    pipMid      = { 1.00, 0.60, 0.15 },       -- 3-4 points
    pipMax      = { 1.00, 0.25, 0.20 },       -- 5 points
    energyBg    = { 0.12, 0.12, 0.12, 1 },
    spark       = { 1, 1, 1, 0.9 },
    markerIdle  = { 0.45, 0.45, 0.45, 1 },
    markerReady = { 1, 1, 1, 1 },
    text        = { 1, 1, 1, 1 },
    textDim     = { 0.6, 0.6, 0.6, 1 },
    ready       = { 0.30, 1.00, 0.30 },
    panel       = { 0.06, 0.06, 0.06, 0.95 },
    control     = { 0.15, 0.15, 0.15, 1 },
    controlHover= { 0.22, 0.22, 0.22, 1 },
}

Style.sizes = {
    pip         = 18,
    pipGap      = 2,
    energyWidth = 200,
    energyHeight= 14,
    stripHeight = 3,
    sparkWidth  = 2,
    fontSmall   = 10,
    fontNormal  = 12,
    fontLarge   = 16,
    gridSnap    = 4,
}

Style.dimAlpha = 0.35  -- combo bar with no valid target

local BACKDROP = {
    bgFile = Style.FLAT,
    edgeFile = Style.FLAT,
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}

-- Dark panel with a 1px black border. Frame must use BackdropTemplate.
function Style.ApplyBackdrop(frame, bg)
    if not frame.SetBackdrop then return end
    frame:SetBackdrop(BACKDROP)
    local c = bg or Style.colors.background
    frame:SetBackdropColor(c[1], c[2], c[3], c[4] or 1)
    local b = Style.colors.border
    frame:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 1)
end

function Style.CreatePanel(name, parent, bg)
    local f = CreateFrame("Frame", name, parent, "BackdropTemplate")
    Style.ApplyBackdrop(f, bg)
    return f
end

function Style.FlatTexture(parent, layer, color, sublevel)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sublevel)
    t:SetTexture(Style.FLAT)
    if color then t:SetVertexColor(color[1], color[2], color[3], color[4] or 1) end
    return t
end

function Style.SetFont(fs, size, color)
    fs:SetFont(Style.FONT, size or Style.sizes.fontNormal, Style.FONT_FLAGS)
    local c = color or Style.colors.text
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetShadowOffset(0, 0)
end

function Style.FontString(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    Style.SetFont(fs, size, color)
    return fs
end

function Style.ColorOf(c)
    return c[1] or c.r, c[2] or c.g, c[3] or c.b, c[4] or c.a or 1
end

ns.Style = Style
