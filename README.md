# Quest Friends Forever

QFF 0.1.0 is a party planner for WoW Forever, interface 16001.

## Installation

Each player needs Polestar with QuestDB enabled. Enable Polestar Codex for dungeon classification and Polestar party sharing for live objective counts. Developed against the installed Polestar 0.5.1 data pack. Its internal Lua interfaces may change.

Place the QuestFriendsForever folder directly under _forever_/Interface/AddOns. The toc and three runtime Lua files must be directly inside that folder. Restart WoW, form a normal party and type /qff. Use /qff sync to retry. Scroll inside the window for more results.

## How it works

Polestar supplies player context, availability, completion checks, quest titles, map names, prerequisites, dungeon membership and live party counts. QFF does not ship a quest database. It exchanges delta encoded IDs for active, completed and estimated pickup states over the ordinary PARTY addon channel automatically, even with the panel closed. Anyone in that party with a compatible listener can read these states. Disable QFF to stop sharing. The last synced companions are retained per character in QFFSaved for Solo.

Dashboard ranks by shared quest count with a bonus for active quests. Zones use Polestar's quest zone, which can differ from the objective location. Dungeons contain shared quests in the catalog. Chains surfaces possible direct prerequisites, including alternatives. Solo lists quests others have already finished. Check the names and timestamps before relying on saved results. Party shows counts in objective order.

Pickup estimates omit grey quests, quests more than three levels above you, skill and holiday quests. Item drops, reputation, branches and other conditions can affect actual access. Missing data is unknown. This build does not calculate travel times, full chain paths or XP per hour. Raids are unsupported.

## Verification

Run lua test.lua with Lua 5.1. The test uses simulated APIs. In Forever, compare two characters with one shared active quest and one different prerequisite. Check Party after a kill, turn in a quest and check Zones after the next scan. Leave the group and verify Solo. Use Sync after a lost message or reload.
