-- Core: init, event dispatch, class check, saved settings, the shared
-- tick tracker, and a few API feature-detect helpers (design §5).
-- No version checks: we test whether a function exists.

local addonName, ns = ...

ns.name = addonName
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
    or function() end)(addonName, "Version") or "dev"

------------------------------------------------------------------------
-- API helpers
------------------------------------------------------------------------

local API = {}
ns.API = API

local PowerType = Enum and Enum.PowerType
API.ENERGY = (PowerType and PowerType.Energy) or 3
API.COMBO_POINTS = (PowerType and PowerType.ComboPoints) or 4

function API.GetEnergy()
    return UnitPower("player", API.ENERGY) or 0
end

function API.GetMaxEnergy()
    local m = UnitPowerMax("player", API.ENERGY)
    if not m or m <= 0 then m = 100 end
    return m
end

function API.GetTargetComboPoints()
    if not UnitExists("target") then return 0 end
    if GetComboPoints then
        return GetComboPoints("player", "target") or 0
    end
    return UnitPower("player", API.COMBO_POINTS) or 0
end

local GetPowerCostRaw = (C_Spell and C_Spell.GetSpellPowerCost) or GetSpellPowerCost

-- Energy cost of a spell from the live API, or nil.
function API.GetEnergyCost(spellID)
    if not GetPowerCostRaw then return nil end
    return ns.Abilities.EnergyFromPowerCosts(GetPowerCostRaw(spellID), API.ENERGY)
end

function API.HasHostileTarget()
    return UnitExists("target") and UnitCanAttack("player", "target")
        and not UnitIsDeadOrGhost("target")
end

function API.InCombat()
    return UnitAffectingCombat("player") and true or false
end

function API.IsStealthed()
    return IsStealthed and IsStealthed() and true or false
end

------------------------------------------------------------------------
-- Saved settings (RoguenatorDB, per character)
------------------------------------------------------------------------

ns.defaults = {
    locked = true,
    scale = 1.0,
    alpha = 1.0,
    fadeOOC = false,      -- fade when out of combat with no target
    fadeAlpha = 0.25,
    positions = {},       -- [element] = { x, y } relative to the root centre
    costOverrides = {},   -- [abilityKey] = energy cost
    colors = {},          -- [Style.colors key] = { r, g, b } user choices
    tick = { interval = 2.0, amount = 20 },
    combo = {
        enabled = true,
        pipSize = 18,
        spacing = 2,
        colorRamp = true,
        hideNoTarget = false,
    },
    energy = {
        enabled = true,
        width = 200,
        height = 14,
        showText = true,
        sparkMode = "BAR", -- "BAR" | "STRIP"
    },
    markers = {
        enabled = true,
        showLabels = true,
        pulse = true,
        abilities = { SinisterStrike = true, Eviscerate = true },
        labels = {},      -- [abilityKey] = custom label
    },
    countdown = {
        enabled = true,
        ability = "Sap",
        showWhen = "STEALTH_OR_OOC", -- "ALWAYS" | "STEALTH_OR_OOC" | "STEALTH" | "OOC"
        showBar = true,
    },
}

ns.defaultPositions = {
    combo     = { 0, 22 },
    energy    = { 0, 0 },
    countdown = { 0, -26 },
}

local function copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = copy(x) end
    return t
end
ns.CopyTable = copy

-- Fill keys missing from `db` with defaults. User-keyed sub-tables
-- (abilities, overrides, positions) are only copied when absent.
local function merge(db, defaults)
    for k, v in pairs(defaults) do
        if db[k] == nil then
            db[k] = copy(v)
        elseif type(v) == "table" and type(db[k]) == "table"
            and k ~= "abilities" and k ~= "labels" and k ~= "colors" then
            merge(db[k], v)
        end
    end
end

local function InitDB()
    if type(RoguenatorDB) ~= "table" then RoguenatorDB = {} end
    merge(RoguenatorDB, ns.defaults)
    ns.db = RoguenatorDB
    -- Apply saved colour choices on top of the Style defaults.
    for name, c in pairs(ns.db.colors) do
        local target = ns.Style.colors[name]
        if target and type(c) == "table" then
            target[1], target[2], target[3] = c[1], c[2], c[3]
        end
    end
end

------------------------------------------------------------------------
-- Internal messages
------------------------------------------------------------------------

local listeners = {}

function ns:On(message, fn)
    listeners[message] = listeners[message] or {}
    table.insert(listeners[message], fn)
end

function ns:Fire(message, ...)
    local list = listeners[message]
    if not list then return end
    for i = 1, #list do list[i](...) end
end

-- Messages:
--   ENERGY (energy, maxEnergy, isTick)
--   COMBO
--   STATE     combat / stealth / target changed
--   SETTINGS  settings changed: re-layout everything
--   LOCK      lock state changed

------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------

local eventFrame = CreateFrame("Frame")
local handlers = {}
ns.eventFrame = eventFrame

-- Register an event, ignoring events this build doesn't know.
function ns:RegisterEvent(event, fn, unit)
    if not handlers[event] then
        local ok
        if unit and eventFrame.RegisterUnitEvent then
            ok = pcall(eventFrame.RegisterUnitEvent, eventFrame, event, unit)
        else
            ok = pcall(eventFrame.RegisterEvent, eventFrame, event)
        end
        if not ok then return false end
        handlers[event] = {}
    end
    table.insert(handlers[event], fn)
    return true
end

eventFrame:SetScript("OnEvent", function(_, event, ...)
    local list = handlers[event]
    if not list then return end
    for i = 1, #list do list[i](event, ...) end
end)

------------------------------------------------------------------------
-- Modules
------------------------------------------------------------------------

ns.modules = {}

function ns:RegisterModule(name, module)
    module.name = name
    table.insert(ns.modules, module)
    ns[name] = module
end

function ns:Print(msg)
    local c = ns.Style.colors.accent
    local function byte(v) return math.floor(v * 255 + 0.5) end
    DEFAULT_CHAT_FRAME:AddMessage(string.format("|cff%02x%02x%02xRoguenator|r: %s",
        byte(c[1]), byte(c[2]), byte(c[3]), tostring(msg)))
end

------------------------------------------------------------------------
-- Energy sampling
------------------------------------------------------------------------

local function SampleEnergy()
    local energy, maxEnergy = API.GetEnergy(), API.GetMaxEnergy()
    local isTick = ns.tracker:Observe(GetTime(), energy, maxEnergy)
    ns.energy, ns.maxEnergy = energy, maxEnergy
    ns:Fire("ENERGY", energy, maxEnergy, isTick)
end

local function ResyncEnergy()
    ns.tracker:Reset()
    SampleEnergy()
end

function ns:ApplyTickSettings()
    ns.tracker:Configure({ interval = ns.db.tick.interval, amount = ns.db.tick.amount })
end

------------------------------------------------------------------------
-- Root frame, scale/alpha, fade, movers
------------------------------------------------------------------------

local root

function ns:GetRoot() return root end

function ns:UpdateRootAlpha()
    local db = ns.db
    local a = db.alpha
    if db.fadeOOC and db.locked and not API.InCombat() and not UnitExists("target") then
        a = math.min(a, db.fadeAlpha)
    end
    root:SetAlpha(a)
end

local function Snap(v)
    local g = ns.Style.sizes.gridSnap
    return math.floor(v / g + 0.5) * g
end

function ns:PlaceElement(frame, key)
    local pos = ns.db.positions[key] or ns.defaultPositions[key] or { 0, 0 }
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", root, "CENTER", pos[1], pos[2])
end

-- Make an element draggable while unlocked. Positions are saved as
-- offsets from the root centre, snapped to the grid.
function ns:MakeMovable(frame, key, label)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")

    local overlay = ns.Style.FlatTexture(frame, "OVERLAY", { 0.2, 0.6, 1, 0.25 }, 7)
    overlay:SetAllPoints()
    overlay:Hide()
    local text = ns.Style.FontString(frame, ns.Style.sizes.fontSmall)
    text:SetPoint("BOTTOM", frame, "TOP", 0, 2)
    text:SetText(label or key)
    text:Hide()

    frame:SetScript("OnDragStart", function(self)
        if not ns.db.locked then self:StartMoving() end
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if self.SetUserPlaced then self:SetUserPlaced(false) end
        local fx, fy = self:GetCenter()
        local rx, ry = root:GetCenter()
        if fx and rx then
            ns.db.positions[key] = { Snap(fx - rx), Snap(fy - ry) }
        end
        ns:PlaceElement(self, key)
    end)

    frame.moverOverlay, frame.moverLabel = overlay, text
    frame.moverKey = key
    ns.movers = ns.movers or {}
    table.insert(ns.movers, frame)
end

function ns:UpdateMovers()
    local unlocked = not ns.db.locked
    for _, f in ipairs(ns.movers or {}) do
        f:EnableMouse(unlocked)
        f.moverOverlay:SetShown(unlocked)
        f.moverLabel:SetShown(unlocked)
    end
end

function ns:SetLocked(locked)
    ns.db.locked = locked and true or false
    ns:UpdateMovers()
    ns:UpdateRootAlpha()
    ns:Fire("LOCK")
    ns:Fire("SETTINGS")
end

function ns:ResetPositions()
    wipe(ns.db.positions)
    for _, f in ipairs(ns.movers or {}) do ns:PlaceElement(f, f.moverKey) end
end

function ns:ApplySettings()
    root:SetScale(ns.db.scale)
    ns:ApplyTickSettings()
    ns:UpdateRootAlpha()
    ns:UpdateMovers()
end

------------------------------------------------------------------------
-- Startup
------------------------------------------------------------------------

local function Enable()
    ns.enabled = true
    ns.tracker = ns.TickTracker.new()
    ns.Abilities.SetCostSource(API.GetEnergyCost)

    root = CreateFrame("Frame", "RoguenatorFrame", UIParent)
    root:SetSize(1, 1)
    root:SetPoint("CENTER", UIParent, "CENTER", 0, -160)

    for _, m in ipairs(ns.modules) do
        if m.Enable then m:Enable() end
    end

    ns:On("SETTINGS", function() ns:ApplySettings() end)
    ns:ApplySettings()

    -- Energy
    ns:RegisterEvent("UNIT_POWER_FREQUENT", function(_, unit, powerType)
        if unit == "player" and powerType == "ENERGY" then SampleEnergy() end
    end, "player")
    ns:RegisterEvent("UNIT_MAXPOWER", function(_, unit, powerType)
        if unit == "player" and (powerType == nil or powerType == "ENERGY") then SampleEnergy() end
    end, "player")
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
        ResyncEnergy()
        ns:Fire("COMBO")
        ns:Fire("STATE")
        ns:UpdateRootAlpha()
    end)

    -- Combo points
    local function combo() ns:Fire("COMBO") end
    ns:RegisterEvent("UNIT_POWER_UPDATE", function(_, unit, powerType)
        if unit == "player" and powerType == "COMBO_POINTS" then combo() end
    end, "player")
    ns:RegisterEvent("UNIT_POWER_FREQUENT", function(_, unit, powerType)
        if unit == "player" and powerType == "COMBO_POINTS" then combo() end
    end, "player")
    ns:RegisterEvent("PLAYER_COMBO_POINTS", combo) -- may not exist on this build

    -- State: target, combat, stealth
    local function state()
        ns:Fire("STATE")
        ns:UpdateRootAlpha()
    end
    ns:RegisterEvent("PLAYER_TARGET_CHANGED", function() combo(); state() end)
    ns:RegisterEvent("UNIT_FLAGS", function(_, unit) if unit == "target" then state() end end)
    ns:RegisterEvent("UNIT_HEALTH", function(_, unit) if unit == "target" then state() end end)
    ns:RegisterEvent("PLAYER_REGEN_DISABLED", state)
    ns:RegisterEvent("PLAYER_REGEN_ENABLED", state)
    ns:RegisterEvent("UPDATE_STEALTH", state)
    ns:RegisterEvent("UPDATE_SHAPESHIFT_FORM", state)

    -- Ability costs can change with talents / new ranks
    local function costs()
        ns.Abilities.Invalidate()
        ns:Fire("SETTINGS")
    end
    ns:RegisterEvent("SPELLS_CHANGED", costs)
    ns:RegisterEvent("CHARACTER_POINTS_CHANGED", costs)
    ns:RegisterEvent("PLAYER_TALENT_UPDATE", costs)

    if ns.Options and ns.Options.Init then ns.Options:Init() end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == addonName then
        InitDB()
    elseif event == "PLAYER_LOGIN" then
        self:UnregisterAllEvents()
        if not ns.db then InitDB() end
        local _, class = UnitClass("player")
        if class ~= "ROGUE" then
            -- Stay dormant on other classes.
            eventFrame:UnregisterAllEvents()
            return
        end
        Enable()
    end
end)
