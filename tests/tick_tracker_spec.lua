local helper = dofile("tests/helper.lua")
local TickTracker = helper.load("TickTracker").TickTracker

describe("TickTracker", function()
    local t
    before_each(function()
        t = TickTracker.new({ interval = 2.0, amount = 20 })
    end)

    it("is not synced until a tick is seen", function()
        t:Observe(10.0, 40, 100)
        assert.is_false(t:IsSynced())
        assert.is_nil(t:TimeToNextTick(10.5))
        assert.is_nil(t:Progress(10.5))
    end)

    it("syncs on the first tick-sized gain", function()
        t:Observe(10.0, 40, 100)
        assert.is_true(t:Observe(10.7, 60, 100))
        assert.is_true(t:IsSynced())
        assert.near(2.0, t:TimeToNextTick(10.7), 1e-9)
        assert.near(1.5, t:TimeToNextTick(11.2), 1e-9)
        assert.near(0.25, t:Progress(11.2), 1e-9)
    end)

    it("ignores spends", function()
        t:Observe(10.0, 60, 100)
        assert.is_false(t:Observe(10.3, 15, 100))
        assert.is_false(t:IsSynced())
    end)

    it("ignores gains that are not tick sized while unsynced", function()
        t:Observe(10.0, 40, 100)
        assert.is_false(t:Observe(10.2, 65, 100)) -- Relentless Strikes (25)
        assert.is_false(t:IsSynced())
    end)

    it("accepts a tick cut short by max energy", function()
        t:Observe(10.0, 90, 100)
        assert.is_true(t:Observe(10.4, 100, 100))
        assert.is_true(t:IsSynced())
    end)

    it("accepts double ticks (Adrenaline Rush) and remembers the amount", function()
        t:Observe(10.0, 20, 100)
        assert.is_true(t:Observe(10.5, 60, 100))
        assert.are.equal(40, t:TickAmount())
    end)

    it("does not learn the amount from a capped tick", function()
        t:Observe(10.0, 95, 100)
        t:Observe(10.5, 100, 100)
        assert.are.equal(20, t:TickAmount())
    end)

    it("keeps predicting while energy is full", function()
        t:Observe(10.0, 80, 100)
        t:Observe(10.0 + 0.3, 100, 100) -- tick at 10.3, now full
        -- no samples for a while: ticks continue every 2 s unseen
        assert.near(10.3 + 8.0, t:NextTick(17.0), 1e-9)
        assert.near(1.3, t:TimeToNextTick(17.0), 1e-9)
    end)

    it("returns the next tick strictly after now", function()
        t:Observe(10.0, 20, 100)
        t:Observe(11.0, 40, 100)
        assert.near(15.0, t:NextTick(13.0), 1e-9)
    end)

    it("re-anchors on in-tolerance ticks", function()
        t:Observe(10.0, 20, 100)
        t:Observe(11.0, 40, 100)
        assert.is_true(t:Observe(13.1, 60, 100)) -- 0.1 s late
        assert.near(15.1, t:NextTick(13.5), 1e-9)
    end)

    it("ignores a tick-sized gain far from the prediction", function()
        t:Observe(10.0, 20, 100)
        t:Observe(11.0, 40, 100)
        assert.is_false(t:Observe(12.0, 60, 100)) -- e.g. a 20-energy refund
        assert.near(13.0, t:NextTick(12.0), 1e-9)
    end)

    it("ignores Thistle Tea", function()
        t:Observe(10.0, 0, 100)
        assert.is_false(t:Observe(10.5, 100, 100)) -- +100, too big even capped
        assert.is_false(t:IsSynced())
    end)

    it("resyncs after two off-phase ticks one interval apart", function()
        t:Observe(10.0, 20, 100)
        t:Observe(11.0, 40, 100)            -- phase .0
        assert.is_false(t:Observe(12.0, 60, 100)) -- phase moved to .0+1
        assert.is_true(t:Observe(14.0, 80, 100))
        assert.near(16.0, t:NextTick(14.5), 1e-9)
    end)

    it("handles a tick and a spend in the same sample", function()
        t:Observe(10.0, 20, 100)
        t:Observe(11.0, 40, 100)
        -- spend 45 and tick 20 land together: net -25, no tick seen
        assert.is_false(t:Observe(13.0, 15, 100))
        -- prediction still holds
        assert.near(15.0, t:NextTick(13.0), 1e-9)
        assert.is_true(t:Observe(15.02, 35, 100))
    end)

    it("Resync drops the phase but keeps the last energy", function()
        t:Observe(10.0, 20, 100)
        t:Observe(11.0, 40, 100)
        t:Resync()
        assert.is_false(t:IsSynced())
        assert.is_true(t:Observe(30.5, 60, 100))
        assert.near(32.5, t:NextTick(31.0), 1e-9)
    end)

    it("Reset forgets the last energy sample", function()
        t:Observe(10.0, 20, 100)
        t:Reset()
        assert.is_false(t:Observe(11.0, 40, 100))
    end)

    it("Configure changes interval and amount", function()
        t:Configure({ interval = 1.0, amount = 10 })
        t:Observe(10.0, 20, 100)
        assert.is_true(t:Observe(10.4, 30, 100))
        assert.near(11.4, t:NextTick(10.5), 1e-9)
    end)
end)
