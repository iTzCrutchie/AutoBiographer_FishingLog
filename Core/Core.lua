local addonName, ns = ...
local function Initialize()
    if ns.ready then return end
    if type(AutoBiographer_FishingLogDB) ~= "table" then AutoBiographer_FishingLogDB = {} end
    local db = AutoBiographer_FishingLogDB
    if db.version and db.version ~= 1 then error("unsupported bridge database version; keeping saved data intact") end
    db.version = 1
    if type(db.quietLogin) ~= "boolean" then db.quietLogin = false end
    if type(db.filters) ~= "table" then db.filters = {} end
    if type(db.characters) ~= "table" then db.characters = {} end
    if type(db.sessions) ~= "table" then db.sessions = {} end
    for key, value in pairs(ns.sessionDefaults) do
        local saved = ns.Number(db.sessions[key])
        db.sessions[key] = saved and math.max(0, math.floor(saved)) or value
    end
    for key, enabled in pairs(ns.defaults) do if type(db.filters[key]) ~= "boolean" then db.filters[key] = enabled end end
    local ok, player = pcall(UnitName, "player")
    player = ok and ns.Text(player, "Unknown") or "Unknown"
    local realmOK, realm = pcall(GetRealmName or function() return "Unknown" end)
    realm = realmOK and ns.Text(realm, "Unknown") or "Unknown"
    local key = ns.ID(realm, player)
    if type(db.characters[key]) ~= "table" then db.characters[key] = {} end
    local character = db.characters[key]
    if type(character.synced) ~= "table" then character.synced = {} end
    character.serial = ns.Number(character.serial) or 0
    character.count = 0
    for _ in pairs(character.synced) do character.count = character.count + 1 end
    ns.db, ns.character = db, character
    for _, registered in ipairs(ns.modules) do
        if registered.module.OnInit then
            local success, err = pcall(registered.module.OnInit, registered.module)
            if success then
                if not db.quietLogin then ns.Print("|cff60dd80" .. registered.name .. " loaded.|r") end
            else ns.Warn(registered.name, err) end
        end
    end
    ns.ready = true
    if not db.quietLogin then ns.Print("|cff60dd80Loaded v" .. ns.version .. ". /abfl status|r") end
end
local function Status()
    for _, dependency in ipairs({ "AutoBiographer", "AutoBiographer_StoryWeaver", "TheFishingLog" }) do
        local optional = dependency == "AutoBiographer_StoryWeaver"
        local getter = C_AddOns and C_AddOns.GetAddOnMetadata or GetAddOnMetadata
        if optional and type(AutoBiographer_StoryWeaver) ~= "table" then
            ns.Print(dependency .. ": not installed (optional)")
        else
            local ok, version = ns.Call("addon metadata", getter, dependency, "Version")
            ns.Print(dependency .. ": " .. (ok and ns.Text(version, "unknown version") or "unavailable"))
        end
    end
    local count = 0
    for _ in pairs(ns.character.synced) do count = count + 1 end
    ns.Print("Synced entries (this character): " .. ns.Writer:OwnedCount() .. " (" .. count .. " source IDs)")
    for _, name in ipairs({ "TFL_CATCH", "TFL_MATCH_FINISHED", "TFL_LOGIN", "CheckSpotRecord", "StopSession", "CheckBountyRewards", "StoryWeaver", "CampfireMemories" }) do
        ns.Print(name .. ": " .. (ns.hooks[name] and "active" or "unavailable"))
    end
    if AutoBiographer_StoryWeaver and AutoBiographer_StoryWeaver.Disabled then ns.Print("StoryWeaver is disabled by its own compatibility check.") end
    for key, message in pairs(ns.warnings) do ns.Print("Warning: " .. key .. ": " .. message) end
end
local function Config(rest)
    local key, value = rest:match("^(%S+)%s*(%S*)$")
    if key == "quiet" or key == "quietlogin" then
        if value ~= "" and value ~= "on" and value ~= "off" then ns.Print("Use /abfl config quiet <on|off>."); return end
        ns.db.quietLogin = value == "" and not ns.db.quietLogin or value == "on"
        if ns.Options then ns.Options:Refresh() end
        ns.Print("Quiet login: " .. (ns.db.quietLogin and "on" or "off"))
        return
    end
    local threshold = ({ minseconds = "minSeconds", minfish = "minFish" })[key]
    if threshold then
        local number = tonumber(value)
        if not ns.Number(number) or number < 0 or number ~= math.floor(number) then
            ns.Print("Use /abfl config " .. key .. " <nonnegative integer>."); return
        end
        ns.db.sessions[threshold] = number
        ns.RefreshStories()
        ns.Print(key .. ": " .. number)
        return
    end
    if key and ns.defaults[key] ~= nil then
        if value == "on" or value == "off" or value == "" then
            if value == "" then ns.db.filters[key] = not ns.db.filters[key]
            else ns.db.filters[key] = value == "on" end
            ns.RefreshStories()
            if ns.Options then ns.Options:Refresh() end
        else ns.Print("Use /abfl config <filter> <on|off>."); return end
    elseif key then ns.Print("Unknown filter: " .. key) end
    for _, filter in ipairs({ "records", "bests", "species", "sessions", "competitions", "catches", "stories" }) do
        ns.Print(filter .. ": " .. (ns.db.filters[filter] and "on" or "off"))
    end
    ns.Print("/abfl config <filter> [on|off]; omitted value toggles. Re-enable then /abfl sync to backfill.")
    ns.Print("Session minimum: " .. ns.db.sessions.minSeconds .. " seconds and " .. ns.db.sessions.minFish
        .. " fish. /abfl config minseconds <n> | minfish <n>")
    ns.Print("Quiet login: " .. (ns.db.quietLogin and "on" or "off") .. ". /abfl config quiet <on|off>")
end
local function Command(input)
    if not ns.ready then ns.Print("Still initializing. Try after login."); return end
    local command, rest = (input or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "" or command == "status" then Status()
    elseif command == "dryrun" then ns.Writer:Sync(true)
    elseif command == "sync" then ns.Print("Imported " .. ns.Writer:Sync(false) .. " new entries.")
    elseif command == "rewrite" then
        ns.Print("Rewrote " .. ns.Writer:Rewrite() .. " existing fishing entries. Use /reload if AutoBiographer caches old memories.")
    elseif command == "purge" then
        if rest == "confirm" then
            ns.Print("Removed " .. ns.Writer:Purge() .. " fishing entries and cleared this character's sync map. Use /reload if memories are cached.")
        else ns.Print(ns.Writer:OwnedCount() .. " synced Fishing Log entries. Run /abfl purge confirm to remove them.") end
    elseif command == "preview" then ns.Stories:Preview()
    elseif command == "config" then Config(rest)
    else ns.Print("/abfl status | dryrun | sync | rewrite | purge [confirm] | preview | config") end
end
SLASH_ABFL1 = "/abfl"
SlashCmdList.ABFL = ns.Safe("slash command", Command)
local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", ns.Safe("lifecycle", function(_, event, name)
    if event == "ADDON_LOADED" and name == addonName then
        -- Dependency files have loaded, but their PLAYER_LOGIN work may still be pending.
        ns.loaded = true
    elseif event == "PLAYER_LOGIN" then
        local ok, err = pcall(Initialize)
        if not ok then ns.Warn("initialization", err); return end
        local function Backfill() if not ns.cancelLoginSync then ns.Writer:Sync(false) end end
        if C_Timer and type(C_Timer.After) == "function" then
            ns.Call("login backfill timer", C_Timer.After, 1, ns.Safe("login backfill", Backfill))
        else ns.Safe("login backfill", Backfill)() end
    end
end))
