-- TickTracker: pure logic that turns energy samples into energy tick
-- predictions. It never touches the WoW API, so it can be unit-tested
-- offline (tests/tick_tracker_spec.lua). Written for Lua 5.1.
--
-- Usage:
--   local t = TickTracker.new({ interval = 2.0, amount = 20 })
--   t:Observe(GetTime(), UnitPower("player", 3), UnitPowerMax("player", 3))
--   local secs = t:TimeToNextTick(GetTime())   -- nil until synced

local _, ns = ...
ns = ns or {}

local floor, abs = math.floor, math.abs

local TickTracker = {}
TickTracker.__index = TickTracker

local DEFAULTS = {
    interval  = 2.0,   -- seconds between server energy ticks
    amount    = 20,    -- energy per normal tick
    slack     = 1,     -- accepted +/- deviation from the tick amount
    tolerance = 0.15,  -- seconds an observed tick may be off the prediction
}

function TickTracker.new(opts)
    local self = setmetatable({}, TickTracker)
    opts = opts or {}
    for k, v in pairs(DEFAULTS) do
        if opts[k] ~= nil then self[k] = opts[k] else self[k] = v end
    end
    self:Reset()
    return self
end

-- Change interval / amount at runtime (from settings).
function TickTracker:Configure(opts)
    for k in pairs(DEFAULTS) do
        if opts[k] ~= nil then self[k] = opts[k] end
    end
end

-- Forget everything, including the last energy sample.
function TickTracker:Reset()
    self.lastEnergy = nil
    self:Resync()
end

-- Drop the tick phase but keep the last energy sample. Used after loading
-- screens: the next tick-sized gain re-anchors the timer.
function TickTracker:Resync()
    self.lastTick = nil
    self.candidate = nil
    self.lastAmount = nil
end

function TickTracker:IsSynced()
    return self.lastTick ~= nil
end

local function near(value, target, slack)
    return abs(value - target) <= slack
end

-- Does a gain of `delta` look like a tick? A tick that hits max energy
-- can be cut short, so any gain up to a (double) tick counts there.
function TickTracker:IsTickSized(delta, energy, maxEnergy)
    if near(delta, self.amount, self.slack)
        or near(delta, self.amount * 2, self.slack) then -- Adrenaline Rush
        return true, false
    end
    if maxEnergy and energy >= maxEnergy and delta > 0
        and delta <= self.amount * 2 + self.slack then
        return true, true
    end
    return false, false
end

-- Predicted tick time closest to `now` (may be in the past).
function TickTracker:NearestPrediction(now)
    local n = floor((now - self.lastTick) / self.interval + 0.5)
    return self.lastTick + n * self.interval
end

function TickTracker:Accept(now, delta, capped)
    self.lastTick = now
    self.candidate = nil
    if not capped then self.lastAmount = delta end
end

-- Feed one energy sample. Returns true if this sample was taken as a tick.
function TickTracker:Observe(now, energy, maxEnergy)
    local prev = self.lastEnergy
    self.lastEnergy = energy
    if prev == nil then return false end

    local delta = energy - prev
    if delta <= 0 then return false end -- spend, or no change

    local tickSized, capped = self:IsTickSized(delta, energy, maxEnergy)
    if not tickSized then return false end -- Thistle Tea, Relentless Strikes...

    if not self.lastTick then
        self:Accept(now, delta, capped)
        return true
    end

    local offset = now - self:NearestPrediction(now)
    if abs(offset) <= self.tolerance then
        self:Accept(now, delta, capped)
        return true
    end

    -- Tick-sized but off the prediction: either a non-tick gain of the same
    -- size, or our phase has drifted. Re-anchor only if a second tick-sized
    -- gain arrives one interval after the first.
    local c = self.candidate
    if c and near(now - c, self.interval, self.tolerance) then
        self:Accept(now, delta, capped)
        return true
    end
    self.candidate = now
    return false
end

-- Time of the next tick strictly after `now`, or nil if not synced.
-- Keeps stepping by `interval` while no ticks are seen (e.g. full energy).
function TickTracker:NextTick(now)
    if not self.lastTick then return nil end
    local elapsed = now - self.lastTick
    if elapsed < 0 then return self.lastTick end
    local n = floor(elapsed / self.interval) + 1
    return self.lastTick + n * self.interval
end

function TickTracker:TimeToNextTick(now)
    local nextTick = self:NextTick(now)
    if not nextTick then return nil end
    return nextTick - now
end

-- 0 right after a tick, approaching 1 just before the next one.
function TickTracker:Progress(now)
    local remaining = self:TimeToNextTick(now)
    if not remaining then return nil end
    local p = 1 - remaining / self.interval
    if p < 0 then p = 0 elseif p > 1 then p = 1 end
    return p
end

-- Energy the next tick is expected to give: the last full tick we saw
-- (40 under Adrenaline Rush) or the configured amount.
function TickTracker:TickAmount()
    return self.lastAmount or self.amount
end

ns.TickTracker = TickTracker
return TickTracker
