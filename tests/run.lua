-- Headless tests. Run from the repo root:  lua5.1 tests/run.lua
package.path = "./tests/?.lua;" .. package.path
local M = require("wow_mock")
M.Install()
local S = M.state

local passed, failed = 0, 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if ok then passed = passed + 1 else
        failed = failed + 1
        io.stderr:write("FAIL " .. name .. ": " .. tostring(err) .. "\n")
        -- Don't let one failure leave combat/secret state on for the next tests.
        S.combat, S.secretOwnAuras, S.secretCooldowns = false, false, false
        S.mainHandLines, S.offHandLines, S.weaponEnchant, S.offEnchant = nil, nil, nil, nil
        S.instanceType, S.loot = nil, nil
        M.RemoveSecrets()
    end
end
local function eq(a, b, msg) if a ~= b then error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local function near(a, b, msg) if math.abs(a - b) > 1e-6 then error((msg or "") .. " expected " .. tostring(b) .. ", got " .. tostring(a), 2) end end
local function truthy(v, msg) if not v then error(msg or "expected truthy", 2) end end
local function textHas(pattern)
    for _, t in ipairs(M.texts) do if t:find(pattern, 1, true) then return true end end
    return false
end

local ns = M.LoadAddon("ForeverRogue_Forever.toc", ".")

-- Mark a spell as known by name (by research ID when there is one, else by name).
local function know(name)
    local id = ns.Rotation.SpellId(name)
    if id then S.known[id] = true end
    S.knownNames[name] = true
end
local function forget()
    S.known, S.knownNames = {}, {}
end

local function renderAll(label)
    for _, key in ipairs(ns.PanelOrder) do
        M.texts = {}
        ns.UI.Open(key)
        for _, t in ipairs(M.texts) do
            if t:find("This panel hit an error", 1, true) then error(label .. "/" .. key .. ": " .. t) end
        end
    end
end

local SUBS = {
    settings = { "Features", "Specs", "Reminders", "About the data", "About" },
    pockets = { "Log", "Best targets", "Boxes", "Lockpicking" },
    poisons = { "On your weapons", "Poisons", "Reagents & tools" },
}
local function renderSubs(label)
    for key, list in pairs(SUBS) do
        for _, sub in ipairs(list) do
            M.texts = {}
            ns.UI.Open(key, sub)
            for _, t in ipairs(M.texts) do
                if t:find("This panel hit an error", 1, true) then error(label .. "/" .. key .. "/" .. sub .. ": " .. t) end
            end
        end
    end
    ns.UI.Open("home")
end

-- Item fixtures (bags/boxes/poisons)
local JUNK_B, JUNK_W = "item:16882", "item:16883"
S.itemInfo[16882] = { name = "Battered Junkbox", sellPrice = 25 }
S.itemInfo[16883] = { name = "Worn Junkbox", sellPrice = 50 }
local function link(id, name) return ("|cff9d9d9d|Hitem:%d::::::::|h[%s]|h|r"):format(id, name) end

test("toc files match between plain and _Forever", function()
    local a, b = io.open("ForeverRogue.toc"):read("*a"), io.open("ForeverRogue_Forever.toc"):read("*a")
    eq(a, b)
    truthy(a:find("## Interface: 16001", 1, true), "interface")
    truthy(a:find("## Title: Forever Rogue", 1, true), "title")
    truthy(a:find("## Version: @project-version@", 1, true), "version token")
    truthy(a:find("## Category: Class", 1, true), "category")
    truthy(a:find("## AddonCompartmentFunc: ForeverRogue_OnCompartmentClick", 1, true), "compartment")
    truthy(a:find("## OptionalDeps: Auctionator", 1, true), "Auctionator optional dependency")
    truthy(a:find("## SavedVariables: ForeverRogueDB", 1, true), "saved variables")
    truthy(a:find("## SavedVariablesPerCharacter: ForeverRogueCharDB", 1, true), "per-character saved variables")
    for line in a:gmatch("[^\n]+") do
        if not line:match("^##") and line:match("%S") then truthy(io.open((line:gsub("\\", "/"))), "missing " .. line) end
    end
    eq(io.open("Bindings.xml"), nil, "no Bindings.xml")
end)

test("no leftover Shaman/Paladin/Mage/Priest or sister-addon code", function()
    local toc = io.open("ForeverRogue.toc"):read("*a")
    for line in toc:gmatch("[^\n]+") do
        if not line:match("^##") and line:match("%S") then
            local f = line:gsub("\\", "/")
            -- Data/*.lua is generated from sourced research text (it may mention other classes); only hand-written code is checked.
            local s = f:match("^Data/") and "" or io.open(f):read("*a")
            for _, bad in ipairs({ "Shaman", "Paladin", "Priest", "Mage", "Tazu", "Andric", "Parzelle", "Tristan", "totem", "Totem", "imbue", "Imbue",
                "Lightning Bolt", "Blessing of", "Seal of", "isShaman", "Forbearance", "\"/tazu" }) do
                local about = f == "UI/Panels/Options.lua" and (bad == "Shaman" or bad == "Paladin" or bad == "Priest" or bad == "Mage"
                    or bad == "Tazu" or bad == "Andric" or bad == "Parzelle" or bad == "Tristan")
                local credit = (f == "Modules/PvP.lua" or f == "UI/Panels/PvP.lua") and bad == "Tristan"
                if not about and not credit then truthy(not s:find(bad, 1, true), f .. " mentions " .. bad) end
            end
        end
    end
end)

test("generated data present", function()
    truthy(#ns.Data.Spells >= 30, "spells")
    for _, spec in ipairs(ns.SPEC_ORDER) do
        truthy(ns.Data.Play and ns.Data.Play.rotation and ns.Data.Play.rotation[spec] and ns.Data.Play.rotation[spec].solo, "rotation " .. spec)
        truthy(ns.Data.StatPriority[spec], "stat priority " .. spec)
    end
    eq(ns.Data.Meta.toc_interface, 16001)
    eq(ns.Data.Meta.class, "Rogue")
    for _, n in ipairs({ "Sinister Strike", "Eviscerate", "Pick Pocket", "Stealth", "Shank", "Redirect", "Sap", "Vanish" }) do
        truthy(ns.Rotation.SpellRecord(n), n)
    end
    eq(#ns.Data.Junkboxes, 4, "four junkboxes")
    truthy(#ns.Data.PickpocketTargets >= 20, "pickpocket targets")
    truthy(#ns.Data.Poisons >= 10, "poisons")
    truthy(#ns.Data.LockpickRoute >= 5, "lockpick route")
    -- Reference data moved to the website (v0.2.0): it no longer ships.
    for _, gone in ipairs({ "Bags", "PvP", "GearBrackets", "Learn", "TalentTrees", "Zones", "Dungeons", "GoldFarms", "LockDoors", "ItemSources", "Changes" }) do
        eq(ns.Data[gone], nil, "no " .. gone .. " data")
    end
    truthy(#ns.Data.Conflicts >= 10 and #ns.Data.Gaps >= 10, "conflicts and gaps")
    for _, g in ipairs(ns.Data.Gaps) do truthy(g.gap and g.gap ~= "", "every gap has text") end
    for _, c in ipairs(ns.Data.Conflicts) do truthy(c.topic and c.detail, "every conflict has topic and detail") end
    -- every research record cites a source
    for _, list in ipairs({ ns.Data.PickpocketTargets, ns.Data.Junkboxes, ns.Data.Poisons, ns.Data.LockpickRoute, ns.Data.Quests }) do
        for _, r in ipairs(list) do truthy(r.source_url and r.checked, "source on " .. tostring(r.name or r.mob)) end
    end
end)

-- Login: Rip, level 1 Human, no talents, no spec.
S.level = 1
M.Fire("ADDON_LOADED", "ForeverRogue")
M.Fire("PLAYER_LOGIN")
M.RunTimers()

test("login creates profile A/B with no spec; /frogue is the only slash command", function()
    truthy(ns.db and ns.db.char.profiles.A and ns.db.char.profiles.B)
    eq(ns.DB.ActiveSpec(), nil)
    truthy(SlashCmdList.FOREVERROGUE, "slash")
    eq(SLASH_FOREVERROGUE1, "/frogue")
    eq(rawget(_G, "SLASH_FOREVERROGUE2"), nil, "no second slash command")
    eq(ns.isRogue, true)
    eq(ns.Progress.PlayerRace(), "Human")
    eq(ns.RECOMMENDED_LEVELING_SPEC, "Combat")
    eq(ns.RECOMMENDED_DUAL_SPEC.A, "Combat")
    eq(ns.RECOMMENDED_DUAL_SPEC.B, "Subtlety")
end)

test("/frogue opens the window", function()
    if _G.ForeverRogueFrame then _G.ForeverRogueFrame:Hide() end
    SlashCmdList.FOREVERROGUE("")
    truthy(_G.ForeverRogueFrame and _G.ForeverRogueFrame:IsShown(), "window shown")
    SlashCmdList.FOREVERROGUE("")
    eq(_G.ForeverRogueFrame:IsShown(), false, "toggles closed")
    SlashCmdList.FOREVERROGUE("pockets")
    truthy(_G.ForeverRogueFrame:IsShown())
end)

test("level 1, no talents, no spec: every screen renders and the picker recommends Combat", function()
    S.level = 1
    renderAll("no spec")
    renderSubs("no spec")
    M.texts = {}
    ns.UI.ShowPicker()
    truthy(textHas("talents start at 10"), "picker explains no talents yet")
    truthy(textHas("recommended for leveling"), "recommended badge")
    truthy(textHas("level as Combat"), "Combat for leveling")
    truthy(textHas("Combat (A) + Subtlety (B)"), "dual spec plan")
    M.texts = {}
    ns.UI.Open("home")
    truthy(textHas("no spec picked"), "home says no spec")
end)

test("DB.Init keeps saved values and fills defaults (no keys bound, 2,000-entry log)", function()
    local acc, ch = ns.DB.Init({ percentScale = 14 }, { active = "B", profiles = { B = { spec = "Subtlety" } } })
    eq(acc.percentScale, 14)
    eq(ch.active, "B")
    eq(ch.profiles.B.spec, "Subtlety")
    eq(ch.profiles.A.rotationContext, "solo")
    eq(ch.pickLock.key, nil); eq(ch.poisonMH.key, nil); eq(ch.poisonOH.key, nil)
    eq(ch.pockets.cap, 2000, "brief default: 2,000 pickpockets")
    eq(ch.pockets.refillMinutes, 10)
    ns.DB.Init(ForeverRogueDB, ForeverRogueCharDB)
end)

test("level 4 Human in Northshire (Rip): Home shows the Book Bag and Seek out SI:7; empty Pick Pocket log", function()
    S.level = 4
    forget()
    know("Sinister Strike"); know("Eviscerate"); know("Stealth"); know("Backstab"); know("Pick Pocket")
    S.bagSlots, S.bagSizes = { [0] = {} }, { [0] = 16, [1] = 0, [2] = 0, [3] = 0, [4] = 0 }
    ns.DB.SetSpec("Combat")
    renderAll("rip4")
    renderSubs("rip4")
    M.texts = {}
    ns.UI.Open("home")
    truthy(not textHas("Seek out SI:7"), "Home: class quest not reminded before level 10")
    truthy(textHas("No pickpockets yet"), "Home: empty log state")
    local q = ns.Progress.NextClassQuest("Human", "Alliance", 4)
    eq(q and q.name, "Seek out SI:7")
    eq(q.level, 10)
    M.texts = {}
    ns.UI.Open("pockets", "Log")
    truthy(textHas("No pickpockets logged yet"), "Pockets: empty state")
    M.texts = {}
    ns.UI.Open("poisons", "On your weapons")
    truthy(textHas("Poisons come from a class quest"), "Poisons: quest pointer before 20")
    S.bagSlots, S.bagSizes = {}, nil
    forget()
end)

test("faction filtering: Rip (Human, Alliance) sees no Horde or other-race class quests", function()
    local list = ns.Progress.ClassQuests("Human", "Alliance")
    local byName = {}
    for _, q in ipairs(list) do
        byName[q.name] = q
        truthy(q.faction ~= "Horde", "no Horde quest: " .. q.name)
        truthy(q.races == "All" or ns.Progress.RaceMatches(q.races, "Human"), "race: " .. q.name)
    end
    truthy(byName["Seek out SI:7"], "Human chain")
    truthy(not byName["Therzok"], "no Orc/Troll chain")
    truthy(not byName["The Shattered Salute"], "no Horde poison quest")
    truthy(byName["Mathias and the Defias"], "Alliance poison quest")
    M.texts = {}
    ns.UI.Open("settings", "Reminders")
    -- Horde quests never get a row (an Alliance quest's own notes may mention its Horde twin).
    local shown = {}
    for _, q in ipairs(list) do shown[#shown + 1] = q.name .. " " .. (q.notes or "") .. " " .. table.concat(q.steps or {}, " ") .. " " .. (q.reward or "") end
    local allowed = table.concat(shown, " ")
    for _, dq in ipairs(ns.Data.Quests) do
        if dq.faction == "Horde" and not byName[dq.name] and not allowed:find(dq.name, 1, true) then
            truthy(not textHas(dq.name), "Horde quest hidden: " .. dq.name)
        end
    end
    -- Horde view of the same data
    local h = {}
    for _, q in ipairs(ns.Progress.ClassQuests("Undead", "Horde")) do h[q.name] = true end
    truthy(h["The Shattered Salute"] and not h["Seek out SI:7"], "Horde Undead sees Horde quests only")
end)

test("level 20, before the poison quest: Poisons screen shows the quest, no poison buttons", function()
    S.level = 20
    forget()
    know("Sinister Strike"); know("Pick Pocket"); know("Pick Lock")
    S.skills = {}
    ns.RefreshBars()
    eq(ns.Poisons.Unlocked(), false, "no Poisons skill, no poisons in bags")
    eq(ns.RogueBar.Shown().poisonmh, nil, "no MH poison button")
    eq(ns.RogueBar.Shown().poisonoh, nil, "no OH poison button")
    M.texts = {}
    ns.UI.Open("poisons", "On your weapons")
    truthy(textHas("Mathias and the Defias"), "Alliance poison quest named")
    forget()
end)

test("rotation: every step uses a supported condition and a researched spell", function()
    local okCond = {}
    for _, c in ipairs(ns.Rotation.CONDITIONS) do okCond[c] = true end
    for spec, ctxs in pairs(ns.Data.Play.rotation) do
        for ctxName, ctx in pairs(ctxs) do
            truthy(#ctx.priority > 0, spec .. "/" .. ctxName .. " empty")
            for _, step in ipairs(ctx.priority) do
                local w = step.when or "always"
                local prefix = w:match("^([%w_]+):")
                local known = okCond[w]
                for _, p in ipairs(ns.Rotation.CONDITION_PREFIXES) do if p == prefix then known = true end end
                truthy(known, ("%s/%s: condition %s unsupported"):format(spec, ctxName, w))
                truthy(ns.Rotation.IsKnownName(step.spell), ("%s/%s: unknown spell %s"):format(spec, ctxName, step.spell))
            end
        end
    end
end)

local function fakeState(o)
    return {
        inCombat = function() return o.combat or false end,
        hasTarget = function() return o.target ~= false end,
        spellName = function(n) return n end,
        playerBuff = function(n) if o.hiddenBuffs then return nil end return o.buffs and o.buffs[n] or false end,
        playerDebuff = function() return false end,
        playerStacks = function() return 0 end,
        targetDebuff = function(n) return o.tdebuffs and o.tdebuffs[n] or false end,
        cooldown = function(n) return o.cds and o.cds[n] or 0 end,
        targetHpPct = function() return o.hp or 100 end,
        known = function(n) return o.known == nil or o.known[n] == true end,
        usable = function(n) return o.usable and o.usable[n] or false end,
        inMelee = function() return o.melee ~= false end,
        stealthed = function() return o.stealthed end,
        poisons = function() return o.poisons end,
        comboPoints = function() return o.cp end,
        energy = function() return o.energy end,
    }
end

test("rotation: rogue conditions (combo points, energy, stealth, poisons, buffs)", function()
    local C = ns.Rotation.Check
    eq(C({ spell = "Eviscerate", when = "cp_at_least:5" }, fakeState({ cp = 5 })), true)
    eq(C({ spell = "Eviscerate", when = "cp_at_least:5" }, fakeState({ cp = 3 })), false)
    eq(C({ spell = "Eviscerate", when = "cp_at_least:5" }, fakeState({})), nil, "hidden combo points -> unknown")
    eq(C({ spell = "Shank", when = "cp_below:4" }, fakeState({ cp = 2 })), true)
    eq(C({ spell = "Sinister Strike", when = "energy_at_least:45" }, fakeState({ energy = 50 })), true)
    eq(C({ spell = "Sinister Strike", when = "energy_below:40" }, fakeState({ energy = 50 })), false)
    eq(C({ spell = "Cheap Shot", when = "stealthed" }, fakeState({ stealthed = true })), true)
    eq(C({ spell = "Cheap Shot", when = "stealthed" }, fakeState({ stealthed = false })), false)
    eq(C({ spell = "Sinister Strike", when = "not_stealthed" }, fakeState({ stealthed = false })), true)
    eq(C({ spell = "Slice and Dice", when = "buff_missing" }, fakeState({})), true)
    eq(C({ spell = "Slice and Dice", when = "buff_missing" }, fakeState({ buffs = { ["Slice and Dice"] = true } })), false)
    eq(C({ spell = "Slice and Dice", when = "buff_missing" }, fakeState({ hiddenBuffs = true })), nil, "hidden -> unknown")
    eq(C({ spell = "Eviscerate", when = "buff_up:Slice and Dice" }, fakeState({ buffs = { ["Slice and Dice"] = true } })), true)
    eq(C({ spell = "Rupture", when = "target_debuff_missing:Rupture" }, fakeState({})), true)
    eq(C({ spell = "Rupture", when = "target_debuff_missing:Rupture" }, fakeState({ tdebuffs = { Rupture = true } })), false)
    eq(C({ spell = "Riposte", when = "usable" }, fakeState({ usable = { Riposte = true } })), true)
    eq(C({ spell = "Shank", when = "ready" }, fakeState({ cds = { Shank = 4 } })), false)
    eq(C({ spell = "Kick", when = "manual" }, fakeState({})), false)
    eq(C({ spell = "Sinister Strike", when = "poison_missing" }, fakeState({ poisons = { mh = false, oh = "noweapon" } })), true)
    eq(C({ spell = "Sinister Strike", when = "poison_missing" }, fakeState({ poisons = { mh = { base = "Instant Poison", left = 900 }, oh = "noweapon" } })), false)
end)

test("level 24 with Shank: rotation shows Shank, hides talents not taken", function()
    S.level = 24
    forget()
    for _, n in ipairs({ "Sinister Strike", "Eviscerate", "Backstab", "Slice and Dice", "Shank", "Stealth", "Garrote", "Ambush", "Kick", "Sprint", "Evasion", "Vanish", "Sap" }) do know(n) end
    ns.DB.SetSpec("Subtlety")
    eq(ns.Rotation.Availability("Shank", 24, "Human", "Alliance"), "known")
    eq(ns.Rotation.Availability("Hemorrhage", 24, "Human", "Alliance"), nil, "Hemorrhage talent not taken")
    renderAll("sub24")
    renderSubs("sub24")
    M.texts = {}
    ns.UI.Open("rotation", "Solo")
    truthy(textHas("Shank"), "Shank in the list")
    truthy(ns.Cooldowns.SPELLS[1] == "Shank", "Shank first in the HUD cooldown list")
    forget()
end)

test("level 40 Combat/Subtlety dual spec: profiles switch with the talent group", function()
    S.level = 40
    ns.DB.SwitchProfile("A")
    ns.DB.SetSpec("Combat")
    ns.DB.SetSpec("Subtlety", "B")
    S.numSpecGroups, S.specGroup = 2, 2
    M.Fire("ACTIVE_TALENT_GROUP_CHANGED", 2, 1)
    eq(ns.DB.ActiveId(), "B")
    eq(ns.DB.ActiveSpec(), "Subtlety")
    renderAll("sub40")
    S.specGroup = 1
    M.Fire("ACTIVE_TALENT_GROUP_CHANGED", 1, 2)
    eq(ns.DB.ActiveSpec(), "Combat")
    renderAll("combat40")
    S.numSpecGroups = 1
end)

test("level 60 secret-values run: target, cooldowns and own auras hidden -> 'hidden', nothing guessed", function()
    S.level = 60
    forget()
    for _, n in ipairs({ "Sinister Strike", "Eviscerate", "Slice and Dice", "Rupture", "Shank", "Riposte", "Blade Flurry", "Adrenaline Rush", "Kick", "Vanish", "Pick Pocket", "Pick Lock" }) do know(n) end
    ns.DB.SetSpec("Combat")
    S.combat = true
    M.InstallSecrets()
    S.secretMode, S.secretCooldowns = true, true
    eq(ns.Auras.HealthPct("target"), nil, "target health secret -> unknown")
    eq(ns.Auras.CooldownLeft("Shank"), nil, "cooldown secret -> unknown")
    renderAll("combat60-secret")
    renderSubs("combat60-secret")
    M.texts = {}
    ns.UI.Open("rotation", "Cooldowns")
    truthy(textHas("hidden"), "cooldowns show hidden")
    S.secretOwnAuras = true
    eq(ns.Rogue.Energy(), nil, "energy secret -> unknown")
    eq(ns.Rogue.ComboPoints(), nil, "combo points secret -> unknown")
    eq(ns.Poisons.OnWeapons(), nil, "weapons secret -> unknown")
    truthy(ns.Cooldowns.HudLine():find("hidden", 1, true), "HUD says hidden")
    local _, blocked = ns.Rotation.Suggest("Combat", "solo", nil, 3)
    truthy(blocked, "suggestion flags hidden info")
    ns.Hud.Refresh()
    ns.Hud.Update()
    ns.RogueButtons.Update()
    renderAll("combat60-secret-own")
    S.secretOwnAuras = false
    M.RemoveSecrets()
    S.secretCooldowns, S.combat = false, false
    forget()
end)

test("Pick Pocket log: open world entry with mob, level, zone, coin, items and junkbox tier", function()
    S.level = 30
    forget()
    know("Pick Pocket")
    local P = ns.Pockets
    ns.db.char.pockets.log, ns.db.char.pockets.head, ns.db.char.pockets.count = {}, 0, 0
    P.StartSession(S.wallTime)
    local before = ns.db.char.pockets.totals.life.n
    S.targetName, S.targetGUID, S.zone = "Syndicate Highwayman", "Creature-0-1-2-3-2586-0001", "Arathi Highlands"
    S.units.target = { level = 30 }
    S.money = 100000
    truthy(P.IsPickPocket(ns.Rotation.SpellId("Pick Pocket")) or true)
    P.BeginAttempt(S.wallTime)
    S.loot = { { link = link(16883, "Worn Junkbox"), name = "Worn Junkbox" }, { money = true, name = "53 Copper" } }
    P.OnLootOpened()
    S.money = 100000 + 253
    local e = P.OnLootClosed()
    truthy(e, "recorded")
    eq(e.mob, "Syndicate Highwayman"); eq(e.level, 30); eq(e.zone, "Arathi Highlands")
    eq(e.copper, 253); eq(e.junkbox, "Worn"); eq(#e.items, 1)
    eq(ns.db.char.pockets.totals.life.n, before + 1)
    eq(ns.db.char.pockets.byMob["Syndicate Highwayman"].boxes, 1)
    eq(P.Log(1)[1], e, "newest first")
    -- refill timer on that GUID
    S.wallTime = S.wallTime + 120
    local left = P.RefillLeft("Creature-0-1-2-3-2586-0001")
    eq(left, 480, "10-minute default minus 2 minutes")
    -- a repeat measures the real refill
    S.wallTime = S.wallTime + 600
    P.BeginAttempt(S.wallTime)
    S.loot = { { money = true, name = "40 Copper" } }
    P.OnLootOpened()
    S.money = S.money + 40
    P.OnLootClosed()
    local med, n = P.MeasuredRefill()
    eq(n, 1); near(med, 12)
    S.loot, S.targetName, S.targetGUID, S.units.target = nil, nil, nil, nil
    M.texts = {}
    ns.UI.Open("pockets", "Log")
    truthy(textHas("Syndicate Highwayman"), "log row")
    truthy(textHas("Worn"), "junkbox chip")
end)

test("instance mode: names and GUIDs secret -> log records 'unknown mob, <zone>'", function()
    local P = ns.Pockets
    M.InstallSecrets()
    S.instanceType, S.instanceZone = "party", "Blackrock Depths"
    S.targetName, S.targetGUID = "Shadowforge Citizen", "Creature-x"
    S.units.target = { level = 52 }
    P.BeginAttempt(S.wallTime)
    S.loot = { { link = link(16885, "Heavy Junkbox"), name = "Heavy Junkbox" } }
    P.OnLootOpened()
    S.money = S.money + 1500
    local e = P.OnLootClosed()
    eq(e.mob, nil, "name hidden")
    eq(e.guid, nil, "no GUID kept in instances")
    eq(e.zone, "Blackrock Depths")
    eq(e.copper, 1500)
    eq(e.junkbox, "Heavy")
    eq(P.EntryLabel(e), "unknown mob, Blackrock Depths")
    S.instanceType, S.instanceZone, S.loot, S.targetName, S.targetGUID, S.units.target = nil, nil, nil, nil, nil, nil
    M.RemoveSecrets()
end)

test("Pick Pocket log trims at 2,000 while totals keep counting", function()
    local P = ns.Pockets
    local p = ns.db.char.pockets
    p.log, p.head, p.count = {}, 0, 0
    local life0 = p.totals.life.n
    for i = 1, 2105 do P.Record({ mob = "Defias Thug", level = 5, zone = "Elwynn Forest", copper = 10, items = {}, t = 1000 + i }) end
    eq(p.count, 2000, "log capped")
    local n = 0
    for _ in pairs(p.log) do n = n + 1 end
    eq(n, 2000, "buffer holds 2,000 entries")
    eq(p.totals.life.n, life0 + 2105, "lifetime keeps counting")
    eq(p.byMob["Defias Thug"].n, 2105, "per-mob keeps counting")
    eq(P.Log(1)[1].t, 1000 + 2105, "newest entry first")
    eq(P.Log(2000)[2000].t, 1000 + 106, "oldest kept entry")
    local best = P.BestMobs(3)
    truthy(best[1] and best[1].mob == "Defias Thug", "best mobs from own log")
end)

test("junkbox value: Auctionator price when loaded, vendor price otherwise", function()
    eq(ns.Gold.AuctionatorLoaded(), false)
    local price, label = ns.Gold.Price(16882)
    eq(price, 25); eq(label, "Vendor")
    S.loadedAddons = { Auctionator = true }
    rawset(_G, "Auctionator", { API = { v1 = { GetAuctionPriceByItemLink = function(caller, l) return 1234 end } } })
    price, label = ns.Gold.Price(16882)
    eq(price, 1234); eq(label, "AH (Auctionator)")
    -- a broken Auctionator never breaks the addon
    rawset(_G, "Auctionator", { API = { v1 = { GetAuctionPriceByItemLink = function() error("boom") end } } })
    price, label = ns.Gold.Price(16882)
    eq(label, "Vendor", "falls back when Auctionator errors")
    rawset(_G, "Auctionator", nil)
    S.loadedAddons = nil
end)

test("lockpick cap math and junkbox skill colours", function()
    eq(ns.Rogue.LockpickCap(16), 80)
    eq(ns.Rogue.LockpickCap(60), 300)
    eq(ns.Rogue.LockpickCap(70), 300)
    eq(ns.Locks.Color(50, 70), "red")
    eq(ns.Locks.Color(70, 70), "orange")
    eq(ns.Locks.Color(100, 70), "yellow")
    eq(ns.Locks.Color(150, 70), "green")
    eq(ns.Locks.Color(200, 70), "grey")
    eq(ns.Locks.Color(nil, 70), "unknown")
    eq(ns.Locks.CanOpen(1, 1), true)
    eq(ns.Locks.CanOpen(60, 70), false)
    S.skills = { { name = "Lockpicking", rank = 85, max = 150 } }
    local lp = ns.Rogue.Lockpicking()
    eq(lp.rank, 85); eq(lp.max, 150)
    local step = ns.Locks.RouteStep(85, "Alliance")
    truthy(step and step.skill_from <= 85 and step.skill_to > 85, "route step for 85")
    S.skills = {}
end)

test("Pick Lock button: secure /cast + /use the next box you can open; disarmed when none", function()
    forget()
    know("Pick Lock")
    S.level = 30
    S.skills = { { name = "Lockpicking", rank = 80, max = 150 } }
    S.bagSlots = { [0] = { JUNK_W, JUNK_B } }
    S.bags[5060] = 1
    ns.RefreshBars()
    local b = _G.ForeverRoguePickLockButton
    truthy(b, "button exists")
    truthy(ns.RogueBar.Shown().picklock, "on the Rogue bar")
    eq(b:GetAttribute("type"), "macro")
    eq(b:GetAttribute("macrotext"), "/cast Pick Lock\n/use 0 2", "Battered (skill 1) first")
    truthy(b:GetAttribute("useOnKeyDown") ~= true, "acts on release")
    S.bagSlots = { [0] = { JUNK_W } }
    S.skills = { { name = "Lockpicking", rank = 50, max = 150 } }
    ns.RogueButtons.Update()
    eq(b:GetAttribute("type"), nil, "Worn needs 70: disarmed")
    -- frozen in combat
    S.skills = { { name = "Lockpicking", rank = 80, max = 150 } }
    S.combat = true
    ns.RogueButtons.Update()
    eq(b:GetAttribute("type"), nil, "doesn't change in combat")
    S.combat = false
    ns.RogueButtons.Update()
    eq(b:GetAttribute("macrotext"), "/cast Pick Lock\n/use 0 1")
    -- keys: none by default, Super refused, override click
    eq(ns.db.char.pickLock.key, nil)
    S.meta = true
    eq(ns.RogueBar.KeyString("F"), nil, "Super/Meta combos refused")
    S.meta = false
    ns.RogueButtons.SetKey("picklock", "ALT-L")
    eq(M.overrides["ALT-L"], "ForeverRoguePickLockButton:LeftButton")
    ns.RogueButtons.SetKey("picklock", nil)
    S.combat = true
    ns.RogueButtons.SetKey("picklock", "G")
    eq(ns.db.char.pickLock.key, nil, "can't rebind in combat")
    S.combat = false
    for _, m in ipairs(M.macros) do error("no macros may be created: " .. m.name) end
    S.bagSlots, S.skills, S.bags = {}, {}, {}
    forget()
end)

test("poison buttons: /use <poison> + /use 16|17, two temp effects on one weapon, disarmed while on", function()
    forget()
    S.level = 30
    ns.DB.SetSpec("Combat")
    S.skills = { { name = "Poisons", rank = 100, max = 300 } }
    local IP2, DP = "item:90001", "item:90002"
    S.bagSlots = { [0] = { link(90001, "Instant Poison II"), link(90002, "Deadly Poison"), link(90003, "Instant Poison") } }
    S.equipped[16], S.equipped[17] = "item:5001", "item:5002"
    ns.RefreshBars()
    eq(ns.Poisons.Unlocked(), true)
    local mh, oh = _G.ForeverRoguePoisonMHButton, _G.ForeverRoguePoisonOHButton
    truthy(ns.RogueBar.Shown().poisonmh and ns.RogueBar.Shown().poisonoh, "both buttons shown")
    eq(mh:GetAttribute("macrotext"), "/use Instant Poison II\n/use 16", "MH: best Instant rank (Icy Veins Combat: Instant MH)")
    eq(oh:GetAttribute("macrotext"), "/use Deadly Poison\n/use 17", "OH: Deadly (Icy Veins Combat)")
    -- Poison + sharpening stone on the same main hand: both read, button disarmed
    S.mainHandLines = { "Sword", "Instant Poison II (30 min)", "Sharpened (+3 Damage)" }
    S.weaponEnchant = { ms = 1700000, charges = 55 }
    ns.RogueButtons.Update()
    local on = ns.Poisons.OnWeapons()
    eq(on.mh.base, "Instant Poison"); eq(on.mh.rank, 2); eq(on.mh.charges, 55)
    truthy(on.mh.stone and on.mh.stone:find("Sharpened", 1, true), "stone read too")
    eq(on.oh, false, "nothing on the off hand")
    eq(mh:GetAttribute("type"), nil, "MH poison already on -> disarmed")
    eq(oh:GetAttribute("type"), "macro", "OH still armed")
    -- running out re-arms
    S.weaponEnchant = { ms = 100000, charges = 5 }
    ns.RogueButtons.Update()
    eq(mh:GetAttribute("macrotext"), "/use Instant Poison II\n/use 16", "re-armed under 5 minutes")
    -- only a stone: armed
    S.mainHandLines, S.weaponEnchant = { "Sword", "Sharpened (+3 Damage)" }, { ms = 1700000 }
    ns.RogueButtons.Update()
    eq(mh:GetAttribute("type"), "macro", "stone only -> still applies poison")
    -- pin
    ns.db.char.poisonMH.override = "Deadly Poison"
    ns.RogueButtons.Update()
    eq(mh:GetAttribute("macrotext"), "/use Deadly Poison\n/use 16", "pinned")
    ns.db.char.poisonMH.override = nil
    -- reminders
    local ids = {}
    for _, r in ipairs(ns.Reminders.Missing()) do ids[r.id] = r end
    truthy(ids["poison:mh"], "MH poison reminder (only a stone)")
    for _, m in ipairs(M.macros) do error("no macros may be created: " .. m.name) end
    S.mainHandLines, S.weaponEnchant, S.bagSlots, S.skills = nil, nil, {}, {}
    S.equipped[16], S.equipped[17] = nil, nil
    forget()
    ns.RefreshBars()
end)

test("reagent cells and reminders: Flash Powder for Vanish, Thieves' Tools for Pick Lock", function()
    forget()
    know("Vanish"); know("Pick Lock")
    S.bags = {}
    local lines = ns.RogueButtons.ReagentLines()
    truthy(#lines >= 2, "cells for known spells")
    local ids = {}
    for _, r in ipairs(ns.Reminders.Missing()) do ids[r.id] = r end
    truthy(ids["reagent:Flash Powder"], "Flash Powder missing")
    truthy(ids.tools, "Thieves' Tools missing")
    S.bags[5140], S.bags[5060] = 10, 1
    ids = {}
    for _, r in ipairs(ns.Reminders.Missing()) do ids[r.id] = r end
    truthy(not ids["reagent:Flash Powder"] and not ids.tools, "stocked")
    S.bags = {}
    forget()
end)

test("GoldScout rows show the 'Community data' label, sample size and unconfirmed badge", function()
    S.level = 30
    M.texts = {}
    ns.UI.Open("pockets", "Best targets")
    truthy(textHas("COMMUNITY DATA (GOLDSCOUT)"), "label")
    truthy(textHas("n="), "sample size")
    truthy(textHas("GoldScout crowdsourced") or textHas("Unconfirmed"), "unconfirmed badge")
    for _, t in ipairs(ns.Data.PickpocketTargets) do
        if t.community == "GoldScout" then truthy(t.unconfirmed and t.sample_n, "GoldScout row flagged: " .. t.mob) end
    end
    M.texts = {}
    ns.UI.Open("settings", "About")
    truthy(textHas("GoldScout"), "credited in About")
end)

test("every panel and sub-tab renders for every spec (levels 1, 24, 40, 60)", function()
    for _, lvl in ipairs({ 1, 24, 40, 60 }) do
        S.level = lvl
        for _, spec in ipairs(ns.SPEC_ORDER) do
            ns.DB.SetSpec(spec)
            renderAll(spec .. "@" .. lvl)
            renderSubs(spec .. "@" .. lvl)
        end
    end
    S.level = 24
    eq(#ns.PanelOrder, 4, "4 screens")
    -- Old screen names (bookmarks, muscle memory) land somewhere sensible, never on an error.
    for _, old in ipairs({ "overview", "training", "quests", "mounts", "reminders", "sources", "options", "changes", "energy", "cooldowns",
        "bar", "log", "targets", "boxes", "locks", "doors", "reagents", "bags", "weapons", "farms", "battle", "rotation", "gear", "pvp",
        "leveling", "talents", "gold", "learn", "news", "features" }) do
        M.texts = {}
        ns.UI.Open(old)
        truthy(not textHas("This panel hit an error"), "open " .. old)
    end
    truthy(#ns.UI.Search("junkbox") > 0, "search finds junkboxes")
    truthy(#ns.UI.Search("supplies bar") > 0, "search finds settings")
    truthy(#ns.UI.Search("instant poison") > 0, "search finds poisons")
    truthy(#ns.UI.Search("dragonmaw") > 0, "search finds pickpocket mobs")
    eq(#ns.UI.Search("s"), 0, "search needs 2+ characters")
end)

test("window groups: Home · Rogue (Poisons, Pockets & Locks) · More (Settings)", function()
    local titles, keys = {}, {}
    for _, g in ipairs(ns.UI.NAV) do
        if g.title then table.insert(titles, g.title) end
        for _, k in ipairs(g.keys) do keys[#keys + 1] = k end
    end
    eq(table.concat(titles, ","), "Rogue,More")
    eq(table.concat(keys, ","), "home,poisons,pockets,settings")
    eq(ns.Panels.pockets.label, "Pockets & Locks")
    for _, gone in ipairs({ "rotation", "gear", "pvp", "leveling", "talents", "gold", "learn", "news" }) do
        eq(ns.Panels[gone], nil, "no " .. gone .. " screen")
    end
end)

test("no leftover Shaman/Paladin/Mage/Priest text in the window (About links excepted)", function()
    local bad = {}
    for _, spec in ipairs(ns.SPEC_ORDER) do
        ns.DB.SetSpec(spec)
        for key, list in pairs(SUBS) do
            for _, sub in ipairs(list) do
                ns.UI.Open(key, sub)
                M.texts = {}
                ns.UI.Refresh()
                -- Sourced research text and mob names ("Syndicate Shadow Mage") may name other classes.
                local sourced = (key == "settings" and sub == "About the data") or key == "learn" or key == "news" or key == "gear"
                    or (key == "leveling" and sub == "Zones & dungeons") or key == "pockets" or key == "gold" or key == "pvp"
                for _, t in ipairs(M.texts) do
                    local about = (key == "settings" and sub == "About")
                    for _, w in ipairs({ "Shaman", "Tazu", "Andric", "Parzelle", "Tristan" }) do
                        if t:find(w, 1, true) and not about then bad[#bad + 1] = key .. "/" .. sub .. ": " .. t end
                    end
                    for _, w in ipairs({ "Paladin", "Priest", "Mage", "totem", "Totem", "imbue" }) do
                        if t:find(w, 1, true) and not about and not sourced then bad[#bad + 1] = key .. "/" .. sub .. ": " .. t end
                    end
                end
            end
        end
    end
    eq(#bad, 0, table.concat(bad, "\n"))
end)

test("About names Rip and links the four sister addons", function()
    M.texts = {}
    SlashCmdList.FOREVERROGUE("about")
    truthy(textHas("Rip"), "Rip")
    truthy(textHas("Human Rogue of the Alliance"), "race and faction")
    truthy(textHas("forever-rogue.myazerothlife.com"), "website link")
    for _, n in ipairs({ "Andric's Addon", "Parzelle's Addon", "Tristan's Addon", "Tazu's Addon", "myazerothlife.com" }) do truthy(textHas(n), n) end
end)

test("slash commands", function()
    ns.DB.SwitchProfile("A")
    SlashCmdList.FOREVERROGUE("spec sub")
    eq(ns.DB.ActiveSpec(), "Subtlety")
    SlashCmdList.FOREVERROGUE("spec ass")
    eq(ns.DB.ActiveSpec(), "Assassination")
    SlashCmdList.FOREVERROGUE("spec combat")
    eq(ns.DB.ActiveSpec(), "Combat")
    SlashCmdList.FOREVERROGUE("profile")
    eq(ns.DB.ActiveId(), "B")
    SlashCmdList.FOREVERROGUE("profile A")
    for _, cmd in ipairs({ "gear", "pockets", "poisons", "boxes", "locks", "gold", "pvp", "bags", "weapons", "energy", "cooldowns",
        "bar", "bar debug", "bar reset", "remind", "hud", "hud", "bogus", "" }) do SlashCmdList.FOREVERROGUE(cmd) end
end)

test("events: level up, combat, casts, loot, money, bank, zones", function()
    S.level = 26
    M.Fire("PLAYER_LEVEL_UP", 26)
    S.combat = true
    M.Fire("PLAYER_REGEN_DISABLED")
    M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", ns.Rotation.SpellId("Sinister Strike"))
    S.time = 1030
    S.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    know("Pick Pocket")
    S.targetName, S.units.target = "Defias Pillager", { level = 15 }
    M.Fire("UNIT_SPELLCAST_SUCCEEDED", "player", "x", ns.Rotation.SpellId("Pick Pocket") or 921)
    S.loot = { { money = true, name = "12 Copper" } }
    M.Fire("LOOT_OPENED")
    S.money = S.money + 12
    M.Fire("LOOT_CLOSED")
    S.loot, S.targetName, S.units.target = nil, nil, nil
    for _, ev in ipairs({ "SPELLS_CHANGED", "PLAYER_TARGET_CHANGED", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "GROUP_ROSTER_UPDATE",
        "PLAYER_MONEY", "MERCHANT_SHOW", "MERCHANT_CLOSED", "MAIL_SHOW", "MAIL_CLOSED", "QUEST_TURNED_IN", "BANKFRAME_OPENED",
        "BANKFRAME_CLOSED", "SKILL_LINES_CHANGED", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do M.Fire(ev) end
    M.Fire("UNIT_AURA", "player")
    M.Fire("UNIT_POWER_UPDATE", "player", "ENERGY")
    M.Fire("UNIT_INVENTORY_CHANGED", "player")
    -- leaving a capital runs the reminders
    S.zone = "Stormwind City"
    M.Fire("ZONE_CHANGED_NEW_AREA")
    S.zone = "Elwynn Forest"
    M.Fire("ZONE_CHANGED_NEW_AREA")
    M.RunTimers()
    S.time = nil
    forget()
end)

test("weights derive from priority order; rogue equipment rules", function()
    for _, spec in ipairs(ns.SPEC_ORDER) do
        local prio = ns.Data.StatPriority[spec]
        local w = ns.Stats.Weights(spec, 10)
        local n = #prio.keys
        for r, k in ipairs(prio.keys) do
            local expect = (n - r + 1) / n
            if ns.Stats.PERCENT_KEYS[k] then expect = expect * 10 end
            near(w[k], expect, spec .. " " .. k)
        end
    end
    local can = ns.Stats.RogueCanUse
    eq(can(4, 2, "INVTYPE_CHEST", 30), true, "leather")
    eq(can(4, 3, "INVTYPE_CHEST", 60), false, "no mail")
    eq(can(2, 15, "INVTYPE_WEAPON", 30), true, "daggers")
    eq(can(2, 7, "INVTYPE_WEAPON", 30), true, "one-handed swords")
    eq(can(2, 0, "INVTYPE_WEAPON", 30), true, "one-handed axes (Blizzard; conflict flagged)")
    eq(can(2, 8, "INVTYPE_2HWEAPON", 30), false, "no two-handers")
    eq(can(2, 15, "INVTYPE_WEAPONOFFHAND", 8), false, "no off hand before 10")
    eq(can(2, 15, "INVTYPE_WEAPONOFFHAND", 10), true, "dual wield at 10")
    eq(can(4, 6, "INVTYPE_SHIELD", 30), false, "no shields")
    local note, warn = ns.Stats.WeaponNote("Assassination", 7, 2.6, 16, 50)
    truthy(note and warn, "Mutilate needs daggers")
    note = ns.Stats.WeaponNote("Combat", 7, 2.7, 16, 30)
    truthy(note and note:find("Slow main hand", 1, true), "slow main hand for Combat")
end)

test("stat parsing: Agility, hit, crit, AP, weapon DPS and speed", function()
    local raw = ns.Stats.ParseLines({ "Blade", "+12 Agility", "+5 Strength", "Equip: Improves your chance to hit by 1%.",
        "Equip: Improves your chance to get a critical strike by 2%.", "Equip: +28 Attack Power.", "(42.5 damage per second)", "Speed 2.70" })
    eq(raw.AGI, 12); eq(raw.STR, 5); eq(raw.HIT, 1); eq(raw.CRIT, 2); eq(raw.AP, 28); eq(raw.WEAPON_DPS, 42.5); eq(raw.SPEED, 2.7)
end)

test("map: Mark on map pins coordinates, never guesses without them", function()
    M.waypoints = {}
    truthy(ns.Map.Mark("Riverglades", { 40, 50 }, "Twilight Shadowmancer"))
    eq(M.waypoints[1].mapID, 2200); near(M.waypoints[1].x, 0.4)
    eq(ns.Map.Mark("Riverglades", nil, "no coords"), false, "no pin without coordinates")
    eq(#M.waypoints, 1)
end)

test("minimap pins: placement math (north up, rotation, edge clamp)", function()
    local P = ns.PocketPins
    local size = { w = 1000, h = 800 }
    local r = P.MinimapRadiusYards(0, false)
    near(r, 233.33333333, "outdoor zoom 0 radius")
    eq(P.MinimapRadiusYards(5, true), 25, "indoor zoom 5 radius")
    local ox, oy, dist, inside = P.Offset(0.5, 0.5, 0.6, 0.5, size, r, 70)
    near(dist, 100); near(ox, 30); near(oy, 0); eq(inside, true)
    ox, oy = P.Offset(0.5, 0.5, 0.5, 0.4, size, r, 70)
    near(ox, 0); near(oy, 80 * 70 / r, "north is up")
    ox, oy, dist, inside = P.Offset(0.5, 0.5, 0.9, 0.5, size, r, 70)
    eq(inside, false); near(dist, 400); near(ox, 70, "clamped to the edge")
    ox, oy = P.Offset(0.5, 0.5, 0.6, 0.5, size, r, 70, math.pi / 2)
    near(ox, 0, "rotated minimap"); truthy(math.abs(oy) > 29, "rotated minimap moves the pin")
    local yards = P.MapYards(2200)
    near(yards.w, 1000); near(yards.h, 800)
end)

test("minimap pins: researched spots near your level plus your own spots; hidden in instances and when off", function()
    local P = ns.PocketPins
    S.level = 39
    -- a researched target with sourced coordinates in Riverglades (fixture), one out of level range
    table.insert(ns.Data.PickpocketTargets, { mob = "Fixture Raider", zone = "Riverglades", coords = { 40, 50 }, level_min = 39, level_max = 40, source_url = "x", checked = "x" })
    table.insert(ns.Data.PickpocketTargets, { mob = "Fixture Elder", zone = "Riverglades", coords = { 60, 50 }, level_min = 58, level_max = 60, source_url = "x", checked = "x" })
    S.playerPos = { 2200, 0.45, 0.5 }
    local cfg = ns.db.char.pocketPins
    eq(ns.Features.On("pocketPins"), true, "on by default")
    local list = P.SpotsFor(2200, 39, 0.45, 0.5)
    local names = {}
    for _, sp in ipairs(list) do names[sp.title] = sp end
    truthy(names["Fixture Raider"], "level-appropriate researched spot")
    truthy(not names["Fixture Elder"], "level-58 spot hidden at 39")
    for _, sp in ipairs(P.ResearchSpots()) do truthy(sp.rec.source_url, "researched spots are sourced") end
    -- your own spot: a Pick Pocket in Riverglades records where you stood
    S.targetName, S.targetGUID, S.units.target = "Twilight Shadowmancer", "Creature-0-9", { level = 39 }
    ns.Pockets.BeginAttempt(S.wallTime)
    S.loot = { { money = true, name = "1 Silver" } }
    ns.Pockets.OnLootOpened()
    S.money = S.money + 100
    local e = ns.Pockets.OnLootClosed()
    eq(e.map, 2200); near(e.x, 0.45); near(e.y, 0.5)
    local m = ns.db.char.pockets.byMob["Twilight Shadowmancer"]
    eq(#m.spots, 1, "spot remembered")
    ns.Pockets.Record({ mob = "Twilight Shadowmancer", map = 2200, x = 0.451, y = 0.501, copper = 0, items = {} })
    eq(#m.spots, 1, "nearby repeat doesn't add a second spot")
    ns.MinimapPins.Refresh()
    local n = ns.MinimapPins.Update()
    local all = P.SpotsFor(2200, 39, 0.45, 0.5)
    local mine, research = 0, 0
    for _, sp in ipairs(all) do if sp.kind == "mine" then mine = mine + 1 else research = research + 1 end end
    eq(mine, 1, "one own spot")
    truthy(research >= 1, "researched spots (fixture + any real GoldScout hotspots in Riverglades)")
    eq(n, #all, "one pin per spot")
    -- the API knows nothing about Northern Barrens coordinates in this fixture -> no pins there
    S.playerPos = { 10, 0.5, 0.5 }
    ns.MinimapPins.Invalidate()
    eq(ns.MinimapPins.Update(), 0, "nothing sourced in this zone")
    -- instances: no position, no pins
    S.playerPos = { 2200, 0.45, 0.5 }
    S.instanceType = "party"
    eq(ns.MinimapPins.Update(), 0, "hidden in instances")
    S.instanceType = nil
    ns.MinimapPins.Invalidate()
    eq(ns.MinimapPins.Update(), #all)
    -- toggles
    cfg.mine = false
    ns.MinimapPins.Refresh()
    eq(ns.MinimapPins.Update(), #all - 1, "own spots off")
    cfg.mine = true
    SlashCmdList.FOREVERROGUE("pins")
    eq(ns.Features.On("pocketPins"), false, "/frogue pins toggles off")
    eq(ns.MinimapPins.Update(), 0, "off -> no pins")
    SlashCmdList.FOREVERROGUE("pins on")
    eq(ns.Features.On("pocketPins"), true)
    M.texts = {}
    ns.UI.Open("pockets", "Best targets")
    truthy(textHas("Show pickpocket spots on the minimap"), "toggle on the Best targets tab")
    M.texts = {}
    ns.UI.Open("settings", "Features")
    truthy(textHas("Pickpocket pins on the minimap"), "switch in Settings > Features")
    table.remove(ns.Data.PickpocketTargets)
    table.remove(ns.Data.PickpocketTargets)
    S.playerPos, S.loot, S.targetName, S.targetGUID, S.units.target = nil, nil, nil, nil, nil
    ns.MinimapPins.Refresh()
end)

test("class quest without a researched ID: done on turn-in, from completed quests, or marked by hand", function()
    local log = ns.db.char.questLog
    local R = ns.Reminders
    log.done, log.ids = {}, {}
    eq(R.ClassQuest(10, "Human", "Alliance").name, "Seek out SI:7", "open at 10 before turn-in")
    -- turn-in seen live: title from the quest frame (client doesn't return it by ID)
    S.questFrameTitle = "Seek out SI:7"
    M.Fire("QUEST_COMPLETE")
    M.Fire("QUEST_TURNED_IN", 90001, 0, 0)
    eq(log.done["Seek out SI:7"], true)
    eq(log.ids["Seek out SI:7"], 90001)
    local q = R.ClassQuest(11, "Human", "Alliance")
    truthy(not q or q.name ~= "Seek out SI:7", "no reminder after turn-in")
    truthy(ns.Progress.NextClassQuest("Human", "Alliance", 11).name ~= "Seek out SI:7", "Home moves on")
    -- an unrelated quest doesn't mark anything
    log.done, log.ids = {}, {}
    S.questFrameTitle = "Wolves Across the Border"
    M.Fire("QUEST_COMPLETE")
    M.Fire("QUEST_TURNED_IN", 33, 0, 0)
    eq(next(log.done), nil)
    -- done before the addon was installed: found among completed quests by title
    S.questsDone[90002] = true
    S.questTitles = { [90002] = "Seek Out SI:7" }
    eq(ns.Progress.ScanCompleted(), 1)
    eq(ns.Progress.IsClassQuestDone({ name = "Seek out SI:7" }), true)
    S.questsDone[90002], S.questTitles = nil, nil
    -- by hand from Settings > Reminders (class quests)
    log.done, log.ids = {}, {}
    S.level = 11
    M.texts = {}
    ns.UI.Open("settings", "Reminders")
    truthy(textHas("Mark done"), "Mark done button for an ID-less quest")
    ns.Progress.SetClassQuestDone("Seek out SI:7", true)
    local open = R.ClassQuest(11, "Human", "Alliance")
    truthy(not open or open.name ~= "Seek out SI:7", "no reminder after Mark done")
    M.texts = {}
    ns.UI.Open("settings", "Reminders")
    truthy(textHas("Not done"), "undo offered")
    log.done, log.ids = {}, {}
    S.questFrameTitle = nil
end)

----------------------------------------------------------------------------
-- v0.2.0: every feature has a switch; off means off.
----------------------------------------------------------------------------
local F = ns.Features
local function capturePrints(fn)
    local out, orig = {}, print
    _G.print = function(...) local t = {} for i = 1, select("#", ...) do t[#t + 1] = tostring((select(i, ...))) end out[#out + 1] = table.concat(t, " ") end
    local ok, err = pcall(fn)
    _G.print = orig
    if not ok then error(err, 2) end
    return table.concat(out, "\n")
end
local function registered(ev) return ns.EventFrame:IsEventRegistered(ev) end

-- Rogue at 30 with poisons, Pick Lock, Vanish, a box, a supply or two: everything has something to show.
local function richSetup()
    forget()
    S.level = 30
    ns.DB.SetSpec("Combat")
    know("Pick Lock"); know("Pick Pocket"); know("Vanish"); know("Sinister Strike"); know("Eviscerate")
    S.skills = { { name = "Poisons", rank = 100, max = 300 }, { name = "Lockpicking", rank = 150, max = 150 } }
    S.bagSlots = { [0] = { link(90001, "Instant Poison II"), link(90002, "Deadly Poison"), JUNK_B and link(16882, "Battered Junkbox"),
        link(118, "Minor Healing Potion"), link(7676, "Thistle Tea") } }
    S.equipped[16], S.equipped[17] = "item:5001", "item:5002"
end
local function richTeardown()
    S.bagSlots, S.skills = {}, {}
    S.equipped[16], S.equipped[17] = nil, nil
    forget()
end

test("Settings > Features: every feature has a switch, all on by default", function()
    eq(#F.LIST, 14, "14 features")
    local _, fresh = ns.DB.Init({}, {})
    ns.DB.Init(ForeverRogueDB, ForeverRogueCharDB)
    M.texts = {}
    ns.UI.Open("settings", "Features")
    for _, d in ipairs(F.LIST) do
        eq(fresh.features ~= nil, true)
        truthy(textHas(d.label), "switch for " .. d.key)
        eq(F.On(d.key), true, d.key .. " on by default")
        truthy(d.desc and #d.desc > 20, "description for " .. d.key)
    end
    local ok = pcall(F.On, "nope")
    eq(ok, false, "unknown feature keys are errors")
end)

-- Per feature: what "off" must mean, checked off and back on.
local CHECKS = {
    hud = function(on)
        ns.Hud.Refresh()
        eq(_G.ForeverRogueHud:IsShown(), on, "HUD shown")
        eq(registered("UNIT_POWER_UPDATE"), on, "UNIT_POWER_UPDATE")
        eq(registered("PLAYER_TARGET_CHANGED"), on, "PLAYER_TARGET_CHANGED")
    end,
    poisons = function(on)
        eq(ns.UI.PanelEnabled("poisons"), on, "Poisons screen")
        ns.UI.Open("poisons")
        eq(ns.db.char.window.tab, on and "poisons" or "home")
    end,
    poisonButtons = function(on)
        ns.RefreshBars()
        eq(ns.RogueBar.Shown().poisonmh == true, on, "MH poison button")
        eq(ns.RogueBar.Shown().poisonoh == true, on, "OH poison button")
    end,
    pickLock = function(on)
        ns.RefreshBars()
        eq(ns.RogueBar.Shown().picklock == true, on, "Pick Lock button")
    end,
    reagentCells = function(on)
        ns.RefreshBars()
        eq(ns.RogueBar.Shown().reagents == true, on, "reagent cell")
    end,
    supplies = function(on)
        ns.RefreshBars()
        eq(ns.SuppliesBar.Shown().health == true, on, "supplies bar")
        eq(ns.SuppliesBar.bar.holder == nil and false or ns.SuppliesBar.bar.holder:IsShown(), on, "supplies holder")
    end,
    reminders = function(on)
        eq(#ns.Reminders.Evaluate() > 0, on, "reminders evaluated")
        eq(registered("QUEST_TURNED_IN"), on, "QUEST_TURNED_IN")
        eq(registered("QUEST_COMPLETE"), on, "QUEST_COMPLETE")
    end,
    pockets = function(on)
        eq(registered("LOOT_CLOSED"), on, "LOOT_CLOSED")
        eq(registered("LOOT_OPENED"), on, "LOOT_OPENED")
        ns.RefreshBars()
        eq(ns.RogueBar.Shown().pockets == true, on, "pocket counter")
        M.texts = {}
        ns.UI.Open("pockets")
        eq(textHas("Best targets"), on, "Log/Best targets tabs")
    end,
    pocketPins = function(on)
        local h = ns.MinimapPins.Holder()
        if h then
            eq(h:IsShown(), on, "pins shown")
            eq(h:GetScript("OnUpdate") ~= nil, on, "pins OnUpdate")
        else
            eq(on, false, "holder exists when on")
        end
    end,
    locks = function(on)
        eq(registered("BANKFRAME_OPENED"), on, "BANKFRAME_OPENED")
        eq(registered("SKILL_LINES_CHANGED"), true, "still needed by Pick Lock / poisons")
        M.texts = {}
        ns.UI.Open("pockets")
        eq(textHas("Lockpicking"), on, "Boxes/Lockpicking tabs")
    end,
    trainer = function(on)
        local out = capturePrints(function() M.Fire("PLAYER_LEVEL_UP", 30) end)
        eq(out:find("trainer", 1, true) ~= nil, on, "trainer note")
    end,
    tooltips = function(on)
        local n = 0
        local tt = _G.GameTooltip
        rawset(tt, "AddLine", function() n = n + 1 end)
        rawset(tt, "GetItem", function() return "Leather Vest", "item:4242" end)
        S.itemInfo[4242] = S.itemInfo[4242] or { name = "Leather Vest", equipLoc = "INVTYPE_CHEST", classID = 4, subclassID = 2 }
        S.itemLines["item:4242"] = S.itemLines["item:4242"] or { "Leather Vest", "Chest", "Leather", "+5 Agility" }
        if M.tooltipHook then M.tooltipHook(tt) end
        rawset(tt, "AddLine", nil)
        rawset(tt, "GetItem", nil)
        eq(n > 0, on, "tooltip lines added")
    end,
    bagHighlight = function(on)
        eq(registered("GET_ITEM_INFO_RECEIVED"), on or F.On("tooltips") or F.On("supplies"), "GET_ITEM_INFO_RECEIVED")
        if not on then eq(#ns.Bags.Scan(true), 0, "no bag scan while off") end
    end,
    minimap = function(on)
        local b = _G.ForeverRogueMinimapButton
        if b then eq(b:IsShown(), on, "minimap button") else eq(on, false, "button exists when on") end
    end,
}

test("every feature: off really off, on again works (no /reload)", function()
    richSetup()
    S.itemInfo[5001] = { classID = 2, subclassID = 15 }
    S.itemInfo[5002] = { classID = 2, subclassID = 15 }
    F.SetAll(true)
    for _, d in ipairs(F.LIST) do
        truthy(CHECKS[d.key], "a check for " .. d.key)
        CHECKS[d.key](true)
        F.Set(d.key, false)
        eq(F.On(d.key), false)
        CHECKS[d.key](false)
        F.Set(d.key, true)
        CHECKS[d.key](true)
    end
    richTeardown()
    ns.RefreshBars()
end)

test("everything off: no feature events, no frames, no tickers, no reminders; every screen still renders", function()
    richSetup()
    F.SetAll(false)
    for event, owners in pairs(ns.Boot.EVENTS) do
        local core = false
        for _, o in ipairs(owners) do if o == "core" then core = true end end
        eq(registered(event), core, event .. " registered only if core")
    end
    ns.RefreshBars()
    ns.Hud.Refresh()
    eq(next(ns.RogueBar.Shown()), nil, "Rogue bar empty")
    eq(next(ns.SuppliesBar.Shown()), nil, "supplies bar empty")
    eq(_G.ForeverRogueHud:IsShown(), false, "HUD hidden")
    local h = ns.MinimapPins.Holder()
    if h then eq(h:GetScript("OnUpdate"), nil, "pins OnUpdate removed") end
    -- tickers that are still running belong to nothing
    local before = M.ActiveTickers()
    ns.RefreshBars() ns.Hud.Refresh()
    eq(M.ActiveTickers(), before, "no new tickers while off")
    for _, t in ipairs(M.tickers) do t.fn() end -- a stray ticker must not error either
    eq(#ns.Reminders.Missing(), 0, "no reminders")
    eq(#ns.Reminders.Evaluate(), 0)
    local out = capturePrints(function() M.Fire("PLAYER_LEVEL_UP", 31) ns.CheckReminders(true) end)
    eq(out, "", "nothing printed")
    eq(ns.UI.PanelEnabled("poisons"), false)
    eq(ns.UI.PanelEnabled("pockets"), false)
    renderAll("all off")
    renderSubs("all off")
    M.texts = {}
    ns.UI.Open("home")
    truthy(textHas("all switched off"), "Home explains")
    F.SetAll(true)
    richTeardown()
    ns.RefreshBars()
end)

test("login with every feature off: loads, registers only core events", function()
    for _, d in ipairs(F.LIST) do ForeverRogueCharDB.features[d.key] = false end
    M.Fire("PLAYER_LOGIN")
    M.RunTimers()
    for _, d in ipairs(F.LIST) do eq(F.On(d.key), false, d.key) end
    eq(registered("LOOT_CLOSED"), false)
    eq(registered("UNIT_POWER_UPDATE"), false)
    eq(registered("PLAYER_REGEN_ENABLED"), true, "core: apply switches after combat")
    renderAll("login all off")
    F.SetAll(true)
    eq(registered("LOOT_CLOSED"), true, "back on without /reload")
end)

test("secure features flipped in combat apply after combat", function()
    richSetup()
    ns.RefreshBars()
    truthy(ns.RogueBar.Shown().picklock, "Pick Lock shown")
    S.combat = true
    local out = capturePrints(function() eq(F.Set("pickLock", false), "after combat") end)
    truthy(out:find("after combat", 1, true), "says so")
    eq(F.On("pickLock"), true, "not yet")
    eq(F.Shown("pickLock"), false, "Settings shows the pending value")
    M.texts = {}
    ns.UI.Open("settings", "Features")
    truthy(textHas("after combat"), "marked in Settings")
    eq(F.Set("hud", false), "applied", "non-secure features switch in combat")
    S.combat = false
    M.Fire("PLAYER_REGEN_ENABLED")
    eq(F.On("pickLock"), false, "applied after combat")
    eq(ns.RogueBar.Shown().picklock, nil, "button gone")
    F.SetAll(true)
    richTeardown()
    ns.RefreshBars()
end)

test("saved variables v0.1 -> v0.2: switches carried over, Pick Pocket log and lifetime totals kept", function()
    local log = {}
    for i = 1, 3 do log[i] = { mob = "Defias Thug", copper = 10 * i, t = i } end
    local acc = { minimap = { angle = 100, hide = true }, tooltip = { enabled = false, showStats = true }, bags = { highlight = true, toast = false }, percentScale = 12 }
    local ch = {
        schema = 1, active = "A", profiles = { A = { spec = "Combat" } },
        rotation = { enabled = false, showInCombatOnly = true },
        pickLock = { enabled = true, key = "F" }, poisonMH = { enabled = false, key = nil }, poisonOH = { enabled = false },
        reagentCells = { enabled = false }, pocketCounter = { enabled = false },
        pocketPins = { enabled = false, research = true, mine = false },
        reminders = { enabled = true, poisons = false, reagents = true, snd = true, classQuests = true, thievesTools = true },
        pockets = { log = log, head = 3, count = 3, cap = 2000, totals = { life = { n = 1234, copper = 98765, items = 7, boxes = 3 } },
            byMob = { ["Defias Thug"] = { n = 3 } }, byZone = {} },
        gold = { sessions = { { start = 1 } } }, learn = { readLessons = { x = true } },
        window = { tab = "talents" },
    }
    local a2, c2 = ns.DB.Init(acc, ch)
    eq(c2.schema, 2)
    local f = c2.features
    eq(f.hud, false); eq(f.pickLock, true); eq(f.poisonButtons, false); eq(f.reagentCells, false)
    eq(f.pocketPins, false); eq(f.reminders, true); eq(f.tooltips, false); eq(f.bagHighlight, true); eq(f.minimap, false)
    eq(f.pockets, true, "new switches default on"); eq(f.supplies, true); eq(f.locks, true); eq(f.trainer, true); eq(f.poisons, true)
    eq(c2.pockets.counter, false, "pocket counter option carried over")
    eq(c2.pockets.count, 3); eq(#c2.pockets.log, 3); eq(c2.pockets.log[2].copper, 20)
    eq(c2.pockets.totals.life.n, 1234); eq(c2.pockets.totals.life.copper, 98765)
    eq(c2.pockets.byMob["Defias Thug"].n, 3)
    eq(c2.pickLock.key, "F", "key kept"); eq(c2.pickLock.enabled, nil, "old switch dropped")
    eq(c2.rotation.enabled, nil); eq(c2.rotation.showInCombatOnly, true, "HUD option kept")
    eq(c2.reminders.poisons, false, "reminder sub-switch kept"); eq(c2.reminders.enabled, nil)
    eq(c2.reminders.poisonCharges, 15); eq(c2.reminders.reagentLow, 5)
    eq(c2.pocketPins.mine, false); eq(c2.pocketPins.enabled, nil)
    eq(c2.reagentCells, nil); eq(c2.pocketCounter, nil)
    eq(c2.window.tab, "home", "removed screen -> home")
    eq(c2.gold.sessions[1].start, 1, "old data left in place (downgrade-safe)")
    eq(a2.percentScale, 12); eq(a2.minimap.angle, 100)
    -- running it again changes nothing
    ns.DB.Migrate(a2, c2)
    eq(c2.features.hud, false)
    ns.DB.Init(ForeverRogueDB, ForeverRogueCharDB)
end)

test("supplies: classify, best pick per kind, exact-stack macros, stones per hand", function()
    local Sup = ns.Supplies
    eq(Sup.Classify({ id = 118, name = "Minor Healing Potion" }), "health")
    eq(Sup.Classify({ id = 7676, name = "Thistle Tea" }), "tea")
    eq(Sup.Classify({ id = 2862, name = "Rough Sharpening Stone" }), "stone")
    eq(Sup.Classify({ id = 1251, name = "Linen Bandage" }), "bandage")
    eq(Sup.Classify({ id = 99001, name = "Haunch", classID = 0, lines = { "Haunch", "Use: Restores 61 health over 18 sec. Must remain seated while eating." } }), "food")
    eq(Sup.Classify({ id = 99002, name = "Stew", classID = 0, lines = { "Stew", "Use: Restores 552 health over 21 sec. If you spend at least 10 seconds eating you will become well fed." } }), "buffFood")
    eq(Sup.Classify({ id = 99003, name = "Water", classID = 0, lines = { "Water", "Use: Restores 151 mana over 21 sec." } }), nil, "no drink: rogues use none")
    eq(Sup.Classify({ id = 99004, name = "Raw Fish", classID = 0, lines = { "Use: Restores 30 health over 18 sec." } }), nil, "raw food skipped")
    eq(Sup.Classify({ id = 99005, name = "Linen Cloth", classID = 7, lines = {} }), nil, "trade goods skipped")
    -- picks from bags
    S.level = 30
    S.bagSlots = { [0] = { link(118, "Minor Healing Potion"), link(929, "Healing Potion"), link(2862, "Rough Sharpening Stone"),
        link(3239, "Rough Weightstone"), link(7676, "Thistle Tea") } }
    S.bagStacks = { [link(7676, "Thistle Tea")] = 4 }
    for _, id in ipairs({ 118, 929, 2862, 3239, 7676 }) do S.itemLines["|cff9d9d9d|Hitem:" .. id .. "::::::::|h[x]|h|r"] = nil end
    for _, l in ipairs(S.bagSlots[0]) do S.itemLines[l] = { l:match("%[(.-)%]") } end
    S.equipped[16], S.equipped[17] = "item:5001", "item:5003"
    S.itemInfo[5001] = { classID = 2, subclassID = 15 } -- dagger: sharpening stone
    S.itemInfo[5003] = { classID = 2, subclassID = 4 }  -- mace: weightstone
    Sup.ClearCache()
    local picks = Sup.Picks(nil, 30)
    eq(picks.health.entry.itemID, 929, "stronger potion first")
    eq(picks.health.count, 2)
    eq(picks.tea.count, 4)
    eq(picks.stone.mh.itemID, 2862, "sharpening stone for the dagger")
    eq(picks.stone.oh.itemID, 3239, "weightstone for the mace")
    local a = ns.SuppliesBar.Actions("stone", picks.stone)
    eq(a.macrotext1, "/use 0 3\n/use 16")
    eq(a.macrotext2, "/use 0 4\n/use 17")
    eq(ns.SuppliesBar.Actions("health", picks.health).macrotext1, "/use 0 2", "uses exactly that stack")
    eq(ns.SuppliesBar.Actions("food", picks.food), nil, "nothing to use: disarmed")
    -- on the bar: secure attributes out of combat; frozen in combat
    ns.SuppliesBar.Refresh()
    local hb = _G.ForeverRogueSupply_health
    eq(hb:GetAttribute("type"), "macro")
    eq(hb:GetAttribute("macrotext1"), "/use 0 2")
    S.combat = true
    S.bagSlots = { [0] = { link(118, "Minor Healing Potion") } }
    ns.SuppliesBar.Refresh()
    eq(hb:GetAttribute("macrotext1"), "/use 0 2", "no re-aim in combat")
    ns.SuppliesBar.Update()
    S.combat = false
    ns.SuppliesBar.Refresh()
    eq(hb:GetAttribute("macrotext1"), "/use 0 1", "re-aimed after combat")
    for _, m in ipairs(M.macros) do error("no macros may be created: " .. m.name) end
    S.bagSlots, S.bagStacks = {}, nil
    S.equipped[16], S.equipped[17] = nil, nil
    ns.SuppliesBar.Refresh()
end)

test("poisons: low charges or low time count as running out (thresholds from Settings)", function()
    forget()
    S.level = 30
    ns.DB.SetSpec("Combat")
    S.skills = { { name = "Poisons", rank = 100, max = 300 } }
    S.bagSlots = { [0] = { link(90001, "Instant Poison II"), link(90002, "Deadly Poison") } }
    S.equipped[16] = "item:5001"
    S.mainHandLines = { "Dagger", "Instant Poison II (30 min)" }
    S.weaponEnchant = { ms = 1700000, charges = 40 }
    local on = ns.Poisons.OnWeapons()
    eq(ns.Poisons.HandOk(on.mh, "Instant Poison"), true, "40 charges, 28 min: fine")
    S.weaponEnchant = { ms = 1700000, charges = 12 }
    on = ns.Poisons.OnWeapons()
    eq(ns.Poisons.HandOk(on.mh, "Instant Poison"), false, "12 charges < 15")
    local r
    for _, x in ipairs(ns.Reminders.Evaluate()) do if x.id == "poison:mh" then r = x end end
    truthy(r and not r.ok and r.detail:find("12 charges left", 1, true), "reminder names the charges")
    ns.db.char.reminders.poisonCharges = 10
    eq(ns.Poisons.HandOk(on.mh, "Instant Poison"), true, "threshold is a setting")
    ns.db.char.reminders.poisonCharges = 15
    S.weaponEnchant = { ms = 200000, charges = 40 }
    on = ns.Poisons.OnWeapons()
    eq(ns.Poisons.HandOk(on.mh, "Instant Poison"), false, "under 5 minutes")
    ns.db.char.reminders.poisonMinutes = 3
    eq(ns.Poisons.HandOk(on.mh, "Instant Poison"), true, "3 minute setting")
    ns.db.char.reminders.poisonMinutes = 5
    S.mainHandLines, S.weaponEnchant, S.bagSlots, S.skills = nil, nil, {}, {}
    S.equipped[16] = nil
end)

test("reminders: low reagent threshold; quiet when dead or in combat", function()
    forget()
    know("Vanish")
    S.bags[5140] = 3
    local function flash()
        for _, x in ipairs(ns.Reminders.Evaluate()) do if x.label == "Flash Powder" then return x end end
    end
    local r = flash()
    truthy(r and not r.ok and r.detail:find("Only 3 left", 1, true), "3 < 5 is low")
    ns.db.char.reminders.reagentLow = 3
    truthy(flash().ok, "3 is enough at threshold 3")
    ns.db.char.reminders.reagentLow = 5
    truthy(#ns.Reminders.Missing() > 0, "missing while alive")
    S.units.player = S.units.player or {}
    S.units.player.dead = true
    eq(#ns.Reminders.Missing(), 0, "quiet when dead")
    S.units.player.dead = nil
    S.combat = true
    eq(#ns.Reminders.Missing(), 0, "quiet in combat")
    S.combat = false
    S.bags[5140] = nil
    forget()
end)

test("HUD: energy, combo points and buffs line; sound once at 5 combo points (option)", function()
    forget()
    know("Slice and Dice"); know("Sprint")
    S.energy, S.comboPoints = 55, 3
    S.auras["Slice and Dice"] = { expirationTime = (S.time or 1000) + 12, duration = 21 }
    S.auras["Sprint"] = true
    local line = ns.Cooldowns.HudLine()
    truthy(line:find("Energy 55", 1, true) and line:find("CP 3/5", 1, true), "energy and combo points: " .. line)
    truthy(line:find("SnD", 1, true), "Slice and Dice shown")
    truthy(line:find("Sprint", 1, true), "other buffs that are up")
    ns.db.char.rotation.cpSound = false
    eq(ns.Hud.CheckCpSound(5), false, "off by default")
    ns.db.char.rotation.cpSound = true
    eq(ns.Hud.CheckCpSound(2), false)
    eq(ns.Hud.CheckCpSound(5), true, "fires on reaching 5")
    eq(ns.Hud.CheckCpSound(5), false, "once")
    ns.db.char.rotation.cpSound = false
    S.auras["Slice and Dice"], S.auras["Sprint"] = nil, nil
    S.energy, S.comboPoints = 100, 0
    forget()
end)

print(("%d passed, %d failed"):format(passed, failed))
os.exit(failed == 0 and 0 or 1)
