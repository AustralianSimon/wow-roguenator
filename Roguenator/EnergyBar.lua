-- EnergyBar: current/max energy, the tick spark (design §2.2) and
-- markers at the cost of chosen abilities (design §2.4).

local _, ns = ...
local Style = ns.Style

local UPDATE_INTERVAL = 0.016 -- ~60 fps for the moving spark
local PULSE_SPEED = 1.5       -- pulses per second

local EnergyBar = {}

function EnergyBar:Enable()
    local f = Style.CreatePanel("RoguenatorEnergyBar", ns:GetRoot())
    self.frame = f

    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture(Style.FLAT)
    bar:SetMinMaxValues(0, 100)
    local bg = Style.FlatTexture(bar, "BACKGROUND", Style.colors.energyBg)
    bg:SetAllPoints()
    self.bar = bar

    -- Markers and spark sit above the bar fill.
    local overlay = CreateFrame("Frame", nil, bar)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(bar:GetFrameLevel() + 2)
    self.overlay = overlay

    self.text = Style.FontString(overlay, Style.sizes.fontSmall)
    self.text:SetPoint("CENTER")

    self.spark = Style.FlatTexture(overlay, "OVERLAY", Style.colors.spark, 2)
    self.spark:SetWidth(Style.sizes.sparkWidth)

    -- Optional strip below the bar for the tick sweep.
    local strip = CreateFrame("StatusBar", nil, f, "BackdropTemplate")
    Style.ApplyBackdrop(strip)
    strip:SetStatusBarTexture(Style.FLAT)
    strip:SetStatusBarColor(Style.ColorOf(Style.colors.spark))
    strip:SetMinMaxValues(0, 1)
    strip:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, 1)
    strip:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, 1)
    strip:SetHeight(Style.sizes.stripHeight + 2)
    self.strip = strip

    self.markers = {}

    ns:MakeMovable(f, "energy", "Energy")

    -- Marker positions depend on the bar width, which is only known
    -- once the frame has been laid out.
    bar:SetScript("OnSizeChanged", function() self:Update() end)
    f:SetScript("OnUpdate", function(_, elapsed) self:OnUpdate(elapsed) end)
    ns:On("ENERGY", function() self:Update() end)
    ns:On("SETTINGS", function() self:Layout() end)
    self:Layout()
end

function EnergyBar:GetMarker(i)
    local m = self.markers[i]
    if not m then
        m = {}
        m.line = Style.FlatTexture(self.overlay, "OVERLAY", Style.colors.markerIdle, 1)
        m.line:SetWidth(1)
        m.label = Style.FontString(self.overlay, Style.sizes.fontSmall - 1, Style.colors.markerIdle)
        self.markers[i] = m
    end
    return m
end

function EnergyBar:Layout()
    local db = ns.db.energy
    local f = self.frame
    f:SetShown(db.enabled)
    f:SetSize(db.width, db.height)
    self.bar:SetStatusBarColor(Style.ColorOf(Style.colors.accent))
    self.text:SetShown(db.showText)
    self.strip:SetShown(db.sparkMode == "STRIP")
    self.spark:SetShown(db.sparkMode ~= "STRIP")
    self.spark:ClearAllPoints()
    self.spark:SetHeight(db.height - 2)

    -- Build the marker list from settings, in ability list order.
    local mdb = ns.db.markers
    self.active = {}
    if mdb.enabled then
        for _, a in ipairs(ns.Abilities.list) do
            if mdb.abilities[a.key] then
                local cost = ns.Abilities.GetCost(a.key, ns.db.costOverrides)
                if cost and cost > 0 then
                    table.insert(self.active, {
                        cost = cost,
                        label = mdb.labels[a.key] or a.label,
                    })
                end
            end
        end
    end
    for i = #self.active + 1, #self.markers do
        self.markers[i].line:Hide()
        self.markers[i].label:Hide()
    end

    ns:PlaceElement(f, "energy")
    self:Update()
end

function EnergyBar:Update()
    local energy = ns.energy or ns.API.GetEnergy()
    local maxEnergy = ns.maxEnergy or ns.API.GetMaxEnergy()
    self.bar:SetMinMaxValues(0, maxEnergy)
    self.bar:SetValue(energy)
    self.text:SetText(string.format("%d / %d", energy, maxEnergy))

    local width = self.bar:GetWidth()
    local height = self.bar:GetHeight()
    self.laidOutWidth = width
    local perTick = ns.tracker:TickAmount()
    local showLabels = ns.db.markers.showLabels
    for i, info in ipairs(self.active or {}) do
        local m = self:GetMarker(i)
        if info.cost < maxEnergy then
            local x = math.floor(info.cost / maxEnergy * width + 0.5)
            m.line:ClearAllPoints()
            m.line:SetPoint("TOPLEFT", self.bar, "TOPLEFT", x, 0)
            m.line:SetHeight(height)
            m.line:Show()
            m.label:ClearAllPoints()
            m.label:SetPoint("BOTTOM", self.bar, "TOPLEFT", x, 2)
            m.label:SetText(info.label)
            m.label:SetShown(showLabels)

            local ready = energy >= info.cost
            local c = ready and Style.colors.markerReady or Style.colors.markerIdle
            m.line:SetVertexColor(Style.ColorOf(c))
            m.label:SetTextColor(Style.ColorOf(c))
            info.pulse = ns.db.markers.pulse
                and ns.Countdown.NextTickAffords(info.cost, energy, perTick)
            if not info.pulse then
                m.line:SetAlpha(1)
                m.label:SetAlpha(1)
            end
        else
            m.line:Hide()
            m.label:Hide()
            info.pulse = false
        end
    end
end

function EnergyBar:OnUpdate(elapsed)
    self.elapsed = (self.elapsed or 0) + elapsed
    if self.elapsed < UPDATE_INTERVAL then return end
    self.elapsed = 0

    -- Markers are placed from the bar width. If the size settled after
    -- the last Update (and OnSizeChanged didn't fire), place them again.
    if self.bar:GetWidth() ~= self.laidOutWidth then self:Update() end

    local now = GetTime()
    local progress = ns.tracker:Progress(now)
    if ns.db.energy.sparkMode == "STRIP" then
        self.strip:SetValue(progress or 0)
    elseif progress then
        self.spark:ClearAllPoints()
        self.spark:SetPoint("CENTER", self.bar, "LEFT", progress * self.bar:GetWidth(), 0)
        self.spark:Show()
    else
        self.spark:Hide()
    end

    local pulseAlpha = 0.55 + 0.45 * math.sin(now * PULSE_SPEED * 2 * math.pi)
    for i, info in ipairs(self.active or {}) do
        if info.pulse then
            local m = self.markers[i]
            m.line:SetAlpha(pulseAlpha)
            m.label:SetAlpha(pulseAlpha)
        end
    end
end

ns:RegisterModule("EnergyBar", EnergyBar)
