local addonName, ns = ...
ns.name, ns.version = addonName, "0.1.1"
ns.modules, ns.warnings, ns.hooks = {}, {}, {}
ns.defaults = { records = true, bests = true, species = true, sessions = true,
    competitions = true, catches = false, stories = true }
ns.sessionDefaults = { minSeconds = 120, minFish = 3 }
function ns.Register(name, module)
    ns[name] = module
    ns.modules[#ns.modules + 1] = { name = name, module = module }
end
function ns.Print(message)
    local text = "|cff70cfff[ABFL]|r " .. tostring(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage(text) else print(text) end
end
function ns.Warn(key, message)
    if ns.warnings[key] then return end
    ns.warnings[key] = tostring(message)
    ns.Print("|cffff6060" .. key .. ": " .. tostring(message) .. "|r")
end
