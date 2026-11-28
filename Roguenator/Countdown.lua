-- Countdown: pure logic for "how long until I can afford this ability".
-- Energy only arrives in ticks, so once the tick phase is known the answer
-- is exact. No WoW API here (tests/countdown_spec.lua).

local _, ns = ...
ns = ns or {}

local ceil = math.ceil

local Countdown = {}

Countdown.READY       = "READY"       -- enough energy now
Countdown.EXACT       = "EXACT"       -- tick phase known
Countdown.ESTIMATE    = "ESTIMATE"    -- phase unknown, worst case assumed
Countdown.UNREACHABLE = "UNREACHABLE" -- cost above max energy / no regen

-- Number of ticks needed to go from `energy` to `cost`.
function Countdown.TicksNeeded(cost, energy, perTick)
    local needed = cost - energy
    if needed <= 0 then return 0 end
    return ceil(needed / perTick)
end

-- Returns seconds, state.
--   cost           energy cost of the ability
--   energy         current energy
--   maxEnergy      max energy (nil = unknown, no reachability check)
--   timeToNextTick seconds until the next tick, or nil if not synced
--   perTick        energy per tick (default 20)
--   interval       seconds per tick (default 2.0)
function Countdown.SecondsUntil(cost, energy, maxEnergy, timeToNextTick, perTick, interval)
    perTick = perTick or 20
    interval = interval or 2.0
    if energy >= cost then return 0, Countdown.READY end
    if (maxEnergy and cost > maxEnergy) or perTick <= 0 then
        return nil, Countdown.UNREACHABLE
    end
    local ticks = Countdown.TicksNeeded(cost, energy, perTick)
    if timeToNextTick then
        return timeToNextTick + (ticks - 1) * interval, Countdown.EXACT
    end
    return ticks * interval, Countdown.ESTIMATE
end

-- True when we can't afford `cost` yet but the next tick gets us there.
function Countdown.NextTickAffords(cost, energy, perTick)
    perTick = perTick or 20
    return energy < cost and energy + perTick >= cost
end

ns.Countdown = Countdown
return Countdown
