local addonName, ns = ...
local Source = { seenCatches = setmetatable({}, { __mode = "k" }) }
ns.Register("Source", Source)
local function Table(value) return ns.Read(value, "table") and value or {} end
local function N(value) return ns.Number(value) or 0 end
local function Name(db, id, fallback)
    return ns.Text(fallback) or ns.Text(Table(db.fishNames)[id]) or ("fish #" .. tostring(id))
end
local function Coords(where)
    if not where then return nil end
    local map, x, y = ns.Number(where.map), ns.Number(where.x), ns.Number(where.y)
    if map and map > 0 and x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
        return { MapId = map, X = x, Y = y }
    end
end
local function Entry(list, category, id, at, text, fields)
    local e = fields or {}
    e.id, e.category, e.at, e.text = id, category, ns.Number(at), text
    e.undated = not e.at or e.at <= 0
    list[#list + 1] = e
end
function Source:HasSessionBest(entry)
    local h = Table(entry.highlights)
    local ended, elapsed = ns.Number(entry.at or h.when), ns.Number(h.elapsed or entry.duration or h.duration)
    if not ended or not elapsed then return false end
    local names = {}
    if entry.spot or h.sub then names[entry.spot or h.sub] = true end
    for _, spot in ipairs(Table(h.spots)) do if ns.Read(spot.name, "string") then names[spot.name] = true end end
    local db, cdb = Table(TheFishingLogDB), Table(TheFishingLogChar)
    for key, records in pairs(Table(cdb.records)) do
        if names[Table(db.spotNames)[key]] then
            for _, rec in pairs(Table(records)) do
                local stamp = ns.Read(rec, "table") and ns.Number(rec.when)
                if stamp and stamp >= ended - elapsed and stamp <= ended then return true end
            end
        end
    end
    return false
end
function Source:Collect(scope)
    -- Copy before formatting: no reference into the source can escape into AB's saved events.
    if not ns.Read(TheFishingLogChar, "table") or not ns.Read(TheFishingLogChar.profile, "table")
        or not ns.Read(TheFishingLogDB, "table") then
        return {}
    end
    local original, account = TheFishingLogChar, TheFishingLogDB
    local profile, bests, cards, waters = original.profile, original.records, original.profile.journal, account.spots
    if scope then
        -- A catch only changes one card and one water. Do not copy the realm archive on every bobber.
        local id, key = scope.itemID, Table(scope.spot).key
        if id and key then
            cards = { [id] = Table(cards)[id] }
            bests = { [key] = { [id] = Table(Table(bests)[key])[id] } }
            waters = { [key] = Table(waters)[key] }
        end
    end
    local cdb = ns.Copy({ records = bests, profile = { journal = cards,
        bountyProgress = not scope and profile.bountyProgress,
        bountyRewardResults = not scope and profile.bountyRewardResults },
        history = not scope and original.history, bounties = not scope and original.bounties })
    local db = ns.Copy({ fishNames = account.fishNames, spotNames = account.spotNames,
        spotWhere = account.spotWhere, spots = waters })
    local p, entries = cdb.profile, {}
    local records, journal = Table(cdb.records), Table(cdb.profile.journal)
    local hasBest = {}
    for key, fish in pairs(records) do
        for id, rec in pairs(Table(fish)) do
            if type(rec) == "table" and N(rec.weight) > 0 then
                hasBest[id] = true
                local spot = ns.Text(Table(db.spotNames)[key], tostring(key))
                local name = Name(db, id, rec.name)
                Entry(entries, "bests", ns.ID("pb", key, id, rec.when, rec.weight), rec.when,
                    "Personal best: " .. name .. ", " .. ns.Weight(rec.weight) .. " at " .. spot
                    .. (rec.specimen and " (rare specimen)." or "."),
                    { fish = name, weight = rec.weight, specimen = rec.specimen, spot = spot,
                        coordinates = Coords(Table(db.spotWhere)[key]) })
            end
        end
    end
    for id, j in pairs(journal) do
        if type(j) == "table" then
            local first, name = Table(j.firstCatch), Name(db, id)
            local spot = ns.Text(first.name)
            Entry(entries, "species", ns.ID("species", id), first.at,
                "Collected the " .. name .. " fishing card" .. (spot and (" at " .. spot) or "") .. ".",
                { fish = name, spot = spot, coordinates = Coords(first) })
            if not hasBest[id] and N(j.b) > 0 then
                Entry(entries, "bests", ns.ID("journal-best", id, j.b), nil,
                    "Saved journal best: " .. name .. ", " .. ns.Weight(j.b) .. ".",
                    { fish = name, weight = j.b })
            end
            -- The journal stores the best specimen, not a dated specimen archive.
            if N(j.s) > 0 then
                Entry(entries, "bests", ns.ID("specimen-best", id, j.s), nil,
                    "Rare specimen best: " .. name .. ", " .. ns.Weight(j.s) .. ".",
                    { fish = name, weight = j.s, specimen = true })
            end
        end
    end
    for key, spot in pairs(Table(db.spots)) do
        if type(spot) == "table" then
            local maximum, leaders = 0, 0
            for _, rec in pairs(Table(spot.fish)) do
                if type(rec) == "table" then
                    if N(rec.w) > maximum then maximum, leaders = N(rec.w), 1
                    elseif N(rec.w) == maximum then leaders = leaders + 1 end
                end
            end
            for _, scope in ipairs({ "fish", "season" }) do
                for id, rec in pairs(Table(spot[scope])) do
                    if type(rec) == "table" and N(rec.w) > 0 then
                        local mf = TheFishingLog
                        local ok, mine = ns.Call("TheFishingLog.IsMe", mf and mf.IsMe, mf, rec.h)
                        if ok and mine == true then
                            local name = Name(db, id)
                            local where = ns.Text(Table(db.spotNames)[key], tostring(key))
                            local crown = scope == "fish" and rec.w == maximum and leaders == 1
                            Entry(entries, "records", ns.ID("record", scope, key, id, rec.t, rec.w,
                                scope == "season" and spot.seasonID or nil), rec.t,
                                (scope == "fish" and "All-time" or "Season") .. " spot record: " .. name .. ", "
                                .. ns.Weight(rec.w) .. " at " .. where .. (crown and "; King of the Spot." or "."),
                                { fish = name, weight = rec.w, spot = where, king = crown,
                                    record = scope, specimen = rec.s, coordinates = Coords(Table(db.spotWhere)[key]) })
                        end
                    end
                end
            end
        end
    end
    local occurrences = {}
    for _, h in ipairs(Table(cdb.history)) do
        if type(h) == "table" then
            -- Summary fields can settle after Stop. Identity uses only immutable origin fields.
            local origin = ns.ID("history", h.when, h.solo, h.season, h.spot, h.sub, h.mode, h.host)
            occurrences[origin] = (occurrences[origin] or 0) + 1
            local id = ns.ID(origin, occurrences[origin])
            local spot = ns.Text(h.sub, "unknown waters")
            if h.season then
                Entry(entries, "sessions", id, h.when, "Fishing season " .. tostring(h.season) .. " ended: "
                    .. N(h.xp) .. " XP, " .. N(h.records) .. " records and " .. N(h.kings) .. " crowns.",
                    { kind = "season", highlights = h })
            elseif h.solo then
                if N(h.count) > 0 or N(h.finds) > 0 then
                    local text = "Session at " .. spot .. ": " .. N(h.count) .. " fish in " .. N(h.duration)
                        .. " seconds; " .. N(h.specimens) .. " specimens"
                    if N(h.biggest) > 0 then text = text .. "; largest " .. Name(db, 0, h.biggestName) .. " " .. ns.Weight(h.biggest) end
                    Entry(entries, "sessions", id, h.when, text .. ".",
                        { spot = spot, zone = ns.Text(h.zone), fish = ns.Text(h.biggestName), weight = h.biggest,
                            count = h.count, specimens = h.specimens, duration = h.duration, highlights = h,
                            personalBest = self:HasSessionBest({ at = h.when, spot = h.sub, duration = h.duration, highlights = h }) })
                end
            elseif h.mode then
                Entry(entries, "competitions", id, h.when, "Fishing match (" .. ns.Text(h.mode, "unknown") .. ") at "
                    .. spot .. ": place " .. N(h.place) .. " of " .. N(h.players) .. ", " .. N(h.count) .. " fish.",
                    { spot = spot, place = h.place, players = h.players, mode = h.mode, highlights = h })
            end
        end
    end
    local spans = { day = 86400, week = 604800, month = 2419200 }
    for kind, span in pairs(spans) do
        local held = {}
        for period, score in pairs(Table(Table(cdb.bounties)[kind])) do held[period] = score end
        for period, progress in pairs(Table(Table(p.bountyProgress)[kind])) do
            if type(progress) == "table" then held[period] = progress.score end
        end
        for period, score in pairs(held) do
            -- Only ended periods are summaries; a score changing each catch is not a story beat.
            if ns.Number(period) and N(score) > 0 and (period + 1) * span <= ns.Now() then
                Entry(entries, "competitions", ns.ID("bounty-summary", kind, period), (period + 1) * span,
                    "Ended " .. kind .. " fishing bounty: saved score " .. tostring(score) .. " (not a certified placing).",
                    { bounty = kind, period = period, score = score })
            end
        end
        local result = Table(Table(p.bountyRewardResults)[kind])
        if result.period then
            Entry(entries, "competitions", ns.ID("bounty-result", kind, result.period), result.at,
                "Locally settled " .. kind .. " fishing bounty: place " .. N(result.place) .. ", score "
                .. N(result.score) .. ", " .. N(result.xp) .. " XP.",
                { bounty = kind, period = result.period, place = result.place, score = result.score })
        end
    end
    return entries
end
function Source:Sync(live, scope)
    if not ns.ready then return end
    local entries = self:Collect(scope)
    if live then for _, entry in ipairs(live) do entries[#entries + 1] = entry end end
    self.pending = self.pending or {}
    for _, entry in ipairs(entries) do self.pending[#self.pending + 1] = entry end
    if self.queued then return end
    self.queued = true
    if C_Timer and type(C_Timer.After) == "function" then
        local batch = self.pending
        local ok = ns.Call("catch coalescing timer", C_Timer.After, 0.2, ns.Safe("catch coalescing", function()
            if self.pending == batch then self:Flush() end
        end))
        if not ok then self:Flush() end
    else self:Flush() end
end
function Source:Flush()
    local entries = self.pending
    self.pending, self.queued = nil, false
    if entries and ns.ready then ns.Writer:Sync(false, entries) end
end
function Source:CancelPending()
    self.pending, self.queued = nil, false
end
function Source:Catch(c)
    if not ns.Read(c, "table") or self.seenCatches[c] then return end
    self.seenCatches[c] = true
    c = ns.Copy(c)
    if not c or c.test or c.junk then return end
    local live, spot = {}, Table(c.spot)
    local id = ns.Number(c.itemID)
    if not id and ns.Read(c.link, "string") then id = tonumber(string.match(c.link, "|Hitem:(%d+)")) end
    if not id then return end
    c.itemID = id
    local signature = ns.ID("catch", id, c.at, c.weight, spot.key)
    if ns.db.filters.catches or (c.specimen and ns.db.filters.bests) then
        ns.character.serial = ns.character.serial + 1
        local name = ns.Text(c.name, "fish #" .. id)
        local where = ns.Text(spot.name, "unknown waters")
        Entry(live, c.specimen and "bests" or "catches", ns.ID(signature, ns.character.serial), c.at,
            (c.specimen and "Reeled in a rare specimen: " or "Caught ") .. name .. ", " .. ns.Weight(c.weight)
            .. " at " .. where .. ".", { fish = name, weight = c.weight, spot = where,
                zone = ns.Text(c.zone), specimen = c.specimen, coordinates = Coords({ map = spot.mapID, x = spot.x, y = spot.y }) })
    end
    self:Sync(live, c)
end
function Source:OnInit()
    local mf = TheFishingLog
    if type(mf) ~= "table" or mf.inert then ns.Warn("TheFishingLog", "active namespace unavailable"); return end
    for event, callback in pairs({
        TFL_CATCH = function(_, c) self:Catch(c) end,
        TFL_MATCH_FINISHED = function() self:Sync() end,
        TFL_LOGIN = function() self:Sync() end,
    }) do
        local ok = ns.Call("TheFishingLog.On " .. event, mf.On, mf, event, ns.Safe(event, callback))
        ns.hooks[event] = ok
    end
    for _, target in ipairs({ "CheckSpotRecord", "StopSession", "CheckBountyRewards" }) do
        local callback
        if target == "CheckSpotRecord" then
            callback = function(_, c)
                c = ns.Copy(c)
                if type(c) == "table" and not c.test and (c.recordAllTime or c.recordSeason) then self:Sync(nil, c) end
            end
        elseif target == "CheckBountyRewards" then
            local previous = ""
            callback = function()
                local results = Table(Table(Table(mf.cdb).profile).bountyRewardResults)
                local fields = {}
                for _, kind in ipairs({ "day", "week", "month" }) do
                    local r = results and results[kind]
                    fields[#fields + 1] = ns.ID(kind, r and r.period, r and r.at)
                end
                local signature = table.concat(fields)
                if signature ~= previous then previous = signature; self:Sync() end
            end
        else callback = function() self:Sync() end end
        if type(mf[target]) == "function" then
            ns.hooks[target] = ns.Call("hook " .. target, hooksecurefunc, mf, target, ns.Safe(target, callback))
        else ns.Warn("hook " .. target, "missing; historical sync is still available") end
    end
    -- Logout cannot wait for a timer; TFL's session finalizer has already run.
    ns.Call("logout fishing flush", mf.On, mf, "PLAYER_LOGOUT", ns.Safe("logout fishing flush", function() self:Flush() end))
end
