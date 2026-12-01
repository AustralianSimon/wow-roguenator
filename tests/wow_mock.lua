-- A small, permissive mock of the WoW client API: just enough to load the
-- whole addon, fire events and click through the settings offline.
-- Unknown widget methods are no-ops returning nil.

local Mock = {}

local function noop() end

local methods = {}
-- Setter-style methods we don't model are no-ops; anything else that is
-- missing is nil, so real gaps show up as errors.
local NOOP_PREFIXES = { "Set", "Enable", "Register", "Clear", "Start", "Stop", "Unregister" }
local MT = {
    __index = function(_, k)
        if methods[k] then return methods[k] end
        for _, p in ipairs(NOOP_PREFIXES) do
            if k:sub(1, #p) == p then return noop end
        end
        return nil
    end,
}

local registry -- frames listening to events

local function new(objType, parent)
    local o = setmetatable({
        _type = objType, _shown = true, _scripts = {}, _w = 0, _h = 0,
        _regions = {}, _events = {}, _alpha = 1, _text = "", _value = 0,
        _parent = parent, _textures = {},
    }, MT)
    return o
end
Mock.new = new

function methods:IsObjectType(t) return self._type == t end
function methods:GetObjectType() return self._type end
function methods:SetSize(w, h) self._w, self._h = w, h end
function methods:SetWidth(w) self._w = w end
function methods:SetHeight(h) self._h = h end
function methods:GetWidth() return self._w end
function methods:GetHeight() return self._h end
function methods:GetSize() return self._w, self._h end
function methods:GetCenter() return 100, 100 end
function methods:GetParent() return self._parent end
function methods:SetParent(p)
    local old = self._parent
    if old and old._children then
        for i, c in ipairs(old._children) do
            if c == self then table.remove(old._children, i) break end
        end
    end
    self._parent = p
    if p and self._isFrame then
        p._children = p._children or {}
        table.insert(p._children, self)
    end
end
function methods:GetName() return self._name end
function methods:GetChildren() return unpack(self._children or {}) end
function methods:IsMouseOver() return self._mouseOver and true or false end
function methods:GetFrameLevel() return 1 end
function methods:SetAlpha(a) self._alpha = a end
function methods:GetAlpha() return self._alpha end
function methods:IsShown() return self._shown end
function methods:IsVisible()
    local f = self
    while f do
        if not f._shown then return false end
        f = f._parent
    end
    return true
end
function methods:Show()
    if not self._shown then
        self._shown = true
        local s = self._scripts.OnShow
        if s then s(self) end
    end
end
function methods:Hide()
    if self._shown then
        self._shown = false
        local s = self._scripts.OnHide
        if s then s(self) end
    end
end
function methods:SetShown(v) if v then self:Show() else self:Hide() end end
function methods:SetScript(name, fn) self._scripts[name] = fn end
function methods:GetScript(name) return self._scripts[name] end
function methods:HookScript(name, fn)
    local old = self._scripts[name]
    self._scripts[name] = function(...) if old then old(...) end fn(...) end
end
function methods:RegisterEvent(event)
    if Mock.unknownEvents[event] then
        error("Attempt to register unknown event \"" .. event .. "\"")
    end
    self._events[event] = true
    registry[self] = true
end
function methods:RegisterUnitEvent(event) return methods.RegisterEvent(self, event) end
function methods:UnregisterEvent(event) self._events[event] = nil end
function methods:UnregisterAllEvents() self._events = {} end
function methods:CreateTexture()
    local t = new("Texture", self)
    table.insert(self._regions, t)
    return t
end
function methods:CreateFontString()
    local t = new("FontString", self)
    table.insert(self._regions, t)
    return t
end
function methods:GetRegions() return unpack(self._regions) end
function methods:SetText(t) self._text = t end
function methods:GetText() return self._text end
function methods:GetStringWidth() return #tostring(self._text) * 6 end
function methods:SetChecked(v) self._checked = v end
function methods:GetChecked() return self._checked end
function methods:SetMinMaxValues(lo, hi) self._min, self._max = lo, hi end
function methods:SetValue(v)
    if self._min then v = math.max(self._min, math.min(self._max, v)) end
    self._value = v
    local s = self._scripts.OnValueChanged
    if s then s(self, v, false) end
end
function methods:GetValue() return self._value end
function methods:SetVertexColor(r, g, b, a) self._color = { r, g, b, a } end
function methods:SetTextColor(r, g, b, a) self._color = { r, g, b, a } end

local function textureGetter(kind)
    methods["Set" .. kind .. "Texture"] = function(self)
        self._textures[kind] = self._textures[kind] or new("Texture", self)
    end
    methods["Get" .. kind .. "Texture"] = function(self)
        self._textures[kind] = self._textures[kind] or new("Texture", self)
        return self._textures[kind]
    end
end
for _, kind in ipairs({ "Normal", "Pushed", "Highlight", "Checked",
    "DisabledChecked", "Thumb", "StatusBar" }) do
    textureGetter(kind)
end

-- Fire a client event at every registered frame.
function Mock.Fire(event, ...)
    for f in pairs(registry) do
        if f._events[event] and f._scripts.OnEvent then
            f._scripts.OnEvent(f, event, ...)
        end
    end
end

-- Run OnUpdate on every frame that has one.
function Mock.Tick(elapsed)
    for _, f in ipairs(Mock.frames) do
        local s = f._scripts.OnUpdate
        if s and f:IsVisible() then s(f, elapsed) end
    end
end

-- Install a fresh mock environment into _G.
-- opts: class, settingsAPI (bool), cSpell (bool)
function Mock.Install(opts)
    opts = opts or {}
    registry = {}
    for _, name in ipairs(Mock.names or {}) do _G[name] = nil end
    Mock.names = {}
    Mock.frames = {}
    Mock.messages = {}
    Mock.unknownEvents = { PLAYER_COMBO_POINTS = true, PLAYER_TALENT_UPDATE = true }
    local state = {
        time = 1000, energy = 100, maxEnergy = 100, target = false,
        hostile = true, dead = false, combo = 0, combat = false,
        stealth = false, class = opts.class or "ROGUE",
    }
    Mock.state = state

    _G.unpack = _G.unpack or table.unpack -- luacheck: ignore 143
    _G.UIParent = new("Frame")
    _G.UIParent._isFrame, _G.UIParent._name = true, "UIParent"
    _G.WorldFrame = nil
    -- Walks frames in creation order, like the client.
    _G.EnumerateFrames = function(prev)
        if prev == nil then return Mock.frames[1] end
        return Mock.frames[prev._index + 1]
    end
    _G.CreateFrame = function(objType, name, parent)
        local f = new(objType, parent)
        f._isFrame = true
        if parent then
            parent._children = parent._children or {}
            table.insert(parent._children, f)
        end
        table.insert(Mock.frames, f)
        f._index = #Mock.frames
        if name then f._name = name; _G[name] = f; table.insert(Mock.names, name) end
        return f
    end
    _G.GetTime = function() return state.time end
    _G.Enum = { PowerType = { Energy = 3, ComboPoints = 4 } }
    _G.UnitPower = function(_, t)
        if t == 3 then return state.energy end
        if t == 4 then return state.combo end
        return 0
    end
    _G.UnitPowerMax = function() return state.maxEnergy end
    _G.UnitClass = function() return "X", state.class end
    _G.UnitExists = function(u) return u == "target" and state.target or u == "player" end
    _G.UnitCanAttack = function() return state.hostile end
    _G.UnitIsDeadOrGhost = function() return state.dead end
    _G.UnitAffectingCombat = function() return state.combat end
    _G.IsStealthed = function() return state.stealth end
    _G.GetComboPoints = function() return state.target and state.combo or 0 end
    _G.GetSpellPowerCost = nil
    _G.C_Spell = nil
    if opts.cSpell ~= false then
        _G.C_Spell = {
            GetSpellPowerCost = function(id)
                if id == 6770 then return { { type = 3, name = "ENERGY", cost = 65 } } end
                return {}
            end,
        }
    end
    _G.C_AddOns = { GetAddOnMetadata = function() return "0.1.0" end }
    _G.C_Timer = { After = function(_, fn) fn() end }
    _G.DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) table.insert(Mock.messages, m) end }
    _G.SlashCmdList = {}
    _G.UISpecialFrames = {}
    _G.tinsert = table.insert
    _G.wipe = function(t) for k in pairs(t) do t[k] = nil end return t end
    _G.ShowUIPanel = function(f) f:Show() end
    _G.ColorPickerFrame = new("Frame")
    _G.ColorPickerFrame.SetupColorPickerAndShow = function(_, info) Mock.colorInfo = info end
    _G.ColorPickerFrame.GetColorRGB = function() return 0.1, 0.2, 0.3 end
    _G.RoguenatorDB = nil
    if opts.settingsAPI == false then
        _G.Settings = nil
    else
        _G.Settings = {
            RegisterCanvasLayoutCategory = function(frame, name)
                Mock.settingsCanvas = frame
                return { ID = 42, name = name, GetID = function(self) return self.ID end }
            end,
            RegisterAddOnCategory = function(cat) Mock.settingsCategory = cat end,
            OpenToCategory = function(id) Mock.openedCategory = id end,
        }
    end
    return state
end

-- Load the addon files listed in the TOC, sharing one namespace.
function Mock.LoadAddon()
    local ns = {}
    for line in io.lines("Roguenator/Roguenator.toc") do
        if line:match("%.lua%s*$") then
            local chunk = assert(loadfile("Roguenator/" .. line:match("^%s*(.-)%s*$")))
            chunk("Roguenator", ns)
        end
    end
    return ns
end

return Mock
