-- ComboBar: 5 pips for combo points on the current target (design §2.1).

local _, ns = ...
local Style = ns.Style

local MAX_POINTS = 5

local ComboBar = {}

function ComboBar:Enable()
    local f = Style.CreatePanel("RoguenatorComboBar", ns:GetRoot())
    self.frame = f
    self.pips = {}
    self.pipBorders = {}
    for i = 1, MAX_POINTS do
        -- Each pip gets its own 1px outline so empty slots stay visible
        -- on dark backgrounds (task #14).
        self.pipBorders[i] = Style.FlatTexture(f, "BORDER", Style.colors.pipBorder)
        self.pips[i] = Style.FlatTexture(f, "ARTWORK", Style.colors.pipEmpty)
    end
    ns:MakeMovable(f, "combo", "Combo points")

    ns:On("COMBO", function() self:Update() end)
    ns:On("STATE", function() self:Update() end)
    ns:On("SETTINGS", function() self:Layout() end)
    self:Layout()
end

function ComboBar:Layout()
    local db = ns.db.combo
    local f = self.frame
    local size, gap = db.pipSize, db.spacing
    f:SetSize(MAX_POINTS * size + (MAX_POINTS - 1) * gap + 2 * (gap + 1),
        size + 2 * (gap + 1))
    for i, pip in ipairs(self.pips) do
        pip:ClearAllPoints()
        pip:SetSize(size, size)
        pip:SetPoint("LEFT", f, "LEFT", gap + 1 + (i - 1) * (size + gap), 0)
        local border = self.pipBorders[i]
        border:ClearAllPoints()
        border:SetPoint("TOPLEFT", pip, "TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", pip, "BOTTOMRIGHT", 1, -1)
    end
    ns:PlaceElement(f, "combo")
    self:Update()
end

function ComboBar:PipColor(points)
    if ns.db.combo.colorRamp then
        if points >= MAX_POINTS then return Style.colors.pipMax end
        if points >= 3 then return Style.colors.pipMid end
    end
    return Style.colors.accent
end

function ComboBar:Update()
    local db = ns.db.combo
    local f = self.frame
    local unlocked = not ns.db.locked
    local valid = ns.API.HasHostileTarget()

    if not db.enabled or (db.hideNoTarget and not valid and not unlocked) then
        f:Hide()
        return
    end
    f:Show()

    local points = ns.API.GetTargetComboPoints()
    if unlocked and points == 0 then points = 3 end -- preview while placing
    local on = self:PipColor(points)
    for i, pip in ipairs(self.pips) do
        local c = (i <= points) and on or Style.colors.pipEmpty
        pip:SetVertexColor(Style.ColorOf(c))
    end
    f:SetAlpha((valid or unlocked) and 1 or Style.dimAlpha)
end

ns:RegisterModule("ComboBar", ComboBar)
