-- CountdownFrame: seconds until you can afford the chosen ability
-- (default Sap), or READY (design §2.3).

local _, ns = ...
local Style = ns.Style
local Countdown = ns.Countdown

local UPDATE_INTERVAL = 0.05

local CountdownFrame = {}

function CountdownFrame:Enable()
    local f = Style.CreatePanel("RoguenatorCountdown", ns:GetRoot())
    f:SetSize(90, 20)
    self.frame = f

    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetPoint("TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture(Style.FLAT)
    bar:SetMinMaxValues(0, 1)
    self.bar = bar

    local overlay = CreateFrame("Frame", nil, f)
    overlay:SetAllPoints()
    overlay:SetFrameLevel(bar:GetFrameLevel() + 2)

    self.label = Style.FontString(overlay, Style.sizes.fontSmall, Style.colors.textDim)
    self.label:SetPoint("LEFT", 4, 0)
    self.value = Style.FontString(overlay, Style.sizes.fontNormal)
    self.value:SetPoint("RIGHT", -4, 0)

    ns:MakeMovable(f, "countdown", "Countdown")

    f:SetScript("OnUpdate", function(_, elapsed)
        self.elapsed = (self.elapsed or 0) + elapsed
        if self.elapsed < UPDATE_INTERVAL then return end
        self.elapsed = 0
        self:Update()
    end)
    ns:On("STATE", function() self:UpdateVisibility() end)
    ns:On("SETTINGS", function() self:Layout() end)
    self:Layout()
end

function CountdownFrame:Layout()
    local db = ns.db.countdown
    local a = ns.Abilities.Get(db.ability) or ns.Abilities.Get("Sap")
    self.ability = a
    self.label:SetText(a.label)
    local c = Style.colors.accent
    self.bar:SetStatusBarColor(c[1], c[2], c[3], 0.35)
    self.bar:SetShown(db.showBar)
    ns:PlaceElement(self.frame, "countdown")
    self:UpdateVisibility()
end

function CountdownFrame:ShouldShow()
    local db = ns.db.countdown
    if not db.enabled then return false end
    if not ns.db.locked then return true end
    local when = db.showWhen
    if when == "ALWAYS" then return true end
    local stealthed, inCombat = ns.API.IsStealthed(), ns.API.InCombat()
    if when == "STEALTH" then return stealthed end
    if when == "OOC" then return not inCombat end
    return stealthed or not inCombat -- STEALTH_OR_OOC
end

function CountdownFrame:UpdateVisibility()
    self.frame:SetShown(self:ShouldShow())
    if self.frame:IsShown() then self:Update() end
end

function CountdownFrame:Update()
    local cost = ns.Abilities.GetCost(self.ability.key, ns.db.costOverrides) or 0
    local energy = ns.energy or ns.API.GetEnergy()
    local maxEnergy = ns.maxEnergy or ns.API.GetMaxEnergy()
    local tracker = ns.tracker
    local secs, state = Countdown.SecondsUntil(cost, energy, maxEnergy,
        tracker:TimeToNextTick(GetTime()), tracker:TickAmount(), tracker.interval)

    if state == Countdown.READY then
        self.value:SetText("READY")
        self.value:SetTextColor(Style.ColorOf(Style.colors.ready))
    elseif state == Countdown.UNREACHABLE then
        self.value:SetText("--")
        self.value:SetTextColor(Style.ColorOf(Style.colors.textDim))
    else
        local fmt = (state == Countdown.ESTIMATE) and "~%.1f" or "%.1f"
        self.value:SetText(string.format(fmt, secs))
        self.value:SetTextColor(Style.ColorOf(Style.colors.text))
    end
    self.bar:SetValue(cost > 0 and math.min(energy / cost, 1) or 1)
end

ns:RegisterModule("CountdownFrame", CountdownFrame)
