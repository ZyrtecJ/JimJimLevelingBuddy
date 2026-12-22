# Changelog

## v1.0.4 (2026-12-21)

- Fixed `SmartStart` route ordering so hub turn-in steps containing incomplete active quests (e.g., turning in `Frostmane Hold` / `Operation Recombobulation` at Kharanos) can no longer jump ahead of their field objective steps.
- Deferred level-gated `.xp` steps (e.g., `Reach level 10`), unrelated future turn-ins not tied to active or planned quests, and incomplete passive `Camping 101:` skill-up quests (while keeping completed `Camping 101` turn-ins active) out of early routing phases and `FindBestStep`.
- Added a final dependency safety check in `OptimizeRouteForQuestLog` guaranteeing no Phase 1 or Phase 2 step precedes a later Phase 2 objective step for a quest it turns in.

## v1.0.3 (2026-12-20)

- Improved WoW Forever (`16001`) Quest Log detection: added `C_QuestLog.GetQuestObjectives` objective reading, `GetLogIndexForQuestID` fallback in `IsOnQuest`, objective-completion fallback in `IsQuestComplete`, `C_QuestLog.ExpandHeader` fallback in `ExpandQuestHeaders`, and `QUEST_LOG_UPDATE` / `UNIT_QUEST_LOG_CHANGED` events on `.accept`.
- Added **Smart Quest-Log Sync** (enabled by default in General settings) with live auto-skipping of unlearned `Camping 101` profession quests (via new `addon.HasProfession` helper) and passed earlier quests not in your Quest Log; skipped quests stay manually toggleable and automatically un-skip if accepted later.
- Upgraded `SmartStart` into an **Area-to-Area Multi-Quest Batching & Turn-In Router** (`/jjlb smartsync`, `/jjlb sync`, `/jjlb route`, and the Smart Sync footer button): parses nearby chapters to match your active Quest Log, automatically syncs guides loaded fresh mid-questing, picks up nearby hub quests, clusters active objectives geographically to complete multiple quests per area (handling in-field chain handoffs in order), and batches hub turn-ins afterward.

## v1.0.2 (2026-12-20)

- Fixed oversized unwrapped world map and minimap pin tooltips (`map.lua`): enabled word-wrapping on all lines, deduplicated repeated step headers and step lines, capped mega-hub pin tooltips at 22 lines with a summary line, and added edge-aware left/right anchoring and screen clamping.
- Wrapped and clamped related tooltips across the addon (`GuideWindow.lua`, `QuestLog.lua`, `Talents.lua`, `CptStadicsVendorTreasures.lua`, `Targeting.lua`, `UI/V2/Core.lua`, `ItemUpgrades.lua`) and added forbidden-frame / owner-guarded tooltip hiding.
- Wrapped floating waypoint arrow labels at 220px, cached arrow title color substitution, fixed pooled circle pin sizing and mouse/reference cleanup, removed world-map canvas flicker, and fixed loop waypoint reset checks.
- Added runtime safety and performance improvements: batched background `BottomFrame` refreshes in `RXPGuides.lua`, guarded WoW Forever surname and secret-value checks in `RXPGuides.lua` / `Communications.lua` / `LevelingTracker.lua`, prevented `UnitXPMax` division-by-zero, prevented duplicate `NotifyInspect` hook stacking, and guarded `Targeting.lua` party marker lookups.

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
