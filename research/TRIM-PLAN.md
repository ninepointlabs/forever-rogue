# Forever Rogue: trim plan (2026-12-10)

Author: Claude Code for Hermes / Tim. Written 2026-12-10 (CT). Branch `feature/trim-and-toggles`.

## Summary

**Process note.** The brief said to stop after this plan and wait for Tim's OK. Mid-task the operator said to ignore the
"never push to main, merge, tag, publish or release" rule and "go to completion", so Phase 2 was built in the same
session and released. Everything below was decided by Claude Code; Tim can reverse any of it (the cut screens are in
git history at `v0.1.2`).

**Stays (13 of the 14 switches; the 14th is the new Supplies bar):** Poisons screen and poison status, the two poison buttons, the Pick Lock
button, reagent counts, Reminders, the Pick Pocket log, minimap pickpocket pins, Boxes and Lockpicking, the trainer note
at level up, gear upgrade tooltips, the bag upgrade glow, the minimap button. The rotation helper stays as the
**Rogue HUD** (energy, combo points, own buffs and cooldowns, next-ability hint).

**Goes (moved to the website, not lost):** Rotation screen, Gear screen (gear lists by bracket, BiS, bags, consumables,
weights), PvP, Leveling (path, zones and dungeons, trainer list, weapon skills, riding), Talents, Gold (sessions, farms,
tips), Learn the Rogue (lessons, first-spell hints, lesson toasts), What's new, the Doors tab, the post-fight chat
summary. Class quests move into Settings > Reminders (with Mark done).

**New:** Settings > Features (one switch per feature, options under each); the **Supplies bar** (healing potion, food,
buff food, bandage, Thistle Tea, sharpening stone or weightstone: best one you carry, exact stack, stones per hand);
poison warnings on low **charges** as well as low time (thresholds in Settings); a low-reagent threshold (Flash
Powder under 5); reminders stay quiet when dead or on a flight path; more own buffs on the HUD (Sprint, Poised and
others with time left); a sound at 5 combo points (off by default).

**Size (shipped files: Core, Data, Modules, UI):** 63 files, 32,244 lines, 1.39 MB before; 44 files, 13,953 lines,
0.60 MB after (-57% lines). Data alone: 1.01 MB to 0.29 MB. Screens: 12 to 4 (Home, Poisons, Pockets & Locks, Settings).

**Decisions in STATUS.md that this changes (flagged):**
- Decision 4 "PvP is in v0.1": PvP is cut from the addon (website). The PvP poison picks stay on the Poisons screen.
- Default 8 "Gold screen ships a simple version": cut. Junkbox values (Decision 2, Auctionator or vendor) stay.
- Decisions 1 (name, `/frogue`), 2 (Auctionator), 3 (GoldScout data ships, labelled), defaults 3 (2,000-entry log),
  4 (buttons, no keys), 6 (10-minute refill) stand unchanged.

**Not built (left for later):** an energy-tick timer (two sources say Forever energy is continuous); finisher timers
from your own casts; learned cooldown lengths; nameplate pocket marks.


## 1. What a Rogue needs in play on Forever

Checked 2026-12-10 (CT). Sources reused from the v0.1 research keep their 2026-11-19 check date. Source keys [S..] are
listed at the end of this section. "Unconfirmed" = one source only. "Classic baseline" = Forever sources are silent.

New since the v0.1 research (Nov 19): Nov 20 hotfix (Blade Flurry cleaves Shank), Nov 22 lockbox change, Nov 25 poisons
and Blinding Powder bind-on-pickup, Dec 1 +25% health from bandages, food and potions, Dec 3 fixes, Dec 7 Rogue buffs.

### Poisons

- Unlock: client lists Poisons at 20; quest data has Klaven's Tower / Hinott's Assistance at 24-26 [S6]; wiki: Klaven's
  Tower 24 (Alliance), Mission: Possible But Not Probable 21 (Horde) [S9]. **Conflict kept.** The chain also teaches
  Thistle Tea [S8, S10]. Chest lock: 75 [S8] vs 70 [S19] vs "at least 80" [S10]. **Conflict.**
- Learn levels: Instant and Crippling 20, Mind-numbing 24, Deadly 30, Wound 32 [S6, S10 agree].
- Charges: "increased on all poisons" [S1]; about 50% over Classic (Instant I 60, Deadly I 90) [S6, S7]. Deadly V 180 vs 240
  and Mind-numbing figures conflict inside wowfdb [S6]. Crippling shows no charges [S6].
- Duration: 30 min [S6, S7] vs 1 h [S8]. **Conflict: read the expiry from the game, never assume.** Buff may drop when
  changing instances [S8, unconfirmed].
- Per hand: groups Instant MH, Deadly OH [S8]; leveling Instant on both, Crippling if mobs run [S8]; Mind-numbing vs
  casters and PvP, Wound mostly PvP [S6].
- Poison and stone on one weapon: announced [S1], method.gg says "can and should" [S11], client data did not show it on
  Nov 19 [S6]. Verify in game.
- Hotfixes: max rank cap Nov 16 [S2]; poisons and Blinding Powder bind-on-pickup Nov 25, not reversed through Dec 7 [S2b,
  S3c]; Dec 7 Deadly +35%, Instant +20% [S3c].
- Addon should: show per hand what is on, time and charges left; count poisons in bags; suggest per hand; remind after
  zoning; warn on low time or charges.

### Buffs

- Own: Slice and Dice (keep up always [S8]), Adrenaline Rush, Blade Flurry, Evasion, Sprint, Stealth. Forever-only: Poised
  (next ability -10 energy at full energy out of combat, from 18 [S6, S7, S9]), Venom (6 s after Shank, Assassination
  [S6]), Boot Knife finisher discount (Dec 7 [S3c]), Ghostly Strike opener window [S6].
- Received (Classic baseline): Fortitude, Mark of the Wild, Kings, Might, Battle Shout. Well Fed: minor [S6]; method.gg
  recommends Grilled Squid [S11].
- Addon should: show own buff time where readable (HUD), offer buff food out of combat (supplies bar).

### Food, bandages, potions, Thistle Tea, powders, tools

- Rogues need food, no drink (Classic baseline). Dec 1: +25% health from bandages, food and potions [S2c, S5].
- No self-heal: Blind or Gouge, then bandage [S8]. First Aid also makes basic Healing Potions on Forever [S8]. Heavy
  Runecloth Bandage and Major Healing Potion "vital" at 60 [S11].
- Thistle Tea: recipe from the poison chain [S8, S10]. **Forever effect not published** [S12b]; Classic baseline 100 energy,
  5 min cooldown [S13]. The addon shows it as an item only, no effect text.
- Flash Powder: Vanish still uses one (client data) unless the Reagent Economy perk [S6]. Blinding Powder for Blind,
  crafted from 34 [S6]. Thieves' Tools needed for Pick Lock, not used up; vendor in conflict [S19].
- Addon should: count food, bandages, potions, Thistle Tea, Flash and Blinding Powder; check Thieves' Tools; warn when low,
  also when leaving a city.

### Energy, combo points, cooldowns

- Energy: "regenerates continuously instead of in 2-second ticks" [S6]; "recovers continuously" [S7]; Icy Veins "very
  stable at 10 Energy a second" [S8]. No Blizzard statement. Some Forever addons still sell tick sparks (section 2).
  **Decision: no energy-tick timer in this version.** Recheck in game.
- Combo points survive a target switch on Forever [S6, S21 snippet only]. Nov 16: Shank no longer wipes combo points on
  other targets without Boot Knife [S2]. Combo points may be secret in some content (an addon author, section 2).
- Shank (new, 24): 5 energy, 10 s cooldown, gives 15 energy (25 at rank 2) [S6, S7, S14]; use on cooldown unless it
  overcaps [S8].
- Cooldowns (datamined [S14]): Stealth, Kick, Gouge, Feint 10 s; Kidney Shot 20 s; Vanish, Evasion, Sprint, Blind 5 min.
  Adrenaline Rush, Blade Flurry, Riposte: gap. The addon reads every number from the game.
- Stealth: Sap no longer breaks Stealth [S1, S6]; Vanish does not drop combat in PvE [S8].

### Pick Pocket, boxes, Lockpicking

- Pick Pocket at 4 [S9]; Pick Lock level 1 / 15 / 16 conflict. Paletusks can't be pickpocketed since Nov 17 [S2].
- Junkboxes only from pockets vs also from kills: **conflict** [S19]. Lock values in guides are Classic placeholders [S19].
- Nov 22 temporary lockbox change, fix in progress (one source citing Blizzard) [S18, unconfirmed].
- Addon should: count boxes, show which you can open, one-press Pick Lock, remind Thieves' Tools, log pockets. Out of
  combat features.

### Talent rework (Nov 2) and after

- New baseline Shank and Poised. Assassination: Venom passive, Mutilate row 7, Blood Splatter. Combat: Coup de Grace,
  Efficient Strikes, Composure, Flash of Steel. Subtlety: Death Mark replaces Thousand Cuts, Boot Knife, Quick Getaway.
  Removed: Murder, Cutthroat, Quietus, Improved Distract [S6].
- Conflicts: Flawless Execution -10 [S1] vs -15 [S6]. Poised 18 [S6, S7, S9] vs 32 (one dev-notes line in the old
  What's new feed that also names Mage talents; not reliable).
- Dec 7 tuning: Eviscerate +11%, Garrote and Rupture +18%, Mutilate changes, Aggression, Hemorrhage, Death Mark cap [S3c].

### API limits that shape the addon

- Combat log restricted; don't build on it [S15]. Midnight-style secret values are active in Forever: in combat,
  encounters and PvP [S15]. Health, names, casts, auras, cooldowns hidden in restricted content [S16]. Cooldown widgets and
  StatusBars accept secret values [S15].
- **No source says whether your own auras or GetWeaponEnchantInfo are secret in combat.** Every read stays pcall-wrapped
  and secret-checked, and shows "hidden".

### Still to test in game

Energy ticks vs continuous; own auras and weapon enchant info in combat, dungeons and battlegrounds; poison duration;
poison plus stone on one weapon; Thistle Tea effect; poisons still bind-on-pickup; cooldowns of Adrenaline Rush, Blade
Flurry, Riposte.

### Sources (check date 2026-12-10 unless marked)

- [S1] Blizzard, Forever Class Deep Dives: Rogue and Warlock, news.blizzard.com/en-us/article/24310968 (published 2026-10-07; checked 2026-11-19)
- [S2] Blizzard forums, Forever hotfixes thread, us.forums.blizzard.com/en/wow/t/2403040 (posts Nov 6-17; checked 2026-11-19); [S2b] Nov 25 post /p/31066529; [S2c] Dec 1 post /t/2403040/17
- [S3a] patchbot.io Forever hotfixes Nov 20; [S3b] Dec 3; [S3c] Dec 7 (Blizzard original /t/2403040/20)
- [S4] player.one Nov 20 hotfix coverage (published 2026-11-23)
- [S5] warcrafttavern.com Dec 1 hotfixes (published 2026-12-01)
- [S6] wowfdb.com/classes/rogue/ (abilities, utility, changes), datamined client 70959 (checked 2026-11-19)
- [S7] gamer-guides.com/warcraft-forever/rogue-talents-changes/ (updated 2026-11-27)
- [S8] Icy Veins Forever rogue guides, see research/sources.md (checked 2026-11-19)
- [S9] warcraft.wiki.gg/wiki/Rogue_abilities_(Forever) (edited 2026-11-05)
- [S10] warcrafttavern.com/forever/guides/poisons/ (no date shown)
- [S11] method.gg Assassination Rogue Forever enchants and consumables (updated 2026-12-10)
- [S12] wowhead.com/forever/item=5140 Flash Powder; [S12b] item=7676 Thistle Tea (no tooltip)
- [S13] warcraft.wiki.gg/wiki/Thistle_Tea (edited 2026-08-04, not Classic-specific)
- [S14] endgametools.com/en/wow-forever/spells/rogue (checked 2026-11-19)
- [S15] github.com/Tautellini/TautelliniAddons docs/forever-addon-development.md (checked against build 70790, 2026-11-04)
- [S16] curseforge.com/wow/addons/whyhidden (updated 2026-11-14)
- [S17] warcraft.wiki.gg/wiki/Patch_12.0.0/API_changes (Midnight)
- [S18] kami-labs.fr lockbox change (published 2026-11-24)
- [S19] Lockpicking guides: conquestcapped, kickegg, warcrafttavern, wowgoldscout (checked 2026-11-19)
- [S21] mobalytics.gg Forever rogue overview (search snippet only, page 403)


## 2. Other Rogue addons

Survey done 2026-12-10 (CT). Method: `omaforge search -c forever -p curseforge --json` for 15 terms (rogue, poison, energy,
combo, buff, reminder, consumable, weapon, enchant, pickpocket, lockbox, tick, stealth, cooldown, food). Every result it
returned declares Forever compatibility. GitHub search inside omaforge hit its rate limit, so only CurseForge results are
covered there. On the web: the CurseForge pages of about 17 addons and the NugEnergy source (`ticker.lua`, read only).
Dates are each page's "Last Update". Licenses only where a page lists one ("n/v" = not verified). No code was copied; most
Forever addons are All Rights Reserved, so only ideas are taken.

What authors say about Forever's API (their words, not verified by us; check in game):

- Rogue Arsenal: secret values block arithmetic on many numbers in combat; it cannot read the Slice and Dice timer and
  works it out from combo points spent; cooldown numbers are restricted in combat, so it replays lengths learned out of
  combat.
- SliceReminder: "supports combo-point values that Forever protects" (combo points may be secret too).
- Thousand Knives: turns off its kill highlight and timer in instances and PvP; says energy fills smoothly with
  "Forever's constant regen". Forever Mana Tick and NugEnergy still predict 2 s energy ticks. **Conflict: ticks or constant
  regen. Unresolved; test in game.**

| Addon | Link | Updated | Forever | What it does | Fits Forever's API | License | Ideas worth taking |
|---|---|---|---|---|---|---|---|
| Rogue Arsenal | curseforge.com/wow/addons/roguearsenal | 2026-12-10 | yes | One HUD: HP, energy, combo points, poisons, cooldowns, auras | built for it | ARR | energy cost markers; last 3 s of a buff in red; poison missing or expiring when entering combat; hide out of combat |
| Thousand Knives | curseforge.com/wow/addons/thousand-knives-combo-points-for-rogues | 2026-12-10 | yes | combo points under the nameplate, energy bar, alerts | built for it | ARR | sound at 5 combo points; warn when a builder lands at 5 |
| SliceReminder | curseforge.com/wow/addons/slicereminder | 2026-11-27 | yes | SnD and Sap timers, energy markers, poisons, stones, container button | secure, out of combat changes | ARR | SnD length from combo points spent; container button filtered by Lockpicking skill |
| Roguetimer | curseforge.com/wow/addons/roguetimer | 2026-12-04 | yes | SnD, Rupture, Expose Armor, Garrote bars from own casts | own events only | ARR | finisher length preview at current combo points |
| Rogue CC Tracker Forever | curseforge.com/wow/addons/rogue-cc-tracker | 2026-11-07 | yes | CC countdowns from own casts | own casts, says it cannot confirm hits | ARR | honest "estimated" labels |
| Nightlock | curseforge.com/wow/addons/nightlock-brew-coat-track-your-poisons | 2026-12-09 | yes | poison overlay, one-click recoat, saved poison pairs | secure buttons | ARR | charges shown as "56 / 60"; orange when low, red when clean; one button that coats the next blade |
| Simple Poisons | curseforge.com/wow/addons/simple-poisons | 2026-12-05 | yes | two weapon buttons for poisons and stones | own weapon only | n/v | warn at 3 min or 10 charges |
| RoguePrep | curseforge.com/wow/addons/rogueprep | 2026-11-27 | yes | warns on poisons (missing, low time, low charges), low Flash Powder | out of combat only | MIT | 15 charges / 5 min thresholds; Flash Powder under 5; repeat every 60 s after combat; silent when dead or on a flight path |
| Rogue Restock | curseforge.com/wow/addons/rogue-restock | 2026-12-08 | yes | popup at a vendor when poisons or powders run low | bags and vendor | n/v | restock list at vendors |
| Rogue WeaponSwap | curseforge.com/wow/addons/rogue-weaponswap | 2026-11-29 | yes | dagger for openers, sword after | macros | n/v | (not taken: automation) |
| Forever Mana Tick | curseforge.com/wow/addons/forever-mana-tick | 2026-11-21 | yes | mana and energy tick spark | says power values can be restricted | MIT | spark on the existing bar |
| Sleight of Hand | curseforge.com/wow/addons/sleight-of-hand-pickpocket-tracker | 2026-12-07 | yes | pocket refill countdowns on nameplates, junkbox button, loot stats | needs nameplates | ARR | refill timer that adapts to observed times (we already measure repeats) |
| Pickpocket Companion | curseforge.com/wow/addons/pickpocket-companion | 2026-12-10 | yes | pickpocket marks on nameplates, gold per hour | mob identity hidden in instances | ARR | one junkbox button, one click per step (we have Pick Lock) |
| Lazy LockBoxes | curseforge.com/wow/addons/lazy-lockboxes | 2026-12-09 | yes (also Era) | Pick Lock and Open for each box | secure, one click per box | n/v | show the skill each box needs (we do) |
| Connoisseur & Restocker | curseforge.com/wow/addons/connoisseur-restocker | 2026-11-08 | yes | macros that use your best food, potion, bandage, poison | rewritten out of combat | n/v | "best bandage or potion" one key |
| NugEnergy | github.com/rgd87/NugEnergy | 2026-11-05 | on omaforge Forever list | energy bar with tick predictor | player energy only | no license file | tick = a +18 to +22 jump, skip Thistle Tea jumps, 2 s period |
| EnergyWatch Classic | curseforge.com/wow/addons/energywatch-classic | 2026-10-10 | no | energy, combo points, tick bar | player only | Public Domain | brighter spark once synced |
| PoisonCharges | curseforge.com/wow/addons/poisoncharges | 2023-08-23 | no | poison time, charges, bag count | player weapon only | GPLv3 | poisons left in bags next to charges |
| ImbueTrax | curseforge.com/wow/addons/imbuetrax | 2026-07-20 | no | MH/OH imbue timers | player weapon only | BSD | colour by percent left; hide with a fishing pole |
| OmniCC / Forever OmniCC | github.com/tullamods/OmniCC, curseforge.com/wow/addons/forever-omnicc | 2025-12-14 / 2026-12-10 | Forever port | cooldown text on buttons | button cooldown frames | MIT | skip: point players to it |
| Classic pickpocket trackers (RoF, Rogue Pick Pocket Tracker, PickPocket Tracker) | curseforge.com/wow/addons/rof etc. | n/v | no | copper and items per mob and zone | loot events | n/v | nothing new vs ours |
| WeakAuras rogue packs | Wago | n/v | not checked | generic auras | many need the combat log | GPL-2.0 | skip |

Not verified (no row): Poisoner, RoguePowerBars, ComboPointsRedux, ConsumeTracker, Buffwatch, NeedToKnow, GoldScout addon,
OpenAll, Thistle Tea helpers, Forever Consumables.

Ideas taken into the new version (ranked by value in play):

1. Poison warnings with both a time and a charge threshold (RoguePrep, Simple Poisons, Nightlock): reminders now fire on
   "missing", "under 5 minutes" or "under N charges" (default 15).
2. Charges shown next to the poison, plus how many of that poison are left in your bags (PoisonCharges, Nightlock).
3. Reagent low warning with a threshold (RoguePrep: Flash Powder under 5) instead of only "none".
4. Silence reminders when dead, on a taxi or in combat (RoguePrep).
5. A consumables bar with "best item you carry" per kind (Connoisseur & Restocker, our Mage addon's Quick Bar).
6. Sound at 5 combo points (Thousand Knives): an option on the HUD, off by default.

Not taken: an energy tick spark (NugEnergy, Forever Mana Tick). Two play sources say Forever energy is continuous
(section 1), so a tick timer would likely show something false. Recheck in game.

Ideas left for later (not in this version): finisher timers from your own casts and combo points spent; learned cooldown
lengths; CC timers; nameplate pocket marks; a single "coat the next blade" button.

## 3. Audit of v0.1.2

Sizes are lines in the shipped files at `v0.1.2`. "Use in play" is how often a Rogue would open or rely on it while
playing. Saved data is per character unless noted.

| Feature or screen | What it does | Use in play | Size | Saved data | Verdict |
|---|---|---|---|---|---|
| Home | do-next cards, needs attention, rotation, latest news | often (glance) | 187 | none | **merge**: rewritten as a short "ready" view built from the features that are on |
| Rotation screen | priorities per spec and context, Cooldowns, Energy tabs | rarely (reading) | 185 + Learn rotation data | rotationContext | **merge** into the HUD (context picker moves to Settings) |
| Rogue HUD (UI/Hud.lua) | next ability, cooldown row, energy and combo points | every fight | 209 + Rotation 262 + Cooldowns 85 | position | **keep** |
| Post-fight summary | chat line after each fight | noise | 82 | summary.enabled | **cut** (no combat log, little to say) |
| Gear screen | for my level, best overall, by bracket, bags, consumables, weights | rarely | 518 + Gear data 6,079 + ItemSources 2,083 | none | **move out** (website) |
| Tooltip upgrade tips | upgrade or not vs what you wear | often while leveling | 149 + Stats 369 | account options | **keep** |
| Bag upgrade glow | highlight and toast | often while leveling | 148 | account options | **keep** |
| PvP | honor and rank probes, battlegrounds, notes, gear | rarely | 118 + 181 + PvP data 1,506 | pvp.rewardGoal | **move out** |
| Pockets & Locks: Log | every pickpocket, totals, refill timer | often | 313 (module) + 220 (screen) | log ring (2,000) + totals | **keep** (headline feature) |
| Pockets & Locks: Best targets | own best mobs + GoldScout | sometimes | part of above + PickpocketTargets 1,207 | none | **keep** (Tim's Decision 3) |
| Pockets & Locks: Boxes | boxes in bags and bank, value | sometimes | Locks 164 + Junkboxes/Lockboxes 968 | boxes opened | **keep** |
| Pockets & Locks: Lockpicking | skill vs cap, next route step | sometimes | LockpickRoute 296 | lockpick history (200) | **keep** |
| Pockets & Locks: Doors | dungeon doors and chests | almost never | LockDoors 112 | none | **move out** |
| Minimap pins | pickpocket spots near you | sometimes | 183 + 129 | own spots in byMob | **keep** |
| Poisons screen | on your weapons, poison list, reagents | often | 129 + Poisons 204 + data 373 | pinned poison per hand | **keep** |
| Rogue bar | Pick Lock, MH and OH poison buttons, reagent cell, pocket counter | every session | 215 + 302 | positions, keys | **keep** (each part its own switch) |
| Reminders | poisons, reagents, Thieves' Tools, class quests, leaving a city | every session | 97 + 31 | reminder switches | **keep**, extended |
| Leveling: Path, Zones & dungeons | leveling route | rarely | 149 + World data 699 | none | **move out** |
| Leveling: Trainer | spells to train | at level up | 41 + Training 84 | none | **merge** into a trainer note at level up |
| Leveling: Class quests | quest list, Mark done | a few times | 68 + Quests data | questLog | **merge** into Settings > Reminders |
| Leveling: Weapon skills, Riding & gold | trainers, mount costs | rarely | 50 + data | none | **move out** |
| Talents | 7 decoded builds, rework notes | at level up (but you use the game's talent frame) | 166 + Talents data 1,356 + Builds 203 | none | **move out** |
| Gold | session by source, history, farms, tips | rarely | 87 + 174 | gold sessions (30) | **cut** (prices kept for junkbox values) |
| Learn the Rogue | 53 lessons, spells, talents, mechanics | rarely after week one | 159 + 89 + Learn data 2,921 | read lessons, seen spells | **move out** (the Mage addon did the same in v0.2.0) |
| What's new | change feed from the poller | rarely | 31 + 52 + 35 | read ids (account) | **move out** (poller now writes `research/changes/` for the website) |
| Search box | spells, items, mobs, quests | rarely | in Main 541 | none | **keep**, trimmed to poisons, mobs, boxes, quests, settings |
| About the data | gaps, conflicts, assumptions, sources | rarely, but it is the honesty page | 44 + Notes data 779 | none | **keep** (Notes trimmed to gaps and conflicts) |
| Specs and dual spec | A/B profiles following talent groups | set once | DualSpec 69 + DB | profiles | **keep** (poison picks, HUD hint, tooltips use it) |

Leftover found during the audit: Settings > General said "The plan: Enhancement on A, Restoration on B" (Shaman text
copied from Tazu's Addon). Gone with the rewrite.

## 4. Feature list for v0.2.0

Every switch is in Settings > Features, per character, default **on** unless noted. "Button" features own secure frames:
a switch flipped in combat is saved and applied when combat ends (Blizzard rule), and the setting says so.

| Switch (key) | What it does | Why | Options | Depends on |
|---|---|---|---|---|
| Rogue HUD (`hud`) | energy, combo points, Slice and Dice and other own buffs with time left, cooldown row, next-ability hint | the moment-to-moment view; reads only your own state | only in combat (off), next-ability hint (on), sound at 5 combo points (off), solo/dungeon/raid, reset position | spec for the hint |
| Poisons screen and poison status (`poisons`) | what is on each weapon, time and charges, stock in bags, suggested poison per hand, duration conflict shown | poisons are the Rogue's main upkeep | pin a poison per hand (on the screen) | Poisons skill line |
| Poison buttons (`poisonButtons`, button) | MH and OH: one press applies the suggested poison | one press per weapon | per hand on/off, keys | Poisons screen data |
| Pick Lock button (`pickLock`, button) | Pick Lock on the next box you can open | boxes from pockets | key | Thieves' Tools, Lockpicking |
| Reagent counts (`reagentCells`) | Flash Powder, Blinding Powder, Thieves' Tools on the Rogue bar, red when low | Vanish and Blind need them | low threshold (in Reminders) | |
| Supplies bar (`supplies`, button, new) | potion, food, buff food, bandage, Thistle Tea, stone; best item, exact stack; stone left MH, right OH | no self-heal, bandage after Gouge or Blind; stones stack with poisons on Forever | which kinds, reset position | |
| Reminders (`reminders`) | poison missing or running out (time or charges), reagents low, no Thieves' Tools, next class quest; quiet in combat, dead, on a taxi; also when leaving a city | catch it before the pull | each kind, poison minutes (5), poison charges (15), low reagents (5) | |
| Pick Pocket log (`pockets`) | log, totals, best targets, refill timer, pocket counter cell | headline feature, Tim's pick | counter cell | |
| Pickpocket pins (`pocketPins`) | researched and own spots on the minimap | where to farm | researched, own | Pick Pocket log for own spots |
| Boxes and Lockpicking (`locks`) | boxes in bags and bank with value, skill, next route step | boxes and skill-ups | | Auctionator optional |
| Trainer note at level up (`trainer`) | chat line and toast when spells wait at the trainer | the only leveling bit used in play | | |
| Upgrade tips on tooltips (`tooltips`) | upgrade or downgrade vs what you wear | gear decisions while leveling | stat changes, hit/crit value | spec |
| Upgrade glow in bags (`bagHighlight`) | glow and a note when an upgrade lands | same | toast | spec |
| Minimap button (`minimap`) | opens the window | convenience | | |

Off means off: Core/Boot.lua registers an event only while a feature that needs it is on (only combat end and the dual
spec event stay), frames are hidden, the HUD ticker and the pins' OnUpdate stop, nothing is reminded or printed. The
tooltip hook cannot be removed (Blizzard has no unhook) so it returns at once while off.

Saved variables: schema 2. `DB.Migrate` maps the v0.1 toggles to switches (HUD, Pick Lock, poison buttons, reagent cells,
pins, reminders, tooltips, bag glow, minimap), keeps keys, positions, the Pick Pocket log, lifetime totals, per-mob data,
box and lockpicking history, and leaves the data of removed screens (gold, learn, pvp) in place so a downgrade works.

