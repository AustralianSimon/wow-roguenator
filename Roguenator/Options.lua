-- Options: the settings canvas (design §4.1).
-- One canvas frame with our own tab strip, hosted either in the game's
-- options window (Settings API) or in a standalone movable window.
-- Stock widget types are used and re-skinned flat (§4.2).

local _, ns = ...
local Style = ns.Style
local C = Style.colors

local Options = {}

local CANVAS_WIDTH, CANVAS_HEIGHT = 620, 520
local ROW = 30        -- default vertical step between controls
local LEFT = 16       -- left margin inside a page

local function Changed()
    ns:Fire("SETTINGS")
end

local function SetColor(tex, c)
    tex:SetVertexColor(Style.ColorOf(c))
end

------------------------------------------------------------------------
-- Widgets
------------------------------------------------------------------------

local W = {}

-- Flat 1px-bordered box behind a control.
local function Box(frame, color)
    local border = Style.FlatTexture(frame, "BACKGROUND", C.border, -8)
    border:SetAllPoints()
    local fill = Style.FlatTexture(frame, "BACKGROUND", color or C.control, -7)
    fill:SetPoint("TOPLEFT", 1, -1)
    fill:SetPoint("BOTTOMRIGHT", -1, 1)
    return fill
end

-- Hide the stock art of a templated frame (we draw our own).
local function StripTextures(frame)
    for _, region in ipairs({ frame:GetRegions() }) do
        if region.IsObjectType and region:IsObjectType("Texture") then
            region:SetAlpha(0)
        end
    end
end

function W.Label(parent, text, size, color)
    local fs = Style.FontString(parent, size or Style.sizes.fontNormal, color)
    fs:SetText(text)
    return fs
end

function W.Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width or 120, 22)
    local fill = Box(b)
    b.text = W.Label(b, text)
    b.text:SetPoint("CENTER")
    b:SetScript("OnEnter", function() SetColor(fill, C.controlHover) end)
    b:SetScript("OnLeave", function() SetColor(fill, C.control) end)
    b:SetScript("OnClick", onClick)
    b.Refresh = function() end
    return b
end

-- Checkbox: UICheckButtonTemplate, re-skinned flat.
function W.Check(parent, text, get, set)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetSize(16, 16)
    -- Replacing the state textures drops the stock art.
    cb:SetNormalTexture(Style.FLAT)
    SetColor(cb:GetNormalTexture(), C.control)
    cb:SetPushedTexture(Style.FLAT)
    SetColor(cb:GetPushedTexture(), C.controlHover)
    cb:SetHighlightTexture(Style.FLAT)
    cb:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.1)
    cb:SetCheckedTexture(Style.FLAT)
    local checked = cb:GetCheckedTexture()
    SetColor(checked, C.accent)
    checked:ClearAllPoints()
    checked:SetPoint("TOPLEFT", 3, -3)
    checked:SetPoint("BOTTOMRIGHT", -3, 3)
    cb:SetDisabledCheckedTexture(Style.FLAT)
    SetColor(cb:GetDisabledCheckedTexture(), C.textDim)
    local border = Style.FlatTexture(cb, "BACKGROUND", C.border, -8)
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    for _, k in ipairs({ "Text", "text" }) do
        local fs = cb[k]
        if type(fs) == "table" and fs.SetText then fs:SetText("") end
    end

    cb.label = W.Label(cb, text or "")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 6, 0)

    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        Changed()
    end)
    cb.Refresh = function(self) self:SetChecked(get() and true or false) end
    return cb
end

-- Slider: a stock Slider widget with a flat track and thumb.
function W.Slider(parent, text, minV, maxV, step, get, set, fmt)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(260, 34)
    fmt = fmt or "%.2f"

    local label = W.Label(holder, text)
    label:SetPoint("TOPLEFT")
    local valueText = W.Label(holder, "", Style.sizes.fontNormal, C.accent)
    valueText:SetPoint("TOPRIGHT")

    local s = CreateFrame("Slider", nil, holder)
    s:SetOrientation("HORIZONTAL")
    s:SetPoint("BOTTOMLEFT")
    s:SetPoint("BOTTOMRIGHT")
    s:SetHeight(12)
    Box(s)
    s:SetThumbTexture(Style.FLAT)
    local thumb = s:GetThumbTexture()
    SetColor(thumb, C.accent)
    thumb:SetSize(8, 12)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    s:EnableMouseWheel(true)

    local updating = false
    local function round(v) return math.floor(v / step + 0.5) * step end
    s:SetScript("OnValueChanged", function(_, v)
        v = round(v)
        valueText:SetText(string.format(fmt, v))
        if not updating then
            set(v)
            Changed()
        end
    end)
    s:SetScript("OnMouseWheel", function(self, delta)
        local v = round(self:GetValue() + delta * step)
        self:SetValue(math.max(minV, math.min(maxV, v)))
    end)

    holder.Refresh = function()
        updating = true
        s:SetValue(get())
        valueText:SetText(string.format(fmt, get()))
        updating = false
    end
    return holder
end

-- Number input: InputBoxTemplate, re-skinned. get() returns the shown
-- number; set(nil) is called for an empty box.
function W.Number(parent, width, get, set, isOverridden)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width or 50, 20)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(4)
    e:SetJustifyH("CENTER")
    StripTextures(e)
    Box(e)
    e:SetFont(Style.FONT, Style.sizes.fontNormal, Style.FONT_FLAGS)
    e:SetTextInsets(2, 2, 0, 0)

    local function commit(self)
        local text = self:GetText()
        set(text ~= "" and tonumber(text) or nil)
        self:ClearFocus()
        Changed()
    end
    e:SetScript("OnEnterPressed", commit)
    e:SetScript("OnEditFocusLost", function(self)
        if self.dirty then commit(self) end
    end)
    e:SetScript("OnTextChanged", function(self, userInput)
        if userInput then self.dirty = true end
    end)
    e:SetScript("OnEscapePressed", function(self)
        self.dirty = false
        self:Refresh()
        self:ClearFocus()
    end)
    e.Refresh = function(self)
        self.dirty = false
        local v = get()
        self:SetText(v and tostring(v) or "")
        local c = (isOverridden and isOverridden()) and C.accent or C.text
        self:SetTextColor(Style.ColorOf(c))
    end
    return e
end

-- Text input for short labels.
function W.Text(parent, width, get, set, maxLetters)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width or 60, 20)
    e:SetAutoFocus(false)
    e:SetMaxLetters(maxLetters or 6)
    StripTextures(e)
    Box(e)
    e:SetFont(Style.FONT, Style.sizes.fontNormal, Style.FONT_FLAGS)
    e:SetTextInsets(4, 4, 0, 0)
    local function commit(self)
        local text = self:GetText()
        set(text ~= "" and text or nil)
        self:ClearFocus()
        Changed()
    end
    e:SetScript("OnEnterPressed", commit)
    e:SetScript("OnEditFocusLost", function(self) if self.dirty then commit(self) end end)
    e:SetScript("OnTextChanged", function(self, userInput) if userInput then self.dirty = true end end)
    e:SetScript("OnEscapePressed", function(self) self:Refresh(); self:ClearFocus() end)
    e.Refresh = function(self)
        self.dirty = false
        self:SetText(get() or "")
    end
    return e
end

-- Dropdown: a flat button with a shared popup list.
local popup
local function GetPopup()
    if popup then return popup end
    popup = Style.CreatePanel("RoguenatorOptionsPopup", UIParent, C.panel)
    popup:SetFrameStrata("FULLSCREEN_DIALOG")
    popup:SetClampedToScreen(true)
    popup:EnableMouse(true)
    popup:Hide()
    popup.items = {}
    return popup
end

function W.Dropdown(parent, text, width, choices, get, set)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width + 140, 22)
    local label = W.Label(holder, text)
    label:SetPoint("LEFT")

    local b = CreateFrame("Button", nil, holder)
    b:SetSize(width, 22)
    b:SetPoint("LEFT", holder, "LEFT", 140, 0)
    local fill = Box(b)
    b.text = W.Label(b, "")
    b.text:SetPoint("LEFT", 6, 0)
    local arrow = W.Label(b, "v", Style.sizes.fontSmall, C.textDim)
    arrow:SetPoint("RIGHT", -6, 0)
    b:SetScript("OnEnter", function() SetColor(fill, C.controlHover) end)
    b:SetScript("OnLeave", function() SetColor(fill, C.control) end)

    local function textFor(value)
        for _, ch in ipairs(choices) do
            if ch.value == value then return ch.text end
        end
        return tostring(value)
    end

    b:SetScript("OnClick", function()
        local p = GetPopup()
        if p:IsShown() and p.owner == b then p:Hide() return end
        p.owner = b
        for _, item in ipairs(p.items) do item:Hide() end
        for i, ch in ipairs(choices) do
            local item = p.items[i]
            if not item then
                item = CreateFrame("Button", nil, p)
                item:SetHeight(18)
                item.hl = Style.FlatTexture(item, "BACKGROUND", { 1, 1, 1, 0.1 })
                item.hl:SetAllPoints()
                item.hl:Hide()
                item.text = W.Label(item, "")
                item.text:SetPoint("LEFT", 6, 0)
                item:SetScript("OnEnter", function(self) self.hl:Show() end)
                item:SetScript("OnLeave", function(self) self.hl:Hide() end)
                p.items[i] = item
            end
            item:ClearAllPoints()
            item:SetPoint("TOPLEFT", p, "TOPLEFT", 1, -1 - (i - 1) * 18)
            item:SetPoint("RIGHT", p, "RIGHT", -1, 0)
            item.text:SetText(ch.text)
            item.text:SetTextColor(Style.ColorOf(ch.value == get() and C.accent or C.text))
            item:SetScript("OnClick", function()
                set(ch.value)
                p:Hide()
                holder:Refresh()
                Changed()
            end)
            item:Show()
        end
        p:SetSize(width, #choices * 18 + 2)
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -1)
        p:Show()
    end)
    b:SetScript("OnHide", function()
        if popup and popup.owner == b then popup:Hide() end
    end)

    holder.Refresh = function() b.text:SetText(textFor(get())) end
    return holder
end

-- Colour swatch: opens the stock ColorPickerFrame.
local function OpenColorPicker(r, g, b, onChange)
    local prev = { r, g, b }
    local function apply()
        local nr, ng, nb = ColorPickerFrame:GetColorRGB()
        onChange(nr, ng, nb)
    end
    local function cancel()
        onChange(prev[1], prev[2], prev[3])
    end
    if ColorPickerFrame.SetupColorPickerAndShow then
        ColorPickerFrame:SetupColorPickerAndShow({
            r = r, g = g, b = b,
            hasOpacity = false,
            swatchFunc = apply,
            cancelFunc = cancel,
        })
    else
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.func = apply
        ColorPickerFrame.opacityFunc = nil
        ColorPickerFrame.cancelFunc = cancel
        ColorPickerFrame.previousValues = prev
        ColorPickerFrame:SetColorRGB(r, g, b)
        ColorPickerFrame:Hide() -- re-show so it picks up the new values
        ShowUIPanel(ColorPickerFrame)
    end
end

-- Edits Style.colors[name] in place and saves it in ns.db.colors.
function W.Color(parent, text, name)
    local color = C[name]
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    Box(b)
    local swatch = Style.FlatTexture(b, "ARTWORK")
    swatch:SetPoint("TOPLEFT", 2, -2)
    swatch:SetPoint("BOTTOMRIGHT", -2, 2)
    local label = W.Label(b, text)
    label:SetPoint("LEFT", b, "RIGHT", 6, 0)

    b:SetScript("OnClick", function(self)
        OpenColorPicker(color[1], color[2], color[3], function(r, g, bl)
            color[1], color[2], color[3] = r, g, bl
            ns.db.colors[name] = { r, g, bl }
            self:Refresh()
            Changed()
        end)
    end)
    b.Refresh = function()
        swatch:SetVertexColor(color[1], color[2], color[3], 1)
    end
    return b
end

Options.widgets = W

------------------------------------------------------------------------
-- Pages
------------------------------------------------------------------------

-- A page lays out controls top to bottom and refreshes them on show.
local function NewPage(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetAllPoints()
    page:Hide()
    page.controls = {}
    page.y = -12
    function page:Add(control, height, x)
        control:SetPoint("TOPLEFT", self, "TOPLEFT", x or LEFT, self.y)
        self.y = self.y - (height or ROW)
        if control.Refresh then table.insert(self.controls, control) end
        return control
    end
    function page:Header(text)
        self.y = self.y - 6
        local fs = W.Label(self, text, Style.sizes.fontLarge, C.accent)
        fs:SetPoint("TOPLEFT", self, "TOPLEFT", LEFT, self.y)
        self.y = self.y - 24
    end
    function page:Refresh()
        for _, c in ipairs(self.controls) do c:Refresh() end
    end
    page:SetScript("OnShow", function(self) self:Refresh() end)
    return page
end

-- get/set helpers for ns.db paths like ("combo", "pipSize").
local function Getter(section, key)
    if key == nil then return function() return ns.db[section] end end
    return function() return ns.db[section][key] end
end
local function Setter(section, key)
    if key == nil then return function(v) ns.db[section] = v end end
    return function(v) ns.db[section][key] = v end
end

local function BuildGeneral(page)
    page:Header("General")
    page:Add(W.Check(page, "Lock frames",
        function() return ns.db.locked end,
        function(v) ns:SetLocked(v) end))
    page:Add(W.Slider(page, "Scale", 0.5, 2.0, 0.05, Getter("scale"), Setter("scale")), 44)
    page:Add(W.Slider(page, "Opacity", 0.1, 1.0, 0.05, Getter("alpha"), Setter("alpha")), 44)
    page:Add(W.Check(page, "Fade out of combat with no target", Getter("fadeOOC"), Setter("fadeOOC")))
    page:Add(W.Slider(page, "Faded opacity", 0, 1.0, 0.05, Getter("fadeAlpha"), Setter("fadeAlpha")), 44)
    page:Add(W.Button(page, "Reset positions", 140, function() ns:ResetPositions() end), 34)
    page:Add(W.Color(page, "Accent colour (energy, pips)", "accent"))
end

local function BuildCombo(page)
    page:Header("Combo points")
    page:Add(W.Check(page, "Show combo points", Getter("combo", "enabled"), Setter("combo", "enabled")))
    page:Add(W.Check(page, "Hide with no hostile target", Getter("combo", "hideNoTarget"), Setter("combo", "hideNoTarget")))
    page:Add(W.Check(page, "Colour ramp (3-4 orange, 5 red)", Getter("combo", "colorRamp"), Setter("combo", "colorRamp")))
    page:Add(W.Slider(page, "Pip size", 8, 40, 1, Getter("combo", "pipSize"), Setter("combo", "pipSize"), "%d"), 44)
    page:Add(W.Slider(page, "Pip spacing", 0, 10, 1, Getter("combo", "spacing"), Setter("combo", "spacing"), "%d"), 44)
    page:Add(W.Color(page, "3-4 points colour", "pipMid"))
    page:Add(W.Color(page, "5 points colour", "pipMax"))
end

local function BuildEnergy(page)
    page:Header("Energy bar")
    page:Add(W.Check(page, "Show energy bar", Getter("energy", "enabled"), Setter("energy", "enabled")))
    page:Add(W.Check(page, "Show numbers", Getter("energy", "showText"), Setter("energy", "showText")))
    page:Add(W.Dropdown(page, "Tick timer", 140, {
        { value = "BAR", text = "Spark on bar" },
        { value = "STRIP", text = "Strip below bar" },
    }, Getter("energy", "sparkMode"), Setter("energy", "sparkMode")))
    page:Add(W.Slider(page, "Width", 80, 400, 2, Getter("energy", "width"), Setter("energy", "width"), "%d"), 44)
    page:Add(W.Slider(page, "Height", 6, 40, 1, Getter("energy", "height"), Setter("energy", "height"), "%d"), 44)
    page:Header("Energy ticks")
    page:Add(W.Slider(page, "Seconds per tick", 1.0, 3.0, 0.1, Getter("tick", "interval"), Setter("tick", "interval"), "%.1f"), 44)
    page:Add(W.Slider(page, "Energy per tick", 5, 40, 1, Getter("tick", "amount"), Setter("tick", "amount"), "%d"), 44)
end

local function BuildMarkers(page)
    page:Header("Ability markers")
    page:Add(W.Check(page, "Show markers", Getter("markers", "enabled"), Setter("markers", "enabled")))
    page:Add(W.Check(page, "Show labels", Getter("markers", "showLabels"), Setter("markers", "showLabels")))
    page:Add(W.Check(page, "Pulse when the next tick is enough", Getter("markers", "pulse"), Setter("markers", "pulse")))
    page:Add(W.Color(page, "Affordable colour", "markerReady"))

    -- Column headings
    local head = CreateFrame("Frame", nil, page)
    head:SetSize(CANVAS_WIDTH - 2 * LEFT, 16)
    page:Add(head, 20)
    local h1 = W.Label(head, "Ability", Style.sizes.fontSmall, C.textDim)
    h1:SetPoint("LEFT", 22, 0)
    local h2 = W.Label(head, "Cost", Style.sizes.fontSmall, C.textDim)
    h2:SetPoint("LEFT", 200, 0)
    local h3 = W.Label(head, "Label", Style.sizes.fontSmall, C.textDim)
    h3:SetPoint("LEFT", 290, 0)

    -- Scrollable checklist
    local scroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT, page.y)
    scroll:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -30, 12)
    local bg = Style.FlatTexture(scroll, "BACKGROUND", { 0, 0, 0, 0.3 })
    bg:SetAllPoints()
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CANVAS_WIDTH - 2 * LEFT - 30, #ns.Abilities.list * 24 + 4)
    scroll:SetScrollChild(content)

    local overrides = function() return ns.db.costOverrides end
    for i, a in ipairs(ns.Abilities.list) do
        local key = a.key
        local row = CreateFrame("Frame", nil, content)
        row:SetSize(content:GetWidth(), 22)
        row:SetPoint("TOPLEFT", 0, -2 - (i - 1) * 24)

        local cb = W.Check(row, a.name,
            function() return ns.db.markers.abilities[key] end,
            function(v) ns.db.markers.abilities[key] = v or nil end)
        cb:SetPoint("LEFT", 4, 0)

        local cost = W.Number(row, 50,
            function() return (ns.Abilities.GetCost(key, overrides())) end,
            function(v) overrides()[key] = v end,
            function() return overrides()[key] ~= nil end)
        cost:SetPoint("LEFT", 196, 0)

        local resetCost = W.Button(row, "x", 18, function()
            overrides()[key] = nil
            Changed()
            cost:Refresh()
        end)
        resetCost:SetHeight(18)
        resetCost:SetPoint("LEFT", cost, "RIGHT", 4, 0)

        local label = W.Text(row, 60,
            function() return ns.db.markers.labels[key] or a.label end,
            function(v) ns.db.markers.labels[key] = (v ~= a.label) and v or nil end)
        label:SetPoint("LEFT", 290, 0)

        table.insert(page.controls, cb)
        table.insert(page.controls, cost)
        table.insert(page.controls, label)
    end
end

local function BuildCountdown(page)
    page:Header("Countdown")
    page:Add(W.Check(page, "Show countdown", Getter("countdown", "enabled"), Setter("countdown", "enabled")))
    page:Add(W.Check(page, "Show fill bar", Getter("countdown", "showBar"), Setter("countdown", "showBar")))

    local choices = {}
    for _, a in ipairs(ns.Abilities.list) do
        table.insert(choices, { value = a.key, text = a.name })
    end
    table.sort(choices, function(x, y) return x.text < y.text end)
    page:Add(W.Dropdown(page, "Ability", 160, choices, Getter("countdown", "ability"), Setter("countdown", "ability")))

    page:Add(W.Dropdown(page, "Show", 160, {
        { value = "STEALTH_OR_OOC", text = "Stealth or out of combat" },
        { value = "STEALTH", text = "Only in stealth" },
        { value = "OOC", text = "Only out of combat" },
        { value = "ALWAYS", text = "Always" },
    }, Getter("countdown", "showWhen"), Setter("countdown", "showWhen")))

    -- Cost override for the selected ability (shared with the markers tab).
    local holder = CreateFrame("Frame", nil, page)
    holder:SetSize(300, 22)
    local lbl = W.Label(holder, "Cost (blank = automatic)")
    lbl:SetPoint("LEFT")
    local function key() return ns.db.countdown.ability end
    local input = W.Number(holder, 50,
        function() return ns.db.costOverrides[key()] end,
        function(v) ns.db.costOverrides[key()] = v end)
    input:SetPoint("LEFT", holder, "LEFT", 140, 0)
    local auto = W.Label(holder, "", Style.sizes.fontSmall, C.textDim)
    auto:SetPoint("LEFT", input, "RIGHT", 8, 0)
    holder.Refresh = function()
        input:Refresh()
        local cost, source = ns.Abilities.GetCost(key(), {})
        auto:SetText(string.format("automatic: %d (%s)", cost or 0,
            source == "api" and "from game" or "default"))
    end
    ns:On("SETTINGS", function() if holder:IsVisible() then holder.Refresh() end end)
    page:Add(holder)

    page:Add(W.Color(page, "READY colour", "ready"))
end

local function BuildAttach(page)
    page:Header("EllesmereUI resource bar")
    page:Add(W.Check(page, "Show ability markers on the EllesmereUI bar",
        Getter("attach", "enabled"), Setter("attach", "enabled")))
    page:Add(W.Check(page, "Show the tick spark on it too",
        Getter("attach", "showSpark"), Setter("attach", "showSpark")))

    -- Current state, refreshed while the page is open (the bar can turn
    -- up a few seconds after login).
    local status = CreateFrame("Frame", nil, page)
    status:SetSize(CANVAS_WIDTH - 2 * LEFT, 18)
    local statusText = W.Label(status, "", Style.sizes.fontNormal, C.textDim)
    statusText:SetPoint("LEFT")
    status.Refresh = function()
        statusText:SetText("Status: " .. ns.AttachBar:Status())
    end
    local since = 0
    status:SetScript("OnUpdate", function(self, elapsed)
        since = since + elapsed
        if since >= 1 then since = 0; self.Refresh() end
    end)
    page:Add(status, 26)

    local holder = CreateFrame("Frame", nil, page)
    holder:SetSize(CANVAS_WIDTH - 2 * LEFT, 22)
    local lbl = W.Label(holder, "Bar frame (blank = auto-detect)")
    lbl:SetPoint("LEFT")
    local input = W.Text(holder, 260,
        function() return ns.db.attach.frame end,
        function(v) ns.db.attach.frame = v or "" end, 200)
    input:SetPoint("LEFT", holder, "LEFT", 200, 0)
    holder.Refresh = function() input:Refresh() end
    page:Add(holder)

    page:Add(W.Button(page, "Auto-detect", 140, function()
        ns.AttachBar:Use("")
        page:Refresh()
    end), 34)

    page.y = page.y - 6
    for _, line in ipairs({
        "Markers use the abilities, costs and labels from the Ability markers tab.",
        "If the bar isn't found, hover the mouse over the EllesmereUI energy bar",
        "and type  /rgn attach  in chat. The bar is remembered per character.",
        "You can turn off Roguenator's own energy bar on the Energy bar tab.",
    }) do
        local fs = W.Label(page, line, Style.sizes.fontNormal, C.textDim)
        fs:SetPoint("TOPLEFT", page, "TOPLEFT", LEFT, page.y)
        page.y = page.y - 18
    end
end

local TABS = {
    { text = "General",          build = BuildGeneral },
    { text = "Combo points",     build = BuildCombo },
    { text = "Energy bar",       build = BuildEnergy },
    { text = "Ability markers",  build = BuildMarkers },
    { text = "Countdown",        build = BuildCountdown },
    { text = "EllesmereUI",      build = BuildAttach },
}

------------------------------------------------------------------------
-- Canvas
------------------------------------------------------------------------

function Options:SelectTab(index)
    for i, tab in ipairs(self.tabs) do
        local selected = (i == index)
        tab.page:SetShown(selected)
        tab.button.underline:SetShown(selected)
        tab.button.text:SetTextColor(Style.ColorOf(selected and C.accent or C.textDim))
    end
    self.selected = index
end

function Options:BuildCanvas()
    local canvas = CreateFrame("Frame", "RoguenatorOptionsCanvas", UIParent, "BackdropTemplate")
    canvas:SetSize(CANVAS_WIDTH, CANVAS_HEIGHT)
    canvas:Hide()
    Style.ApplyBackdrop(canvas, C.panel)
    self.canvas = canvas

    local title = W.Label(canvas, "Roguenator", Style.sizes.fontLarge + 2, C.accent)
    title:SetPoint("TOPLEFT", 16, -12)
    local version = W.Label(canvas, ns.version, Style.sizes.fontSmall, C.textDim)
    version:SetPoint("LEFT", title, "RIGHT", 8, 0)

    -- Tab strip
    local strip = CreateFrame("Frame", nil, canvas)
    strip:SetPoint("TOPLEFT", 8, -40)
    strip:SetPoint("TOPRIGHT", -8, -40)
    strip:SetHeight(24)
    local line = Style.FlatTexture(strip, "BACKGROUND", C.control)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)

    local body = CreateFrame("Frame", nil, canvas)
    body:SetPoint("TOPLEFT", strip, "BOTTOMLEFT", 0, -4)
    body:SetPoint("BOTTOMRIGHT", -8, 8)

    self.tabs = {}
    local x = 0
    for i, def in ipairs(TABS) do
        local b = CreateFrame("Button", nil, strip)
        b.text = W.Label(b, def.text)
        b.text:SetPoint("CENTER")
        local w = math.max(80, (b.text:GetStringWidth() or 60) + 20)
        b:SetSize(w, 24)
        b:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, 0)
        x = x + w + 2
        b.underline = Style.FlatTexture(b, "ARTWORK", C.accent)
        b.underline:SetPoint("BOTTOMLEFT")
        b.underline:SetPoint("BOTTOMRIGHT")
        b.underline:SetHeight(2)
        b:SetScript("OnClick", function() self:SelectTab(i) end)

        local page = NewPage(body)
        def.build(page)
        self.tabs[i] = { button = b, page = page }
    end

    canvas:SetScript("OnShow", function()
        local tab = self.tabs[self.selected or 1]
        self:SelectTab(self.selected or 1)
        if tab.page:IsShown() then tab.page:Refresh() end
    end)
    canvas:SetScript("OnHide", function()
        if popup then popup:Hide() end
    end)
    return canvas
end

------------------------------------------------------------------------
-- Hosting: game options (Settings API) or standalone window
------------------------------------------------------------------------

local function HasSettingsAPI()
    return Settings and Settings.RegisterCanvasLayoutCategory
        and Settings.RegisterAddOnCategory and true or false
end

function Options:BuildStandalone(canvas)
    local host = CreateFrame("Frame", "RoguenatorOptionsWindow", UIParent)
    host:SetSize(CANVAS_WIDTH, CANVAS_HEIGHT)
    host:SetPoint("CENTER")
    host:SetFrameStrata("DIALOG")
    host:SetMovable(true)
    host:SetClampedToScreen(true)
    host:EnableMouse(true)
    host:RegisterForDrag("LeftButton")
    host:SetScript("OnDragStart", host.StartMoving)
    host:SetScript("OnDragStop", host.StopMovingOrSizing)
    host:Hide()
    tinsert(UISpecialFrames, "RoguenatorOptionsWindow") -- close on Escape

    canvas:SetParent(host)
    canvas:ClearAllPoints()
    canvas:SetAllPoints()
    canvas:Show()

    local close = W.Button(canvas, "x", 22, function() host:Hide() end)
    close:SetPoint("TOPRIGHT", -8, -8)
    self.host = host
end

-- A small page in the game's AddOns options with a button that opens our
-- window. The full canvas used to live there, but on this client
-- Settings.OpenToCategory doesn't reliably show it and the panel can be
-- too small for the ability list (task #14), so it is always hosted in
-- our own window now.
function Options:BuildLauncher()
    local launcher = CreateFrame("Frame", "RoguenatorOptionsLauncher", UIParent)
    launcher:Hide()
    local title = W.Label(launcher, "Roguenator", Style.sizes.fontLarge + 2, C.accent)
    title:SetPoint("TOPLEFT", 16, -16)
    local info = W.Label(launcher, "Settings open in their own window. You can also type /rgn.",
        Style.sizes.fontNormal, C.textDim)
    info:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    local open = W.Button(launcher, "Open settings", 160, function()
        if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then
            pcall(HideUIPanel, SettingsPanel)
        end
        self:Open()
    end)
    open:SetPoint("TOPLEFT", info, "BOTTOMLEFT", 0, -14)
    self.launcher = launcher
    return launcher
end

function Options:Init()
    if self.canvas then return end
    local canvas = self:BuildCanvas()
    self:BuildStandalone(canvas)
    if HasSettingsAPI() then
        local launcher = self:BuildLauncher()
        local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, launcher, "Roguenator")
        if ok and category then
            pcall(Settings.RegisterAddOnCategory, category)
            self.category = category
        end
    end
end

-- Show the settings window. With a tab index, open on that tab and keep
-- the window open; without one, toggle it.
function Options:Open(tab)
    if not self.canvas then self:Init() end
    if tab then
        self.selected = tab
        if self.tabs then self:SelectTab(tab) end
        self.host:Show()
    else
        self.host:SetShown(not self.host:IsShown())
    end
end

Options.TAB_MARKERS = 4
Options.TAB_ATTACH = 6

ns.Options = Options
