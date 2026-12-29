# Contributing

Start at the [project repository](https://github.com/f8al/QuestFriendsForever). For bugs, include the QFF version, quest provider, party size and steps to reproduce. See [Security reporting](SECURITY.md) for sensitive reports.

For code changes, run `lua test.lua` with Lua 5.1 from the repository root. Describe which checks used simulated clients and which ran in WoW Forever. Preserve copyright notices and submit changes under GNU GPL version 3 only.

## Publishing through CurseForge

Set the Source for CurseForge project 1912633 to the public Git repository at https://github.com/f8al/QuestFriendsForever.git and choose packaging for tagged commits only. Confirm that ordinary commits will not publish alpha files before running setup.

Run `./tools/SetupPackaging.ps1` once from the repository root in PowerShell with GitHub CLI signed in as a repository administrator. It checks for an existing hook, pushes main without tags and prompts for a dedicated CurseForge API token. The token is stored in the GitHub webhook URL. Treat hook configuration and delivery logs as sensitive. Revoke the token if exposed.

Before releasing, update CHANGELOG.md for the intended version, run `lua test.lua`, commit and push main. Verify the tag is unused and the version is not already listed on CurseForge. Push one annotated tag for the intended release. For example, for a future beta:

```powershell
git tag -a 0.3.2-beta1 -m "QFF 0.3.2 beta 1"
git push origin refs/tags/0.3.2-beta1
```

Use a tag such as `0.3.2-alpha1` for alpha or `0.3.2` for a stable release. The tag supplies the TOC version. Check GitHub webhook deliveries and the CurseForge build log. Verify the Forever flavor, changelog, license and matching QuestFriendsForever folder and TOC before announcing the build. Do not also upload a manual ZIP for the same version.
