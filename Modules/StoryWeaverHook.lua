local addonName, ns = ...
local Stories = { memoryCache = setmetatable({}, { __mode = "k" }) }
ns.Register("Stories", Stories)
local KIND = "FishingLog"
function Stories:Titles(detail)
    local spot = ns.Text(detail.spot or detail.zone)
    if spot and (spot == "unknown waters" or spot:find("^a%d+$")) then spot = nil end
    spot = spot and ns.Clip(spot, 30)
    local at = spot and (" at " .. spot) or ""
    local kind = ns.Writer:Kind(detail)
    if detail.king then return { spot and ("King of " .. spot) or "King of the Water", "A Crown from the Water",
        "The Catch That Took the Crown", "A Heavy Line", "A Record on the Bank", "My Name on the Board" } end
    if kind == "session" then return { "Quiet Waters" .. at, "A Spell by the Water", "Between Casts",
        "Time for One More Cast", "A Fishing Stop" .. at, "What the Water Gave Me" } end
    if kind == "record" then return { "The Big One" .. at, "A Heavy Line", "My Name on the Board",
        "The Catch to Beat", "A Record from the Water", "The Weighing" } end
    if kind == "specimen" or kind == "specimenBest" then return { "A Rare Catch" .. at, "Something Worth Weighing",
        "The Fish I Kept a Note Of", "A Heavy Line", "An Unusual Catch", "A Specimen to Remember" } end
    if kind == "bounty" then return { "Fishing for the Bounty", "When the Bounty Closed", "A Place on the Board",
        "Lines in the Water", "A Bounty Worth Fishing", "The Anglers' Reckoning" } end
    if kind == "match" then return { "Lines Against Lines", "The Anglers" .. at, "At the Weigh-In",
        "A Match on the Water", "My Catch Against Theirs", "When the Lines Came In" } end
    if kind == "species" then return { "A New Card" .. at, "A Fish I Hadn't Caught", "Another Page in the Journal",
        "The First of Its Kind", "A New Catch", "Something New on the Line" } end
    if kind == "season" then return { "A Season on the Water", "The Last Cast of the Season", "A Season's Catch",
        "Putting the Rod Away", "Looking Back from the Bank", "Another Fishing Season" } end
    return { "The Big One" .. at, "A Heavy Line", "My Best Catch Yet", "A Fish Worth Weighing",
        "A Catch to Remember", "What Came Up on My Line" }
end
function Stories:Arc(entry, detail)
    local facts, titles = {}, self:Titles(detail)
    for i = 1, 6 do
        facts["fishingDetail" .. i] = ns.Writer:Describe(detail, i, true)
        facts["fishingTitle" .. i] = titles[i]
    end
    return { Kind = KIND, Key = KIND .. ":" .. detail.id, Entries = { entry },
        Score = 34 + (detail.king and 15 or 0) + (detail.specimen and 8 or 0), Facts = facts }
end
function Stories:Detect(entries)
    if not ns.db.filters.stories then return {} end
    local arcs = {}
    for _, entry in ipairs(entries or {}) do
        local detail = ns.Writer:Detail(entry.Event)
        if detail and ns.db.filters[detail.category] and ns.Writer:Eligible(detail) then
            arcs[#arcs + 1] = self:Arc(entry, detail)
        end
    end
    return arcs
end
function Stories:Memory(event, memory)
    local detail = ns.Writer:Detail(event)
    if not detail then return memory end
    if not ns.Writer:Eligible(detail) then return nil end
    local description, sw = ns.Writer:Describe(detail), AutoBiographer_StoryWeaver
    local tone, weaveEnabled = "Mix", true
    if sw and type(sw.Settings) == "function" then
        local ok, settings = ns.Call("StoryWeaver.Settings", sw.Settings)
        if ok and type(settings) == "table" then
            tone = settings.Tone or tone
            weaveEnabled = not (type(settings.Arcs) == "table" and settings.Arcs[KIND] == false)
        end
    end
    local signature = ns.ID(description, tone, weaveEnabled, ns.db.filters.stories, sw and sw.Disabled)
    local cached = self.memoryCache[event]
    if cached and cached.signature == signature then return ns.Copy(cached.memory) end
    local titles, suggestions = self:Titles(detail), {}
    local chosenTitle = titles[ns.Seed(detail.id) % #titles + 1]
    local arc = self:Arc({ Event = event, Time = event.Timestamp }, detail)
    for i = 1, 6 do
        local tale
        if ns.hooks.StoryWeaver and weaveEnabled and ns.db.filters.stories and ns.db.filters[detail.category]
            and sw and not sw.Disabled and sw.Weaver and type(sw.Weaver.Weave) == "function" then
            local ok, woven = ns.Call("StoryWeaver.Weave memory", sw.Weaver.Weave, arc,
                (ns.Seed(detail.id) + i * 7919) % 2147483646 + 1, tone, {}, {})
            if ok and type(woven) == "table" and ns.Read(woven.Text, "string") and #woven.Text <= 255 then tale = woven end
        end
        suggestions[i] = tale and tale.Text or ns.Writer:Describe(detail, i, true)
        if i == 1 and tale then chosenTitle = tale.Title end
    end
    local enriched = { Title = chosenTitle, Suggestions = suggestions, Timestamp = event.Timestamp,
        Description = ns.Writer:Label(detail), SubType = event.SubType, Category = "Fishing" }
    self.memoryCache[event] = { signature = signature, memory = enriched }
    return ns.Copy(enriched)
end
function Stories:InstallMemories()
    if self.memoriesInstalled then return end
    local tales = CampfireTales
    if type(tales) ~= "table" or type(tales.GetMemory) ~= "function" then
        ns.Warn("CampfireTales.GetMemory", "missing; native fishing memory enrichment is unavailable")
        return
    end
    local original = tales.GetMemory
    -- Secure post-hooks cannot change a return value. Wrap this data-only function,
    -- preserving the original result for every non-bridge event and never touching drafts.
    tales.GetMemory = function(event, ...)
        local ok, memory = ns.Call("CampfireTales.GetMemory original", original, event, ...)
        if not ok then memory = nil end
        local enriched, result = pcall(self.Memory, self, event, memory)
        if enriched then return result end
        ns.Warn("Fishing memory enrichment", result)
        -- A bridge failure must not fall back to leaking its old telemetry text.
        if ns.Writer:Detail(event) then return nil end
        return memory
    end
    self.memoriesInstalled, ns.hooks.CampfireMemories = true, true
end
function Stories:OnInit()
    local sw = AutoBiographer_StoryWeaver
    if type(sw) ~= "table" or sw.Disabled then return end
    self:InstallMemories()
    if type(sw) ~= "table" or type(sw.ArcKinds) ~= "table" or type(sw.ArcLabels) ~= "table"
        or type(sw.ArcShortLabels) ~= "table" or not sw.Arcs or type(sw.Arcs.Detectors) ~= "table"
        or not sw.Grammar or type(sw.Grammar.Kinds) ~= "table" or not sw.Weaver
        or type(sw.Weaver.Invalidate) ~= "function" then
        ns.Warn("StoryWeaver", "extension tables changed; fishing journal sync remains available")
        return
    end
    if sw.Grammar.Kinds[KIND] or sw.Arcs.Detectors[KIND] then
        ns.Warn("StoryWeaver", "FishingLog kind already exists; refusing to overwrite it")
        return
    end
    local shape = { Name = "Chronological", Weight = 1, Max = 2 }
    local kind = { Titles = {}, Beats = {}, ByName = {}, Shapes = { shape }, ShapeByName = { Chronological = shape } }
    local endings = {
        Heroic = { "Some journeys are measured from the bank.", "I had something to tell when I returned to the fire.",
            "That catch earned its place in my journal.", "I would remember that stretch of water.",
            "A rod has its place beside a sword.", "There are good reasons to stop beside the water." },
        Wry = { "A rod asks fewer questions than a quest giver.", "I have spent longer on less rewarding errands.",
            "It gave me something to talk about over supper.", "Fishing makes a fair change from being bitten.",
            "For once, my supper came with a story.", "I have brought worse stories back to an inn." },
        Silly = { "I still think the fish got the worse end of it.", "Try getting a murloc to appreciate that.",
            "I would tell the fish my side, but it wasn't listening.", "My rod deserves a better seat by the fire.",
            "That is a fine use for a stick and some string.", "I call that a respectable use of a stick." },
    }
    for _, tone in ipairs({ "Heroic", "Wry", "Silly" }) do
        kind.Titles[tone] = {}
        for i = 1, 6 do kind.Titles[tone][i] = "{fishingTitle" .. i .. "}" end
    end
    -- Prepare only this kind; rebuilding Grammar.Prepare would affect upstream stories.
    for _, name in ipairs({ "incident", "reflection" }) do
        local beat = { Name = name, Label = name, Phrasings = {}, Joins = {} }
        for _, tone in ipairs({ "Heroic", "Wry", "Silly" }) do
            beat.Phrasings[tone], beat.Joins[tone] = {}, {}
            for i = 1, 6 do
                beat.Phrasings[tone][i] = { Template = name == "incident" and ("{fishingDetail" .. i .. "}") or endings[tone][i],
                    Id = KIND .. "." .. name .. "." .. tone .. "." .. i, Gives = {}, Quip = false }
            end
        end
        kind.Beats[#kind.Beats + 1], kind.ByName[name] = beat, { beat }
    end
    sw.Grammar.Kinds[KIND] = kind
    sw.Arcs.Detectors[KIND] = function(entries)
        local ok, result = pcall(self.Detect, self, entries)
        if ok then return result end
        ns.Warn("Fishing story detector", result)
        return {}
    end
    sw.ArcLabels[KIND], sw.ArcShortLabels[KIND] = "Fishing Log memories", "Fishing"
    sw.ArcKinds[#sw.ArcKinds + 1] = KIND
    ns.hooks.StoryWeaver = true
    ns.RefreshStories()
end
function Stories:Preview()
    local sw = AutoBiographer_StoryWeaver
    if type(sw) ~= "table" or sw.Disabled or not ns.hooks.StoryWeaver then
        ns.Print("StoryWeaver must be installed and enabled for woven fishing tale previews.")
        return
    end
    local entries = {}
    for index, event in ipairs(ns.Writer:Events() or {}) do
        if ns.Writer:Detail(event) then entries[#entries + 1] = { Event = event, Index = index, Time = event.Timestamp } end
    end
    local arcs, shown = self:Detect(entries), 0
    for _, arc in ipairs(arcs) do
        if shown >= 3 then break end
        local ok, tale = ns.Call("StoryWeaver preview", sw.Weaver and sw.Weaver.Weave, arc, ns.Seed(arc.Key), nil, {}, {})
        if ok and type(tale) == "table" and ns.Read(tale.Text, "string") then
            shown = shown + 1
            ns.Print(tale.Title .. ": " .. tale.Text)
        end
    end
    if shown == 0 then ns.Print("No fishing tales to preview yet. Sync some fishing memories or enable their story filters first.") end
end
