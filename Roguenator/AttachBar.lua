-- AttachBar: draws the ability markers (and optionally the tick spark)
-- on top of another addon's resource bar, e.g. the EllesmereUI energy
-- bar (task #17).
--
-- We don't depend on EllesmereUI's internals. The bar is found by:
--   1. a saved frame path (ns.db.attach.frame), set with /rgn attach
--      while the mouse is over the bar, or typed in by hand; or
--   2. auto-detect: a visible frame whose global name contains
--      "Ellesmere" and a power word (power / resource / energy).
-- A frame path is a global frame name, optionally followed by child
-- indexes for unnamed children: "SomeBarFrame.2.1".

local _, ns = ...
local Style = ns.Style
local Markers = ns.Markers

local UPDATE_INTERVAL = 0.016
local PULSE_SPEED = 1.5
local SEARCH_INTERVAL = 2   -- seconds between searches for the bar
local SEARCH_TRIES = 15     -- give up after this many (30 s), until settings change

local AttachBar = {}

------------------------------------------------------------------------
-- Finding frames
------------------------------------------------------------------------

local function IsFrame(f)
    return type(f) == "table" and type(f.GetObjectType) == "function"
end

-- Call a frame method, tolerating forbidden frames and missing methods.
local function Try(f, method, ...)
    local fn = f[method]
    if type(fn) ~= "function" then return nil end
    local ok, a, b = pcall(fn, f, ...)
    if ok then return a, b end
    return nil
end

local function IsOurs(f)
    while f do
        if f.roguenatorOwned then return true end
        f = Try(f, "GetParent")
    end
    return false
end

-- Global frame name + child indexes -> frame, or nil.
function AttachBar.Resolve(path)
    if type(path) ~= "string" then return nil end
    local first, rest = path:match("^([^%.]+)(.*)$")
    if not first then return nil end
    local f = _G[first]
    for idx in rest:gmatch("%.(%d+)") do
        local n = tonumber(idx)
        if n < 1 or not IsFrame(f) or not f.GetChildren then return nil end
        f = (select(n, f:GetChildren()))
    end
    if IsFrame(f) then return f end
    return nil
end

-- Frame -> path that Resolve turns back into the same frame, or nil.
function AttachBar.PathOf(f)
    local parts = {}
    while IsFrame(f) do
        local name = Try(f, "GetName")
        if name and _G[name] == f and not name:find(".", 1, true) then
            table.insert(parts, 1, name)
            return table.concat(parts, ".")
        end
        local parent = Try(f, "GetParent")
        if not IsFrame(parent) or not parent.GetChildren then return nil end
        local index
        local kids = { parent:GetChildren() }
        for i, kid in ipairs(kids) do
            if kid == f then index = i break end
        end
        if not index then return nil end
        table.insert(parts, 1, tostring(index))
        f = parent
    end
    return nil
end

-- Walk every frame the client knows about.
local function EachFrame(fn)
    if not EnumerateFrames then return end
    local f = EnumerateFrames()
    while f do
        if not Try(f, "IsForbidden") then fn(f) end
        f = EnumerateFrames(f)
    end
end

local POWER_WORDS = { "power", "resource", "energy" }

-- Is this global name an EllesmereUI power bar?
function AttachBar.LooksLikeEllesmereBar(name)
    if type(name) ~= "string" then return false end
    local lower = name:lower()
    if not lower:find("ellesmere", 1, true) then return false end
    for _, w in ipairs(POWER_WORDS) do
        if lower:find(w, 1, true) then return true end
    end
    return false
end

local function Area(f)
    local w, h = Try(f, "GetWidth") or 0, Try(f, "GetHeight") or 0
    return w * h
end

-- Better candidate first: StatusBars, then (for auto-detect) the
-- largest, (for mouse picking) the smallest.
local function Better(a, b, preferSmall)
    if not b then return true end
    local sa, sb = Try(a, "IsObjectType", "StatusBar"), Try(b, "IsObjectType", "StatusBar")
    if sa ~= sb then return sa and true or false end
    if preferSmall then return Area(a) < Area(b) end
    return Area(a) > Area(b)
end

function AttachBar.AutoDetect()
    local best
    EachFrame(function(f)
        if IsOurs(f) or not Try(f, "IsVisible") then return end
        if not AttachBar.LooksLikeEllesmereBar(Try(f, "GetName")) then return end
        if Area(f) <= 0 then return end
        if Better(f, best, false) then best = f end
    end)
    return best
end

-- The visible bar under the mouse cursor, or nil.
function AttachBar.FrameUnderMouse()
    local best
    EachFrame(function(f)
        if f == UIParent or f == WorldFrame or IsOurs(f) then return end
        if not Try(f, "IsVisible") or not Try(f, "IsMouseOver") then return end
        if Area(f) <= 0 then return end
        if Better(f, best, true) then best = f end
    end)
    return best
end

------------------------------------------------------------------------
-- Module
------------------------------------------------------------------------

function AttachBar:Enable()
    self.markers = {}
    self.active = {}

    -- Drives searching, pulsing and the spark even while no bar is found.
    local driver = CreateFrame("Frame")
    driver:SetScript("OnUpdate", function(_, elapsed) self:OnUpdate(elapsed) end)
    self.driver = driver

    ns:On("ENERGY", function() self:Update() end)
    ns:On("SETTINGS", function() self:Layout() end)
    ns:RegisterEvent("PLAYER_ENTERING_WORLD", function() self:Search() end)
    self:Layout()
end

function AttachBar:GetOverlay()
    if not self.overlay then
        local o = CreateFrame("Frame", "RoguenatorAttachOverlay", UIParent)
        o.roguenatorOwned = true
        o:Hide()
        self.overlay = o
        self.spark = Style.FlatTexture(o, "OVERLAY", Style.colors.spark, 2)
    end
    return self.overlay
end

-- Put our overlay on top of `bar` (or take it off with nil).
function AttachBar:SetTarget(bar)
    if bar == self.target then return end
    self.target = bar
    local o = self:GetOverlay()
    if not bar then
        o:Hide()
        o:SetParent(UIParent)
        return
    end
    -- Parented to the bar, so it shows, hides and fades with it.
    o:SetParent(bar)
    o:ClearAllPoints()
    o:SetAllPoints(bar)
    local strata = Try(bar, "GetFrameStrata")
    if strata then o:SetFrameStrata(strata) end
    o:SetFrameLevel((Try(bar, "GetFrameLevel") or 1) + 10)
    o:Show()
    self.laidOutWidth, self.laidOutHeight = nil, nil
end

-- Look for the bar now. Returns it, or nil.
function AttachBar:Find()
    local db = ns.db.attach
    if db.frame and db.frame ~= "" then
        return AttachBar.Resolve(db.frame)
    end
    return AttachBar.AutoDetect()
end

-- (Re)start the search for the bar.
function AttachBar:Search()
    self.tries = 0
    self.sinceSearch = SEARCH_INTERVAL -- search on the next frame
    if ns.db.attach.enabled then
        self:SetTarget(self:Find())
        self:Update()
    end
end

function AttachBar:Layout()
    self.active = Markers.BuildActive()
    Markers.HideFrom(self, #self.active + 1)
    if not ns.db.attach.enabled then
        self:SetTarget(nil)
        return
    end
    -- The saved frame may have changed: check the current one is still it.
    local found = self:Find()
    if found ~= self.target then self:SetTarget(found) end
    self.tries = 0
    self:Update()
end

function AttachBar:Update()
    local bar = self.target
    if not bar or not ns.db.attach.enabled then return end
    local energy = ns.energy or ns.API.GetEnergy()
    local maxEnergy = ns.maxEnergy or ns.API.GetMaxEnergy()
    self.laidOutWidth, self.laidOutHeight = bar:GetWidth(), bar:GetHeight()
    Markers.Place(self, bar, energy, maxEnergy)
end

function AttachBar:UpdateSpark(now)
    local spark, bar = self.spark, self.target
    local progress = ns.db.attach.showSpark and ns.tracker:Progress(now)
    if not progress then
        spark:Hide()
        return
    end
    local vertical, reverse = Markers.Direction(bar)
    local d = Markers.Offset(bar, progress, vertical, reverse)
    spark:ClearAllPoints()
    if vertical then
        spark:SetSize(bar:GetWidth(), Style.sizes.sparkWidth)
        spark:SetPoint("CENTER", bar, "BOTTOM", 0, d)
    else
        spark:SetSize(Style.sizes.sparkWidth, bar:GetHeight())
        spark:SetPoint("CENTER", bar, "LEFT", d, 0)
    end
    spark:Show()
end

function AttachBar:OnUpdate(elapsed)
    local db = ns.db.attach
    if not db.enabled then return end

    if not self.target then
        if (self.tries or 0) >= SEARCH_TRIES then return end
        self.sinceSearch = (self.sinceSearch or 0) + elapsed
        if self.sinceSearch < SEARCH_INTERVAL then return end
        self.sinceSearch = 0
        self.tries = (self.tries or 0) + 1
        local bar = self:Find()
        if bar then
            self:SetTarget(bar)
            self:Update()
        end
        return
    end

    self.elapsed = (self.elapsed or 0) + elapsed
    if self.elapsed < UPDATE_INTERVAL then return end
    self.elapsed = 0
    if not self.overlay:IsVisible() then return end

    local bar = self.target
    if bar:GetWidth() ~= self.laidOutWidth or bar:GetHeight() ~= self.laidOutHeight then
        self:Update()
    end
    local now = GetTime()
    self:UpdateSpark(now)
    Markers.Pulse(self, 0.55 + 0.45 * math.sin(now * PULSE_SPEED * 2 * math.pi))
end

------------------------------------------------------------------------
-- Commands (/rgn attach ...)
------------------------------------------------------------------------

-- Human-readable state for chat and the settings page.
function AttachBar:Status()
    local db = ns.db.attach
    if not db.enabled then return "off" end
    local how = (db.frame and db.frame ~= "") and db.frame or "auto-detect"
    if self.target then
        local path = AttachBar.PathOf(self.target) or "?"
        return string.format("attached to %s (%s)", path, how)
    end
    return string.format("no bar found yet (%s)", how)
end

-- Attach to the bar under the mouse. Returns true on success.
function AttachBar:PickUnderMouse()
    local f = AttachBar.FrameUnderMouse()
    if not f then
        ns:Print("no bar under the mouse. Hover over the EllesmereUI energy bar, then type /rgn attach.")
        return false
    end
    local path = AttachBar.PathOf(f)
    if not path then
        ns:Print("found a frame under the mouse, but can't find a name for it. Try /rgn attach <FrameName> (see /fstack).")
        return false
    end
    self:Use(path)
    if path:match("^UIParent%.") then
        ns:Print("note: this bar has no name of its own, so it may not be found again after a /reload.")
    end
    return true
end

-- Attach to a frame path (or "" for auto-detect) and turn the feature on.
function AttachBar:Use(path)
    ns.db.attach.frame = path or ""
    ns.db.attach.enabled = true
    ns:Fire("SETTINGS")
    self:Search()
    ns:Print(self:Status())
end

function AttachBar:Disable()
    ns.db.attach.enabled = false
    ns:Fire("SETTINGS")
    ns:Print("markers removed from the attached bar.")
end

ns:RegisterModule("AttachBar", AttachBar)
