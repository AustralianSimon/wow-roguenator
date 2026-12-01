-- Markers: ability cost lines drawn on top of a bar (design §2.4).
-- Shared by our own EnergyBar and by AttachBar, which draws them on
-- another addon's resource bar (EllesmereUI).
--
-- An "owner" is any table with these fields:
--   overlay  frame the marker textures are created on
--   markers  array of { line, label } (filled lazily)
--   active   array of { cost, label, pulse } from Markers.BuildActive

local _, ns = ...
local Style = ns.Style

local Markers = {}

-- Chosen abilities with a known cost, in ability list order.
function Markers.BuildActive()
    local active = {}
    local mdb = ns.db.markers
    if not mdb.enabled then return active end
    for _, a in ipairs(ns.Abilities.list) do
        if mdb.abilities[a.key] then
            local cost = ns.Abilities.GetCost(a.key, ns.db.costOverrides)
            if cost and cost > 0 then
                table.insert(active, {
                    cost = cost,
                    label = mdb.labels[a.key] or a.label,
                })
            end
        end
    end
    return active
end

function Markers.Get(owner, i)
    local m = owner.markers[i]
    if not m then
        m = {}
        m.line = Style.FlatTexture(owner.overlay, "OVERLAY", Style.colors.markerIdle, 1)
        m.line:SetWidth(1)
        m.label = Style.FontString(owner.overlay, Style.sizes.fontSmall - 1, Style.colors.markerIdle)
        owner.markers[i] = m
    end
    return m
end

-- Hide markers from index `first` on.
function Markers.HideFrom(owner, first)
    for i = first, #owner.markers do
        owner.markers[i].line:Hide()
        owner.markers[i].label:Hide()
    end
end

function Markers.HideAll(owner)
    Markers.HideFrom(owner, 1)
    for _, info in ipairs(owner.active or {}) do info.pulse = false end
end

-- Fill direction of a bar: vertical, reversed (both false for a plain
-- left-to-right bar or a frame that isn't a StatusBar).
function Markers.Direction(bar)
    local vertical, reverse = false, false
    if bar.GetOrientation then
        local ok, o = pcall(bar.GetOrientation, bar)
        vertical = ok and o == "VERTICAL"
    end
    if bar.GetReverseFill then
        local ok, r = pcall(bar.GetReverseFill, bar)
        reverse = ok and r and true or false
    end
    return vertical, reverse
end

-- Distance in pixels from the bar's start corner (BOTTOMLEFT) to the
-- point `fraction` (0..1) along its fill direction.
function Markers.Offset(bar, fraction, vertical, reverse)
    local length = vertical and bar:GetHeight() or bar:GetWidth()
    if reverse then fraction = 1 - fraction end
    return math.floor(fraction * length + 0.5)
end

-- Place and colour the markers of `owner` on `bar`.
function Markers.Place(owner, bar, energy, maxEnergy)
    local vertical, reverse = Markers.Direction(bar)
    local width, height = bar:GetWidth(), bar:GetHeight()
    local perTick = ns.tracker:TickAmount()
    local mdb = ns.db.markers
    for i, info in ipairs(owner.active or {}) do
        local m = Markers.Get(owner, i)
        if info.cost < maxEnergy then
            local d = Markers.Offset(bar, info.cost / maxEnergy, vertical, reverse)
            m.line:ClearAllPoints()
            m.label:ClearAllPoints()
            if vertical then
                m.line:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", 0, d)
                m.line:SetSize(width, 1)
                m.label:SetPoint("LEFT", bar, "BOTTOMRIGHT", 2, d)
            else
                m.line:SetPoint("BOTTOMLEFT", bar, "BOTTOMLEFT", d, 0)
                m.line:SetSize(1, height)
                m.label:SetPoint("BOTTOM", bar, "TOPLEFT", d, 2)
            end
            m.line:Show()
            m.label:SetText(info.label)
            m.label:SetShown(mdb.showLabels)

            local ready = energy >= info.cost
            local c = ready and Style.colors.markerReady or Style.colors.markerIdle
            m.line:SetVertexColor(Style.ColorOf(c))
            m.label:SetTextColor(Style.ColorOf(c))
            info.pulse = mdb.pulse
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

-- Pulse the markers the next tick will make affordable.
function Markers.Pulse(owner, alpha)
    for i, info in ipairs(owner.active or {}) do
        if info.pulse then
            local m = owner.markers[i]
            m.line:SetAlpha(alpha)
            m.label:SetAlpha(alpha)
        end
    end
end

ns.Markers = Markers
