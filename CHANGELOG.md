# Changelog

## v1.0.12 (2026-12-25)

- Fixed live objective progress counters across `.complete` (OpenXP `: 10` format lines now update `x/y` in real time instead of staying static), `.finish` (live multi-objective progress summary), and `.collect` (clean inline `x/y`), and added `QUEST_WATCH_UPDATE` and `BAG_UPDATE_DELAYED` to `events.complete` / `events.finish`.
- Fixed skipped `.trainer` steps: persisted per-character trained level (`JJLBCData.lastTrainedLevel`) and completed trainer steps (`JJLBCData.completedTrainerSteps`), expanded `GuideLoader.lua` class-trainer resolution to all starter-zone `.trainer` phrasings (e.g., `Inside Anvilmar`, `Level 4 spells`), and updated `SmartStart.lua` so uncompleted class-trainer steps are never marked `allDone` when you have new even-level spells to learn.
- Added debounced, combat-safe live auto-sync (`SmartStart:InitLiveSync`) for out-of-order quest accepts/turn-ins, newly completed `Camping 101:` skill-ups, and zone changes when your current guide has no remaining work in the new zone.

## v1.0.11 (2026-12-24)

- Fixed `SmartStart` local-pickup routing so future quest-chain follow-ups (e.g., `Kelsey Fargo: Accept The Big Picture`) can no longer jump ahead of active steps when you walk near their NPC: added a chapter-frontier guard (`i <= highestFrontier`), a preceding same-NPC uncompleted `.turnin` chain guard (including optional turn-ins like `Mining Consultant`), and a QuestieDB `IsDoable` prerequisite check when QuestieDB is installed.

## v1.0.10 (2026-12-24)

- Updated Active Target tracking (`Targeting.lua`) to track full NPC interactions (`QUEST_DETAIL`, `TRAINER_SHOW`, `QUEST_FINISHED`, `GOSSIP_CLOSED`, `MERCHANT_CLOSED`, `TRAINER_CLOSED`, `QUEST_ACCEPTED`, `QUEST_TURNED_IN`) and remove finished NPCs from Active Targets once their active-step tasks are complete.
- Automatically clears raid markers on finished NPCs: directly via `SetRaidTarget` on unprotected clients, and on WoW Forever (`16001`, where Blizzard restricts `SetRaidTarget` to hardware-click `/tm` macros) by prepending `/cleartarget /targetexact <NPC> /tm 0` to your next Active Target click and `RXPTargeting` macro, plus a 1-click green-check Clear Mark button when no next target remains.
- Bound unparented `.target` lines to their preceding objective and added resolved class-trainer targets to generic `.trainer >>Train your new spells` steps in `GuideLoader.lua` so trainers appear in Active Targets automatically and clear when training finishes.

## v1.0.9 (2026-12-24)

- Fixed prefix-`.goto` parent binding in `GuideLoader.lua` so quest and NPC waypoints bind to the objective they precede and clear as soon as that objective completes instead of lingering on an unrelated NPC (e.g., Deputy Willem on Step 17 after accepting `Brotherhood of Thieves`).
- Added automatic class-trainer waypoint and trainer-name resolution (`addon.CLASS_TRAINERS`) for generic `.trainer >>Train your new spells` steps across all Alliance and Horde starter zones and capitals (e.g., pointing a Paladin to `Brother Sammuel, inside the Abbey` right after Deputy Willem).

## v1.0.8 (2026-12-23)

- Fixed Smart Quest-Log Sync so it now preserves and re-syncs your Giant-Circle route on login, `/reload`, and addon updates (including mid-chapter `guideStep > 1`, with a 2.5s cold-login Quest Log retry), instead of reverting to raw linear order and stranding earlier ready turn-ins behind your current step.
- Updated mid-chapter re-routing (`SmartStart:OptimizeRouteForQuestLog`) to keep upcoming chapter steps (`>= savedStepIndex`) ahead of earlier skipped unaccepted steps so the route flows cleanly into the next zone/hub.
- Preserved the saved step untouched on reload/login when no active quests match, for legacy flow-control guides, or on failsafe fallback.

## v1.0.7 (2026-12-23)

- Fixed an `attempt to compare number with nil` Lua error in `addon.GetStepQuestReward` (`RXPGuides.lua`) when turning in optional (negative-ID / `skipIfMissing`) `.turnin` quests where `element.reward` is `nil`.

## v1.0.6 (2026-12-21)

- Added repeatable-quest filtering (`IsRepeatableQuest`, `HasCompletedQuestOnce`, `ShouldIgnoreRepeatableQuest`, `MarkQuestTurnedIn`, `MarkRepeatableQuest`) with per-character persistence in `JJLBCData.turnedInQuests`.
- Repeatable quests are now ignored everywhere (auto-accept, auto-turn-in, guide tracking, `FindBestStep`, and `SmartStart` routing) **except** on their first-time completion for guide-directed or first-time-then-repeatable quests (such as Thunderbrew's `Guarded Thunderbrew Barrel` `403` / `Distracting Jarven` `308`, `Zamek's Distraction` `1191`, `Water Pouch Bounty` `1878`, Scourgestones, etc.).
- Added `supersededBy` completion detection so `403` and `308` automatically count as turned in once `Bitter Rivals` (`310`) or `Return to Marleth` (`311`) is completed or active, and pure replacement repeatable quests (such as Shaman replacement Saptas) are always skipped.
- Guarded `GOSSIP_SHOW`, `QUEST_GREETING`, `QUEST_PROGRESS`, `QUEST_DETAIL`, `QUEST_COMPLETE`, `QuestAutoAccept`, and `GetStepQuestReward` against repeatedly interacting with repeatables.

## v1.0.5 (2026-12-21)

- Replaced `SmartStart`'s rigid global phases (all objectives before all turn-ins) with a unified dependency-aware **Giant-Circle zone-loop router** (`orderZoneLoop`): completed turn-ins and handoff hubs are now visited smoothly on the way around a zone instead of being delayed behind distant hubs, while keeping area-by-area multi-quest objective clustering intact.
- Added typed, dependency-safe clustering, soft/hard prerequisite edges (with cycle prevention) to batch courier follow-ups cleanly without holding back ready hubs under your feet, angular-momentum and end-anchor scoring to minimize U-turns and round trips, and dependency-respecting Or-opt-1 + 2-opt route refinement.
- Added 1-hop same-zone chain expansion so newly unlocked follow-up objectives and fully covered turn-in hubs integrate into the current loop without pulling in late cross-zone hubs.
- Allowed mixed hub steps (such as `Thunderbrew Distillery` with both a ready turn-in and an incomplete `Camping 101:` quest) into the loop while still deferring pure incomplete `Camping 101:` trainer steps.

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
