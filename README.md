# Forever Rogue

What a Rogue uses while playing **World of Warcraft: Forever**: poisons with time and charges, a Rogue bar (Pick Lock
and poison buttons), a supplies bar (potion, food, bandage, Thistle Tea, stones), a HUD with energy, combo points,
your buffs and cooldowns, reminders, a Pick Pocket log with earnings, and boxes and Lockpicking. **Every feature has its
own on/off switch** (Settings > Features). It works for every Rogue race and both factions. The test character is **Rip**, a Human Rogue of the Alliance from Northshire Valley.

It's the fifth sibling of [Andric's Addon](https://andricsaddon.myazerothlife.com) (Priest),
[Parzelle's Addon](https://parzelles-addon.myazerothlife.com) (Mage),
[Tristan's Addon](https://tristans-addon.myazerothlife.com) (Paladin) and
[Tazu's Addon](https://tazus-addon.myazerothlife.com) (Shaman), from the makers of [My Azeroth Life](https://myazerothlife.com).

> **Status:** [v0.2.0](https://github.com/ninepointlabs/forever-rogue/releases/latest). Trimmed to what a Rogue uses in play; see `research/TRIM-PLAN.md` for what went and why, and `STATUS.md` for the in-game checklist.

- Website (text only for now): files in `docs/`, planned for `forever-rogue.myazerothlife.com` (the domain isn't set up).
- WoW Forever only (`WOW_PROJECT_ID 18`), Interface `16001`. No Ace3; Blizzard API only. MIT.

## Install

### With OmaForge (Linux)

Search for "forever rogue" in OmaForge, or:

```sh
omaforge install -c forever github:ninepointlabs/forever-rogue
omaforge update -c forever          # later versions
```

### By hand (any OS)

Download the zip from [GitHub Releases](https://github.com/ninepointlabs/forever-rogue/releases) and unzip it so the folder is
`World of Warcraft/_forever_/Interface/AddOns/ForeverRogue`. From a checkout, `tools/install-dev.sh <AddOns folder>` copies
only the files WoW needs. Then `/reload` and `/frogue`.

## Getting started

1. Type `/frogue` (the only slash command).
2. Pick a spec. It sets the suggested poisons, the HUD hint and the gear tips. Under level 10 there are no talents, so
   pick what you plan to level as. The default plan: **level as Combat**, then at 40 dual spec **Combat (A) +
   Subtlety (B)**.
3. Drag the **Rogue bar** and the **Supplies bar** somewhere handy. Keys are optional and unbound by default.
4. Turn off what you don't want in **Settings > Features**. Off means off: no events, no frames, no reminders.

## Features

Screens: **Home** · *Rogue:* Poisons, Pockets & Locks · Settings (Features, Specs, Reminders, About the data, About).

| Switch | What it does | Default |
|---|---|---|
| Rogue HUD | energy, combo points, Slice and Dice and other buffs on you, your cooldowns, a next-ability hint; optional sound at 5 combo points | on |
| Poisons screen and poison status | what is on each weapon (poison and stone), time and charges left, stock, suggested poison per hand | on |
| Poison buttons | main hand and off hand: one press applies the suggested poison (out of combat) | on |
| Pick Lock button | one press picks the next box you have the skill for | on |
| Reagent counts | Flash Powder, Blinding Powder, Thieves' Tools on the Rogue bar, red when low | on |
| Supplies bar | healing potion, food, buff food, bandage, Thistle Tea, sharpening stone or weightstone: the best one you carry, that exact stack; stone left-click main hand, right-click off hand | on |
| Reminders | poison missing or running out (5 minutes or 15 charges, both settings), low reagents, no Thieves' Tools, your next class quest; quiet in combat, when dead, on a flight path; also when you leave a capital | on |
| Pick Pocket log | every pickpocket (coin, items, junkbox tier, mob, zone), session, day and lifetime totals, best targets with GoldScout's community data, a refill timer per mob, a counter on the Rogue bar | on |
| Pickpocket pins on the minimap | researched spots near your level and your own spots, open world only | on |
| Boxes and Lockpicking | boxes in bags and bank with their value (Auctionator or vendor), your skill and the next place to train it | on |
| Trainer note at level up | a short note when new spells wait at your trainer | on |
| Upgrade tips on item tooltips | does an item beat what you wear for your spec | on |
| Upgrade glow in bags | glow and a note when an upgrade lands in your bags | on |
| Minimap button | opens the window | on |

Class quests (with **Mark done** for quests the research has no ID for) are under Settings > Reminders.

Gear lists, talent builds, leveling routes, PvP notes and Learn the Rogue moved out of the addon (v0.2.0); they belong on
the website.

## What it can't do (and why)

Forever gives addons no combat log, and other units' health, casts and auras are secret in combat. Inside instances
creature names and GUIDs are secret too, so dungeon pickpockets are logged as "unknown mob, <zone>". Secure buttons only
change out of combat, and every action needs your click or key press. No source says yet whether your own auras and
weapon enchant info stay readable in combat on Forever; where they don't, the addon shows "hidden". There is no energy
tick timer: two sources say Forever's energy regenerates continuously.

## Where the information comes from

Blizzard (deep dive, hotfix articles), Icy Veins and Wowhead guides, wowfdb and endgametools (datamined, marked
unconfirmed when single-source), community pickpocket data from **GoldScout** (wowgoldscout.com, crowdsourced by its
addon's users), and fan lockpicking guides (marked unconfirmed). Every fact carries its source and check date in game.
Conflicts between sources are shown, not decided.

## For developers

```sh
python3 research/merge.py        # research/parts/*.json -> research/data.json
python3 tools/build_data.py      # -> Data/*.lua (--check fails if stale)
python3 tools/ivcalc.py          # every talent build decodes to 51 points (website data; not shipped since v0.2.0)
lua5.1 tests/run.lua             # headless tests against the strict WoW mock
python3 tools/rogue-changes-poller/tests/test_poller.py
```

`research/raw/` (archived pages) stays local. Optional dependency: Auctionator (prices).

## License and credits

MIT, Nine Point Labs. Forever Rogue is an unofficial fan project, not affiliated with or endorsed by Blizzard
Entertainment. World of Warcraft and Warcraft are trademarks of Blizzard Entertainment, Inc.
