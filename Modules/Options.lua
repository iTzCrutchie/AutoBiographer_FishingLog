local addonName, ns = ...
local Options = { checks = {} }
ns.Register("Options", Options)
local labels = { records = "Spot and season records", bests = "Personal bests and rare specimens",
    species = "New species cards", sessions = "Session summaries", competitions = "Bounties and matches",
    catches = "All individual catches", stories = "Fishing stories (requires StoryWeaver)" }
function Options:Refresh()
    if not ns.db then return end
    for key, check in pairs(self.checks) do
        check:SetChecked(key == "quietLogin" and ns.db.quietLogin or (key ~= "quietLogin" and ns.db.filters[key]))
    end
end
function Options:Build()
    if self.panel then return end
    local panel = CreateFrame("Frame")
    panel.name = "AutoBiographer: Fishing Log"
    self.panel = panel
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(panel.name)
    local keys = { "records", "bests", "species", "sessions", "competitions", "catches", "stories", "quietLogin" }
    for i, key in ipairs(keys) do
        local setting = key
        local check = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
        check:SetPoint("TOPLEFT", 16, -48 - (i - 1) * 30)
        check:SetSize(26, 26)
        local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", check, "RIGHT", 6, 0)
        text:SetText(labels[setting] or "Quiet login (warnings still shown)")
        check:SetScript("OnClick", ns.Safe("options setting", function(button)
            local value = button:GetChecked() and true or false
            if setting == "quietLogin" then ns.db.quietLogin = value else ns.db.filters[setting] = value end
            ns.RefreshStories()
            self:Refresh()
        end))
        self.checks[setting] = check
    end
    local config = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    config:SetPoint("TOPLEFT", 20, -304)
    config:SetSize(160, 24)
    config:SetText("Show slash settings")
    config:SetScript("OnClick", ns.Safe("options config", function() SlashCmdList.ABFL("config") end))
    panel:SetScript("OnShow", ns.Safe("options refresh", function() self:Refresh() end))
    self:Refresh()
    if Settings and type(Settings.RegisterCanvasLayoutCategory) == "function" and type(Settings.RegisterAddOnCategory) == "function" then
        local ok, category = ns.Call("settings category", Settings.RegisterCanvasLayoutCategory, panel, panel.name)
        if ok and category then
            local registered = ns.Call("settings registration", Settings.RegisterAddOnCategory, category)
            if registered then return end
        end
    end
    if type(InterfaceOptions_AddCategory) == "function" then
        ns.Call("legacy settings registration", InterfaceOptions_AddCategory, panel)
    end
end
function Options:OnInit()
    if InCombatLockdown and InCombatLockdown() then
        local waiter = CreateFrame("Frame")
        waiter:RegisterEvent("PLAYER_REGEN_ENABLED")
        waiter:SetScript("OnEvent", ns.Safe("options deferred registration", function()
            waiter:UnregisterEvent("PLAYER_REGEN_ENABLED")
            self:Build()
        end))
    else self:Build() end
end
