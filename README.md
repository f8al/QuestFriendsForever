# Quest Friends Forever

QFF is a party planner for WoW Forever, interface 16001.

## Installation

Each player needs QFF and either Polestar with QuestDB enabled or Questie with its matching QuestieDB package. Party members can choose different providers. Enable Polestar Codex for the Polestar dungeon catalog. Questie support is experimental and uses internal QuestieDB interfaces after Questie.API.isReady.

* /qff auto selects Polestar when available, then Questie. This is the default.
* /qff questie or /qff polestar selects a provider for this character.
* /qff sync requests new party snapshots.
* /qff ring plays the bundled ring locally through the sound effects channel.
* /qff alerts off or /qff alerts on controls shared objective messages in your local chat.

Questie uses its own eligibility rules and quest area IDs. Dungeon tags are grouped by the recorded area, which may be the pickup zone. Different databases may rank the same party differently. Questie setup reference: https://github.com/Questie/Questie

Place the QuestFriendsForever folder directly under _forever_/Interface/AddOns. The toc and five runtime Lua files must be directly inside that folder. Restart WoW, form a normal party and type /qff. Use /qff sync to retry. Scroll inside the window for more results.

## How it works

The selected provider supplies quest metadata and eligibility. QFF uses the character quest log for progress. QFF does not ship a quest database. It exchanges delta encoded IDs for active, completed and estimated pickup states, plus objective counts over the ordinary PARTY addon channel automatically, even with the panel closed. Anyone in that party with a compatible listener can read these states. Disable QFF to stop sharing. The last synced companions are retained per character in QFFSaved for Solo.

Dashboard ranks by shared quest count with a bonus for active quests. Zones use the provider's quest zone, which can differ from the objective location. Dungeons lists preparation checklists for runs with active quests or estimated pickups, including quests available to only part of the group. Check each player's pickups, objective progress, turn-ins and catch-up steps. With Polestar Codex data, entries can name quest givers, turn-in NPCs, entrance zones and access requirements. Confirm actual access with the party before entering. Chains shows ordered catch-up steps per player for quests someone in the party can already do. It follows multi-step prerequisites, accounts for completed steps, compares alternative paths and skips known branch conflicts. Eligibility and other gates still need to be checked in game. Solo lists quests others have already finished. Check the names and timestamps before relying on saved results. Party shows counts in objective order. Shared objective alerts are enabled by default. When you and at least one party member are on a quest, QFF posts an alert in your local chat after everyone on the quest finishes an objective. Alerts require matching objective counts and a previously observed incomplete state.

Polestar pickup estimates omit grey quests, quests more than three levels above you, skill and holiday quests. Item drops, reputation, branches and other conditions can affect actual access. Missing data is unknown. Raids are unsupported.

Zones and the Dashboard can suggest a route for up to 12 shared quests with known pickups and turn-ins on your current continent. Travel uses straight-line distance from your position at planning time and an assumed ground speed of 7 yards per second. The estimated saving compares the suggested order with the usual recommendation order for the same quests. Terrain, objective locations, mounts and flight paths are outside this estimate.

Estimated quest XP per hour is per viewer. It divides known quest rewards by the route’s walking time plus four minutes per routed quest. The panel shows how many rewards were available. Active quest rewards come from the client, and Questie can supply additional rewards when its XP data is available. The estimate omits combat XP, party members’ individual rewards and any unreported quest rewards.

## Verification

Run lua test.lua with Lua 5.1. The test uses simulated APIs. In Forever, compare two characters with one shared active quest and one different prerequisite. Check Party after a kill, turn in a quest and check Zones after the next scan. Leave the group and verify Solo. Use Sync after a lost message or reload.

## Gear

Click Gear to share upgrade and wishlist item IDs with the current party. Each participant must open Gear. Sharing resets when the roster changes. Closing the window keeps the last results available to that party. Reopen Gear after changing equipment. No equipped item list is sent.

Rankings require Polestar Codex on the viewing client. Automatic upgrade detection requires Polestar gear scoring with Forever Leveling BiS. It considers bosses in dungeons with a minimum level up to three above your level and items usable at your level. Use /qff want 12345 to toggle an item ID on your saved wishlist and share it, including from Questie only clients.

Partial results count only responding players. Dungeons with more interested players rank first, then more unique drops, then fewer contested items. This does not estimate drop rates, check access, or combine quest and loot scores.

## License

Copyright (C) 2026 Skip Cruse (f8al)

Quest Friends Forever is free software. You may redistribute and modify it under version 3 only of the [GNU General Public License](LICENSE), as published by the Free Software Foundation.

This software is distributed without any warranty, including the implied warranties of merchantability or fitness for a particular purpose. See the license for details.

Separately installed addons retain their own licenses.
