-- JimJimLevelingBuddy: WoW Forever Rogue Class Quests
-- Part 1: The Horn of Xelthos (20-25, Pyrewood Signet Ring)
-- Part 2: The Eye of Bhossca (25-35, Ruby-Adorned Blade)
if select(2, UnitClass("player")) ~= "ROGUE" then return end

RXPGuides.RegisterGuide([==[
#forever
#version 1
<< Rogue
#name 20-25 The Horn of Xelthos (Rogue)
#group JimJimLevelingBuddy Class Quests
#subgroup Rogue
#disabledungeons
#next 25-35 The Eye of Bhossca (Rogue)

step
    >>|cRXP_WARN_Part 1 of the Rogue Weapon Chain — Rewards: Pyrewood Signet Ring & unlocks The Eye of Bhossca (Ruby-Adorned Blade)|r
    >>Unlocks at level 20 (recommended level 22-23 for Vanish, or 2-3 points in Master of Deception).
    >>|cRXP_WARN_Cleanse Touch of Zanzil first! If you are on your level 20 Rogue poison quest and still have Touch of Zanzil, remove it before entering — it lowers your Stealth level by 10 and everything will spot you.|r
    >>Visit a mailbox in any major capital city (Stormwind, Ironforge, Undercity, or Orgrimmar) at level 20+ to receive a sealed letter from |cRXP_FRIENDLY_"C"|r.
    +Check a major city mailbox for the sealed letter from "C"
step
    .goto 1421,47.1,71.1
    >>Travel to Silverpine Forest and head to the small ruined cabin just outside the north edge of Pyrewood Village, right near the ramp leading up to Shadowfang Keep.
    >>Click the |cRXP_PICK_Dead Drop|r chest inside the cabin.
    >>|cRXP_WARN_You must enter Shadowfang Keep completely solo (no party or raid), or Gemela and Gefell will not spawn.|r
    .accept 78261 >>Accept The Horn of Xelthos
step
    #optional
    .goto 1442,58.2,51.8
    >>|cRXP_FRIENDLY_Optional Method B (skip this step if using Method A inside SFK):|r
    >>In Windshear Crag (Stonetalon Mountains), pickpocket or slay |cRXP_ENEMY_Venture Co.|r mobs until you loot a |cRXP_LOOT_Venture Co. Work Order|r, then turn it in to |cRXP_FRIENDLY_Veenix|r for a |cRXP_LOOT_Breaching Charge|r to blow open the SFK courtyard door without aggroing the prison room.
    .target Veenix
    .accept 78270,4 >>(Optional) Accept Goblin Lockpicks from Veenix
    .turnin -78270 >>(Optional) Turn in Goblin Lockpicks for the Breaching Charge
step
    .goto 1421,44.8,67.8
    >>Enter |cRXP_WARN_Shadowfang Keep|r completely solo and sneak past the opening humanoids into the prison cell room where |cRXP_ENEMY_Rethilgore|r patrols.
    >>|cRXP_FRIENDLY_Method A (Prison NPC Trick — fastest):|r Wait for Rethilgore to patrol away (or Sap him), open your faction's prisoner cell, and talk to him so he walks over and unlocks the courtyard door.
    >>|cRXP_WARN_Immediately Vanish as nearby mobs aggro onto him — or Sprint + Evasion out the instance portal and zone back in (the courtyard door stays unlocked).|r
    >>|cRXP_FRIENDLY_Method B (Breaching Charge):|r Sneak directly to the locked courtyard door and use your |cRXP_LOOT_Breaching Charge|r to blow it open cleanly.
    .target Deathstalker Adamant << Horde
    .target Sorcerer Ashcrombe << Alliance
    +Open the locked courtyard door inside Shadowfang Keep
step
    >>|cRXP_FRIENDLY_Sister's Half-Key (Gemela):|r
    >>Cross the open Courtyard into the |cRXP_FRIENDLY_Kitchen|r and continue straight into the |cRXP_FRIENDLY_Dining Hall|r (where Baron Silverlaine patrols).
    >>Locate |cRXP_ENEMY_Gemela|r inside the Dining Hall, sneak behind her, and Pick Pocket her for the |cRXP_LOOT_Sister's Half-Key|r.
    .mob Gemela
    +Pickpocket the Sister's Half-Key from Gemela in the Dining Hall
step
    >>|cRXP_FRIENDLY_Brother's Half-Key (Gefell):|r
    >>From the Dining Hall, head up the stairs past Baron Silverlaine. Instead of turning left toward the normal dungeon path, turn |cRXP_WARN_right|r into the side room around the corner.
    >>Locate |cRXP_ENEMY_Gefell|r and Pick Pocket him for the |cRXP_LOOT_Brother's Half-Key|r.
    .mob Gefell
    +Pickpocket the Brother's Half-Key from Gefell in the upstairs right-hand room
step
    >>Find a safe corner away from patrols and right-click one of the half-keys in your bag to combine them into the |cRXP_LOOT_Twin Key|r.
    >>|cRXP_WARN_Warning: Combining the keys breaks Stealth — immediately re-enter Stealth afterward!|r
    +Combine the two half-keys into the Twin Key (re-stealth immediately)
step
    >>Sneak back down to the main |cRXP_FRIENDLY_Courtyard|r and enter the |cRXP_FRIENDLY_Stables|r on the side of the yard.
    >>Use your |cRXP_LOOT_Twin Key|r to open the |cRXP_PICK_Ornamented Chest|r and loot |cRXP_LOOT_The Horn of Xelthos|r.
    .collect 210183,1,78261 >>Loot the Horn of Xelthos from the Ornamented Chest in the SFK Stables
    .complete 78261,1 >>Obtain the Horn of Xelthos
step
    .goto 1421,47.1,71.1
    >>Exit Shadowfang Keep (or Hearthstone out) and return to the |cRXP_PICK_Dead Drop|r cabin beside Pyrewood Village in Silverpine Forest.
    .turnin 78261 >>Turn in The Horn of Xelthos
step
    >>Your ring does not drop immediately. Travel to any major city (Undercity, Orgrimmar, Stormwind, or Ironforge) to trigger "C"'s follow-up payment letter.
    >>|cRXP_FRIENDLY_Alliance Tip:|r Entering the outer Undercity / Lordaeron courtyard in Stealth triggers the mail right away without flying south. << Alliance
    +Trigger and check "C"'s follow-up payment mail in a major city
step
    .goto 1421,47.1,71.1
    >>Return to the Pyrewood Village |cRXP_PICK_Dead Drop|r one final time to claim 6,900 XP and the |cRXP_LOOT_Pyrewood Signet Ring|r!
    .accept 78307,4 >>(Optional) Accept The Horn of Xelthos payment prompt
    .turnin -78307 >>Claim the Pyrewood Signet Ring at the Dead Drop
]==])

RXPGuides.RegisterGuide([==[
#forever
#version 1
<< Rogue
#name 25-35 The Eye of Bhossca (Rogue)
#group JimJimLevelingBuddy Class Quests
#subgroup Rogue
#disabledungeons

step
    >>|cRXP_WARN_Part 2 of the Rogue Weapon Chain — Reward: Ruby-Adorned Blade|r
    >>Requires finishing |cRXP_FRIENDLY_The Horn of Xelthos|r, reaching level 25-30 (quest level 35), and having at least |cRXP_WARN_80-85 Lockpicking|r to open the disguise locker outside Scarlet Monastery.
    >>Check a mailbox in any major capital city (Stormwind, Ironforge, Undercity, or Orgrimmar) for the second letter from |cRXP_FRIENDLY_"C"|r.
    +Check a major city mailbox for the second letter from "C"
step
    .goto 1421,47.1,71.1
    >>Travel to the ruined cabin just south of Pyrewood Village in Silverpine Forest and interact with the |cRXP_PICK_Dead Drop|r chest.
    >>|cRXP_WARN_You must enter all Scarlet Monastery wings completely solo (no party).|r
    .accept 78676 >>Accept The Eye of Bhossca
step
    .goto 1420,81.1,32.1
    >>Head to Scarlet Monastery in northeastern Tirisfal Glades and go around the outer walls to the |cRXP_FRIENDLY_Stables|r behind the main entrance.
    >>Pick the lock (80-85 Lockpicking) on the |cRXP_PICK_Supply Locker|r inside the stables to loot the |cRXP_LOOT_Scarlet Initiate's Uniform|r.
    >>|cRXP_WARN_Disguise Rules:|r Using the uniform makes Scarlet Crusade humanoids friendly, but entering Stealth, attacking, or taking damage drops it, and |cRXP_ENEMY_Scarlet Tracking Hounds|r still see through it. Always give hounds a wide berth and reapply the uniform after dropping Stealth (if right-clicking fails to activate it, drop Stealth and re-equip or /reload).
    +Pick the Supply Locker (81.1, 32.1) and loot the Scarlet Initiate's Uniform
step
    .goto 1420,85.3,32.2
    >>Enter the |cRXP_WARN_Scarlet Monastery Graveyard|r wing (|cRXP_FRIENDLY_far-left portal|r) solo and put on your |cRXP_LOOT_Scarlet Initiate's Uniform|r.
    >>Walk into the first large hall (|cRXP_FRIENDLY_Chamber of Atonement|r) and locate a |cRXP_ENEMY_Scarlet Scryer|r.
    >>Get behind him, enter Stealth (use Sap if needed so he doesn't turn), and Pick Pocket him for the |cRXP_LOOT_Scryer's Key|r. Reapply your disguise and exit the Graveyard wing.
    .mob Scarlet Scryer
    +Pickpocket the Scryer's Key from a Scarlet Scryer in the Chamber of Atonement (SM Graveyard)
step
    .goto 1420,85.3,32.2
    >>Enter the |cRXP_WARN_Scarlet Monastery Library|r wing (|cRXP_FRIENDLY_far-right portal|r) and activate your disguise.
    >>Walk past |cRXP_ENEMY_Houndmaster Loksey|r (stay well clear of his patrolling hounds) and continue through the Gallery of Treasures into the |cRXP_FRIENDLY_Athenaeum|r hallway leading toward Arcanist Doan.
    >>Find the |cRXP_PICK_Personal Letterbox|r built into the |cRXP_WARN_left wall|r, unlock it with your |cRXP_LOOT_Scryer's Key|r, and read the |cRXP_LOOT_Confidential Message|r (clue to sit on the benches between the two statues). Exit the Library wing.
    +Unlock the Personal Letterbox on the left wall in SM Library and read the Confidential Message
step
    .goto 1420,85.3,32.2
    >>Re-enter the |cRXP_WARN_Scarlet Monastery Graveyard|r wing (far-left portal) with your disguise active and head out into the open cemetery (|cRXP_FRIENDLY_Forlorn Cloister|r).
    >>|cRXP_WARN_Undead and ghosts patrolling the graveyard ignore your Scarlet disguise — Stealth past them!|r
    >>Go to the gated alcoves on the |cRXP_WARN_left (west) and right (east)|r sides of the cemetery and type |cRXP_WARN_/sit|r on the benches positioned between the statues in BOTH alcoves until you hear the stone mechanism shift.
    +Sit (/sit) on the benches between the statues in both the west and east alcoves of Forlorn Cloister
step
    .goto 1420,85.3,32.2
    >>Head to the |cRXP_FRIENDLY_northern mausoleum|r at the back of the graveyard and loot the |cRXP_PICK_Stone Coffer|r inside to get the |cRXP_LOOT_Reliquary Key|r.
    >>|cRXP_FRIENDLY_Tip:|r If the tomb entrance is blocked or tricky to reach, walk around behind the mausoleum and interact with the coffer through the back wall using your "Interact with Mouseover" keybind.
    >>Zone out of the Graveyard wing when done.
    +Loot the Reliquary Key from the Stone Coffer in the northern mausoleum
step
    .goto 1420,85.3,32.2
    >>Enter the |cRXP_WARN_Scarlet Monastery Library|r wing (far-right portal) one final time with your disguise active.
    >>Sneak past Houndmaster Loksey and his dogs into the |cRXP_FRIENDLY_Gallery of Treasures|r, then enter the |cRXP_WARN_first small room on your left|r (guarded by three monks).
    >>Open the |cRXP_PICK_Padlocked Reliquary|r chest sitting between the podiums using your |cRXP_LOOT_Reliquary Key|r to loot |cRXP_LOOT_The Eye of Bhossca|r.
    >>|cRXP_WARN_Escape Warning: Looting the Eye immediately breaks your Scarlet Initiate's Uniform — Hearthstone out or Stealth/Sprint to the exit!|r
    .collect 210953,1,78676 >>Loot The Eye of Bhossca from the Padlocked Reliquary in the Gallery of Treasures
    .complete 78676,1 >>Obtain The Eye of Bhossca
step
    .goto 1421,47.1,71.1
    >>Travel back to Silverpine Forest and turn in at the Pyrewood Village |cRXP_PICK_Dead Drop|r.
    >>|cRXP_WARN_Turning in the Eye will not immediately hand over the blade — you must trigger "C"'s final mail in a major city next.|r
    .turnin 78676 >>Turn in The Eye of Bhossca
step
    >>Travel to any major city (Undercity, Orgrimmar, Stormwind, or Ironforge) and check your mailbox for the final letter from |cRXP_FRIENDLY_"C"|r.
    >>|cRXP_FRIENDLY_Alliance Tip:|r Entering the outer Undercity / Lordaeron courtyard in Stealth triggers the mail right away without flying south. << Alliance
    +Check a major city mailbox for "C"'s final letter
step
    .goto 1421,47.1,71.1
    >>Return to the Pyrewood Village |cRXP_PICK_Dead Drop|r chest one last time to claim your |cRXP_LOOT_Ruby-Adorned Blade|r!
    .accept 78699,4 >>(Optional) Accept The Eye of Bhossca reward prompt
    .turnin -78699 >>Open the Dead Drop chest and claim the Ruby-Adorned Blade
]==])
