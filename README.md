# Exfil for Garry's Mod

An original extraction shooter gamemode for Garry's Mod: pick a loadout in the hideout,
deploy with your squad, loot the map, fight raider NPCs, patch each other up with a
body-part medical system, and reach an extract before the timer runs out.

Sister project of the standalone Godot game: https://github.com/ActuallyToxic/Exfil

## Install

Copy (or link) the `exfil` folder into `garrysmod/gamemodes/`, so you have
`garrysmod/gamemodes/exfil/exfil.txt`. Start GMod, choose **Exfil** as the gamemode,
pick a map (gm_construct works; maps with a navmesh spread loot best) and start.
For co-op, start a multiplayer game; friends join through Steam.

## Controls

| Key | Action |
| --- | --- |
| F1 | Hideout: squad, loadout, traders, stash, controls |
| I | Inventory: guns, ammo, meds, backpack (drop items here). In the hideout it opens the stash |
| E | Pick up loot (GMod's Use key) |
| H | Treatment menu (look at a squadmate to treat them) |
| G twice | Give up while unconscious |

Every key except Use can be changed in the hideout menu's **Controls** tab (or with
`exfil_keys` in the console). Your keys are saved on your PC.

## Sandstorm weapons (optional dependency)

Exfil supports the [Sandstorm SWEPs - Vanilla Weapons](https://steamcommunity.com/workshop/filedetails/?id=3833232548)
collection: the SWEP Base plus the assault rifle, pistol, shotgun, LMG and SMG packs (about 4.4 GB).
Subscribe to all six items on the server (the host's GMod for a listen server) and their 64 guns appear
in Sarge's stock, in loadouts and as raid loot, using Exfil's existing ammo boxes. Joining players download
the packs automatically (a dedicated server can load them with `+host_workshop_collection 3833232548`).
Without them the gamemode uses GMod's built-in guns as before.
The gun list, prices and loot chances are in `exfil/gamemode/sh_sandswep.lua`.

## Features

- Hideout with stash and loadout; gear taken into a raid is lost on death
- Four traders who each want different loot (see below), with prices that drop if you flood one with the same item
- Carry limits: one primary and one secondary in hand; extra guns, found ammo and overflow meds go in the backpack
- Body-part medical: wounds, bleeding, blood loss, fractures, pain, unconsciousness;
  bandage, tourniquet, splint, morphine, epinephrine, blood bag, surgical kit
- GMod's built-in guns; Workshop guns can be added with `EXFIL.AddWeapon` (see `sh_items.lua`)
- Raider NPCs, random loot, extraction zones, raid timer, per-player progress saved on the server

## Traders and the economy

Every item has a value. Traders sell kit for about 1.25x its value and buy at a share of it:
70% for items they want, 35% for items they only accept, nothing for the rest.

| Trader | Wants | Sells |
|---|---|---|
| Sarge, quartermaster | Gun parts, ammo, intel, radio parts (takes guns cheaply) | Guns, ammo |
| Doc Vera, medic | Medical goods, chemicals, meds | Meds |
| Ines, engineer | Electronics, materials | Nothing yet (hideout upgrades are planned) |
| Magpie, broker | Valuables; buys anything else cheaply | A few random items each raid |

If you go broke, Magpie leaves you a free salvage kit once per raid. Rates and limits are in
`sh_config.lua`; traders are in `sh_traders.lua`. The full plan, including standing, contracts
and hideout upgrades, is in [docs/design-economy.md](docs/design-economy.md).

## Settings

Raid length, raider count and friendly fire are in GMod's New Game menu.
Everything else is in `exfil/gamemode/sh_config.lua`.

## Self-test

Run `exfil_selftest` in the server console (host or superadmin). It runs a whole raid,
the traders and economy, loot pickup and carry limits, the medical system and extraction, prints `EXFIL-TEST` lines, and restores
your profile afterwards.

## Contributors

- [ActuallyToxic](https://github.com/ActuallyToxic)
- [Abtrifunyun](https://github.com/Abtrifunyun)
