std = "lua51"
max_line_length = false
exclude_files = { ".luarocks", "lua_modules" }

files["tests"] = {
    std = "+busted",
    globals = { "assert" },
}

files["Roguenator"] = {
    globals = {
        "RoguenatorDB",
        "SLASH_ROGUENATOR1", "SLASH_ROGUENATOR2", "SlashCmdList",
    },
    read_globals = {
        "C_AddOns", "C_Spell", "C_Timer", "ColorPickerFrame", "CreateFrame",
        "DEFAULT_CHAT_FRAME", "Enum", "GetAddOnMetadata", "GetBuildInfo", "GetComboPoints",
        "GetSpellPowerCost", "GetTime", "HideUIPanel", "IsStealthed", "Settings",
        "SettingsPanel", "ShowUIPanel", "geterrorhandler", "issecretvalue",
        "UIParent", "UISpecialFrames", "UnitAffectingCombat", "UnitCanAttack",
        "UnitClass", "UnitExists", "UnitIsDeadOrGhost", "UnitPower",
        "UnitPowerMax", "tinsert", "wipe",
    },
}
