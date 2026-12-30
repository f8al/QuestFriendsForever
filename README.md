# Quest Friends Forever

QFF is a party planner for WoW Forever, interface 16001.

## Install and play

1. Download the packaged ZIP from [CurseForge](https://www.curseforge.com/wow/addons/questfriendsforever) or [GitHub Releases](https://github.com/f8al/QuestFriendsForever/releases). On GitHub, choose the `QuestFriendsForever-…-forever.zip` release asset.
2. Extract the `QuestFriendsForever` folder into `_forever_/Interface/AddOns`. The TOC and bundled MP3 should sit directly inside the addon folder. Restart WoW after installing.
3. Each player needs QFF and either Polestar with QuestDB enabled or Questie with its matching QuestieDB package. Players can use different providers. Enable Polestar Codex for detailed dungeon and gear data.
4. Form a party and type `/qff`. If someone is missing from the planner, try `/qff sync`.

Questie uses its own eligibility rules and may group dungeon quests by their pickup area. The two providers can produce different recommendations. [Questie setup](https://github.com/Questie/Questie)

## Commands

| Command | Action |
| --- | --- |
| `/qff` | Open or close the planner |
| `/qff help` | Show commands in local chat |
| `/qff sync` | Request fresh party snapshots |
| `/qff auto` | Select Polestar when available, then Questie (default) |
| `/qff polestar` or `/qff questie` | Select a provider for this character |
| `/qff alerts on` or `/qff alerts off` | Toggle local shared objective alerts (on by default) |
| `/qff ring` | Play the bundled ring locally through the sound effects channel |
| `/qff want <itemID>` | Toggle an item on your character’s wishlist |

## Plan with your party

- **Dashboard** prioritizes shared quests and gives more weight to quests already in party members’ logs.
- **Zones** groups shared quests by their recorded zone and suggests routes when location data is available.
- **Chains** shows possible catch-up steps by player, including alternative paths and known branch conflicts.
- **Dungeons** shows pickups, objective progress, turn-ins and prerequisites by player. Polestar Codex can also show quest givers, entrance zones and known access requirements.
- **Party** shows objective counts in quest log order. When you and another player are on the same quest, an alert appears after everyone on that quest completes an objective. QFF needs matching counts and a previously observed incomplete state.
- **Solo** shows quests your companions already finished. Check the names and timestamps when using saved results.
- **Gear** compares wishlist and upgrade targets across the party.

QFF uses your chosen provider’s quest data and reads progress from your quest log. It shares quest IDs, states and objective counts over the PARTY addon channel, including while the planner is closed. Other compatible listeners in your party can read that data. Disable QFF to stop sharing. The last synced companions are saved per character for the Solo tab.

Polestar pickup estimates omit grey quests, quests more than three levels above you, skill and holiday quests. Item drops, reputation, branches and other conditions can affect actual access. Missing data is unknown. Raids are unsupported.

Zones and the Dashboard can suggest a route for up to 12 shared quests with known pickups and turn-ins on your current continent. Travel uses straight-line distance from your position at planning time and an assumed ground speed of 7 yards per second. The estimated saving compares the suggested order with the usual recommendation order for the same quests. Terrain, objective locations, mounts and flight paths are outside this estimate.

Estimated quest XP per hour is per viewer. It divides known quest rewards by the route’s walking time plus four minutes per routed quest. The panel shows how many rewards were available. Active quest rewards come from the client, and Questie can supply additional rewards when its XP data is available. The estimate omits combat XP, party members’ individual rewards and any unreported quest rewards.

## Verification

Run `lua5.1 test.lua` for the simulated regression suite. The ring command was also tested in WoW Forever with Polestar and Questie. In Forever, compare two characters with one shared active quest and one different prerequisite. Check Party after a kill, turn in a quest and check Zones after the next scan. Leave the group and verify Solo. Use Sync after a lost message or reload.

## Gear

Click Gear to share upgrade and wishlist item IDs with the current party. Each participant must open Gear. Sharing resets when the roster changes. Closing the window keeps the last results available to that party. Reopen Gear after changing equipment. No equipped item list is sent.

Rankings require Polestar Codex on the viewing client. Automatic upgrade detection requires Polestar gear scoring with Forever Leveling BiS. It considers bosses in dungeons with a minimum level up to three above your level and items usable at your level. Use /qff want 12345 to toggle an item ID on your saved wishlist and share it, including from Questie only clients.

Partial results count only responding players. Dungeons with more interested players rank first, then more unique drops, then fewer contested items. This does not estimate drop rates, check access, or combine quest and loot scores.

## License

Copyright (C) 2026 Skip Cruse (f8al)

Quest Friends Forever is free software. You may redistribute and modify it under version 3 only of the [GNU General Public License](LICENSE), as published by the Free Software Foundation.

This software is distributed without any warranty, including the implied warranties of merchantability or fitness for a particular purpose. See the license for details.

Separately installed addons retain their own licenses.
