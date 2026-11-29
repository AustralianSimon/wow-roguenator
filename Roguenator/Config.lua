-- Config: slash commands (/roguenator, /rgn).

local _, ns = ...

local function Help()
    ns:Print("commands:")
    ns:Print("  /rgn config  - open settings")
    ns:Print("  /rgn markers  - choose the abilities marked on the energy bar")
    ns:Print("  /rgn lock | unlock  - lock or move the frames")
    ns:Print("  /rgn reset  - reset frame positions")
    ns:Print("  /rgn debug  - show what the combo bar sees (for bug reports)")
end

-- Readable value; never touches a secret value beyond asking about it.
local function Show(v)
    if ns.API.IsSecret(v) then return "secret" end
    return tostring(v)
end

local function Call(obj, method, ...)
    local fn = obj and obj[method]
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c, d = pcall(fn, obj, ...)
    if ok then return a, b, c, d end
end

-- Diagnostics for combo point problems (task #15).
local function Debug()
    local API = ns.API
    local version, build, interface
    if type(GetBuildInfo) == "function" then
        local ok, v, b, _, i = pcall(GetBuildInfo)
        if ok then version, build, interface = v, b, i end
    end
    ns:Print(string.format("v%s, client %s / %s / %s, secret values: %s",
        ns.version, Show(version), Show(build), Show(interface),
        issecretvalue and "yes" or "no"))

    local fromGet, fromPower = API.ReadComboSources()
    ns:Print(string.format("target: %s, hostile: %s",
        Show(API.Truthy(UnitExists("target"))), Show(API.HasHostileTarget())))
    ns:Print(string.format("combo points: GetComboPoints=%s UnitPower(%s)=%s -> shown %s",
        Show(fromGet), Show(API.COMBO_POINTS), Show(fromPower),
        Show(API.GetTargetComboPoints())))

    local f = ns.ComboBar and ns.ComboBar.frame
    if f then
        local x, y = Call(f, "GetCenter")
        ns:Print(string.format(
            "combo bar: enabled %s, shown %s, visible %s, alpha %s, strata %s, level %s, size %sx%s, at %s,%s",
            Show(ns.db.combo.enabled), Show(Call(f, "IsShown")), Show(Call(f, "IsVisible")),
            Show(Call(f, "GetEffectiveAlpha") or Call(f, "GetAlpha")),
            Show(Call(f, "GetFrameStrata")), Show(Call(f, "GetFrameLevel")),
            Show(Call(f, "GetWidth")), Show(Call(f, "GetHeight")), Show(x), Show(y)))
    end

    local events = {}
    for event, n in pairs(ns.eventCounts or {}) do
        table.insert(events, event .. "=" .. n)
    end
    table.sort(events)
    ns:Print("power events seen: " .. (#events > 0 and table.concat(events, ", ") or "none"))
    ns:Print(string.format("errors: %d", #ns.errors))
    for i = 1, math.min(#ns.errors, 3) do ns:Print("  " .. ns.errors[i]) end
end
ns.Debug = Debug

SLASH_ROGUENATOR1 = "/roguenator"
SLASH_ROGUENATOR2 = "/rgn"
SlashCmdList.ROGUENATOR = function(msg)
    if not ns.enabled then
        ns:Print("only active on Rogues.")
        return
    end
    local cmd = string.lower(string.match(msg or "", "^%s*(%S*)") or "")
    if cmd == "" or cmd == "config" or cmd == "options" then
        ns.Options:Open()
    elseif cmd == "markers" then
        ns.Options:Open(ns.Options.TAB_MARKERS)
    elseif cmd == "lock" then
        ns:SetLocked(true)
        ns:Print("frames locked.")
    elseif cmd == "unlock" then
        ns:SetLocked(false)
        ns:Print("frames unlocked: drag to move, /rgn lock when done.")
    elseif cmd == "debug" then
        Debug()
    elseif cmd == "reset" then
        ns:ResetPositions()
        ns:Print("positions reset.")
    else
        Help()
    end
end
