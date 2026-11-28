-- Abilities: the rogue ability list and energy cost lookup.
-- Cost order: user override -> spell power cost API -> static table.
-- The API lookup is injected (Abilities.SetCostSource) so this file has
-- no hard WoW dependency and can be tested offline.

local _, ns = ...
ns = ns or {}

local Abilities = {}

-- Classic default costs. spellID is rank 1; rogue energy costs are the
-- same across ranks. `label` is the short marker text.
Abilities.list = {
    { key = "SinisterStrike", spellID = 1752,  name = "Sinister Strike", label = "SS",   cost = 45 },
    { key = "Backstab",       spellID = 53,    name = "Backstab",        label = "BS",   cost = 60 },
    { key = "Eviscerate",     spellID = 2098,  name = "Eviscerate",      label = "Evis", cost = 35 },
    { key = "SliceAndDice",   spellID = 5171,  name = "Slice and Dice",  label = "SnD",  cost = 25 },
    { key = "Rupture",        spellID = 1943,  name = "Rupture",         label = "Rup",  cost = 25 },
    { key = "KidneyShot",     spellID = 408,   name = "Kidney Shot",     label = "KS",   cost = 25 },
    { key = "ExposeArmor",    spellID = 8647,  name = "Expose Armor",    label = "EA",   cost = 25 },
    { key = "Sap",            spellID = 6770,  name = "Sap",             label = "Sap",  cost = 65 },
    { key = "CheapShot",      spellID = 1833,  name = "Cheap Shot",      label = "CS",   cost = 60 },
    { key = "Ambush",         spellID = 8676,  name = "Ambush",          label = "Amb",  cost = 60 },
    { key = "Garrote",        spellID = 703,   name = "Garrote",         label = "Gar",  cost = 50 },
    { key = "Gouge",          spellID = 1776,  name = "Gouge",           label = "Gou",  cost = 45 },
    { key = "Kick",           spellID = 1766,  name = "Kick",            label = "Kick", cost = 25 },
    { key = "Feint",          spellID = 1966,  name = "Feint",           label = "Fnt",  cost = 20 },
    { key = "Distract",       spellID = 1725,  name = "Distract",        label = "Dis",  cost = 30 },
    { key = "Blind",          spellID = 2094,  name = "Blind",           label = "Bli",  cost = 30 },
    { key = "Riposte",        spellID = 14251, name = "Riposte",         label = "Rip",  cost = 10 },
    { key = "GhostlyStrike",  spellID = 14278, name = "Ghostly Strike",  label = "GS",   cost = 40 },
    { key = "Hemorrhage",     spellID = 16511, name = "Hemorrhage",      label = "Hemo", cost = 35 },
}

Abilities.byKey = {}
for i, a in ipairs(Abilities.list) do
    a.order = i
    Abilities.byKey[a.key] = a
end

-- fn(spellID) -> energy cost or nil. Set by Core from the live API.
local costSource
local apiCache = {}

function Abilities.SetCostSource(fn)
    costSource = fn
    apiCache = {}
end

-- Clear cached API costs (SPELLS_CHANGED, talent changes).
function Abilities.Invalidate()
    apiCache = {}
end

function Abilities.Get(key)
    return Abilities.byKey[key]
end

-- Cost from the API only (cached). Returns nil if unavailable.
function Abilities.ApiCost(key)
    local a = Abilities.byKey[key]
    if not a or not costSource then return nil end
    local cached = apiCache[key]
    if cached == nil then
        local ok, cost = pcall(costSource, a.spellID)
        cached = (ok and type(cost) == "number") and cost or false
        apiCache[key] = cached
    end
    return cached or nil
end

-- Returns cost, source ("override" | "api" | "default"), or nil.
function Abilities.GetCost(key, overrides)
    local a = Abilities.byKey[key]
    if not a then return nil end
    local o = overrides and overrides[key]
    if type(o) == "number" then return o, "override" end
    local api = Abilities.ApiCost(key)
    if api then return api, "api" end
    return a.cost, "default"
end

-- Extract the energy entry from a GetSpellPowerCost() result table.
-- Entries look like { type = 3, name = "ENERGY", cost = 45, ... }.
function Abilities.EnergyFromPowerCosts(costs, energyType)
    if type(costs) ~= "table" then return nil end
    for _, entry in ipairs(costs) do
        if type(entry) == "table"
            and (entry.type == energyType or entry.name == "ENERGY") then
            return entry.cost or entry.minCost
        end
    end
    return nil
end

ns.Abilities = Abilities
return Abilities
