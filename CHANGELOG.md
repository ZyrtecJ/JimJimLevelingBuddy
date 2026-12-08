# Changelog

## v1.0.1 (2026-12-08)

- Added WoW Forever addon metadata to `JimJimLevelingBuddy.toc` (`IconTexture`, WoW Forever `Notes`, `X-Flavor: Forever`, `X-Category`, and `X-Website`, keeping `Interface: 16001` / `AllowLoadGameType: camelot`).
- Excluded `.github/**` and `*.psd` source files (`Textures/DarkMode/CLASS_ICONS.psd`) from packaged release archives via `.gitattributes`.
- Updated `README.md` with documentation for the four main-frame footer buttons (`Smart Sync`, `Pause/Resume`, `Cancel Guide`, `Hide Window`) and new slash commands (`/jjlb smartsync`, `/jjlb pause`, `/jjlb resume`, `/jjlb cancel`).
- Fixed line-ending preservation in `release.ps1` when updating `## Version:` in `JimJimLevelingBuddy.toc`.

## v1.0.0 (2026-12-06)

- Initial release of **JimJimLevelingBuddy** for **World of Warcraft: Forever** (`Interface: 16001` / `camelot`), English-only.
- Added full 1–60 WoW Forever Alliance (35 chapters) and Horde (30 chapters) leveling guides and 32 Dungeon guides (16 Alliance, 16 Horde) adapted from OpenXP / PoleStar.
- Added separate Rogue class quest guide chain: *The Horn of Xelthos (20–25)* → *The Eye of Bhossca (25–35, Ruby-Adorned Blade)*.
- Added **Smart Start** (`/jjlb smartstart` and Settings button) to auto-select the best 1–60 chapter and step for mid-level characters.
- Added four quick-action footer buttons to the main guide window (both V1 and V2): **Smart Sync** (auto-pick and start a new guide), **Pause / Resume Guide** (pauses step tracking, waypoint arrow, and automation), **Cancel Guide** (unloads the current guide), and **Hide Window** (hides the window; restore via minimap button or `/jjlb show`).
- Added native `.finish` whole-quest completion and optional `.accept` support.
- Finished Camelot/Forever dungeon selection (group-aware `GetDungeons`/`SetAll`/`SetNone`, first-run `InitializeForeverSelection`, and `Clear Optional Dungeons` button) and unified `addon.isForever` checks.
- Removed all non-Forever expansion files, foreign localizations, `NPCnames.lua` startup overhead, and Discord links.
- Isolated all SavedVariables (`JJLBData`, `JJLBDB`, `JJLBSettings`, `JJLBString`, `JJLBCData`, `JJLBCTrackingData`, `JJLBCComms`, `JJLBCSettings`), JJLB-only addon comms prefixes (`JJLBComms`, `JJLBLTComms`), and global frame names, and added `/jjlb`, `/jimjim`, and `/jimjimlevelingbuddy` slash commands.
