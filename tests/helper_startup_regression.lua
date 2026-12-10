local module_path = assert(arg[1], "usage: lua helper_startup_regression.lua <module> <temporary-directory>")
local user_dir = assert(arg[2], "temporary directory required")
local separator = package.config:sub(1, 1)
local function path(name) return user_dir .. separator .. name end

-- An installed helper and missing heartbeat caused the original processor to
-- synchronously invoke a shell. Model a launcher that never becomes available.
for _, name in ipairs({ "cloud_pinyin_async_helper.exe", "cloud_pinyin_async_helper" }) do
    local helper = assert(io.open(path(name), "wb"))
    helper:close()
end
os.remove(path("cloud_pinyin_async.heartbeat"))
os.execute = function() error("input method attempted to wait for a process") end
rime_api = { get_user_data_dir = function() return user_dir end }
log = { error = function() end, info = function() end }
Memory = function() return { disconnect = function() end } end

local notifier = { connect = function() return { disconnect = function() end } end }
local properties = {}
local context = {
    input = "",
    caret_pos = 0,
    update_notifier = notifier,
    select_notifier = notifier,
    commit_notifier = notifier,
    has_menu = function() return false end,
    set_property = function(_, name, value) properties[name] = value end,
    get_property = function(_, name) return properties[name] or "" end,
}
local config = { get_int = function() return nil end, get_bool = function() return nil end }
local env = { engine = { context = context, schema = { config = config } } }
local cloud = assert(dofile(module_path))
cloud.processor.init(env)
assert(properties.cloud_pinyin_async_request and properties.cloud_pinyin_async_request ~= "",
    "initialization must schedule the current context")
assert(cloud.processor.func({ repr = function() return "a" end }, env) == 2,
    "local input must remain available while the helper is stopped")
assert(io.open(path("cloud_pinyin_async.request"), "rb")):close()
cloud.processor.fini(env)
print("helper startup regression: PASS")
