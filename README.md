# JimJimLevelingBuddy

An English-only in-game leveling, dungeon, and class quest guide addon built exclusively for **World of Warcraft: Forever** (`Interface: 16001` / `camelot`).

## Features

- **Full 1–60 WoW Forever Leveling Routes**
  - **Alliance (35 chapters)** — All Alliance starting zones (including **Zephras Isle 1–14** for Skyborne) through level 60.
  - **Horde (30 chapters)** — All Horde starting zones (including **Zephras Isle 1–14** for Skyborne) through level 60.
- **Dungeon Quest Guides** — 16 Alliance and 16 Horde dungeon routes under `JimJimLevelingBuddy Dungeons (A)/(H)`, plus Camelot/Forever required vs. optional dungeon selection support.
- **Dedicated Class Quest Guides** — Separate class quest group (`JimJimLevelingBuddy Class Quests`), starting with the WoW Forever Rogue weapon quest chain:
  - *The Horn of Xelthos (20–25)* → *The Eye of Bhossca (25–35, Ruby-Adorned Blade)*
- **Smart Sync / Smart Start (`/jjlb smartsync` or `/jjlb smartstart`)** — Automatically picks the best 1–60 chapter and jumps to your first unfinished step based on your character's level, race, current zone, quest log, and completed quests.
- **Main Frame Quick-Action Buttons (V1 & V2)** — Built-in footer buttons to **Smart Sync** a new guide, **Pause / Resume** the current guide (pauses tracking, arrow, and automation), **Cancel** the current guide, or **Hide** the window.
- **Built-in Quality-of-Life Modules**
  - Waypoint navigation arrow & world map / minimap pins
  - Quest automation, gossip/flight-path/hearthstone helpers, and orphaned quest cleanup
  - Targeting / proximity unitscan frame & Active Item buttons
  - Leveling tracker, level splits, item upgrade tooltips, vendor treasures, and inventory junk management
- **Lightweight & Self-Contained**
  - Stripped down to WoW Forever (`16001`) + English only (~15 MB total).
  - JJLB-only party sync (`JJLBComms` / `JJLBLTComms`) for version checks, V2 Active Party Steps, group target marking, and leveling report inspections — completely isolated from RestedXP.
  - Isolated `JJLB*` SavedVariables and global frame names so it won't conflict with other guide addons.

## Installation

1. Download the latest `JimJimLevelingBuddy-v1.0.0.zip` from the [Releases](https://github.com/ZyrtecJ/JimJimLevelingBuddy/releases) page (or clone this repository).
2. Extract the **`JimJimLevelingBuddy`** folder into your WoW Forever AddOns directory:
   ```text
   <World of Warcraft>\_forever_\Interface\AddOns\JimJimLevelingBuddy\
   ```
   *(Make sure `JimJimLevelingBuddy.toc` is directly inside `Interface\AddOns\JimJimLevelingBuddy\`.)*
3. Launch WoW Forever and enable **JimJimLevelingBuddy** in the AddOns list.

## Slash Commands

| Command | Description |
| --- | --- |
| `/jjlb` (or `/jimjim`, `/jimjimlevelingbuddy`) | Open general addon settings |
| `/jjlb smartsync` (or `/jjlb smartstart`, `/jjlb smart`) | Auto-pick the best 1–60 guide and step for your character |
| `/jjlb pause` \| `resume` | Pause or resume the current guide (tracking, arrow, automation) |
| `/jjlb cancel` | Unload the current guide |
| `/jjlb import` | Open the Guide Importer window |
| `/jjlb splits` | Toggle Level Splits on or off |
| `/jjlb show` \| `hide` \| `toggle` | Toggle all enabled frames |
| `/jjlb bug` \| `feedback` | Open the local diagnostic/feedback form |
| `/jjlb debug` | Toggle debug output |
| `/jjlb help` | Print command-line help in chat |

## Credits & Licensing

- Core addon framework derived from RestedXP Guides (`LICENSE`, CC BY-NC-SA 4.0).
- 1–60 Alliance & Horde leveling routes, Dungeon guides, and SmartStart concept adapted from **OpenXP 2.0** and **PoleStar** (GPL-3.0; see [Guides/forever/openxp/NOTICE.md](Guides/forever/openxp/NOTICE.md) for full third-party attribution and notices).
- Vendor treasure pins derived from Cpt. Stadic's Map of Vendor Treasures (CC BY-NC 3.0).
