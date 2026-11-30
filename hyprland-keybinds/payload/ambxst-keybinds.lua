-- Load before your bind modules and call finish() after them.
local keybinds = {}
local config = os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")
local state_path = config .. "/hypr/ambxst-keybinds-state.lua"
local bind = hl.bind
local captured = {}
local modifiers = { "SHIFT", "CAPS", "CTRL", "ALT", "MOD2", "MOD3", "SUPER", "MOD5" }
local aliases = { CONTROL = "CTRL", WIN = "SUPER", LOGO = "SUPER", META = "SUPER",
                  MOD1 = "ALT", MOD4 = "SUPER" }

local function normalize(keys)
    if type(keys) ~= "string" then return end
    local parts = {}
    for part in (keys .. "+"):gmatch("(.-)%+") do
        parts[#parts + 1] = part:match("^%s*(.-)%s*$"):upper()
    end
    local key = table.remove(parts)
    if not key:match("^[A-Z0-9_:%-]+$") then return end
    local seen, ordered = {}, {}
    for _, part in ipairs(parts) do seen[aliases[part] or part] = true end
    for _, mod in ipairs(modifiers) do
        if seen[mod] then
            ordered[#ordered + 1] = mod
            seen[mod] = nil
        end
    end
    if next(seen) then return end
    ordered[#ordered + 1] = key
    return table.concat(ordered, " + ")
end

local function copy_options(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, item in pairs(value) do copy[key] = copy_options(item) end
    return copy
end

hl.bind = function(keys, action, opts)
    local handle = bind(keys, action, opts)
    local chord = captured and normalize(keys)
    if chord and handle then
        local entries = captured[chord] or {}
        entries[#entries + 1] = { handle = handle, action = action, opts = copy_options(opts) }
        captured[chord] = entries
    end
    return handle
end

local function registration_keys(chord)
    return chord:gsub("([A-Z]+):(%d+)$", function(prefix, number)
        return prefix:lower() .. ":" .. number
    end):gsub("MOUSE_([A-Z]+)$", function(direction)
        return "mouse_" .. direction:lower()
    end)
end

local function action_for(kind, value)
    if kind == "command" then return hl.dsp.exec_cmd(value) end
    if kind == "close" then return hl.dsp.window.close() end
    if kind == "float" then return hl.dsp.window.float({ action = "toggle" }) end
    if kind == "workspace" then return hl.dsp.focus({ workspace = value }) end
    if kind == "move_workspace" then return hl.dsp.window.move({ workspace = value }) end
    if kind == "special" then return hl.dsp.workspace.toggle_special(value) end
end

function keybinds.finish()
    local entries_by_chord = captured
    if not entries_by_chord then return end
    captured = nil
    hl.bind = bind
    local state = { revision = "-", overrides = {}, created = {} }
    local file = io.open(state_path, "r")
    if file then
        file:close()
        local chunk = assert(loadfile(state_path, "t", {}))
        state = chunk()
    end

    local editable = {}
    local function expose(chord, kind, id)
        editable[#editable + 1] = table.concat({ chord, kind, id }, "\t")
    end

    local launcher = "SUPER + K"
    if not entries_by_chord[launcher] then
        bind(launcher, hl.dsp.exec_cmd("ambxst run keybinds"), { description = "Hyprland keybinds", locked = true })
        entries_by_chord[launcher] = {}
    end

    -- Keep ordering and callbacks for existing entries that have no override.
    -- An override is applied only while both its source and destination are unambiguous.
    local claimed = {}
    for _, chord in pairs(state.overrides) do claimed[chord] = (claimed[chord] or 0) + 1 end
    for _, record in pairs(state.created) do
        claimed[record.chord] = (claimed[record.chord] or 0) + 1
    end
    for chord, entries in pairs(entries_by_chord) do
        local entry = entries[1]
        if #entries == 1 and chord ~= launcher and entry.handle:is_enabled()
            and (entry.handle.submap == "" or entry.handle.submap == "reset") then
            local target = state.overrides[chord]
            local effective = chord
            if target and not entries_by_chord[target] and claimed[target] == 1
                and bind(registration_keys(target), entry.action, entry.opts) then
                entry.handle:remove()
                effective = target
            end
            expose(effective, "existing", chord)
        end
    end
    for id, record in pairs(state.created) do
        if not entries_by_chord[record.chord] and claimed[record.chord] == 1
            and bind(registration_keys(record.chord), action_for(record.kind, record.value),
                     { description = record.description }) then
            expose(record.chord, "created", id)
        end
    end

    -- Read through hyprctl repl. Only stable identities are exported, never callbacks.
    table.sort(editable)
    _G.ambxst_keybinds_status = table.concat({ state.revision, table.concat(editable, "\n") }, "\n")
end

return keybinds
