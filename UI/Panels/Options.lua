-- Settings: Features · Specs · Reminders · About the data · About.
-- Features lists every feature with its on/off switch and, while on, its options.
local _, ns = ...
local UI = ns.UI

UI.SettingsSections = UI.SettingsSections or {}
local S = UI.SettingsSections

local TABS = { "Features", "Specs", "Reminders", "About the data", "About" }
local tab = "Features"

-- Cycle a setting through steps (button label "5 min" -> next value).
local function cycle(cfgT, key, steps, after)
    return function()
        local nextV = steps[1]
        for i, v in ipairs(steps) do if v == cfgT[key] then nextV = steps[i + 1] or steps[1] end end
        cfgT[key] = nextV
        if after then after() end
        UI.Refresh()
    end
end

local function dim(t) return UI.Hex(UI.C.dim) .. t .. "|r" end

local function keyRow(L, key, what, startCapture, clear)
    L:Row({ title = what .. " key", sub = key and "Pressing it presses the button, even if the key is bound to something else in Blizzard's menu." or "No key set (none by default).",
        right = key and (UI.Hex(UI.C.good) .. key .. "|r") or dim("none") })
    L:Buttons({
        { label = "Set key", onClick = startCapture, tip = "Press any key (Shift/Ctrl/Alt combos work). Esc cancels. Out of combat only." },
        { label = "Clear key", onClick = function() clear(nil) UI.Refresh() end },
    })
end

-- Per-feature options, shown under a feature while it's on.
local OPTIONS = {}

OPTIONS.hud = function(L)
    local r = ns.db.char.rotation
    L:Check("  Only in combat", r.showInCombatOnly, function(v) r.showInCombatOnly = v ns.Fire("HUD_TOGGLE") end)
    L:Check("  Next-ability hint for my spec", r.hint, function(v) r.hint = v ns.Fire("HUD_TOGGLE") end,
        "Icons for what to press next, from the research's priority list for your spec. Advice only: it never casts.")
    L:Check("  Sound at 5 combo points", r.cpSound, function(v) r.cpSound = v end)
    local p = ns.DB.Profile()
    local items = {}
    for _, ctx in ipairs({ "solo", "dungeon", "raid" }) do
        table.insert(items, { label = ns.Rotation.CONTEXT_LABELS[ctx], active = (p.rotationContext or "solo") == ctx,
            onClick = function() p.rotationContext = ctx ns.Fire("HUD_TOGGLE") UI.Refresh() end })
    end
    L:Buttons(items, 100)
    L:Buttons({ { label = "Reset HUD position", onClick = function() r.point = nil ns.Fire("HUD_RESET") end } })
    L:Text(dim("No energy tick timer: two sources say Forever's energy regenerates continuously (not confirmed by Blizzard)."), { size = 11, indent = 30 })
end

OPTIONS.poisonButtons = function(L)
    local ch = ns.db.char
    local function hand(label, cfgKey, keyName)
        L:Check("  " .. label, ch[cfgKey].enabled, function(v)
            if InCombatLockdown() then ns.Print("Out of combat only.") return end
            ch[cfgKey].enabled = v
            ns.RefreshBars()
            UI.Refresh()
        end)
        keyRow(L, ch[cfgKey].key, label, function() ns.RogueButtons.StartKeyCapture(keyName) end, function(k) ns.RogueButtons.SetKey(keyName, k) end)
    end
    hand("Main-hand button", "poisonMH", "poisonmh")
    hand("Off-hand button (from level 10)", "poisonOH", "poisonoh")
    L:Buttons({ { label = "Pick poisons", onClick = function() UI.Select("poisons") end },
        { label = "Reset bar position", onClick = function() if not InCombatLockdown() then ns.RogueBar.ResetPosition() end end } })
end

OPTIONS.pickLock = function(L)
    local ch = ns.db.char
    keyRow(L, ch.pickLock.key, "Pick Lock", function() ns.RogueButtons.StartKeyCapture("picklock") end, function(k) ns.RogueButtons.SetKey("picklock", k) end)
end

OPTIONS.supplies = function(L)
    local sc = ns.db.char.supplies
    for _, kind in ipairs(ns.Supplies.KINDS) do
        L:Check("  " .. ns.Supplies.LABELS[kind], sc.show[kind] ~= false, function(v)
            if InCombatLockdown() then ns.Print("Out of combat only.") return end
            sc.show[kind] = v
            ns.RefreshBars()
            UI.Refresh()
        end)
    end
    L:Buttons({ { label = "Reset bar position", onClick = function() if not InCombatLockdown() then ns.SuppliesBar.ResetPosition() end end } })
end

OPTIONS.reminders = function(L)
    local cfg = ns.db.char.reminders
    local function check(label, key)
        L:Check("  " .. label, cfg[key], function(v) cfg[key] = v ns.Fire("REMINDERS_CHANGED") UI.Refresh() end)
    end
    check("Poisons on both weapons (once you have poisons)", "poisons")
    check("Reagents for spells I know (Flash Powder, Blinding Powder)", "reagents")
    check("Thieves' Tools once I know Pick Lock", "thievesTools")
    check("Class quests", "classQuests")
    L:Row({ title = "Poison running out", sub = "Remind (and re-arm the poison button) under this much time or these many charges.",
        button = { label = cfg.poisonMinutes .. " min", onClick = cycle(cfg, "poisonMinutes", { 3, 5, 10, 15 }, ns.RefreshBars) } })
    L:Row({ title = "Poison charges", sub = "Only when the game shows charges.",
        button = { label = cfg.poisonCharges .. " charges", onClick = cycle(cfg, "poisonCharges", { 10, 15, 20, 30 }, ns.RefreshBars) } })
    L:Row({ title = "Low reagents", sub = "Flash Powder or Blinding Powder below this count.",
        button = { label = "under " .. cfg.reagentLow, onClick = cycle(cfg, "reagentLow", { 1, 3, 5, 10 }, ns.RefreshBars) } })
end

OPTIONS.pockets = function(L)
    local pk = ns.db.char.pockets
    L:Check("  Pockets-this-session counter on the Rogue bar", pk.counter, function(v) pk.counter = v ns.RefreshBars() UI.Refresh() end)
end

OPTIONS.pocketPins = function(L)
    local cfg = ns.db.char.pocketPins
    L:Check("  Researched spots (fan guides, GoldScout hotspots)", cfg.research, function(v) cfg.research = v ns.MinimapPins.Refresh() UI.Refresh() end)
    L:Check("  My own spots (from the log)", cfg.mine, function(v) cfg.mine = v ns.MinimapPins.Refresh() UI.Refresh() end)
end

OPTIONS.tooltips = function(L)
    local g = ns.db.global
    L:Check("  Show what improves (stat changes)", g.tooltip.showStats, function(v) g.tooltip.showStats = v end)
    L:Row({ title = "Hit/crit value", sub = "How many points of Agility/attack power 1% hit or crit (or 1 weapon DPS) is worth. An addon assumption, not from the research.",
        button = { label = g.percentScale .. " per 1%", onClick = cycle(g, "percentScale", { 5, 8, 10, 12, 14, 20 }, ns.Stats.ClearCache) } })
end

OPTIONS.bagHighlight = function(L)
    local g = ns.db.global
    L:Check("  Tell me when an upgrade lands in my bags", g.bags.toast, function(v) g.bags.toast = v end)
end

S.Features = function(L, c)
    L:Text("Every feature can be switched off. Off means off: no events, no frames, no reminders. Switches work right away; the ones marked \"button\" change only out of combat (Blizzard rule), so a switch flipped in combat applies when combat ends.", { size = 12 })
    local group
    for _, d in ipairs(ns.Features.LIST) do
        if d.group ~= group then
            group = d.group
            L:Label(group)
        end
        local on = ns.Features.Shown(d.key)
        local pending = ns.Features.pending[d.key] ~= nil
        L:Check(d.label .. (d.secure and dim("  (button)") or "") .. (pending and (UI.Hex(UI.C.warn) .. "  after combat|r") or ""), on,
            function(v) ns.Features.Set(d.key, v) UI.Refresh() end, d.desc)
        L:Text(dim(d.desc), { size = 11, indent = 30 })
        if on and not pending and OPTIONS[d.key] then OPTIONS[d.key](L) end
    end
    L:Space(6)
    L:Buttons({
        { label = "All on", onClick = function() ns.Features.SetAll(true) UI.Refresh() end },
        { label = "All off", onClick = function() ns.Features.SetAll(false) UI.Refresh() end },
    })
    L:Text(dim("Keys: none by default; pick keys your desktop doesn't use (Super/Meta combos are never offered). Slash: /frogue · /frogue spec ass|combat|sub · /frogue hud · /frogue pins · /frogue bar [reset|debug] · /frogue remind"), { size = 12 })
end

S.Specs = function(L, c)
    local g, ch = ns.db.global, ns.db.char
    L:Text(dim("Your spec picks the suggested poisons, the HUD hint and the gear tips."), { size = 12 })
    for _, id in ipairs(ns.DB.PROFILE_IDS) do
        local p = ns.DB.Profile(id)
        local items = {}
        for _, spec in ipairs(ns.SPEC_ORDER) do
            table.insert(items, { label = spec, active = p.spec == spec, onClick = function()
                ns.DB.SetSpec(spec, id)
                UI.Refresh()
            end })
        end
        L:Text(("Profile %s · talent spec %s%s"):format(id, id == "A" and "1" or "2", ns.DB.ActiveId() == id and (UI.Hex(UI.C.good) .. "  (active)|r") or ""))
        L:Buttons(items, 110)
    end
    local cb = L:Check("Switch profile automatically with my talent spec", ch.autoSwitch, function(v)
        ch.autoSwitch = v
        if v then ns.DualSpec.Sync() end
        UI.Refresh()
    end, "Swapping talent specs (dual spec, level 40) swaps the addon profile: spec 1 -> A, spec 2 -> B.")
    if not ns.DualSpec.IsAvailable() then
        cb:Disable()
        L:Text(dim("This client doesn't expose the talent-group API."), { size = 12, indent = 30 })
    else
        local grp = ns.DualSpec.ActiveGroup()
        L:Text(dim(ns.DualSpec.HasDualSpec() and ("Dual spec learned. Active talent spec: " .. tostring(grp or "?") .. ".")
            or "Dual spec not learned yet (level 40, at your class trainer). The plan: Combat on A, Subtlety on B."), { size = 12, indent = 30 })
    end
    L:Check("Debug messages", g.debug, function(v) g.debug = v end)
end

S.About = function(L, c)
    local version = tostring(ns.VERSION)
    if not version:match("^v") then version = "v" .. version end
    L:Row({ icon = ns.NEUTRAL_ICON, title = ns.TITLE .. " " .. version,
        sub = "What a Rogue uses while playing World of Warcraft: Forever, for every Rogue race and both factions. Every feature has its own switch." })
    L:Label("Tested on")
    L:Row({ icon = "Interface\\Icons\\Ability_Stealth", title = "Rip",
        sub = "Human Rogue of the Alliance, on the CAMWOWUS2Realm1PvE realm (Normal). Rip is the test character and the default persona in these pages." })
    L:Text(UI.Hex(UI.C.dim) .. "If your pockets feel lighter in Northshire Valley, say hello.|r", { size = 12 })
    L:Label("Links")
    L:Link("Website", "https://forever-rogue.myazerothlife.com")
    L:Label("Sister addons")
    L:Link("Andric's Addon (Priest)", "https://andricsaddon.myazerothlife.com")
    L:Link("Parzelle's Addon (Mage)", "https://parzelles-addon.myazerothlife.com")
    L:Link("Tristan's Addon (Paladin)", "https://tristans-addon.myazerothlife.com")
    L:Link("Tazu's Addon (Shaman)", "https://tazus-addon.myazerothlife.com")
    L:Link("My Azeroth Life", "https://myazerothlife.com")
    L:Label("Credits")
    L:Row({ title = "Made by Nine Point Labs", sub = "Free and open source, MIT licence." })
    L:Row({ title = "Information from Blizzard, Icy Veins, Wowhead, wowfdb and endgametools", sub = "Credited per fact: see About the data, or the Sources & notes link on each screen. Single-source fan-site facts are marked unconfirmed." })
    L:Row({ title = "Community pickpocket data: GoldScout (wowgoldscout.com)", sub = "Crowdsourced by GoldScout addon users; shown with sample sizes and marked unconfirmed." })
    L:Text(UI.Hex(UI.C.dim) .. "Forever Rogue is an unofficial fan project, not affiliated with or endorsed by Blizzard Entertainment. World of Warcraft and Warcraft are trademarks of Blizzard Entertainment, Inc.|r", { size = 11 })
end

UI.RegisterPanel({
    key = "settings", label = "Settings",
    setSub = function(sub) for _, t in ipairs(TABS) do if t == sub then tab = sub end end end,
    render = function(L, c)
        L:Title("Settings")
        local items = {}
        for _, t in ipairs(TABS) do
            table.insert(items, { label = t, active = tab == t, onClick = function() tab = t UI.Refresh() end })
        end
        L:Tabs(items)
        local fn = S[tab] or S.Features
        fn(L, c)
    end,
})
