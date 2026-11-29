# gw4x

**Call of Duty: Modern Warfare 2 (2009) multiplayer, rebuilt inside Garry's Mod.**

gw4x is a community made overhaul for Garry's Mod, named after and inspired by [IW4x](https://iw4x.io). The goal is simple: recreate the feel of original MW2 multiplayer as closely as possible. That means the menus, the HUD, Create a Class, the challenges and the long climb to tenth prestige, the killstreaks, the killcams and the faction voices, all in a single addon.

> [!NOTE]
> This repository contains the Lua source and the localization files. The playable addon, with its models, materials and sounds, is published separately on the [Releases](../../releases) page.

## Features

### Menus
- A first launch setup screen laid out like MW2's main menu, with Movement, HUD and Gameplay sections. Every feature can be switched on or off.
- The full pause menu: Private Match lobby, Game Setup and Game Rules, Create a Class, Callsign and Killstreaks, Barracks and the post match Game Summary.
- Original fonts, cursor, selection bars, menu music and interface sounds.

### Progression
- Ranks 1 to 70 and ten prestiges, with XP, rank up popups and the MW2 rank insignia.
- The complete MW2 challenge list, from Basic Training to Prestige, plus the perk Pro ladders and the hidden challenges. Each tier shows MW2's popup and awards its XP.
- Every title and emblem is locked behind the same rank, prestige or challenge as in MW2. Weapon mastery cards stay unlocked, since they depend on MW2's own weapon roster.
- Accolades, killstreak unlock tokens and the green "new" badges for anything you have not seen yet.
- An Unlock All option in the Barracks for players who would rather skip the grind.

### Create a Class
- The five standard MW2 classes when Modern Wokefare Classic is installed, plus five custom classes.
- Primary and secondary weapons, attachments (including Bling and Bling Pro), camos, equipment, special grenades, three perk slots and a deathstreak.
- Server side validation, and Game Rules for choosing which weapons are allowed.

### Killstreaks
- All fifteen rewards: UAV, Care Package, Counter-UAV, Sentry Gun, Predator Missile, Precision Airstrike, Harrier Strike, Attack Helicopter, Emergency Airdrop, Pave Low, Stealth Bomber, Chopper Gunner, AC-130, EMP and Tactical Nuke.
- A flyable Predator Missile, Chopper Gunner and AC-130 with its 105, 40 and 25 mm guns, thermal view and flares.
- On small maps the AC-130 and Predator fly outside the playable area and still hit their targets.
- Faction specific aircraft, care package capture, MW2 reward popups and killfeed icons.

### Gameplay
- MW2 movement through MW Mechanics: sprinting, going prone, mantling, ladders, fall damage, shellshock and animations.
- Frag, Semtex, Throwing Knife, Claymore, C4, Tactical Insertion and Blast Shield, with grenade throwback.
- Perks, deathstreaks, Last Stand and the quick knife.
- Team Deathmatch and Free-for-all with the round start countdown, round end and post match summary.

### HUD and presentation
- The MW2 HUD: minimap with the UAV sweep, tactical map, weapon display, scorebar, scoreboard, killfeed, kill medals, hitmarkers, chat and target ID.
- Killcams and final killcams, recorded from the killer's point of view.
- Six factions (Army Rangers, Task Force 141, Navy SEALs, Spetsnaz, OpFor and Militia), each with its own models, announcer and battlechatter.
- Available in English, German, Spanish, French, Italian, Japanese, Korean, Polish, Russian, Swedish, Turkish and Simplified Chinese.

## Requirements

- Garry's Mod. gw4x is developed and tested on the x86-64 branch.
- **Modern Wokefare Classic** for the standard MW2 classes. Without it, gw4x offers only the custom classes.
- Other weapon bases work with Create a Class and the killcam, including ARC9, ArcCW, TFA and MW Base.

## Installation

1. Download the latest build from the [Releases](../../releases) page.
2. Extract it so the folder ends up at `garrysmod/addons/gw4x`.
3. Optional: for the blood defocus effect, copy `shaders/fxc/iw4_splatter_b_*.vcs` into `garrysmod/shaders/fxc`.
4. Start a game. The setup screen opens the first time you join.

## Console commands

| Command | Description |
| --- | --- |
| `gw4x_setupmenu` | Opens the setup screen. |
| `gw4x_pausemenu` | Opens the pause menu. **P** also works when it is not bound to anything else. |
| `gw4x_setup_done 0` | Plays the first launch again, welcome screen included. |
| `gw4x_bind_killstreak` | Sets the key used to call in killstreaks. |
| `gw4x_killstreak_next` | Cycles to the next earned killstreak. |

Host settings such as movement, rules, killstreaks and perks can only be changed by the host or an admin.

## Repository layout

| Path | Contents |
| --- | --- |
| `hud/` | The MW2 HUD, round flow, deployment, scoreboard, killfeed, chat, announcer and challenges |
| `scripts/cod_core/` | Shared text, localization and audio |
| `scripts/cod_pausemenu/` | Pause menu, setup screen, Barracks, callsigns and options |
| `scripts/cod_loadout/` | Create a Class, perks, equipment, deathstreaks and Last Stand |
| `scripts/cod_killstreaks/` | Killstreak rewards, aircraft, the Sentry Gun and care packages |
| `scripts/cod_killcam/` | Killcam recording and playback |
| `scripts/cod_mwmechanics/` | MW2 movement, stance, animation, impacts and damage feedback |
| `scripts/cod_quickknife/` | Quick knife melee |
| `scripts/cod_factionmodels/` | Faction models and appearance |
| `scripts/cod_battlechatter/` | Faction voices and battlechatter |

## Credits

- **[punishedbugra](https://github.com/punishedbugra)** (Steam: landocalrissian), creator of gw4x.
- **[Guy Montag](https://github.com/TheWitness44)**, for MW Mechanics and Modern Wokefare Classic, used and adapted with his permission.
- **[Moka](https://github.com/MokaAkashiya85)**, for the localization files and the previous rewrite of the MW2 HUD.
- **[echo000](https://github.com/echo000)**, for Saluki.
- The **[IW4x](https://iw4x.io)** team, for the inspiration.
- **Infinity Ward** and **Activision**, for Modern Warfare 2.

## Disclaimer

gw4x is a free, non-commercial fan project. It is not affiliated with, endorsed by or sponsored by Activision or Infinity Ward. Call of Duty and Modern Warfare are trademarks of Activision Publishing, Inc. All related assets belong to their respective owners.

The gw4x source code is copyright punishedbugra. All rights reserved. No license is granted to copy, modify or redistribute it.
