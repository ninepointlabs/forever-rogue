-- Supplies bar: one secure button per kind (healing potion, food, buff food,
-- bandage, Thistle Tea, stone), each showing the best one you carry and how
-- many you have. Click uses exactly that stack ("/use <bag> <slot>").
-- Stone button: left-click main hand, right-click off hand.
--
-- Secure buttons: what they use, and the layout, change only out of combat.
-- In combat the counts still update; a new pick waits for combat to end.
-- No timers: bag events drive it (Core/Boot.lua). Off when the "supplies"
-- feature is off: hidden, no events.
local _, ns = ...
local UI = ns.UI
local Bar = ns.RogueBar

local SB = {}
ns.SuppliesBar = SB

local bar = Bar.New("ForeverRogueSuppliesBar", "supplies", "Supplies bar", { "CENTER", UIParent, "CENTER", -160, -280 })
SB.bar = bar
SB.buttons = {}
SB.picks = {}

local function cfg() return ns.db.char.supplies end

local function makeButton(kind, order)
    local cell = bar.Cell(kind, order)
    local btn = CreateFrame("Button", "ForeverRogueSupply_" .. kind, cell, "SecureActionButtonTemplate, BackdropTemplate")
    Bar.Decorate(btn, cell, ns.Supplies.ICONS[kind])
    btn:RegisterForClicks("AnyUp", "AnyDown")
    btn:SetAttribute("useOnKeyDown", false)
    btn.kind, btn.cell = kind, cell
    btn:SetScript("OnEnter", function(s)
        GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
        local p = SB.picks[kind]
        local e = p and p.entry
        GameTooltip:SetText(ns.Supplies.LABELS[kind] .. (e and (": " .. tostring(e.name)) or ""), 1, 0.82, 0)
        if not e then GameTooltip:AddLine("None in your bags.", 0.85, 0.85, 0.85, true) end
        if kind == "stone" then
            GameTooltip:AddLine("Left-click: main hand. Right-click: off hand. A stone and a poison can share a weapon on Forever (verify in game).", 0.85, 0.85, 0.85, true)
        elseif kind == "tea" then
            GameTooltip:AddLine("Thistle Tea's effect on Forever isn't published yet.", 0.85, 0.85, 0.85, true)
        end
        GameTooltip:AddLine("One click, one use. What it uses only changes out of combat.", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    SB.buttons[kind] = btn
    return btn
end

-- Attributes for one kind (pure, for tests): { macrotext1, macrotext2 } or nil.
function SB.Actions(kind, p)
    if not p or not p.entry then return nil end
    if kind == "stone" then
        return { macrotext1 = ns.Supplies.StoneMacro(p.mh, 16), macrotext2 = ns.Supplies.StoneMacro(p.oh, 17) }
    end
    local line = ns.Supplies.UseLine(p.entry)
    return { macrotext1 = line, macrotext2 = line }
end

local function paint(kind)
    local btn, p = SB.buttons[kind], SB.picks[kind]
    if not btn then return end
    local n = p and p.count or 0
    btn.stock:SetText((n > 0 and UI.Hex(UI.C.good) or UI.Hex(UI.C.dim)) .. n .. "|r")
    btn.status:SetText(UI.Hex(UI.C.dim) .. ns.Supplies.LABELS[kind]:gsub("Healing ", ""):gsub(" Food", "") .. "|r")
    Bar.SetLook(btn, n > 0)
end

-- Counts only (safe in combat).
function SB.Update()
    if not ns.Features.On("supplies") then return end
    local scan = ns.Supplies.Scan()
    for _, kind in ipairs(ns.Supplies.KINDS) do
        local p = SB.picks[kind] or {}
        p.count = ns.Supplies.Count(scan.byKind[kind])
        SB.picks[kind] = p
        paint(kind)
    end
end

-- Re-pick and re-aim (out of combat only).
function SB.Refresh()
    if InCombatLockdown() then return end
    local on = ns.Features.On("supplies")
    if not on then
        for _, c in pairs(bar.cells) do c.want = false end
        bar.Layout()
        return
    end
    SB.picks = ns.Supplies.Picks()
    local show = cfg().show
    for i, kind in ipairs(ns.Supplies.KINDS) do
        local btn = SB.buttons[kind] or makeButton(kind, i)
        local p = SB.picks[kind]
        btn.cell.want = show[kind] ~= false
        local a = SB.Actions(kind, p)
        if a then
            btn:SetAttribute("type", "macro")
            btn:SetAttribute("macrotext1", a.macrotext1)
            btn:SetAttribute("macrotext2", a.macrotext2)
        else
            btn:SetAttribute("type", nil)
            btn:SetAttribute("macrotext1", nil)
            btn:SetAttribute("macrotext2", nil)
        end
        if p and p.entry and C_Item and C_Item.GetItemIconByID then
            local ok, icon = pcall(C_Item.GetItemIconByID, p.entry.itemID)
            if ok and icon then btn.icon:SetTexture(icon) end
        end
        paint(kind)
    end
    bar.Layout()
end

function SB.ResetPosition() bar.ResetPosition() end
function SB.Shown() return bar.Shown() end
