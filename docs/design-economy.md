# Exfil: gameplay loop and economy (design proposal)

Status: phase 1 (economy foundation) is built; phases 2 to 4 are still proposals. Numbers are
starting points to tune in playtests.

## 1. Where we are now

Today the whole loop is: buy kit, raid, extract, sell everything to one trader, buy better kit.
Money has no use except buying the gear that makes money, so there is nothing to aim for.

What the code does now (Dec 2026):

| | |
|---|---|
| Traders | One. It buys every item at a fixed price and sells every item, with no limits and no unlocks |
| Loot items | 6 (scrap to intel drive). Their only use is being sold |
| Sell price | Loot sells at its full `value`. Gear sells at 50% of its buy price |
| Money sinks | Buying gear. Nothing else |
| Carry limits | Only loot takes backpack slots. Guns, ammo and meds found in a raid take no space, so one player can carry every distinct gun on the map |
| Death | You lose your whole kit. Start money is $750. Broke players go in with a crowbar |

What the loot table pays out (with the Sandstorm pack installed):

| Category | Share of spawns | Share of money | Average sell price |
|---|---|---|---|
| Loot items | 47% | 26% | $45 |
| Meds | 21% | 5% | $19 |
| Ammo | 18% | 7% | $32 |
| **Guns** | **14%** | **62%** | **$375** |

A fully looted map is worth about $5,800. The real game is "pick up every gun and sell it".
The loot items, which should be the reason to search buildings, barely matter.

## 2. The loop we want

Three layers, each feeding the next:

1. **Raid (15 minutes).** Go in with a kit and a reason (a contract, a material you need), find
   loot, fight, decide when to leave, extract.
2. **Hideout (between raids).** Sell to the trader who pays most for each item, turn in contracts,
   put materials into hideout upgrades, restock.
3. **Long term (hours or weeks).** Earn standing with traders to unlock better stock, and build out
   the hideout. Optionally, aim for an end goal (section 9).

**Why we're making money:** to buy kit, but mostly to pay for **hideout upgrades** and to unlock
**trader stock**. Both are permanent, so a death sets you back but never wipes your progress.
That makes risk feel fair.

## 3. The setting

The setting gives every trader a reason to want or refuse an item.

An isolated region was evacuated and then abandoned. A small settlement of holdouts lives at the
edge of the zone; that settlement is the hideout. Its people need to keep the generators running,
the clinic stocked and the armory supplied, and the zone is the only place left to get any of it.
Raiders (the NPCs) are other groups stripping the same buildings.

So each trader is a person with a job in the settlement. Each buys what that job needs.

## 4. Traders

| Trader | Job in the settlement | Wants (pays well) | Accepts (pays poorly) | Refuses | Sells |
|---|---|---|---|---|---|
| **Sarge**, quartermaster | Runs the armory and patrols | Gun parts, ammo, intel | Guns (salvage for parts) | Medical goods, valuables | Guns, ammo, backpacks |
| **Doc Vera**, medic | Runs the clinic | Medical loot, chemicals, meds | Fuel, alcohol | Guns, gun parts | Meds |
| **Ines**, engineer | Keeps power and water on; builds the hideout | Electronics, materials, fuel | Gun parts | Medical goods, valuables | Hideout upgrades, crafting |
| **Magpie**, broker | Trades with people outside the zone | Valuables | **Anything**, at about 35% | Nothing | A few random items each raid, sometimes rare |

The rules that make this work:
- **Wanted items** sell at 60–75% of the item's value. **Accepted items** sell at 30–40%. Magpie
  pays about 35% for anything, so a full backpack is never worthless.
- **No trader ever buys above what another trader sells for.** This makes buy-low/sell-high loops
  impossible.
- Valuables (watches, jewellery) only sell well to Magpie, and earn no standing with anyone. That
  makes them quick money with no long-term progress.

## 5. What an item is worth

Every item gets one number, its **value V**, meaning what it would cost the settlement to replace.
Everything else is calculated from V:

```
trader sells it for       V x 1.25 (falls to V x 1.10 at max standing)
wanted: trader buys for   V x 0.70 (V x 0.75 at max standing)
accepted: buys for        V x 0.35
Magpie buys for           V x 0.35, anything
```

How V is set:
- **Kit** (guns, ammo, meds): V reflects how much it helps you survive. Ammo and meds are cheap so
  you restock without thinking; guns are tiered (section 7).
- **Loot items**: V reflects how scarce the item is and how much a trader needs it. Crafting and
  upgrade materials are cheap individually but always in demand (section 6).

### Selling the same thing over and over

Each trader keeps a count of how many of each item you sold to them recently. Each one sold lowers
that item's price by 5%, down to a floor of 50%. The count recovers by 25% after every raid.
Dumping 20 copper wires on Ines still pays, but spreading your haul across traders and item types
pays more. It also stops one "best item" from taking over.

## 6. Loot items, rebuilt

Each item belongs to a category, and each category has a trader who wants it. Most items are also
**ingredients** for hideout upgrades or crafting. That's why cheap scrap is still worth carrying.

| Item | Category | V | Wanted by | Also used for |
|---|---|---|---|---|
| Scrap Metal | Materials | 40 | Ines | Almost every upgrade |
| Bolts & Screws | Materials | 30 | Ines | Upgrades, crafting ammo |
| Duct Tape | Materials | 50 | Ines | Upgrades, crafting splints |
| Fuel Canister | Materials | 160 | Ines | Generator |
| Copper Wire | Electronics | 70 | Ines | Upgrades |
| Circuit Board | Electronics | 120 | Ines | Upgrades |
| Power Cell | Electronics | 180 | Ines | Generator, workbench |
| Radio Parts | Electronics | 240 | Ines, Sarge | Radio upgrade (more contracts) |
| Painkillers | Medical | 60 | Doc | Crafting morphine |
| Antiseptic | Medical | 80 | Doc | Crafting bandages |
| Medical Tools | Medical | 220 | Doc | Clinic upgrade, surgical kits |
| Lab Reagents | Chemicals | 320 | Doc | Clinic upgrade, epinephrine |
| Gun Oil | Gun parts | 60 | Sarge | Workbench |
| Spring Set | Gun parts | 100 | Sarge | Crafting, armory upgrade |
| Weapon Parts | Gun parts | 280 | Sarge | Armory upgrade |
| Gold Watch | Valuables | 300 | Magpie | (nothing) |
| Silver Figurine | Valuables | 400 | Magpie | (nothing) |
| Intel Drive | Intel | 600 | Sarge | Contracts |

An average backpack item is worth about $94, so a full 16-slot backpack sells for about $1,000
at the traders who want each item: the target haul for a starter raid.

Spawn weights should make materials common and valuables and intel rare. **Where** things spawn
can also differ by place, for example medical loot in clinics and electronics in industrial areas.
That gives players a reason to choose a route. (This needs loot spawn points per area, so it comes
in a later phase.)

## 7. Guns and gear

- **Carry limits.** You carry one primary and one secondary. Any other gun you find goes in the
  backpack: a pistol takes 1 slot, a long gun takes 3. Found ammo boxes take 1 slot each (load them into
  reserve from the inventory). Found meds go straight into the med pouch, up to 8 of each, and
  into the backpack after that. Every pickup then becomes a choice about what to leave behind.
- **Found guns sell low.** Guns are "accepted, not wanted" by Sarge, at 35%, because he only wants
  them for parts. A found rifle is still a good find, but it no longer beats a backpack of loot.
- **Fewer guns on the ground.** Cut gun spawn weight so guns are about 6% of spawns and 25–30% of
  loot value. Raiders keep dropping their own gun sometimes, which makes fights worth it.
- **Tiers locked behind standing with Sarge:**

  | Standing | Unlocks | Example price (V x 1.25) |
  |---|---|---|
  | 1 | Pistols, basic SMGs, pump shotguns | $190–$900 |
  | 2 | Good SMGs, semi-auto shotguns, basic rifles | $900–$1,900 |
  | 3 | Most assault rifles | $1,900–$2,600 |
  | 4 | Machine guns, best rifles | $2,600–$4,000 |

  Doc Vera locks blood bags at standing 2 and surgical kits at standing 3 the same way.

## 8. Standing and contracts

- **Standing** (levels 1–4) with each trader goes up when you sell them items they want (about 1
  point per $10) and when you finish their contracts. Magpie has no standing.
- **Contracts:** each trader offers 2–3 at a time and replaces them as you finish. They give each
  raid a goal beyond "grab stuff". Examples:
  - Ines: "Bring 3 Power Cells" ($400 + standing)
  - Doc: "Extract with 2 Lab Reagents found in this raid" (found-in-raid items can't be bought, so
    they need a real raid)
  - Sarge: "Kill 6 raiders in one raid", "Extract from Radio Tower"
  - Sarge, at higher standing: "Recover an Intel Drive" (a special spawn, guarded)
- Contract rewards make up a fair share of income for careful players, so you don't have to fight
  or loot everything to progress.

## 9. Hideout upgrades: the main money sink

Ines builds upgrades with **money and materials**. That turns cheap loot into progress and gives
players something to save for.

| Upgrade | Levels | Costs (example, level 1) | Gives |
|---|---|---|---|
| Generator | 3 | $500, 2 Fuel, 2 Power Cells | Needed for most other upgrades |
| Workbench | 3 | $800, 6 Scrap, 4 Bolts, 2 Gun Oil | Craft ammo and splints from materials |
| Clinic | 3 | $1,000, 2 Medical Tools, 4 Antiseptic | Craft bandages and morphine; your body heals faster between raids |
| Armory | 3 | $1,500, 2 Weapon Parts, 3 Spring Sets | Cheaper gun prices, extra loadout presets |
| Radio | 2 | $1,200, 3 Radio Parts, 4 Copper Wire | One more contract from each trader; shows one extract early |
| Storage | 3 | $600, 10 Scrap, 4 Duct Tape | +4 backpack slots per level (16 now, 28 at max) |

Costs rise about 2.5x per level. A full build-out should take a dedicated player several play
sessions.

**End goal (optional, needs a decision):**
- **Open-ended:** finish the hideout and push your standing to max. Simple, and fine for casual co-op.
- **Way out:** a very expensive final project (for example, repairing a vehicle or a radio mast to
  call for evacuation). Finishing it "wins" and offers a fresh start with a cosmetic reward. This
  gives groups a shared target and a natural reset.

## 10. Risk, reward and target numbers

The goal: a careful raid pays clearly more than its kit costs, and a death hurts without
stopping you.

| Kit tier | Kit cost | Target haul for a good extract |
|---|---|---|
| Starter (pistol/SMG, basic meds) | about $600 | $900–$1,300 |
| Mid (rifle, full meds) | about $2,000 | $2,500–$3,500 |
| High (MG or best rifle) | about $5,000 | $5,000–$7,000 (riskier areas and contracts) |

- Higher-tier kit pays back proportionally **less**. Good gear makes you safer and faster, not
  richer per dollar, which keeps cheap runs worth doing.
- **No death spiral:** if your money plus stash is worth less than $400, Magpie gives you a free
  salvage kit (pistol, 2 ammo boxes, 3 bandages, 1 tourniquet) once per raid.
- Squads: loot is shared on the ground, so contracts and standing are what each player earns on
  their own.

## 11. Build order

Each phase is playable on its own.

1. **Economy foundation:** item values, the four traders with want/accept/refuse lists, the
   calculated prices, selling saturation, the new loot items, gun carry limits and lower gun spawns,
   and the salvage kit.
2. **Standing and contracts:** standing levels, stock locked by standing, contract board, and
   found-in-raid tracking.
3. **Hideout upgrades and crafting:** upgrades with material costs, workbench and clinic crafting,
   and storage giving backpack slots.
4. **Later:** loot zones by area, the optional end goal, and balance from playtests.

## Decisions needed

1. **End goal:** open-ended, or a "way out" final project with a fresh start? (Recommended: open-ended
   first; add the way out in phase 4 if wanted.)
2. ~~Profiles on existing servers~~: settled. The six old loot items kept their ids, so old
   stashes carry over (now worth double).
3. **Trader names and personalities:** the ones above are placeholders.
