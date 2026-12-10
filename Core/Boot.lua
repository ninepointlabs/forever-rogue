-- Events, slash command, startup. Loaded last.
--
-- Event gating: EVENTS lists, per game event, the features that need it.
-- Boot.SyncEvents() registers an event only while at least one of those
-- features is on (CORE events stay registered: login, combat end for the
-- "after combat" switches, dual spec). A feature that's off gets no events.
local ADDON, ns = ...

local f = CreateFrame("Frame")
ns.EventFrame = f
local Boot = {}
ns.Boot = Boot

local CORE = "core"
Boot.EVENTS = {
    PLAYER_REGEN_ENABLED = { CORE },
    PLAYER_REGEN_DISABLED = { "hud" },
    PLAYER_LEVEL_UP = { "trainer", "pocketPins", "bagHighlight", "poisonButtons", "reminders" },
    UNIT_SPELLCAST_SUCCEEDED = { "pockets", "hud" },
    LOOT_READY = { "pockets" },
    LOOT_OPENED = { "pockets" },
    LOOT_CLOSED = { "pockets" },
    UNIT_AURA = { "hud", "poisons", "poisonButtons" },
    UNIT_INVENTORY_CHANGED = { "poisons", "poisonButtons", "reminders" },
    PLAYER_EQUIPMENT_CHANGED = { "tooltips", "bagHighlight", "poisons", "poisonButtons", "supplies" },
    BAG_UPDATE_DELAYED = { "poisons", "poisonButtons", "pickLock", "reagentCells", "supplies", "locks", "bagHighlight", "reminders" },
    GET_ITEM_INFO_RECEIVED = { "tooltips", "bagHighlight", "supplies" },
    SPELLS_CHANGED = { "hud", "pickLock", "poisonButtons", "reagentCells", "reminders" },
    SKILL_LINES_CHANGED = { "locks", "pickLock", "poisons", "poisonButtons" },
    UNIT_POWER_UPDATE = { "hud" },
    PLAYER_TARGET_CHANGED = { "hud" },
    BANKFRAME_OPENED = { "locks" },
    BANKFRAME_CLOSED = { "locks" },
    PLAYER_ENTERING_WORLD = { "reminders", "pocketPins", "pockets", "pickLock", "poisonButtons", "supplies" },
    ZONE_CHANGED_NEW_AREA = { "reminders", "pocketPins", "pockets" },
    QUEST_COMPLETE = { "reminders" },
    QUEST_TURNED_IN = { "reminders" },
}
-- Events registered for a single unit.
Boot.UNIT_EVENTS = { UNIT_SPELLCAST_SUCCEEDED = "player", UNIT_AURA = "player", UNIT_INVENTORY_CHANGED = "player", UNIT_POWER_UPDATE = "player" }

local registered = {}

local function wanted(event)
    for _, key in ipairs(Boot.EVENTS[event]) do
        if key == CORE or ns.Features.On(key) then return true end
    end
    return false
end

function Boot.SyncEvents()
    for event in pairs(Boot.EVENTS) do
        local want = wanted(event)
        if want and not registered[event] then
            local unit = Boot.UNIT_EVENTS[event]
            if unit then pcall(f.RegisterUnitEvent, f, event, unit) else pcall(f.RegisterEvent, f, event) end
            registered[event] = true
        elseif not want and registered[event] then
            pcall(f.UnregisterEvent, f, event)
            registered[event] = nil
        end
    end
end

function Boot.Registered(event) return registered[event] == true end

-- Rogue bar and supplies bar (out of combat only).
function ns.RefreshBars()
    pcall(ns.RogueButtons.Refresh)
    pcall(ns.SuppliesBar.Refresh)
end

-- Capital cities: leaving one runs the reminders ("before you leave a city").
ns.CITIES = { ["Stormwind City"] = true, ["Ironforge"] = true, ["Darnassus"] = true, ["Orgrimmar"] = true,
    ["Undercity"] = true, ["Thunder Bluff"] = true }
local lastZone
local questTitle -- title from the quest frame (QUEST_COMPLETE), for QUEST_TURNED_IN

-- Reminder toast, throttled; out of combat only (Reminders.Missing checks the rest).
local lastReminder = 0
local function CheckReminders(force)
    if InCombatLockdown() or not ns.db or not ns.Features.On("reminders") then return end
    local now = GetTime()
    if not force and now - lastReminder < 60 then return end
    local miss = ns.Reminders.Missing()
    if #miss > 0 then
        lastReminder = now
        local names = {}
        for _, r in ipairs(miss) do table.insert(names, r.label) end
        ns.Hud.Toast("Reminder", "Missing: " .. table.concat(names, ", "), miss[1].icon)
    end
end
ns.CheckReminders = CheckReminders

local refreshPending
local function SoftRefresh()
    if refreshPending then return end
    refreshPending = true
    C_Timer.After(0.5, function()
        refreshPending = false
        ns.UI.Refresh()
        ns.UI.UpdateMinimap()
    end)
end

-- Bags: re-check highlights and announce new upgrades (throttled, out of combat).
local bagPending
local function BagRefresh()
    if bagPending or not ns.Features.On("bagHighlight") then return end
    bagPending = true
    C_Timer.After(0.7, function()
        bagPending = false
        pcall(ns.Bags.RefreshAll)
        if not InCombatLockdown() then pcall(ns.Bags.Scan, false) end
    end)
end
ns.BagRefresh = BagRefresh

local function BarsIfSafe()
    if not InCombatLockdown() then ns.RefreshBars() end
end

-- What switching a feature does right away (no /reload).
local APPLY = {
    hud = function() ns.Hud.Refresh() end,
    poisonButtons = BarsIfSafe, pickLock = BarsIfSafe, reagentCells = BarsIfSafe, supplies = BarsIfSafe,
    pockets = function() BarsIfSafe() pcall(ns.MinimapPins.Refresh) end,
    pocketPins = function() pcall(ns.MinimapPins.Refresh) end,
    locks = function() if ns.Features.On("locks") then pcall(ns.Locks.TrackSkill) end end,
    reminders = function() if ns.Features.On("reminders") then pcall(ns.Progress.ScanCompleted) end end,
    tooltips = function() pcall(ns.Tooltip.Install) end,
    bagHighlight = function() pcall(ns.Bags.Install) pcall(ns.Bags.RefreshAll) end,
    minimap = function() ns.UI.MinimapButton() end,
}
ns.On("FEATURE_CHANGED", function(key)
    Boot.SyncEvents()
    if APPLY[key] then pcall(APPLY[key]) end
    ns.UI.RefreshNav()
    ns.UI.Refresh()
end)

local function OnLogin()
    if ns.disabled then
        ns.Print(("This addon is for WoW Forever only (needs WOW_PROJECT_ID %d, this client reports %s). It will stay off."):format(
            ns.FOREVER_PROJECT_ID, tostring(WOW_PROJECT_ID)))
        return
    end
    ForeverRogueDB, ForeverRogueCharDB = ns.DB.Init(ForeverRogueDB, ForeverRogueCharDB)
    local _, class = UnitClass("player")
    ns.isRogue = (class == "ROGUE")
    local On = ns.Features.On

    ns.UI.MinimapButton()
    ns.UI.RegisterSettings()
    if On("tooltips") then ns.Tooltip.Install() end
    if On("bagHighlight") then pcall(ns.Bags.Install) end
    ns.Pockets.Register()
    ns.RefreshBars()
    pcall(ns.MinimapPins.Refresh)
    if On("reminders") then pcall(ns.Progress.ScanCompleted) end
    if On("locks") then pcall(ns.Locks.TrackSkill) end
    ns.DualSpec.Register(f)
    lastZone = ns.Rogue.ZoneName()
    Boot.SyncEvents()

    if not ns.isRogue then
        ns.Print("You're not a Rogue; the window still works for reading.")
    end
    ns.db.char.lastLevel = UnitLevel("player")

    if ns.isRogue and not ns.DB.HasChosenSpec() then
        C_Timer.After(3, function()
            local lvl = UnitLevel("player") or 1
            if lvl < 10 then
                ns.Print(("Welcome! Talents start at level 10. Pick Assassination, Combat or Subtlety any time; for leveling the plan is %s, then dual spec at 40: Combat + Subtlety. (/frogue)"):format(ns.RECOMMENDED_LEVELING_SPEC))
            else
                ns.Print("Welcome! Pick Assassination, Combat or Subtlety so poison picks, the HUD and gear tips fit. (/frogue)")
            end
            ns.UI.ShowPicker()
        end)
    end
    ns.Hud.Refresh()
    if On("bagHighlight") then
        -- Upgrades already sitting in the bags: one summary line, no toast spam.
        C_Timer.After(6, function()
            if not On("bagHighlight") then return end
            local found = ns.Bags.Scan(true)
            if #found > 0 then
                ns.Print(("|cff3fdc5a%d upgrade(s) in your bags|r for %s, highlighted in your bags: %s"):format(#found, tostring(ns.DB.ActiveSpec()), found[1].link .. (#found > 1 and " ..." or "")))
            end
            ns.Bags.RefreshAll()
        end)
    end
end

-- One handler; each branch also checks its feature (an event can serve several).
local On
local function OnEvent(event, ...)
    On = On or ns.Features.On
    if event == "PLAYER_LEVEL_UP" then
        local level = ...
        if On("trainer") then ns.Training.OnLevelUp(level) end
        ns.db.char.lastLevel = level
        if On("pocketPins") then pcall(ns.MinimapPins.Invalidate) end
        BarsIfSafe()
        SoftRefresh()
        BagRefresh()
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns.Hud.Refresh()
    elseif event == "PLAYER_REGEN_ENABLED" then
        ns.Features.ApplyPending()
        ns.Hud.Refresh()
        ns.RefreshBars()
        C_Timer.After(2, function() CheckReminders(false) end)
        SoftRefresh()
        BagRefresh()
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        local unit, _, spellID = ...
        if unit == "player" and not ns.Auras.IsSecret(spellID) then
            if On("hud") then pcall(ns.Cooldowns.OnCast, spellID) end
            if On("pockets") and ns.Pockets.IsPickPocket(spellID) then ns.Pockets.BeginAttempt() end
        end
    elseif event == "LOOT_OPENED" or event == "LOOT_READY" then
        ns.Pockets.OnLootOpened()
    elseif event == "LOOT_CLOSED" then
        local e = ns.Pockets.OnLootClosed()
        if e then pcall(ns.RogueButtons.UpdatePlain) SoftRefresh() end
    elseif event == "QUEST_COMPLETE" then
        local fn = rawget(_G, "GetTitleText")
        local ok, t = pcall(fn or function() end)
        questTitle = ok and t or nil
    elseif event == "QUEST_TURNED_IN" then
        local questID = ...
        local ok, q = pcall(ns.Progress.NoteTurnIn, questID, questTitle)
        questTitle = nil
        if ok and q then
            ns.Print("Class quest done: " .. q.name .. ".")
            SoftRefresh()
        end
    elseif event == "BANKFRAME_OPENED" or event == "BANKFRAME_CLOSED" then
        ns.Locks.SetBankOpen(event == "BANKFRAME_OPENED")
    elseif event == "SKILL_LINES_CHANGED" then
        if On("locks") then pcall(ns.Locks.TrackSkill) end
        BarsIfSafe()
    elseif event == "UNIT_POWER_UPDATE" or event == "PLAYER_TARGET_CHANGED" then
        pcall(ns.Hud.Update)
    elseif event == "SPELLS_CHANGED" then
        BarsIfSafe()
    elseif event == "UNIT_AURA" then
        SoftRefresh()
        pcall(ns.RogueButtons.Update)
    elseif event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        BarsIfSafe()
        local zone = ns.Rogue.ZoneName()
        if lastZone and ns.CITIES[lastZone] and zone ~= lastZone then
            C_Timer.After(2, function() CheckReminders(true) end)
        end
        lastZone = zone or lastZone
        if On("pocketPins") then pcall(ns.MinimapPins.Invalidate) end
        SoftRefresh()
    elseif event == "UNIT_INVENTORY_CHANGED" then
        pcall(ns.RogueButtons.Update)
        SoftRefresh()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
        ns.Stats.ClearCache()
        pcall(ns.RogueButtons.Update)
        SoftRefresh()
        BagRefresh()
    elseif event == "GET_ITEM_INFO_RECEIVED" then
        SoftRefresh() -- uncached items were never stored in the stat cache, so no clear needed
        BagRefresh()
        if On("supplies") and not InCombatLockdown() then pcall(ns.SuppliesBar.Refresh) end
    elseif event == "BAG_UPDATE_DELAYED" then
        SoftRefresh()
        BagRefresh()
        if On("locks") then pcall(ns.Locks.ScanBank) end
        BarsIfSafe()
        if InCombatLockdown() then pcall(ns.SuppliesBar.Update) end
    end
end

f:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... == ADDON then f:UnregisterEvent("ADDON_LOADED") end
        return
    end
    if event == "PLAYER_LOGIN" then
        OnLogin()
        return
    end
    if ns.disabled or not ns.db then return end
    ns.Fire("WOW_" .. event, ...)
    if Boot.EVENTS[event] then OnEvent(event, ...) end
end)
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")

ns.On("SPEC_CHANGED", function()
    ns.Stats.ClearCache()
    ns.Bags.Reset()
    BagRefresh()
    if ns.UI.UpdateMinimap then ns.UI.UpdateMinimap() end
    ns.Hud.Refresh()
    BarsIfSafe()
end)
ns.On("HUD_TOGGLE", function() ns.Hud.Refresh() end)
ns.On("HUD_RESET", function() ns.Hud.Place() end)
ns.On("TOAST", function(title, text, icon) ns.Hud.Toast(title, text, icon) end)
ns.On("KEY_CHANGED", function() ns.UI.Refresh() end)
ns.On("REMINDERS_CHANGED", function() CheckReminders(true) end)

local function Slash(msg)
    if ns.disabled then
        ns.Print("Disabled: WoW Forever only.")
        return
    end
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    local cmd, arg = msg:match("^(%S*)%s*(.*)$")
    local tabs = { home = "home", poisons = "poisons", poison = "poisons", reagents = "reagents",
        pockets = "pockets", log = "log", pickpocket = "pickpocket", targets = "targets", boxes = "boxes", locks = "locks",
        lockpicking = "lockpicking", settings = "settings", options = "settings", config = "settings", features = "features",
        reminders = "reminders", quests = "quests", sources = "sources", about = "about" }
    if cmd == "" then
        ns.UI.Toggle()
    elseif cmd == "spec" then
        local aliases = { ass = "Assassination", assa = "Assassination", assassination = "Assassination", mut = "Assassination",
            combat = "Combat", com = "Combat", sub = "Subtlety", subtlety = "Subtlety", sublety = "Subtlety" }
        local want = aliases[arg]
        if want and ns.Specs[want] then
            ns.DB.SetSpec(want)
            ns.Print("Profile " .. ns.DB.ActiveId() .. " is now " .. want .. ".")
        else
            ns.UI.ShowPicker()
        end
    elseif cmd == "profile" or cmd == "swap" then
        local id = arg ~= "" and arg:upper() or ns.DB.OtherProfileId()
        if ns.DB.SwitchProfile(id) then ns.Print("Switched to profile " .. id .. " (" .. (ns.DB.ActiveSpec() or "no spec") .. ").") end
    elseif cmd == "hud" then
        ns.Features.Set("hud", not ns.Features.On("hud"))
        ns.Print("Rogue HUD " .. (ns.Features.On("hud") and "on." or "off."))
    elseif cmd == "reset-hud" then
        ns.db.char.rotation.point = nil
        ns.Hud.Place()
    elseif cmd == "bar" then
        if arg == "debug" then ns.RogueButtons.Debug() return end
        if InCombatLockdown() then ns.Print("Out of combat only.") return end
        if arg == "reset" then
            ns.RogueBar.ResetPosition()
            ns.SuppliesBar.ResetPosition()
            ns.Print("Rogue bar and supplies bar moved back to their default spots.")
        else
            ns.UI.Open("settings", "Features")
        end
    elseif cmd == "pins" then
        ns.MinimapPins.Toggle(arg == "on" and true or (arg == "off" and false or nil))
    elseif cmd == "remind" then
        CheckReminders(true)
    elseif tabs[cmd] then
        ns.UI.Open(tabs[cmd])
    else
        ns.Print("/frogue [home|poisons|pockets|settings] · also: log targets boxes locks reagents features reminders quests sources about")
        ns.Print("/frogue spec [ass|combat|sub] · /frogue profile [A|B] · /frogue hud · /frogue reset-hud · /frogue remind · /frogue bar [reset|debug] · /frogue pins [on|off]")
    end
end

-- Tim's decision: one slash command, /frogue.
SLASH_FOREVERROGUE1 = "/frogue"
SlashCmdList.FOREVERROGUE = Slash
