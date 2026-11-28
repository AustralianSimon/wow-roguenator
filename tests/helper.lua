-- Load an addon file the way the client does: with (addonName, ns) varargs.
local helper = {}

function helper.load(file, ns)
    ns = ns or {}
    local chunk = assert(loadfile("Roguenator/" .. file .. ".lua"))
    chunk("Roguenator", ns)
    return ns
end

return helper
