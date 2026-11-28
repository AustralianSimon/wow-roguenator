local helper = dofile("tests/helper.lua")
local Countdown = helper.load("Countdown").Countdown

describe("Countdown", function()
    it("is READY when energy covers the cost", function()
        local s, state = Countdown.SecondsUntil(65, 65, 100, 1.0)
        assert.are.equal(0, s)
        assert.are.equal(Countdown.READY, state)
    end)

    it("needs only the next tick", function()
        local s, state = Countdown.SecondsUntil(65, 50, 100, 1.3)
        assert.near(1.3, s, 1e-9)
        assert.are.equal(Countdown.EXACT, state)
    end)

    it("adds whole intervals for further ticks", function()
        -- 65 - 10 = 55 -> 3 ticks -> 0.4 + 2 * 2.0
        local s = Countdown.SecondsUntil(65, 10, 100, 0.4)
        assert.near(4.4, s, 1e-9)
    end)

    it("handles an exact multiple of the tick amount", function()
        -- 65 - 25 = 40 -> 2 ticks
        local s = Countdown.SecondsUntil(65, 25, 100, 0.5)
        assert.near(2.5, s, 1e-9)
    end)

    it("estimates the worst case when the tick phase is unknown", function()
        local s, state = Countdown.SecondsUntil(65, 10, 100, nil)
        assert.near(6.0, s, 1e-9)
        assert.are.equal(Countdown.ESTIMATE, state)
    end)

    it("uses the given tick amount and interval", function()
        -- 65 - 10 = 55 -> 2 ticks of 40
        local s = Countdown.SecondsUntil(65, 10, 100, 0.5, 40, 2.0)
        assert.near(2.5, s, 1e-9)
    end)

    it("is UNREACHABLE when the cost is above max energy", function()
        local s, state = Countdown.SecondsUntil(120, 10, 100, 0.5)
        assert.is_nil(s)
        assert.are.equal(Countdown.UNREACHABLE, state)
    end)

    it("counts ticks needed", function()
        assert.are.equal(0, Countdown.TicksNeeded(65, 70, 20))
        assert.are.equal(1, Countdown.TicksNeeded(65, 45, 20))
        assert.are.equal(2, Countdown.TicksNeeded(65, 44, 20))
    end)

    it("knows when the next tick is enough", function()
        assert.is_true(Countdown.NextTickAffords(45, 30, 20))
        assert.is_false(Countdown.NextTickAffords(45, 20, 20))
        assert.is_false(Countdown.NextTickAffords(45, 50, 20))
    end)
end)
