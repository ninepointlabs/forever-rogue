-- SavedVariables and the dual-spec-ready profile model.
--
-- ForeverRogueDB      (account)        minimap position, tooltip/bag options
-- ForeverRogueCharDB  (per character)  feature switches, two spec profiles A/B + active
--                                      pointer, reminders, the Pick Pocket log and totals,
--                                      boxes opened, lockpicking history, bar positions
--
-- Schema 2 (v0.2.0): one switch per feature in char.features (Core/Features.lua).
-- DB.Migrate carries the v0.1 toggles over. Data of removed screens (learn, gold,
-- pvp, summary) is left in place, unused, so a downgrade still works.
--
-- Every spec-aware feature asks ns.DB.ActiveSpec(); switching profile (manually
-- now, automatically later via Core/DualSpec.lua) re-fires "SPEC_CHANGED".
local _, ns = ...

local DB = {}
ns.DB = DB

DB.SCHEMA = 2
DB.PROFILE_IDS = { "A", "B" }

local function deepDefaults(target, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then target[k] = {} end
            deepDefaults(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
    return target
end
DB.deepDefaults = deepDefaults

function DB.NewProfile()
    return {
        spec = nil,               -- "Assassination" | "Combat" | "Subtlety"; nil until picked
        levelingWeights = nil,    -- nil = spec default (see Modules/Stats.lua)
        weights = {},             -- per-stat overrides of the derived weights
        rotationContext = "solo", -- "solo" | "dungeon" | "raid"
    }
end

DB.accountDefaults = {
    schema = DB.SCHEMA,
    minimap = { angle = 215, hide = false },
    tooltip = { showStats = true },
    bags = { toast = true },
    percentScale = 10, -- points per 1% hit/crit: addon assumption, editable, flagged in-game
    debug = false,
}

-- Brief default (Tim may change): keep the last 2,000 pickpockets per character;
-- the per-mob, per-zone and lifetime totals are never trimmed.
DB.POCKET_LOG_CAP = 2000

DB.charDefaults = {
    schema = DB.SCHEMA,
    active = "A",
    profiles = {},
    autoSwitch = true, -- follow the active talent spec (Core/DualSpec.lua): group 1 = A, group 2 = B
    features = {}, -- filled from ns.Features.Defaults() in DB.Init
    reminders = {
        poisons = true, reagents = true, classQuests = true, thievesTools = true,
        poisonMinutes = 5,  -- a poison with less time than this counts as running out
        poisonCharges = 15, -- ... or fewer charges than this (when the client shows charges)
        reagentLow = 5,     -- Flash Powder / Blinding Powder below this count as low
    },
    -- Rogue HUD (UI/Hud.lua). No energy tick timer: two sources say Forever's
    -- energy is continuous (research/TRIM-PLAN.md section 1).
    rotation = { showInCombatOnly = false, scale = 1, point = nil, hint = true, cpSound = false },
    -- Pick Pocket log (Modules/Pockets.lua): ring buffer + totals that are never trimmed.
    pockets = {
        log = {}, head = 0, count = 0, cap = DB.POCKET_LOG_CAP,
        totals = {
            session = { n = 0, copper = 0, items = 0, boxes = 0, start = nil },
            day = { n = 0, copper = 0, items = 0, boxes = 0, date = nil },
            life = { n = 0, copper = 0, items = 0, boxes = 0 },
        },
        byMob = {}, byZone = {},
        refillMinutes = 10, -- fan-site figure (kickegg), a setting; measured repeats shown next to it
        lastByGuid = {},
        repeats = {},
        counter = true, -- "pockets this session" cell on the Rogue bar
    },
    questLog = { done = {}, ids = {} }, -- class quests without a researched ID: done by name, learned IDs
    boxes = { opened = {}, openedTotal = 0 },
    lockpick = { history = {} },
    -- Rogue bar: Pick Lock button and the two poison buttons are secure macros
    -- (casts/uses, out of combat only); reagent cells and the pocket counter are
    -- plain frames. Keys default to none. poisonMH/OH.enabled = show that hand.
    pickLock = { key = nil },
    poisonMH = { enabled = true, key = nil, override = nil }, -- override: poison base name pinned by the player
    poisonOH = { enabled = true, key = nil, override = nil },
    -- Pickpocket spots on the minimap (UI/MinimapPins.lua): researched spots with
    -- sourced coordinates and your own logged spots. /frogue pins.
    pocketPins = { research = true, mine = true },
    rogueBar = { point = nil },
    -- Supplies bar (UI/SuppliesBar.lua): which kinds to show, position.
    supplies = { point = nil, show = { health = true, food = true, buffFood = true, bandage = true, tea = true, stone = true } },
    window = { tab = "home" },
    lastLevel = nil,
}

-- Wire up (or create) the saved tables. Pure function of its inputs so tests can
-- drive it without a client.
-- v0.1 -> v0.2: the old per-feature toggles become feature switches. Runs on
-- the raw saved tables before defaults are filled, so "never set" stays "on".
local REMOVED_TABS = { rotation = true, gear = true, pvp = true, leveling = true, talents = true, gold = true, learn = true, news = true }
function DB.Migrate(account, char)
    if (char.schema or 1) >= 2 then return end
    local function on(v) return v ~= false end
    local f = type(char.features) == "table" and char.features or {}
    local function t(k) return type(char[k]) == "table" and char[k] or {} end
    if f.hud == nil then f.hud = on(t("rotation").enabled) end
    if f.pickLock == nil then f.pickLock = on(t("pickLock").enabled) end
    if f.poisonButtons == nil then f.poisonButtons = on(t("poisonMH").enabled) or on(t("poisonOH").enabled) end
    if f.reagentCells == nil then f.reagentCells = on(t("reagentCells").enabled) end
    if f.pocketPins == nil then f.pocketPins = on(t("pocketPins").enabled) end
    if f.reminders == nil then f.reminders = on(t("reminders").enabled) end
    local tip = type(account.tooltip) == "table" and account.tooltip or {}
    local bags = type(account.bags) == "table" and account.bags or {}
    local mm = type(account.minimap) == "table" and account.minimap or {}
    if f.tooltips == nil then f.tooltips = on(tip.enabled) end
    if f.bagHighlight == nil then f.bagHighlight = on(bags.highlight) end
    if f.minimap == nil then f.minimap = not mm.hide end
    char.features = f
    if type(char.pockets) == "table" and char.pockets.counter == nil then
        char.pockets.counter = on(t("pocketCounter").enabled)
    end
    -- Old switches now live in features; drop them so nothing reads stale values.
    if type(char.rotation) == "table" then char.rotation.enabled = nil end
    if type(char.pickLock) == "table" then char.pickLock.enabled = nil end
    if type(char.pocketPins) == "table" then char.pocketPins.enabled = nil end
    if type(char.reminders) == "table" then char.reminders.enabled, char.reminders.snd = nil, nil end
    char.reagentCells, char.pocketCounter = nil, nil
    if type(char.window) == "table" and REMOVED_TABS[char.window.tab or ""] then char.window.tab = "home" end
    char.schema = 2
end

function DB.Init(account, char)
    account, char = account or {}, char or {}
    if next(char) ~= nil then DB.Migrate(account, char) end
    account = deepDefaults(account, DB.accountDefaults)
    char = deepDefaults(char, DB.charDefaults)
    deepDefaults(char.features, ns.Features.Defaults())
    char.schema = DB.SCHEMA
    for _, id in ipairs(DB.PROFILE_IDS) do
        char.profiles[id] = deepDefaults(char.profiles[id] or {}, DB.NewProfile())
    end
    if not char.profiles[char.active] then char.active = "A" end
    if type(char.pockets.cap) ~= "number" or char.pockets.cap < 1 then char.pockets.cap = DB.POCKET_LOG_CAP end
    DB.global, DB.char = account, char
    ns.db = { global = account, char = char }
    return account, char
end

function DB.Profile(id)
    return DB.char.profiles[id or DB.char.active]
end

function DB.ActiveId()
    return DB.char.active
end

function DB.ActiveSpec()
    local p = DB.Profile()
    return p and p.spec
end

function DB.HasChosenSpec()
    return DB.ActiveSpec() ~= nil
end

function DB.SetSpec(spec, id)
    assert(ns.Specs[spec], "unknown spec " .. tostring(spec))
    local p = DB.Profile(id)
    local changed = p.spec ~= spec
    p.spec = spec
    if changed and (id == nil or id == DB.char.active) then ns.Fire("SPEC_CHANGED", spec) end
end

function DB.SwitchProfile(id)
    if not DB.char.profiles[id] or DB.char.active == id then return false end
    DB.char.active = id
    ns.Fire("SPEC_CHANGED", DB.ActiveSpec())
    return true
end

function DB.OtherProfileId()
    return DB.char.active == "A" and "B" or "A"
end
