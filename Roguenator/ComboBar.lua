-- ComboBar: 5 pips for combo points on the current target (design §2.1).
--
-- Each pip is its own StatusBar with range (i-1, i) and every pip gets
-- the same value: the number of points. The client fills pip i when
-- points >= i. We never compare the value in Lua, so this works when the
-- client hands us a "secret" number we may not read (task #15: on
-- Midnight-era clients comparing one throws, and the pips never lit).

local _, ns = ...
local Style = ns.Style

local MAX_POINTS = 5

local ComboBar = {}
ComboBar.MAX_POINTS = MAX_POINTS

function ComboBar:Enable()
    local f = Style.CreatePanel("RoguenatorComboBar", ns:GetRoot())
    self.frame = f
    self.pips = {}
    self.pipBorders = {}
    for i = 1, MAX_POINTS do
        -- Each pip gets its own 1px outline so empty slots stay visible
        -- on dark backgrounds (task #14).
        self.pipBorders[i] = Style.FlatTexture(f, "BORDER", Style.colors.pipBorder)

        local pip = CreateFrame("StatusBar", nil, f)
        pip:SetStatusBarTexture(Style.FLAT)
        pip:SetMinMaxValues(i - 1, i)
        pip:SetValue(i - 1)
        pip.bg = Style.FlatTexture(pip, "BACKGROUND", Style.colors.pipEmpty)
        pip.bg:SetAllPoints()
        self.pips[i] = pip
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
        pip.bg:SetVertexColor(Style.ColorOf(Style.colors.pipEmpty))
        local border = self.pipBorders[i]
        border:ClearAllPoints()
        border:SetPoint("TOPLEFT", pip, "TOPLEFT", -1, 1)
        border:SetPoint("BOTTOMRIGHT", pip, "BOTTOMRIGHT", 1, -1)
    end
    ns:PlaceElement(f, "combo")
    self:Update()
end

-- Fill colour for `points` (a plain number). Secret values get the
-- accent colour: the ramp needs a comparison we're not allowed to make.
function ComboBar:PipColor(points)
    if ns.db.combo.colorRamp and not ns.API.IsSecret(points) then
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
    if unlocked and not ns.API.IsSecret(points) and points == 0 then
        points = 3 -- preview while placing
    end
    self.points = points
    local r, g, b, a = Style.ColorOf(self:PipColor(points))
    for _, pip in ipairs(self.pips) do
        pip:SetStatusBarColor(r, g, b, a)
        pip:SetValue(points)
    end
    f:SetAlpha((valid or unlocked) and 1 or Style.dimAlpha)
end

ns:RegisterModule("ComboBar", ComboBar)
