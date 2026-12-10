-- Supplies: one bag scan for the supplies bar (UI/SuppliesBar.lua).
--
-- Kinds a Rogue uses in play (research/TRIM-PLAN.md section 1):
--   health   healing potions         food     food (rogues need no drink)
--   buffFood "Well Fed" food         bandage  bandages (no self-heal: Gouge/Blind, then bandage)
--   tea      Thistle Tea             stone    sharpening stones and weightstones
--
-- Known item IDs are Classic-era IDs (Forever keeps the Classic item list for
-- these; anything new is still caught by the tooltip rules below). Nothing here
-- uses an item: the supplies bar is secure, every use is your click or key.
-- Thistle Tea's Forever effect isn't published, so no effect text is shown.
local _, ns = ...

local Sup = {}
ns.Supplies = Sup

Sup.KINDS = { "health", "food", "buffFood", "bandage", "tea", "stone" }
Sup.LABELS = { health = "Healing Potion", food = "Food", buffFood = "Buff Food", bandage = "Bandage", tea = "Thistle Tea", stone = "Stone" }
Sup.ICONS = {
    health = "Interface\\Icons\\INV_Potion_51", food = "Interface\\Icons\\INV_Misc_Food_15",
    buffFood = "Interface\\Icons\\INV_Misc_Food_65", bandage = "Interface\\Icons\\INV_Misc_Bandage_15",
    tea = "Interface\\Icons\\INV_Drink_Milk_05", stone = "Interface\\Icons\\INV_Stone_SharpeningStone_01",
}

-- id -> tier (higher = stronger). Classic IDs.
Sup.KNOWN = {
    health = { [118] = 1, [858] = 2, [4596] = 2, [929] = 3, [1710] = 4, [3928] = 5, [18839] = 5, [13446] = 6 },
    bandage = { [1251] = 1, [2581] = 2, [3530] = 3, [3531] = 4, [6450] = 5, [6451] = 6, [8544] = 7, [8545] = 8, [14529] = 9, [14530] = 10 },
    tea = { [7676] = 1 },
}
-- Stones: kind "sharp" (bladed: daggers, swords, axes) or "blunt" (maces).
Sup.STONES = {
    [2862] = { kind = "sharp", tier = 1 }, [2863] = { kind = "sharp", tier = 2 }, [2871] = { kind = "sharp", tier = 3 },
    [7964] = { kind = "sharp", tier = 4 }, [12404] = { kind = "sharp", tier = 5 }, [18262] = { kind = "sharp", tier = 6 },
    [3239] = { kind = "blunt", tier = 1 }, [3240] = { kind = "blunt", tier = 2 }, [3241] = { kind = "blunt", tier = 3 },
    [7965] = { kind = "blunt", tier = 4 }, [12643] = { kind = "blunt", tier = 5 },
}
-- Weapon subclass IDs (Enum.ItemWeaponSubclass): 0 axe, 4 mace, 7 sword, 13 fist, 15 dagger.
Sup.BLUNT = { [4] = true }
Sup.SHARP = { [0] = true, [7] = true, [15] = true }

local function clean(line)
    return tostring(line or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
end

-- Kind for one item. info = { id, name, lines, classID }. Pure (tests call it).
function Sup.Classify(info)
    local id, name = info.id, info.name or ""
    for kind, list in pairs(Sup.KNOWN) do
        if id and list[id] then return kind end
    end
    if id and Sup.STONES[id] then return "stone" end
    if name:find("Thistle Tea", 1, true) then return "tea" end
    if name:find("^Raw ") then return nil end
    if info.classID ~= nil and info.classID ~= 0 then return nil end -- consumables only
    local wellFed, food, heal, bandage = false, false, false, false
    for _, line in ipairs(info.lines or {}) do
        local t = clean(line)
        if t:find("well fed", 1, true) then wellFed = true end
        if t:find("^use: restores [%d%.,]+ health over") then food = true end
        if t:find("^use: restores [%d%.,]+ to [%d%.,]+ health") then heal = true end
        if t:find("^use: heals [%d%.,]+ damage over") then bandage = true end
    end
    if wellFed then return "buffFood" end
    if food then return "food" end
    if heal and not name:find("Healthstone", 1, true) then return "health" end
    if bandage then return "bandage" end
    if name:find("Sharpening Stone", 1, true) or name:find("Weightstone", 1, true) then return "stone" end
    return nil
end

-- Biggest number on the "Use:" line, to rank unknown items.
function Sup.Amount(lines)
    local best
    for _, line in ipairs(lines or {}) do
        local t = clean(line)
        if t:find("^use:") then
            for n in t:gmatch("([%d,]+)") do
                local v = tonumber((n:gsub(",", "")))
                if v and (not best or v > best) then best = v end
            end
        end
    end
    return best
end

-- a better than b? (tier, then required level, then amount, then smaller stack first)
function Sup.Better(a, b)
    if (a.tier or 0) ~= (b.tier or 0) then return (a.tier or 0) > (b.tier or 0) end
    if (a.minLevel or 0) ~= (b.minLevel or 0) then return (a.minLevel or 0) > (b.minLevel or 0) end
    if (a.amount or 0) ~= (b.amount or 0) then return (a.amount or 0) > (b.amount or 0) end
    if (a.count or 0) ~= (b.count or 0) then return (a.count or 0) < (b.count or 0) end
    return (a.bag * 100 + a.slot) < (b.bag * 100 + b.slot)
end

function Sup.BestOf(list, level, filter)
    local best
    for _, e in ipairs(list or {}) do
        if (not level or not e.minLevel or e.minLevel <= level) and (not filter or filter(e)) and (not best or Sup.Better(e, best)) then
            best = e
        end
    end
    return best
end

-- Stone kind for the weapon in a slot (16/17): "sharp", "blunt", or nil (unknown/none).
function Sup.WeaponKind(slot)
    local link = GetInventoryItemLink and GetInventoryItemLink("player", slot)
    if not link or ns.Auras.IsSecret(link) then return nil end
    if not (C_Item and C_Item.GetItemInfoInstant) then return nil end
    local ok, _, _, _, _, _, classID, subclassID = pcall(C_Item.GetItemInfoInstant, link)
    if not ok or classID ~= 2 then return nil end
    if Sup.BLUNT[subclassID] then return "blunt" end
    if Sup.SHARP[subclassID] then return "sharp" end
    return nil
end

local cache = {}
function Sup.ClearCache() cache = {} end

local function itemInfo(id, link, name)
    if cache[id] then return cache[id] end
    local lines = ns.Stats.LinesForLink(link)
    if not lines or #lines < 1 then return nil end -- not cached yet: next scan
    local classID, minLevel
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, _, _, cid = pcall(C_Item.GetItemInfoInstant, link)
        if ok then classID = cid end
    end
    local getInfo = (C_Item and C_Item.GetItemInfo) or rawget(_G, "GetItemInfo")
    if getInfo then
        local ok, _, _, _, _, ml = pcall(getInfo, link)
        if ok and type(ml) == "number" then minLevel = ml end
    end
    local kind = Sup.Classify({ id = id, name = name or lines[1], lines = lines, classID = classID })
    local c = { kind = kind or false, minLevel = minLevel, amount = Sup.Amount(lines) }
    if kind and Sup.KNOWN[kind] and Sup.KNOWN[kind][id] then c.tier = Sup.KNOWN[kind][id] end
    local st = Sup.STONES[id]
    if st then c.tier, c.stone = st.tier, st.kind
    elseif kind == "stone" then c.stone = (name or ""):find("Weightstone", 1, true) and "blunt" or "sharp" end
    cache[id] = c
    return c
end

-- Scan the bags: { byKind = { kind = { entries } } }.
function Sup.Scan()
    local byKind = {}
    for _, k in ipairs(Sup.KINDS) do byKind[k] = {} end
    ns.Rogue.EachBagItem(function(bag, slot, id, name, count, link)
        if id then
            local c = itemInfo(id, link, name)
            if c and c.kind then
                table.insert(byKind[c.kind], { bag = bag, slot = slot, itemID = id, name = name, count = count, link = link,
                    tier = c.tier, minLevel = c.minLevel, amount = c.amount, stone = c.stone })
            end
        end
    end)
    return { byKind = byKind }
end

function Sup.Count(list)
    local n = 0
    for _, e in ipairs(list or {}) do n = n + (e.count or 1) end
    return n
end

-- Picks for the bar: kind -> { entry, count, [stone = { mh = entry, oh = entry }] }.
function Sup.Picks(scan, level)
    scan = scan or Sup.Scan()
    level = level or UnitLevel("player")
    local out = {}
    for _, kind in ipairs(Sup.KINDS) do
        local list = scan.byKind[kind]
        local p = { count = Sup.Count(list) }
        if kind == "stone" then
            p.mh = Sup.BestOf(list, level, function(e) local w = Sup.WeaponKind(16) return not w or w == e.stone end)
            p.oh = Sup.BestOf(list, level, function(e) local w = Sup.WeaponKind(17) return not w or w == e.stone end)
            p.entry = p.mh or p.oh
        else
            p.entry = Sup.BestOf(list, level)
        end
        out[kind] = p
    end
    return out
end

-- Macro lines (pure). /use <bag> <slot> uses exactly that stack; stones also
-- target the weapon slot.
function Sup.UseLine(e) return ("/use %d %d"):format(e.bag, e.slot) end
function Sup.StoneMacro(e, slot) return e and (Sup.UseLine(e) .. "\n/use " .. slot) or nil end
