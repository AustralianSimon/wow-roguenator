std = "lua51"
max_line_length = false
-- WoW code is method-heavy (Frame:Method, Module:Method); an unused implicit
-- `self` is normal and not worth flagging.
self = false
exclude_files = { ".luarocks", "lua_modules" }

files["tests"] = {
    std = "+busted",
    globals = { "assert" },
}

-- The built-in runner defines the busted-style globals itself.
files["tests/run.lua"] = {
    std = "+busted",
    globals = { "assert", "describe", "before_each", "it" },
}

files["Roguenator"] = {
    globals = {
        "RoguenatorDB",
        -- Legacy (pre-SetupColorPickerAndShow) API is configured via fields.
        "ColorPickerFrame",
        "SLASH_ROGUENATOR1", "SLASH_ROGUENATOR2", "SlashCmdList",
    },
    read_globals = {
        "C_AddOns", "C_Spell", "C_Timer", "CreateFrame",
        "DEFAULT_CHAT_FRAME", "Enum", "GetAddOnMetadata", "GetComboPoints",
        "GetSpellPowerCost", "GetTime", "IsStealthed", "Settings", "ShowUIPanel",
        "UIParent", "UISpecialFrames", "UnitAffectingCombat", "UnitCanAttack",
        "UnitClass", "UnitExists", "UnitIsDeadOrGhost", "UnitPower",
        "UnitPowerMax", "tinsert", "wipe",
    },
}
