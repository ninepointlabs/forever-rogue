-- Home: a short "am I ready?" view. Every card belongs to a feature and is
-- left out when that feature is off (Settings > Features).
local _, ns = ...
local UI = ns.UI
local On = function(k) return ns.Features.On(k) end

local function poisonCard(c)
    local unlocked = ns.Poisons.Unlocked()
    if not unlocked then
        return { label = "Poisons", title = "Poisons from the class quest", body = "Level 20 in the client, 21 to 26 by quest (sources differ). Until then sharpening stones do the job.",
            button = { label = "Poisons", onClick = function() UI.Select("poisons") end } }
    end
    local on = ns.Poisons.OnWeapons()
    local parts = {}
    for _, hand in ipairs({ "mh", "oh" }) do
        local h = on and on[hand]
        local txt
        if on == nil then txt = "hidden"
        elseif h == false then txt = "none"
        elseif h == "noweapon" then txt = "-"
        else
            txt = (h.base or "stone"):gsub(" Poison", "") .. (h.left and (" " .. ns.Poisons.FormatLeft(h.left)) or "")
                .. (h.charges and (" · " .. h.charges .. " ch") or "")
        end
        parts[#parts + 1] = (hand == "mh" and "MH " or "OH ") .. txt
    end
    return { label = "Poisons", title = "On your weapons", body = table.concat(parts, "\n"), button = { label = "Poisons", onClick = function() UI.Select("poisons") end } }
end

local function pocketCard(c)
    local open = function() UI.Select("pockets", "Log") end
    if not ns.Progress.Knows("Pick Pocket") then
        return { label = "Pick Pocket", title = c.level < 4 and "Pick Pocket at level 4" or "Train Pick Pocket",
            body = "Every pickpocket gets logged: coin, items, junkboxes and the best mobs.", button = { label = "Log", onClick = open } }
    end
    local T = ns.Pockets.Totals()
    if T.life.n == 0 then
        return { label = "Pick Pocket log", title = "No pickpockets yet",
            body = "Stealth up to a humanoid and Pick Pocket it before you attack.", button = { label = "Log", onClick = open } }
    end
    return { label = "Pick Pocket", title = ("%d this session · %s"):format(T.session.n, ns.Gold.Format(T.session.copper, true)),
        body = ("Lifetime %d · %s"):format(T.life.n, ns.Gold.Format(T.life.copper, true)), button = { label = "Log", onClick = open } }
end

local function boxCard(c)
    local lp = ns.Rogue.Lockpicking()
    local total = 0
    for _, e in ipairs(ns.Locks.InBags()) do total = total + e.count end
    local nextBox = ns.Locks.NextBox(lp and lp.rank or nil)
    return { label = "Boxes", title = total .. (total == 1 and " box" or " boxes") .. " in your bags",
        body = "Lockpicking " .. (lp and (lp.rank .. "/" .. (lp.max or "?")) or "hidden or not learned") .. (nextBox and ("\nNext: " .. nextBox.box.name) or ""),
        button = { label = "Boxes", onClick = function() UI.Select("pockets", "Boxes") end } }
end

local function suppliesCard(c)
    local scan = ns.Supplies.Scan()
    local parts = {}
    for _, kind in ipairs(ns.Supplies.KINDS) do
        parts[#parts + 1] = ns.Supplies.LABELS[kind] .. " " .. ns.Supplies.Count(scan.byKind[kind])
    end
    return { label = "Supplies", title = "In your bags", body = table.concat(parts, " · ") }
end

local function trainerCard(c)
    local now = ns.Training.At(c.level, c.spec)
    local nextLvl = ns.Training.NextLevel(c.level, c.spec)
    if #now > 0 then
        return { label = "Trainer", title = #now .. (#now == 1 and " spell" or " spells") .. " to train now", body = ns.Training.Names(now) }
    elseif nextLvl then
        return { label = "Trainer", title = "Next visit at level " .. nextLvl, body = ns.Training.Names(ns.Training.At(nextLvl, c.spec)) }
    end
    return { label = "Trainer", title = "All spells trained", body = "Nothing left to learn from the trainer." }
end

UI.RegisterPanel({
    key = "home", label = "Home",
    render = function(L, c)
        L:Title(("Ready, %s?"):format(c.name or "Rogue"),
            "Level " .. c.level .. (c.spec and (" · " .. c.spec) or " · no spec picked") .. " · profile " .. ns.DB.ActiveId())
        local cards = {}
        if On("poisons") then cards[#cards + 1] = poisonCard(c) end
        if On("supplies") then cards[#cards + 1] = suppliesCard(c) end
        if On("pockets") then cards[#cards + 1] = pocketCard(c) end
        if On("locks") then cards[#cards + 1] = boxCard(c) end
        if On("trainer") then cards[#cards + 1] = trainerCard(c) end
        if #cards == 0 then
            L:Text(UI.Hex(UI.C.dim) .. "Every card here belongs to a feature, and they're all switched off.|r")
        end
        for i = 1, #cards, 3 do
            L:CardRow({ cards[i], cards[i + 1], cards[i + 2] })
        end
        if On("reminders") then
            local list = ns.Reminders.Evaluate()
            local miss = {}
            for _, r in ipairs(list) do if not r.ok then miss[#miss + 1] = r end end
            L:Label("Needs attention")
            if #miss == 0 then L:Text(UI.Hex(UI.C.good) .. "Nothing missing.|r") end
            for _, r in ipairs(miss) do
                L:Row({ chip = { text = r.id == "classQuest" and "Open" or "Missing", kind = "warn" }, icon = r.icon, title = r.label, sub = r.detail })
            end
        end
        L:Buttons({ { label = "Features", onClick = function() UI.Select("settings", "Features") end } })
        L:Note("Forever Rogue keeps to what a Rogue uses while playing. Guides (gear lists, talents, leveling, PvP, Learn the Rogue) are on the website. Every feature has its own switch in Settings > Features.")
    end,
})
