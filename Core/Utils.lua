local addonName, ns = ...
function ns.Read(value, kind)
    return not (issecretvalue and issecretvalue(value)) and type(value) == kind
end
function ns.Number(value)
    if ns.Read(value, "number") and value == value and math.abs(value) < math.huge then return value end
end
function ns.Text(value, fallback)
    if not ns.Read(value, "string") then return fallback end
    -- User-controlled fish/spot text must not inject UI escapes or grammar slots.
    return (value:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        :gsub("|H.-|h(.-)|h", "%1"):gsub("[|{}%c]", ""))
end
function ns.Call(label, fn, ...)
    if type(fn) ~= "function" then ns.Warn(label, "unavailable; this feature is disabled"); return false end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then ns.Warn(label, a) end
    return ok, a, b, c
end
function ns.Safe(label, fn)
    return function(...)
        local ok, err = pcall(fn, ...)
        if not ok then ns.Warn(label, err) end
    end
end
function ns.Copy(value, depth)
    depth = depth or 0
    if depth > 12 then return nil end
    if ns.Read(value, "table") then
        local copy = {}
        for k, v in pairs(value) do
            if ns.Read(k, "string") or ns.Number(k) then copy[k] = ns.Copy(v, depth + 1) end
        end
        return copy
    end
    if ns.Read(value, "string") or ns.Read(value, "boolean") or ns.Number(value) then return value end
end
function ns.ID(...)
    -- Length prefixes avoid delimiter collisions without a lossy numeric hash.
    local fields = {}
    for i = 1, select("#", ...) do
        local v = select(i, ...)
        local s = v == nil and "" or tostring(v)
        fields[#fields + 1] = type(v) .. #s .. ":" .. s
    end
    return table.concat(fields)
end
function ns.Now()
    local ok, value = pcall(GetServerTime or time)
    return ok and ns.Number(value) or 0
end
function ns.Weight(weight)
    return string.format("%.2f lb", ns.Number(weight) or 0)
end
function ns.Seed(key)
    local seed = 7
    for i = 1, #key do seed = (seed * 33 + key:byte(i)) % 2147483647 end
    return seed
end
function ns.Clip(text, limit)
    if #text <= limit then return text end
    local stop = limit - 3
    while stop > 0 and text:byte(stop + 1) >= 128 and text:byte(stop + 1) < 192 do stop = stop - 1 end
    return text:sub(1, stop) .. "..."
end
function ns.RefreshStories()
    if ns.Stories then ns.Stories.memoryCache = setmetatable({}, { __mode = "k" }) end
    local sw = AutoBiographer_StoryWeaver
    if type(sw) == "table" and type(sw.Weaver) == "table" and type(sw.Weaver.Invalidate) == "function" then
        ns.Call("StoryWeaver.Weaver.Invalidate", sw.Weaver.Invalidate)
    end
end
