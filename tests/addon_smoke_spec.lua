-- Loads the whole addon against tests/wow_mock.lua and drives it through
-- login, energy and combo events, slash commands and the settings canvas.

local Mock = dofile("tests/wow_mock.lua")

local function login(opts)
    local state = Mock.Install(opts)
    local ns = Mock.LoadAddon()
    Mock.Fire("ADDON_LOADED", "Roguenator")
    Mock.Fire("PLAYER_LOGIN")
    Mock.Fire("PLAYER_ENTERING_WORLD")
    return ns, state
end

local function energy(state, now, value)
    state.time, state.energy = now, value
    Mock.Fire("UNIT_POWER_FREQUENT", "player", "ENERGY")
end

describe("addon smoke test", function()
    it("logs in as a rogue and builds every element", function()
        local ns = login()
        assert.is_true(ns.enabled)
        assert.is_not_nil(_G.RoguenatorFrame)
        assert.is_not_nil(_G.RoguenatorComboBar)
        assert.is_not_nil(_G.RoguenatorEnergyBar)
        assert.is_not_nil(_G.RoguenatorCountdown)
        assert.are.equal(ns.db, _G.RoguenatorDB)
        assert.are.equal(42, Mock.settingsCategory.ID)
    end)

    it("stays dormant on other classes", function()
        local ns = login({ class = "MAGE" })
        assert.is_nil(ns.enabled)
        assert.is_nil(_G.RoguenatorFrame)
        _G.SlashCmdList.ROGUENATOR("config")
        assert.is_true(Mock.messages[#Mock.messages]:find("only active") ~= nil)
    end)

    it("tracks ticks and counts down to Sap", function()
        local ns, state = login()
        energy(state, 1001.0, 30)   -- spend
        energy(state, 1001.5, 50)   -- tick -> synced
        assert.is_true(ns.tracker:IsSynced())
        state.time = 1002.0
        ns.CountdownFrame:Update()
        -- 65 - 50 = 15 -> one tick at 1003.5 -> 1.5 s
        assert.are.equal("1.5", ns.CountdownFrame.value:GetText())
        energy(state, 1003.5, 70)
        ns.CountdownFrame:Update()
        assert.are.equal("READY", ns.CountdownFrame.value:GetText())
        Mock.Tick(0.1)
    end)

    it("shows combo points on a hostile target", function()
        local ns, state = login()
        state.target, state.combo = true, 4
        Mock.Fire("PLAYER_TARGET_CHANGED")
        local pips = ns.ComboBar.pips
        local mid = ns.Style.colors.pipMid
        assert.are.equal(mid[1], pips[4]._color[1])
        assert.are.equal(ns.Style.colors.pipEmpty[1], pips[5]._color[1])
        state.combo = 5
        Mock.Fire("UNIT_POWER_UPDATE", "player", "COMBO_POINTS")
        assert.are.equal(ns.Style.colors.pipMax[1], pips[5]._color[1])
    end)

    it("hides the countdown in combat unless stealthed", function()
        local ns, state = login()
        assert.is_true(_G.RoguenatorCountdown:IsShown())
        state.combat = true
        Mock.Fire("PLAYER_REGEN_DISABLED")
        assert.is_false(_G.RoguenatorCountdown:IsShown())
        ns.db.countdown.showWhen = "ALWAYS"
        ns:Fire("SETTINGS")
        assert.is_true(_G.RoguenatorCountdown:IsShown())
    end)

    it("handles slash commands", function()
        local ns = login()
        _G.SlashCmdList.ROGUENATOR("unlock")
        assert.is_false(ns.db.locked)
        _G.SlashCmdList.ROGUENATOR("lock")
        assert.is_true(ns.db.locked)
        ns.db.positions.combo = { 10, 10 }
        _G.SlashCmdList.ROGUENATOR("reset")
        assert.is_nil(ns.db.positions.combo)
        _G.SlashCmdList.ROGUENATOR("config")
        assert.is_true(_G.RoguenatorOptionsWindow:IsShown())
        _G.SlashCmdList.ROGUENATOR("config")
        assert.is_false(_G.RoguenatorOptionsWindow:IsShown())
        _G.SlashCmdList.ROGUENATOR("markers")
        assert.is_true(_G.RoguenatorOptionsWindow:IsShown())
        assert.are.equal(ns.Options.TAB_MARKERS, ns.Options.selected)
        assert.is_true(ns.Options.tabs[ns.Options.TAB_MARKERS].page:IsShown())
        _G.SlashCmdList.ROGUENATOR("help")
    end)

    it("builds markers for chosen abilities", function()
        local ns = login()
        ns.db.markers.abilities.Sap = true
        ns:Fire("SETTINGS")
        assert.are.equal(3, #ns.EnergyBar.active)
    end)

    it("opens every settings tab and refreshes controls", function()
        local ns = login()
        ns.Options:Open()
        for i = 1, #ns.Options.tabs do
            ns.Options:SelectTab(i)
            ns.Options.tabs[i].page:Refresh()
            for _, c in ipairs(ns.Options.tabs[i].page.controls) do
                local click = c:GetScript("OnClick")
                if click and c:IsObjectType("CheckButton") then
                    c:SetChecked(not c:GetChecked())
                    click(c)
                end
            end
        end
        -- Toggled everything once: still consistent?
        ns:Fire("SETTINGS")
    end)

    it("edits values through sliders, dropdowns and cost inputs", function()
        local ns = login()
        ns.Options:Open()
        -- Energy bar tab: first slider is Width, the dropdown is the tick mode.
        ns.Options:SelectTab(3)
        local page = ns.Options.tabs[3].page
        for _, c in ipairs(page.controls) do
            for _, child in ipairs(Mock.frames) do
                if child._parent == c and child._type == "Slider" then
                    child:SetValue(250)
                    break
                end
            end
        end
        assert.are.equal(250, ns.db.energy.width)
        assert.are.equal(40, ns.db.tick.amount) -- clamped to the slider max
        assert.are.equal(40, ns.tracker.amount)
        -- Countdown tab: pick Cheap Shot through the dropdown popup.
        local cpage = ns.Options.tabs[5].page
        ns.Options:SelectTab(5)
        local dropdownButton
        for _, child in ipairs(Mock.frames) do
            if child._parent == cpage.controls[3] and child._type == "Button" then dropdownButton = child end
        end
        dropdownButton:GetScript("OnClick")()
        local popup = _G.RoguenatorOptionsPopup
        assert.is_true(popup:IsShown())
        for _, item in ipairs(popup.items) do
            if item.text:GetText() == "Cheap Shot" then item:GetScript("OnClick")() end
        end
        assert.are.equal("CheapShot", ns.db.countdown.ability)
        assert.are.equal("CS", ns.CountdownFrame.label:GetText())
        -- Cost override via the countdown cost box.
        local holder = cpage.controls[5]
        local input
        for _, child in ipairs(Mock.frames) do
            if child._parent == holder and child._type == "EditBox" then input = child end
        end
        input:SetText("50")
        input:GetScript("OnEnterPressed")(input)
        assert.are.equal(50, ns.db.costOverrides.CheapShot)
        input:SetText("")
        input:GetScript("OnEnterPressed")(input)
        assert.is_nil(ns.db.costOverrides.CheapShot)
    end)

    it("adds a launcher page to the game options", function()
        local ns = login()
        local launcher = Mock.settingsCanvas
        assert.are.equal(_G.RoguenatorOptionsLauncher, launcher)
        local button
        for _, child in ipairs(Mock.frames) do
            if child._parent == launcher and child._type == "Button" then button = child end
        end
        button:GetScript("OnClick")()
        assert.is_true(_G.RoguenatorOptionsWindow:IsShown())
        assert.is_true(ns.Options.canvas:IsVisible())
    end)

    it("prints the /rgn hint once", function()
        local ns = login()
        assert.is_true(ns.db.seenHint)
        local hints = 0
        for _, m in ipairs(Mock.messages) do
            if m:find("/rgn") then hints = hints + 1 end
        end
        assert.are.equal(1, hints)
    end)

    it("picks up energy changes when no power event fires", function()
        local ns, state = login()
        state.energy = 35
        Mock.Tick(0.2)
        assert.are.equal(35, ns.energy)
        assert.are.equal("35 / 100", ns.EnergyBar.text:GetText())
        -- Markers follow the polled value too.
        local markerIdle = ns.Style.colors.markerIdle
        ns.EnergyBar.bar:SetSize(198, 12)
        Mock.Tick(0.2)
        local ss = ns.EnergyBar.markers[1] -- Sinister Strike, 45
        assert.are.equal(markerIdle[1], ss.line._color[1])
    end)

    it("refreshes energy on power events with any powerType token", function()
        local ns, state = login()
        state.energy = 20
        Mock.Fire("UNIT_POWER_UPDATE", "player", "SOMETHING_ELSE")
        assert.are.equal(20, ns.energy)
    end)

    it("picks up combo points when no event fires", function()
        local ns, state = login()
        state.target, state.combo = true, 2
        Mock.Tick(0.2)
        local pips = ns.ComboBar.pips
        assert.are.equal(ns.Style.colors.accent[1], pips[2]._color[1])
        assert.are.equal(ns.Style.colors.pipEmpty[1], pips[3]._color[1])
    end)

    it("falls back to UnitPower when GetComboPoints reports 0", function()
        local ns, state = login()
        _G.GetComboPoints = function() return 0 end
        state.target, state.combo = true, 3
        assert.are.equal(3, ns.API.GetTargetComboPoints())
        state.target = false
        assert.are.equal(0, ns.API.GetTargetComboPoints())
    end)

    it("falls back to a standalone window without the Settings API", function()
        local ns = login({ settingsAPI = false, cSpell = false })
        assert.is_nil(ns.Options.category)
        _G.SlashCmdList.ROGUENATOR("config")
        assert.is_true(_G.RoguenatorOptionsWindow:IsShown())
        -- Without C_Spell or GetSpellPowerCost, costs come from the table.
        local cost, source = ns.Abilities.GetCost("Sap")
        assert.are.equal(65, cost)
        assert.are.equal("default", source)
    end)

    it("saves colour choices", function()
        local ns = login()
        local swatch
        for _, c in ipairs(ns.Options.tabs[1].page.controls) do
            if c._type == "Button" and c:GetScript("OnClick") and c._w == 16 then swatch = c end
        end
        assert.is_not_nil(swatch)
        swatch:GetScript("OnClick")(swatch)
        Mock.colorInfo.swatchFunc()
        assert.are.equal(0.1, ns.db.colors.accent[1])
        assert.are.equal(0.1, ns.Style.colors.accent[1])
    end)
end)
