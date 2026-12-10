-- Settings > Reminders: live status, what to remind about, and the class
-- quest list (Mark done for quests without a researched ID).
local _, ns = ...
local UI = ns.UI

UI.SettingsSections = UI.SettingsSections or {}

local function classQuests(L, c)
    L:Text(UI.Hex(UI.C.dim) .. "Rogue class quests for " .. (c.race or "your race") .. " (" .. (c.faction or "?") .. "). The poison quest is the one you really need. Other races' and the other faction's versions stay hidden.|r", { size = 12 })
    local list = ns.Progress.ClassQuests(c.race, c.faction)
    if #list == 0 then L:Text("No class quests in the research for you yet.") end
    for _, q in ipairs(list) do
        local done = ns.Progress.IsClassQuestDone(q)
        local chip
        if done then chip = { text = "Done", kind = "good" }
        elseif q.missing and c.level >= (q.level or 0) then chip = { text = "Ready", kind = "info" }
        elseif q.missing then chip = { text = "Level " .. (q.level or "?"), kind = "neutral" }
        elseif c.level >= (q.level or 0) then chip = { text = "Ready", kind = "info" }
        else chip = { text = "Level " .. (q.level or "?"), kind = "neutral" } end
        local sub = {}
        if q.start_npc then table.insert(sub, "From " .. q.start_npc) end
        if q.zone then table.insert(sub, q.zone) end
        if q.reward_spell then table.insert(sub, "Teaches " .. q.reward_spell) end
        if q.needs then table.insert(sub, "Needs " .. q.needs) end
        if q.reward then table.insert(sub, "Reward: " .. q.reward) end
        if q.unconfirmed then table.insert(sub, UI.FLAG_ICON .. " " .. UI.Hex(UI.C.warn) .. (q.flag or "unconfirmed") .. "|r") end
        if q.notes then table.insert(sub, q.notes) end
        if q.coords then table.insert(sub, "Starts at " .. (type(q.coords) == "table" and table.concat(q.coords, ", ") or tostring(q.coords))) end
        if q.missing and q.type ~= "repeatable" and q.level then
            if done then
                L:Note(q.name .. ": done (seen when you turned it in, or marked by you).")
            else
                L:Note(q.name .. ": the quest ID isn't in the research. The addon marks it done when you turn it in; if you already did, press Mark done.")
            end
        end
        local name = q.name
        L:Row({
            button = (q.missing and q.type ~= "repeatable" and q.level) and {
                label = done and "Not done" or "Mark done",
                onClick = function()
                    ns.Progress.SetClassQuestDone(name, not done)
                    UI.Refresh()
                end } or nil,
            chip = chip, title = q.name, sub = table.concat(sub, " · "),
            right = "level " .. (q.level or "?") .. (q.quest_id and (" · #" .. q.quest_id) or ""),
            onEnter = q.reward_item_id and function(s)
                GameTooltip:SetOwner(s, "ANCHOR_RIGHT")
                GameTooltip:SetItemByID(q.reward_item_id)
                GameTooltip:Show()
            end or nil,
        })
        if q.steps and #q.steps > 0 and not done and c.level >= (q.level or 0) - 2 then
            for i, step in ipairs(q.steps) do L:Text(UI.Hex(UI.C.dim) .. i .. ".|r " .. step, { size = 12, indent = 30 }) end
        end
        L:Source(q)
    end
end
UI.ClassQuestList = classQuests

UI.SettingsSections.Reminders = function(L, c)
    if not ns.Features.On("reminders") then
        L:Text(UI.Hex(UI.C.dim) .. "Reminders are off (Settings > Features).|r")
        return
    end
    local cfg = ns.db.char.reminders
    L:Label("Right now")
    local list = ns.Reminders.Evaluate()
    if #list == 0 then L:Text(UI.Hex(UI.C.dim) .. "Nothing to check yet at your level.|r") end
    for _, r in ipairs(list) do
        local chip = r.ok and { text = "OK", kind = "good" } or { text = r.id == "classQuest" and "Open" or "Missing", kind = "warn" }
        L:Row({ chip = chip, title = r.label, sub = r.detail })
    end
    L:Text(UI.Hex(UI.C.dim) .. "Checked out of combat, not while dead or on a flight path; missing items pop up on screen (also /frogue remind). What to remind about: Settings > Features > Reminders.|r", { size = 12 })
    if cfg.classQuests then
        L:Label("Class quests")
        classQuests(L, c)
    end
end
