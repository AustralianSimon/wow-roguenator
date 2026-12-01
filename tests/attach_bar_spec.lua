-- AttachBar: ability markers on another addon's bar (EllesmereUI, task #17).

local Mock = dofile("tests/wow_mock.lua")

-- Install the mock, let `setup` create other addons' frames, then log in.
local function login(setup)
    local state = Mock.Install()
    if setup then setup() end
    local ns = Mock.LoadAddon()
    Mock.Fire("ADDON_LOADED", "Roguenator")
    Mock.Fire("PLAYER_LOGIN")
    Mock.Fire("PLAYER_ENTERING_WORLD")
    return ns, state
end

local function ellesmereBar()
    local bar = _G.CreateFrame("StatusBar", "EllesmereUIResourceBarsPowerBar", _G.UIParent)
    bar:SetSize(200, 10)
    return bar
end

describe("AttachBar", function()
    it("recognises EllesmereUI power bar names", function()
        local ns = login()
        local looks = ns.AttachBar.LooksLikeEllesmereBar
        assert.is_true(looks("EllesmereUIResourceBarsPowerBar"))
        assert.is_true(looks("ellesmere_energy"))
        assert.is_false(looks("EllesmereUIHealthBar"))
        assert.is_false(looks("RoguenatorEnergyBar"))
        assert.is_false(looks(nil))
    end)

    it("turns frames into paths and back", function()
        local ns = login()
        local container = _G.CreateFrame("Frame", "SomeAddonContainer", _G.UIParent)
        _G.CreateFrame("Frame", nil, container)
        local bar = _G.CreateFrame("StatusBar", nil, container)
        local path = ns.AttachBar.PathOf(bar)
        assert.are.equal("SomeAddonContainer.2", path)
        assert.are.equal(bar, ns.AttachBar.Resolve(path))
        assert.are.equal(container, ns.AttachBar.Resolve("SomeAddonContainer"))
        assert.is_nil(ns.AttachBar.Resolve("SomeAddonContainer.7"))
        assert.is_nil(ns.AttachBar.Resolve("NoSuchFrame"))
        assert.is_nil(ns.AttachBar.Resolve(nil))
    end)

    it("auto-detects the EllesmereUI bar and draws markers on it", function()
        local bar
        local ns = login(function() bar = ellesmereBar() end)
        assert.are.equal(bar, ns.AttachBar.target)
        assert.is_true(_G.RoguenatorAttachOverlay:IsVisible())
        local ss = ns.AttachBar.markers[1] -- Sinister Strike, energy is full
        assert.is_true(ss.line:IsShown())
        assert.are.equal(ns.Style.colors.markerReady[1], ss.line._color[1])
        -- Spending energy recolours the markers on the attached bar too.
        Mock.state.energy = 10
        Mock.Fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
        assert.are.equal(ns.Style.colors.markerIdle[1], ss.line._color[1])
        Mock.Tick(0.1)
    end)

    it("finds a bar that is created after login", function()
        local ns = login()
        assert.is_nil(ns.AttachBar.target)
        local bar = ellesmereBar()
        Mock.Tick(2.1)
        assert.are.equal(bar, ns.AttachBar.target)
    end)

    it("attaches to the bar under the mouse with /rgn attach", function()
        local ns = login()
        local container = _G.CreateFrame("Frame", "SomeAddonContainer", _G.UIParent)
        container:SetSize(300, 40)
        local bar = _G.CreateFrame("StatusBar", nil, container)
        bar:SetSize(200, 10)
        container._mouseOver, bar._mouseOver = true, true
        _G.SlashCmdList.ROGUENATOR("attach")
        assert.are.equal("SomeAddonContainer.1", ns.db.attach.frame)
        assert.are.equal(bar, ns.AttachBar.target)
        assert.is_true(ns.AttachBar:Status():find("attached to SomeAddonContainer.1", 1, true) ~= nil)

        _G.SlashCmdList.ROGUENATOR("detach")
        assert.is_false(ns.db.attach.enabled)
        assert.is_nil(ns.AttachBar.target)
        assert.is_false(_G.RoguenatorAttachOverlay:IsShown())
    end)

    it("takes a frame name or auto from the command line", function()
        local ns = login()
        local named = _G.CreateFrame("StatusBar", "MyCustomBar", _G.UIParent)
        named:SetSize(100, 8)
        _G.SlashCmdList.ROGUENATOR("attach MyCustomBar")
        assert.are.equal("MyCustomBar", ns.db.attach.frame)
        assert.are.equal(named, ns.AttachBar.target)
        local bar = ellesmereBar()
        _G.SlashCmdList.ROGUENATOR("attach auto")
        assert.are.equal("", ns.db.attach.frame)
        assert.are.equal(bar, ns.AttachBar.target)
        _G.SlashCmdList.ROGUENATOR("attach status")
    end)

    it("says so when nothing is under the mouse", function()
        local ns = login()
        _G.SlashCmdList.ROGUENATOR("attach")
        assert.is_nil(ns.AttachBar.target)
        assert.is_true(Mock.messages[#Mock.messages]:find("no bar under the mouse", 1, true) ~= nil)
    end)

    it("places markers along vertical and reversed bars", function()
        local ns = login()
        local bar = _G.CreateFrame("StatusBar", nil, _G.UIParent)
        bar:SetSize(10, 200)
        assert.are.equal(90, ns.Markers.Offset(bar, 0.45, true, false))
        assert.are.equal(110, ns.Markers.Offset(bar, 0.45, true, true))
        assert.are.equal(5, ns.Markers.Offset(bar, 0.45, false, false))
    end)

    it("shows the tick spark on the attached bar when asked", function()
        local ns, state = login(function() ellesmereBar() end)
        ns.db.attach.showSpark = true
        state.time, state.energy = 1001.0, 30
        Mock.Fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
        state.time, state.energy = 1001.5, 50
        Mock.Fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
        state.time = 1002.5
        Mock.Tick(0.1)
        assert.is_true(ns.AttachBar.spark:IsShown())
    end)

    it("has a settings tab", function()
        local ns = login(function() ellesmereBar() end)
        ns.Options:Open(ns.Options.TAB_ATTACH)
        local page = ns.Options.tabs[ns.Options.TAB_ATTACH].page
        assert.is_true(page:IsShown())
        page:Refresh()
        Mock.Tick(1.1)
    end)
end)
