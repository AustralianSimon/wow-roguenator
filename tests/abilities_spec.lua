local helper = dofile("tests/helper.lua")
local Abilities = helper.load("Abilities").Abilities

describe("Abilities", function()
    before_each(function()
        Abilities.SetCostSource(nil)
    end)

    it("defaults Sap to 65 from the static table", function()
        local cost, source = Abilities.GetCost("Sap")
        assert.are.equal(65, cost)
        assert.are.equal("default", source)
    end)

    it("prefers the API over the static table", function()
        Abilities.SetCostSource(function(id) if id == 6770 then return 50 end end)
        local cost, source = Abilities.GetCost("Sap")
        assert.are.equal(50, cost)
        assert.are.equal("api", source)
    end)

    it("prefers a user override over the API", function()
        Abilities.SetCostSource(function() return 50 end)
        local cost, source = Abilities.GetCost("Sap", { Sap = 40 })
        assert.are.equal(40, cost)
        assert.are.equal("override", source)
    end)

    it("falls back when the API errors", function()
        Abilities.SetCostSource(function() error("boom") end)
        assert.are.equal(45, Abilities.GetCost("SinisterStrike"))
    end)

    it("caches API results until invalidated", function()
        local calls = 0
        Abilities.SetCostSource(function() calls = calls + 1; return 40 end)
        Abilities.GetCost("Sap"); Abilities.GetCost("Sap")
        assert.are.equal(1, calls)
        Abilities.Invalidate()
        Abilities.GetCost("Sap")
        assert.are.equal(2, calls)
    end)

    it("returns nil for unknown keys", function()
        assert.is_nil(Abilities.GetCost("Fireball"))
    end)

    it("extracts the energy entry from a power cost table", function()
        local costs = { { type = 0, name = "MANA", cost = 10 }, { type = 3, name = "ENERGY", cost = 45 } }
        assert.are.equal(45, Abilities.EnergyFromPowerCosts(costs, 3))
        assert.is_nil(Abilities.EnergyFromPowerCosts({}, 3))
        assert.is_nil(Abilities.EnergyFromPowerCosts(nil, 3))
    end)
end)
