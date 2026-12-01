-- Minimal busted-compatible runner for environments without busted.
-- Usage (from the repo root):  lua tests/run.lua
-- With busted installed, `busted tests` runs the same spec files.

local results = { passed = 0, failed = 0, failures = {} }
local stack, befores = {}, {}

local function fmt(v)
    if type(v) == "string" then return string.format("%q", v) end
    return tostring(v)
end

local function fail(msg) error(msg, 3) end

assert = setmetatable({}, { __call = function(_, v, msg, ...)
    if not v then error(msg or "assertion failed!", 2) end
    return v, msg, ...
end })
assert.are = {
    equal = function(e, a) if e ~= a then fail("expected " .. fmt(e) .. ", got " .. fmt(a)) end end,
    same = function(e, a)
        for k, v in pairs(e) do if a[k] ~= v then fail("key " .. fmt(k) .. ": expected " .. fmt(v) .. ", got " .. fmt(a[k])) end end
        for k, v in pairs(a) do if e[k] == nil then fail("unexpected key " .. fmt(k) .. " = " .. fmt(v)) end end
    end,
}
assert.equal = assert.are.equal
assert.same = assert.are.same
assert.is_true = function(v) if v ~= true then fail("expected true, got " .. fmt(v)) end end
assert.is_false = function(v) if v ~= false then fail("expected false, got " .. fmt(v)) end end
assert.is_nil = function(v) if v ~= nil then fail("expected nil, got " .. fmt(v)) end end
assert.is_not_nil = function(v) if v == nil then fail("expected a value, got nil") end end
assert.near = function(e, a, tol)
    if type(a) ~= "number" or math.abs(e - a) > tol then
        fail("expected " .. fmt(e) .. " +/- " .. tol .. ", got " .. fmt(a))
    end
end
assert.is_near = assert.near

function describe(name, fn)
    table.insert(stack, name)
    table.insert(befores, false)
    fn()
    table.remove(befores)
    table.remove(stack)
end

function before_each(fn) befores[#befores] = fn end

function it(name, fn)
    for _, b in ipairs(befores) do if b then b() end end
    local ok, err = pcall(fn)
    local full = table.concat(stack, " > ") .. " > " .. name
    if ok then
        results.passed = results.passed + 1
    else
        results.failed = results.failed + 1
        table.insert(results.failures, full .. "\n    " .. tostring(err))
    end
end

local specs = {
    "tests/tick_tracker_spec.lua",
    "tests/countdown_spec.lua",
    "tests/abilities_spec.lua",
    "tests/addon_smoke_spec.lua",
    "tests/attach_bar_spec.lua",
}
for _, path in ipairs(specs) do dofile(path) end

for _, f in ipairs(results.failures) do print("FAIL " .. f) end
print(string.format("%d passed, %d failed", results.passed, results.failed))
os.exit(results.failed == 0 and 0 or 1)
