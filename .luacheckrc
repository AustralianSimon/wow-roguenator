std = "lua51"
max_line_length = false
exclude_files = { ".luarocks", "lua_modules" }
-- WoW method handlers (function X:Foo()) and script callbacks routinely
-- ignore the implicit self, so don't warn about it being unused.
self = false

files["tests"] = {
    std = "+busted",
    globals = { "assert" },
}

-- tests/run.lua is a tiny busted stand-in, so it has to define the
-- busted globals that std "+busted" marks read-only.
files["tests/run.lua"] = {
    ignore = { "121" },
}

files["Roguenator"] = {
    -- SetScript callbacks take the frame as "self", shadowing the method's self.
    ignore = { "432/self" },
    globals = {
        -- Legacy (pre-10.2.5) colour picker API is configured by assigning fields.
        "ColorPickerFrame",
        "RoguenatorDB",
        "SLASH_ROGUENATOR1", "SLASH_ROGUENATOR2", "SlashCmdList",
    },
    read_globals = {
        "C_AddOns", "C_Spell", "C_Timer", "CreateFrame",
        "DEFAULT_CHAT_FRAME", "Enum", "GetAddOnMetadata", "GetBuildInfo", "GetComboPoints",
        "GetSpellPowerCost", "GetTime", "HideUIPanel", "IsStealthed", "Settings",
        "SettingsPanel", "ShowUIPanel", "geterrorhandler", "issecretvalue",
        "UIParent", "UISpecialFrames", "UnitAffectingCombat", "UnitCanAttack",
        "UnitClass", "UnitExists", "UnitIsDeadOrGhost", "UnitPower",
        "UnitPowerMax", "tinsert", "wipe",
    },
}
