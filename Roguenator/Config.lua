-- Config: slash commands (/roguenator, /rgn).

local _, ns = ...

local function Help()
    ns:Print("commands:")
    ns:Print("  /rgn config  - open settings")
    ns:Print("  /rgn markers  - choose the abilities marked on the energy bar")
    ns:Print("  /rgn attach  - put the markers on the bar under the mouse (EllesmereUI)")
    ns:Print("  /rgn attach auto | <FrameName>  - auto-detect, or name the bar")
    ns:Print("  /rgn detach  - stop drawing markers on that bar")
    ns:Print("  /rgn lock | unlock  - lock or move the frames")
    ns:Print("  /rgn reset  - reset frame positions")
end

SLASH_ROGUENATOR1 = "/roguenator"
SLASH_ROGUENATOR2 = "/rgn"
SlashCmdList.ROGUENATOR = function(msg)
    if not ns.enabled then
        ns:Print("only active on Rogues.")
        return
    end
    local cmd = string.lower(string.match(msg or "", "^%s*(%S*)") or "")
    if cmd == "" or cmd == "config" or cmd == "options" then
        ns.Options:Open()
    elseif cmd == "markers" then
        ns.Options:Open(ns.Options.TAB_MARKERS)
    elseif cmd == "attach" then
        -- Frame names are case-sensitive: take the argument as typed.
        local arg = string.match(msg or "", "^%s*%S+%s+(%S+)") or ""
        if arg == "" then
            ns.AttachBar:PickUnderMouse()
        elseif string.lower(arg) == "auto" then
            ns.AttachBar:Use("")
        elseif string.lower(arg) == "status" then
            ns:Print(ns.AttachBar:Status())
        else
            ns.AttachBar:Use(arg)
        end
    elseif cmd == "detach" then
        ns.AttachBar:Disable()
    elseif cmd == "lock" then
        ns:SetLocked(true)
        ns:Print("frames locked.")
    elseif cmd == "unlock" then
        ns:SetLocked(false)
        ns:Print("frames unlocked: drag to move, /rgn lock when done.")
    elseif cmd == "reset" then
        ns:ResetPositions()
        ns:Print("positions reset.")
    else
        Help()
    end
end
