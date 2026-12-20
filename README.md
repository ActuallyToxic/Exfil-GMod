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
| F1 | Hideout: squad, loadout, trader, stash, controls |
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
in the trader, in loadouts and as raid loot, using Exfil's existing ammo boxes. Joining players download
the packs automatically (a dedicated server can load them with `+host_workshop_collection 3833232548`).
Without them the gamemode uses GMod's built-in guns as before.
The gun list, prices and loot chances are in `exfil/gamemode/sh_sandswep.lua`.

## Features

- Hideout with stash, trader and loadout; gear taken into a raid is lost on death
- Body-part medical: wounds, bleeding, blood loss, fractures, pain, unconsciousness;
  bandage, tourniquet, splint, morphine, epinephrine, blood bag, surgical kit
- GMod's built-in guns; Workshop guns can be added with `EXFIL.AddWeapon` (see `sh_items.lua`)
- Raider NPCs, random loot, extraction zones, raid timer, per-player progress saved on the server

## Settings

Raid length, raider count and friendly fire are in GMod's New Game menu.
Everything else is in `exfil/gamemode/sh_config.lua`.

## Self-test

Run `exfil_selftest` in the server console (host or superadmin). It runs a whole raid,
loot pickup, the medical system and extraction, prints `EXFIL-TEST` lines, and restores
your profile afterwards.

## Contributors

- [ActuallyToxic](https://github.com/ActuallyToxic)
- [Abtrifunyun](https://github.com/Abtrifunyun)
