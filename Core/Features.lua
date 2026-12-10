-- Features: one on/off switch per feature (Settings > Features).
--
-- A feature that is off is really off: Core/Boot.lua registers only the events
-- an enabled feature needs, its frames are hidden, its tickers stop, and it
-- adds no reminders. Switching works without /reload. Features that own
-- secure buttons (the Rogue bar buttons, the supplies bar) can only show or
-- hide out of combat (Blizzard rule): a switch flipped in combat is saved and
-- applied when combat ends, and the setting says so.
--
-- Storage: ForeverRogueCharDB.features[key] = true|false (per character).
local _, ns = ...

local F = {}
ns.Features = F

-- Order = the order in Settings > Features.
-- secure: owns secure frames (applies after combat when flipped in combat).
F.LIST = {
    { key = "hud", group = "In combat", label = "Rogue HUD",
        desc = "Energy and combo points, your cooldowns (Vanish, Evasion, Sprint, Kick ...), Slice and Dice and other buffs on you, and a next-ability hint for your spec. Shows \"hidden\" when Forever won't say." },
    { key = "poisons", group = "Weapons", label = "Poisons screen and poison status",
        desc = "What is on each weapon (poison and stone), time and charges left, poisons in your bags, the suggested poison per hand." },
    { key = "poisonButtons", group = "Weapons", label = "Poison buttons (Rogue bar)", secure = true,
        desc = "Main-hand and off-hand buttons: one press applies the suggested poison to that weapon. Out of combat only." },
    { key = "pickLock", group = "Boxes", label = "Pick Lock button (Rogue bar)", secure = true,
        desc = "One press: Pick Lock on the next junkbox or lockbox you have the skill for." },
    { key = "reagentCells", group = "Supplies", label = "Reagent counts (Rogue bar)",
        desc = "Flash Powder, Blinding Powder and Thieves' Tools for the spells you know, red when low. Never acts." },
    { key = "supplies", group = "Supplies", label = "Supplies bar", secure = true,
        desc = "One button per kind: healing potion, food, buff food, bandage, Thistle Tea, sharpening stone or weightstone. Each shows the best one you carry and uses exactly that stack." },
    { key = "reminders", group = "Supplies", label = "Reminders",
        desc = "Out of combat only: a poison missing, running out (time or charges), low reagents, no Thieves' Tools, your next class quest. Also when you leave a capital city." },
    { key = "pockets", group = "Pockets and locks", label = "Pick Pocket log",
        desc = "Every pickpocket with coin, items and junkboxes; session, day and lifetime totals; best targets; a pocket refill timer per mob." },
    { key = "pocketPins", group = "Pockets and locks", label = "Pickpocket pins on the minimap",
        desc = "Researched pickpocket spots near your level, and the spots where you picked pockets yourself. Open world only." },
    { key = "locks", group = "Pockets and locks", label = "Boxes and Lockpicking",
        desc = "Boxes in your bags and bank with their value, your Lockpicking skill and the next place to train it." },
    { key = "trainer", group = "Leveling", label = "Trainer note at level up",
        desc = "A short note when new Rogue spells are waiting at your class trainer." },
    { key = "tooltips", group = "Gear", label = "Upgrade tips on item tooltips",
        desc = "Whether an item beats what you wear for your spec, with weapon-speed and dagger notes." },
    { key = "bagHighlight", group = "Gear", label = "Upgrade glow in bags",
        desc = "A glow and arrow on bag items that beat what you wear, and a short note when one lands in your bags." },
    { key = "minimap", group = "Window", label = "Minimap button",
        desc = "Opens the window. /frogue always works." },
}
F.BY_KEY = {}
for _, d in ipairs(F.LIST) do F.BY_KEY[d.key] = d end

F.pending = {} -- key -> value waiting for combat to end

local function store()
    return ns.db and ns.db.char and ns.db.char.features
end

-- Is the feature on? Unknown keys are an error (tests catch typos).
function F.On(key)
    assert(F.BY_KEY[key], "unknown feature " .. tostring(key))
    local s = store()
    if not s then return false end
    return s[key] == true
end

-- Defaults for DB.charDefaults: every feature on.
function F.Defaults()
    local t = {}
    for _, d in ipairs(F.LIST) do t[d.key] = d.default ~= false end
    return t
end

-- Turn a feature on or off. Returns "applied" or "after combat".
function F.Set(key, on)
    assert(F.BY_KEY[key], "unknown feature " .. tostring(key))
    on = on and true or false
    local def = F.BY_KEY[key]
    if def.secure and InCombatLockdown() then
        F.pending[key] = on
        ns.Print(def.label .. ": " .. (on and "on" or "off") .. " after combat (Blizzard only lets buttons change out of combat).")
        return "after combat"
    end
    F.pending[key] = nil
    store()[key] = on
    ns.Fire("FEATURE_CHANGED", key, on)
    return "applied"
end

-- Flipped in combat: apply now (PLAYER_REGEN_ENABLED).
function F.ApplyPending()
    for key, on in pairs(F.pending) do
        F.pending[key] = nil
        store()[key] = on
        ns.Fire("FEATURE_CHANGED", key, on)
    end
end

-- The value Settings should show (the pending one, if any).
function F.Shown(key)
    if F.pending[key] ~= nil then return F.pending[key] end
    return F.On(key)
end

function F.AnyOn(...)
    for i = 1, select("#", ...) do
        if F.On(select(i, ...)) then return true end
    end
    return false
end

-- Every feature off (tests, and a "turn everything off" check).
function F.SetAll(on)
    for _, d in ipairs(F.LIST) do F.Set(d.key, on) end
end
