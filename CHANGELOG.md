# Changelog

## v1.0.0 (2026-12-06)

- Initial release of **JimJimLevelingBuddy** for **World of Warcraft: Forever** (`Interface: 16001` / `camelot`), English-only.
- Added full 1–60 WoW Forever Alliance (35 chapters) and Horde (30 chapters) leveling guides and 32 Dungeon guides (16 Alliance, 16 Horde) adapted from OpenXP / PoleStar.
- Added separate Rogue class quest guide chain: *The Horn of Xelthos (20–25)* → *The Eye of Bhossca (25–35, Ruby-Adorned Blade)*.
- Added **Smart Start** (`/jjlb smartstart` and Settings button) to auto-select the best 1–60 chapter and step for mid-level characters.
- Added native `.finish` whole-quest completion and optional `.accept` support.
- Finished Camelot/Forever dungeon selection (group-aware `GetDungeons`/`SetAll`/`SetNone`, first-run `InitializeForeverSelection`, and `Clear Optional Dungeons` button) and unified `addon.isForever` checks.
- Removed all non-Forever expansion files, foreign localizations, `NPCnames.lua` startup overhead, Discord links, and `AceComm-3.0` comms channels.
- Isolated all SavedVariables (`JJLBData`, `JJLBDB`, `JJLBSettings`, `JJLBString`, `JJLBCData`, `JJLBCTrackingData`, `JJLBCSettings`) and global frame names, and added `/jjlb`, `/jimjim`, and `/jimjimlevelingbuddy` slash commands.
