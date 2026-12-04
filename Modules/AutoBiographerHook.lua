local addonName, ns = ...
local Writer = {}
ns.Register("Writer", Writer)
local function N(n) return ns.Number(n) or 0 end
local function T(t) return ns.Read(t, "table") and t or {} end
function Writer:Duration(seconds)
    seconds = math.max(0, N(seconds))
    if seconds < 60 then return "under a minute" end
    local minutes = math.floor(seconds / 60)
    if minutes == 1 then return "a minute" end
    if minutes < 60 then return minutes .. " minutes" end
    if minutes == 60 then return "an hour" end
    if minutes < 75 then return "just over an hour" end
    if minutes < 105 then return "about an hour and a half" end
    local hours = math.floor(minutes / 60)
    if minutes % 60 < 15 then return (minutes % 60 == 0 and "" or "just over ") .. hours .. " hours" end
    return (hours == 1 and "an hour" or (hours .. " hours")) .. " and " .. (minutes % 60) .. " minutes"
end
function Writer:Kind(entry)
    if entry.kind then return entry.kind end
    -- Older bridge events already carry structured facts; text is used only to distinguish best variants.
    local text = ns.Text(entry.text, "")
    if entry.category == "sessions" then return T(entry.highlights).season and "season" or ((entry.duration or entry.count or T(entry.highlights).solo) and "session" or "season") end
    if entry.category == "records" then return "record" end
    if entry.bounty then return "bounty" end
    if entry.category == "competitions" then return "match" end
    if entry.category == "species" then return "species" end
    if entry.category == "catches" then return "catch" end
    if text:find("^Rare specimen best:") then return "specimenBest" end
    if text:find("^Reeled in a rare specimen:") then return "specimen" end
    return "personal"
end
function Writer:Eligible(entry)
    if self:Kind(entry) ~= "session" then return true end
    local h = T(entry.highlights)
    local records = T(h.recordStats)
    if N(entry.specimens or h.specimens) > 0 or entry.personalBest or h.personalBest
        or N(h.personalBests) > 0 or N(records.all) > 0 or N(records.season) > 0 then return true end
    local settings = ns.db.sessions
    if N(entry.duration or h.duration) >= settings.minSeconds and N(entry.count or h.count) >= settings.minFish then return true end
    return ns.Source:HasSessionBest(entry)
end
local prose = {
    session = {
        "Spent {duration} casting{where}, bringing in {haul}{best}.",
        "I fished{where} for {duration} and came away with {haul}{best}.",
        "After {duration} with my line in the water{where}, I had {haul}{best}.",
        "Put in {duration} fishing{where}, with {haul} to show for it{best}.",
        "My fishing stop{where} lasted {duration} and brought in {haul}{best}.",
        "I kept casting{where} for {duration}, landing {haul}{best}.",
    },
    personal = {
        "Landed {prize}{where}, my best of that fish yet.",
        "My {prize}{where} set a new personal best.",
        "Pulled in {prize}{where} and raised my own mark.",
        "I had a personal best to bring back: {prize}{where}.",
        "It was {prize}{where} that beat my previous best.",
        "Caught {prize}{where}, heavier than my earlier catches of that fish.",
    },
    specimen = {
        "Reeled in {prize}{where}, a rare specimen worth a second look.",
        "A rare catch came up on my line{where}: {prize}.",
        "I landed {prize}{where}, one of the rare specimens.",
        "My catch{where} included a rare specimen, {prize}.",
        "Brought in {prize}{where}, a rare fish to remember.",
        "There was a rare specimen on the end of my line{where}: {prize}.",
    },
    specimenBest = {
        "My best rare specimen was {prize}{where}.",
        "Among my rare catches{where}, {prize} was my best.",
        "I count {prize}{where} as my best specimen of that fish.",
        "The rare specimen that set my mark was {prize}{where}.",
        "My specimen record belongs to {prize}{where}.",
        "It was {prize}{where} that set my specimen mark.",
    },
    record = {
        "Landed {prize}{where}, heavy enough to take {record}.",
        "My {prize}{where} took {record}.",
        "I pulled in {prize}{where} and put my name on {record}.",
        "Caught {prize}{where}, setting {record} for that fish.",
        "It took {prize}{where} to put me on {record} board.",
        "I had a record catch to bring back: {prize}{where}, taking {record}.",
    },
    bounty = {
        "I fished the {bounty} bounty and {result}.",
        "My {bounty} fishing bounty ended with {resultNoun}.",
        "When the {bounty} bounty closed, I {result}.",
        "I came away from the {bounty} fishing bounty with {resultNoun}.",
        "The {bounty} bounty gave me a reason to cast, and I {result}.",
        "I kept my line busy for the {bounty} bounty and {result}.",
    },
    match = {
        "I entered a fishing match{where} and {matchResult}.",
        "My fishing match{where} ended with {matchNoun}.",
        "I cast alongside the other anglers{where} and {matchResult}.",
        "There was a fishing match{where}, and I {matchResult}.",
        "I came away from the fishing match{where} with {matchNoun}.",
        "I put my catch up against the other anglers{where} and {matchResult}.",
    },
    species = {
        "Caught my first {fish}{where} and added its card to my journal.",
        "A {fish}{where} gave me a new card for my fishing journal.",
        "I added {fish} to my collection after a catch{where}.",
        "My first {fish} came to the line{where}, filling another card.",
        "I had a new fish to put in the journal: {fish}{where}.",
        "Brought in my first {fish}{where} and kept its card.",
    },
    catch = {
        "Reeled in {prize}{where} while I was fishing.", "My line brought up {prize}{where}.",
        "I pulled {prize} from the water{where}.", "Caught {prize}{where} while I had my line out.",
        "I brought in {prize}{where} on my line.", "Another catch for the day: {prize}{where}.",
    },
    season = {
        "I closed another fishing season with {seasonResult}.", "Another season on the water ended with {seasonResult}.",
        "My fishing season came to a close with {seasonResult}.", "I finished the fishing season with {seasonResult}.",
        "The season turned, leaving me with {seasonResult} from my fishing.", "I put away the season's fishing notes with {seasonResult}.",
    },
}
local function Place(number)
    local n = math.floor(N(number))
    local named = { "first", "second", "third", "fourth", "fifth", "sixth", "seventh", "eighth", "ninth", "tenth" }
    if named[n] then return named[n] end
    local suffix = ({[1]="st",[2]="nd",[3]="rd"})[n % 10] or "th"
    if n % 100 >= 11 and n % 100 <= 13 then suffix = "th" end
    return n .. suffix
end
function Writer:Describe(entry, variation, compact)
    local kind, h = self:Kind(entry), T(entry.highlights)
    local fish = ns.Text(entry.fish or h.biggestName, "fish")
    if fish:find("^fish #%d") then fish = "fish" end
    local spot = ns.Text(entry.spot or entry.zone)
    if spot and (spot:find("^a%d+$") or spot == "unknown waters") then spot = nil end
    if compact then fish = ns.Clip(fish, 48); spot = spot and ns.Clip(spot, 35) end
    local weight = N(entry.weight or h.biggest)
    local whole = math.floor(weight)
    local article = (whole == 8 or whole == 11 or whole == 18 or (whole >= 80 and whole < 90)) and "an " or "a "
    if weight <= 0 then article = fish:find("^[AEIOUaeiou]") and "an " or "a " end
    if entry.specimen and kind == "personal" then article = "a rare " end
    local prize = article .. (weight > 0 and string.format("%.2f-pound ", weight) or "") .. fish
    local specimens, count = N(entry.specimens or h.specimens), N(entry.count or h.count)
    local haul = count > 0 and (count .. " fish") or "a few finds"
    local best = weight > 0 and (", the best of the bunch " .. prize) or ""
    if not compact and specimens > 0 then
        best = best .. ", including " .. specimens .. (specimens == 1 and " rare specimen" or " rare specimens")
    elseif compact and specimens > 0 then best = best .. " among the rare specimens" end
    local place, score = N(entry.place), N(entry.score)
    local scoreText = score > 0 and ("a score of " .. tostring(score)) or "a place in the standings"
    local result = place > 0 and ("finished " .. Place(place) .. " by the standings I had") or ("recorded " .. scoreText)
    local resultNoun = place > 0 and (Place(place) .. " place by the standings I had") or scoreText
    local matchResult = place > 0 and ("finished " .. Place(place)) or "saw the match through"
    local matchNoun = place > 0 and (Place(place) .. " place") or "another match behind me"
    if N(entry.players) > 0 and place > 0 then
        matchResult = matchResult .. " among " .. entry.players .. " anglers"
        matchNoun = matchNoun .. " among " .. entry.players .. " anglers"
    end
    local fields = { fish = fish, prize = prize, where = spot and (" at " .. spot) or "",
        duration = self:Duration(entry.duration or h.duration), haul = haul, best = best,
        record = entry.record == "season" and "the season's spot record" or (entry.king and compact and "the spot record and the crown" or "the spot record"),
        bounty = ({day="daily",week="weekly",month="monthly"})[entry.bounty] or "fishing",
        result = result, resultNoun = resultNoun, matchResult = matchResult, matchNoun = matchNoun,
        seasonResult = "another stretch of fishing behind me" }
    if N(h.records) > 0 then fields.seasonResult = h.records .. (h.records == 1 and " record" or " records") end
    if N(h.kings) > 0 then
        local crowns = h.kings .. (h.kings == 1 and " crown" or " crowns")
        fields.seasonResult = N(h.records) > 0 and (fields.seasonResult .. " and " .. crowns) or crowns
    end
    local choices = prose[kind] or prose.catch
    local index = variation or (ns.Seed(ns.ID(entry.id, entry.at)) % #choices + 1)
    local text = choices[(index - 1) % #choices + 1]:gsub("{(%w+)}", function(key) return fields[key] or "" end)
    if kind == "record" and entry.king and not compact then text = text .. " That made me King of the Spot." end
    if entry.milestones and entry.milestones.pb and kind ~= "personal" then text = text .. " A personal best, too." end
    return compact and ns.Clip(text, 175) or text
end
function Writer:Detail(event)
    if not ns.Read(event, "table") then return nil end
    local meta = event.ABFL
    if not ns.Read(meta, "table") or ns.Number(meta.Version) ~= 1 or not ns.Read(meta.ID, "string")
        or not ns.Read(meta.Detail, "table") then return nil end
    local entry = ns.Copy(meta.Detail)
    entry.id, entry.category = meta.ID, ns.Text(meta.Category) or entry.category
    return entry
end
function Writer:CatchKey(entry)
    local kind = self:Kind(entry)
    if kind ~= "record" and kind ~= "personal" and kind ~= "specimen" then return nil end
    local at, weight = ns.Number(entry.at), ns.Number(entry.weight)
    local fish, spot = ns.Text(entry.fish), ns.Text(entry.spot)
    if not at or at <= 0 or not weight or weight <= 0 or not fish or not spot or spot == "unknown waters" then return nil end
    return ns.ID("catch-milestones", at, fish, spot, weight)
end
function Writer:IDs(entry)
    return type(entry.aliases) == "table" and entry.aliases or { entry.id }
end
function Writer:Merge(entries)
    local members, seen = {}, {}
    for _, entry in ipairs(entries) do
        for _, member in ipairs(type(entry.members) == "table" and entry.members or { entry }) do
            if ns.Read(member.id, "string") and not seen[member.id] then
                seen[member.id] = true; members[#members + 1] = ns.Copy(member)
            end
        end
    end
    local function Rank(entry)
        local kind = self:Kind(entry)
        if kind == "record" then return entry.record == "season" and 4 or 5 end
        return kind == "specimen" and 3 or (kind == "personal" and 2 or 1)
    end
    table.sort(members, function(a,b)
        if Rank(a) ~= Rank(b) then return Rank(a) > Rank(b) end
        return a.id < b.id
    end)
    if #members == 1 then return members[1] end
    local combined = ns.Copy(members[1])
    combined.members, combined.aliases, combined.milestones = members, {}, {}
    for _, member in ipairs(members) do
        combined.aliases[#combined.aliases + 1] = member.id
        local kind = self:Kind(member)
        if kind == "record" then combined.milestones[member.record == "season" and "season" or "spot"] = true
        elseif kind == "personal" then combined.milestones.pb = true end
        if kind == "species" then combined.milestones.species = true end
        if member.specimen then combined.milestones.specimen = true; combined.specimen = true end
    end
    return combined
end
function Writer:Group(entries, includeAll)
    local groups, order, origins, cards, weights, archives = {}, {}, {}, {}, {}, {}
    local function Origin(entry)
        if ns.Number(entry.at) and entry.at > 0 and ns.Read(entry.fish, "string") and ns.Read(entry.spot, "string") then
            return ns.ID(entry.at, entry.fish, entry.spot)
        end
    end
    for _, entry in ipairs(entries) do
        if ns.Read(entry, "table") and ns.Read(entry.id, "string") and (includeAll or (ns.db.filters[entry.category] and self:Eligible(entry))) then
            local key = self:CatchKey(entry) or ns.ID("entry", entry.id)
            if not groups[key] then groups[key] = {}; order[#order + 1] = key end
            groups[key][#groups[key] + 1] = entry
            local origin = Origin(entry)
            if origin and self:CatchKey(entry) then
                if origins[origin] == nil then origins[origin] = key
                elseif origins[origin] ~= key then origins[origin] = false end
            elseif origin and self:Kind(entry) == "species" then cards[#cards + 1] = {entry=entry,key=key,origin=origin} end
            if entry.specimen and ns.Number(entry.weight) and ns.Read(entry.fish, "string") then
                local weightKey = ns.ID(entry.fish, entry.weight)
                if self:CatchKey(entry) then
                    if weights[weightKey] == nil then weights[weightKey] = key
                    elseif weights[weightKey] ~= key then weights[weightKey] = false end
                elseif self:Kind(entry) == "specimenBest" then archives[#archives + 1] = {entry=entry,key=key,weightKey=weightKey} end
            end
        end
    end
    for _, card in ipairs(cards) do
        local key = origins[card.origin]
        if key then
            groups[key][#groups[key] + 1] = card.entry
            groups[card.key] = nil
        end
    end
    -- A saved specimen maximum adds no separate story when one dated specimen
    -- uniquely accounts for that fish/weight. Ambiguous archival maxima stay separate.
    for _, archive in ipairs(archives) do
        local key = weights[archive.weightKey]
        if key then groups[key][#groups[key] + 1] = archive.entry; groups[archive.key] = nil end
    end
    local result = {}
    for _, key in ipairs(order) do if groups[key] then result[#result + 1] = self:Merge(groups[key]) end end
    return result
end
function Writer:LabelDuration(seconds)
    local minutes = math.floor(math.max(0, N(seconds)) / 60)
    if minutes < 1 then return "<1 min" end
    if minutes < 60 then return minutes .. " min" end
    local hours, remainder = math.floor(minutes / 60), minutes % 60
    return hours .. " hr" .. (remainder > 0 and (" " .. remainder .. " min") or "")
end
function Writer:Label(entry)
    -- Labels are presentation only. Keep Describe and the original Detail facts
    -- unchanged: StoryWeaver seeds, templates and narrative slots depend on them.
    local kind, h = self:Kind(entry), T(entry.highlights)
    local location = ns.Text(entry.zone or entry.spot or h.zone or h.sub, "Unknown waters")
    if location == "unknown waters" or location:find("^a%d+$") then location = "Unknown waters" end
    local fish = ns.Text(entry.fish or h.biggestName, "Fish")
    if fish:find("^fish #%d") then fish = "Fish" end
    local weight = ns.Number(entry.weight or h.biggest)
    local catch = fish .. (weight and weight > 0 and (" (" .. ns.Weight(weight) .. ")") or "")
    if kind == "session" then
        local fields = { N(entry.count or h.count) .. " fish" }
        if ns.Number(entry.duration or h.duration) then fields[#fields + 1] = self:LabelDuration(entry.duration or h.duration) end
        if entry.fish or h.biggestName or (weight and weight > 0) then fields[#fields + 1] = "largest " .. catch end
        local specimens = N(entry.specimens or h.specimens)
        if specimens > 0 then fields[#fields + 1] = specimens .. (specimens == 1 and " specimen" or " specimens") end
        return "Fishing Session - " .. location .. ": " .. table.concat(fields, ", ")
    end
    if kind == "bounty" or kind == "match" then
        local fields = {}
        local place, players, score, count = N(entry.place), N(entry.players or h.players), ns.Number(entry.score), N(entry.count or h.count)
        if place > 0 then fields[#fields + 1] = "#" .. place .. (players > 0 and (" of " .. players) or "") end
        if score then fields[#fields + 1] = "score " .. score end
        if count > 0 then fields[#fields + 1] = count .. " fish" end
        if #fields == 0 then fields[1] = "completed" end
        local label = "Fishing Match"
        if kind == "bounty" then
            label = (({ day = "Daily", week = "Weekly", month = "Monthly" })[entry.bounty] or "Fishing") .. " Bounty"
        end
        return label .. " - " .. location .. ": " .. table.concat(fields, ", ")
    end
    if kind == "season" then
        local fields = {}
        if N(h.records) > 0 then fields[#fields + 1] = h.records .. (h.records == 1 and " record" or " records") end
        if N(h.kings) > 0 then fields[#fields + 1] = h.kings .. (h.kings == 1 and " crown" or " crowns") end
        if N(h.xp) > 0 then fields[#fields + 1] = h.xp .. " XP" end
        return "Fishing Season - " .. (h.season and tostring(h.season) or location) .. ": "
            .. (#fields > 0 and table.concat(fields, ", ") or "completed")
    end
    local labels = { personal = "Personal Best", specimen = "Rare Specimen", specimenBest = "Rare Specimen",
        species = "New Species", catch = "Fishing Catch" }
    local label = labels[kind] or "Fishing"
    if kind == "record" then label = entry.record == "season" and "Season Record" or "Spot Record" end
    local flags = T(entry.milestones)
    if flags.spot and flags.season then label = "Spot & Season Record" end
    if flags.pb and kind ~= "personal" then label = label .. " (PB)" end
    if flags.specimen and kind == "record" then label = label .. " (Rare Specimen)" end
    if flags.species and kind ~= "species" then label = label .. " (New Species)" end
    return label .. " - " .. location .. ": " .. catch
end
function Writer:OnInit()
    local window = AutoBiographer_EventWindow
    if not window or type(window.UpdateDetails) ~= "function" then
        ns.Warn("Fishing Log detail header", "UpdateDetails is unavailable; keeping the upstream header")
        return
    end
    ns.hooks.FishingLogHeader = ns.Call("Fishing Log detail header hook", hooksecurefunc, window, "UpdateDetails",
        ns.Safe("Fishing Log detail header", function(panel)
            if not panel or not ns.Read(panel.EntriesByEventIndex, "table") then return end
            local index = ns.Number(panel.SelectedEventIndex)
            local selected = index and panel.EntriesByEventIndex[index]
            if not ns.Read(selected, "table") or not self:Detail(selected.Event) then return end
            local title = panel.DetailsTitle
            if not title or type(title.GetText) ~= "function" or type(title.SetText) ~= "function" then
                ns.Warn("Fishing Log detail header", "DetailsTitle is unavailable; keeping the upstream header")
                return
            end
            local ok, text = ns.Call("read detail header", title.GetText, title)
            if ok and ns.Read(text, "string") then
                -- Preserve upstream date formatting, selection, filters and category tables.
                local suffix = text:match("^Custom events(%s+|.*)$")
                if suffix then ns.Call("set detail header", title.SetText, title, "Fishing Log" .. suffix) end
            end
        end))
end
function Writer:Rewrite()
    local rewritten = 0
    local events, details, owners, remove = self:Events() or {}, {}, {}, {}
    for index, event in ipairs(events) do
        local detail = self:Detail(event)
        if detail then
            details[#details + 1] = detail
            for _, id in ipairs(self:IDs(detail)) do owners[id] = index end
        end
    end
    for _, detail in ipairs(self:Group(details, true)) do
        local first
        for _, id in ipairs(self:IDs(detail)) do
            local index = owners[id]
            if index and (not first or index < first) then first = index end
        end
        local event = first and events[first]
        if event then
            for _, id in ipairs(self:IDs(detail)) do
                local index = owners[id]
                if index and index ~= first then remove[index] = true end
                ns.character.synced[id] = true
            end
            detail.id = event.ABFL.ID
            local text = self:Label(detail)
            if event.Text ~= text then rewritten = rewritten + 1 end
            event.Text, event.ABFL.Detail, event.ABFL.IDs = text, detail, ns.Copy(self:IDs(detail))
            event.ABFL.Category, event.ABFL.LabelVersion = detail.category, 1
        end
    end
    for i = #events, 1, -1 do if remove[i] then table.remove(events, i); rewritten = rewritten + 1 end end
    self.cache = nil
    ns.RefreshStories()
    -- Leave existing drafts and saved tales alone. The memory list rebuilds on reopening the panel.
    local window = AutoBiographer_EventWindow
    if not (InCombatLockdown and InCombatLockdown()) and window and type(window.QueueRefresh) == "function" then
        ns.Call("journal refresh", window.QueueRefresh, window)
    end
    return rewritten
end
function Writer:Events()
    local controller = AutoBiographer_Controller
    local ok, events = ns.Call("Controller.GetEvents", controller and controller.GetEvents, controller)
    if ok and ns.Read(events, "table") then return events end
end
function Writer:Existing()
    local events = self:Events() or {}
    if self.cache and self.cache.events == events and self.cache.count == #events then return self.cache.ids end
    local existing = {}
    self.catchEvents = {}
    for _, event in ipairs(events) do
        if ns.Read(event, "table") and ns.Read(event.ABFL, "table") and event.ABFL.Version == 1 then
            local detail = self:Detail(event)
            if detail then
                existing[event.ABFL.ID] = event
                for _, id in ipairs(self:IDs(detail)) do existing[id] = event end
                local key = self:CatchKey(detail)
                if key then self.catchEvents[key] = event end
            end
        end
    end
    self.cache = { events = events, count = #events, ids = existing }
    return existing
end
function Writer:Write(entry, existing)
    if existing[entry.id] or ns.character.synced[entry.id] then return false end
    local controller, factory = AutoBiographer_Controller, CustomEvent
    if not controller or not controller.CharacterData or not ns.Read(controller.CharacterData.Events, "table") then
        ns.Warn("AutoBiographer", "character event store is not ready; use /abfl sync after login")
        return false
    end
    local stamp = entry.at and entry.at > 0 and entry.at or ns.Now()
    if not self:Eligible(entry) then return false end
    local text = self:Label(entry)
    local ok, event = ns.Call("CustomEvent.New", factory and factory.New, stamp, entry.coordinates, text)
    if not ok or not ns.Read(event, "table") then return false end
    event.ABFL = { Version = 1, LabelVersion = 1, ID = entry.id, IDs = ns.Copy(self:IDs(entry)), Category = entry.category, Detail = ns.Copy(entry) }
    event.ZoneName, event.SubZoneName = entry.zone, entry.spot
    local previousCount = #controller.CharacterData.Events
    local added = ns.Call("Controller.AddEvent", controller.AddEvent, controller, event)
    -- AddEvent inserts before refreshing UI. A refresh failure must not duplicate the event on retry.
    local inserted = false
    for index = previousCount + 1, #controller.CharacterData.Events do
        if controller.CharacterData.Events[index] == event then inserted = true; break end
    end
    if inserted then
        for _, id in ipairs(self:IDs(entry)) do ns.character.synced[id] = true; existing[id] = event end
        local key = self:CatchKey(entry)
        if key then self.catchEvents[key] = event end
        if self.cache and self.cache.events == controller.CharacterData.Events then self.cache.count = #controller.CharacterData.Events end
        ns.character.count = ns.character.count + 1
        return true
    end
    if added then ns.Warn("Controller.AddEvent", "returned without retaining the event") end
    return false
end
function Writer:Sync(dryrun, live, scope)
    local entries = ns.Source:Collect(scope)
    if live then for _, entry in ipairs(live) do entries[#entries + 1] = entry end end
    local existing, counts, pending, seen = self:Existing(), {}, {}, {}
    local updated = false
    for _, entry in ipairs(self:Group(entries)) do
        if not seen[entry.id] and ns.db.filters[entry.category] and self:Eligible(entry) then
            seen[entry.id] = true
            local retained = existing[entry.id] or self.catchEvents[self:CatchKey(entry)]
            for _, id in ipairs(self:IDs(entry)) do retained = retained or existing[id] end
            if retained and not dryrun then
                local merged = self:Merge({ self:Detail(retained), entry })
                merged.id = retained.ABFL.ID
                retained.ABFL.Detail, retained.ABFL.IDs = merged, ns.Copy(self:IDs(merged))
                retained.ABFL.Category = merged.category
                retained.Text = self:Label(merged)
                for _, id in ipairs(self:IDs(merged)) do ns.character.synced[id] = true end
                updated = true
            elseif not retained and not ns.character.synced[entry.id] then
                counts[entry.category] = (counts[entry.category] or 0) + 1
                pending[#pending + 1] = entry
            end
        end
    end
    table.sort(pending, function(a, b)
        if (a.at or 0) ~= (b.at or 0) then return (a.at or 0) < (b.at or 0) end
        return a.id < b.id
    end)
    if dryrun then
        ns.Print("Dry run: " .. #pending .. " new entries; no SavedVariables changed.")
        for category, count in pairs(counts) do ns.Print(category .. ": " .. count) end
        for i = 1, math.min(5, #pending) do ns.Print("Preview: " .. self:Label(pending[i])) end
        return #pending
    end
    -- Repair a missing bridge ledger from event provenance, but never during dry-run.
    for id in pairs(existing) do ns.character.synced[id] = true end
    ns.character.count = 0
    for _ in pairs(ns.character.synced) do ns.character.count = ns.character.count + 1 end
    local written = 0
    for _, entry in ipairs(pending) do if self:Write(entry, existing) then written = written + 1 end end
    if written > 0 or updated then ns.RefreshStories() end
    return written
end
function Writer:OwnedCount()
    local count = 0
    for _, event in ipairs(self:Events() or {}) do if self:Detail(event) then count = count + 1 end end
    return count
end
function Writer:Purge()
    ns.cancelLoginSync = true
    ns.Source:CancelPending()
    local events, removed = self:Events() or {}, 0
    for i = #events, 1, -1 do
        if self:Detail(events[i]) then table.remove(events, i); removed = removed + 1 end
    end
    ns.character.synced, ns.character.count, self.cache = {}, 0, nil
    ns.RefreshStories()
    return removed
end
