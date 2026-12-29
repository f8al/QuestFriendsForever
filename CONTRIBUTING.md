# Contributing

Start at the [project repository](https://github.com/f8al/QuestFriendsForever). For bugs, include the QFF version, quest provider, party size and steps to reproduce. See [Security reporting](SECURITY.md) for sensitive reports.

For code changes, run `lua test.lua` with Lua 5.1 from the repository root. Describe which checks used simulated clients and which ran in WoW Forever. Preserve copyright notices and submit changes under GNU GPL version 3 only.

## Packaging and releases

Run **Package QFF** from the repository's [Actions tab](https://github.com/f8al/QuestFriendsForever/actions/workflows/package.yml) to test a build. The run uses Lua 5.1, builds and validates the Forever ZIP, and makes it available with a SHA256 checksum in the `QuestFriendsForever-package` artifact. Download and extract that artifact, then install the addon from the ZIP inside it.

Before releasing, put a `# Version <tag>` heading and release notes at the top of CHANGELOG.md. Commit and push the changes to main, run a manual build, and check that the version is unused on GitHub and CurseForge. Push one annotated tag when ready to publish. For example, for a future beta:

```sh
git tag -a 0.3.2-beta1 -m "Quest Friends Forever 0.3.2 beta 1"
git push origin refs/tags/0.3.2-beta1
```

Tags such as `0.3.2-alpha1`, `0.3.2-beta1` and `0.3.2` become CurseForge alpha, beta and release files, respectively. The unsuffixed 0.3.1 tag is a GitHub prerelease because [its CurseForge beta](https://www.curseforge.com/wow/addons/questfriendsforever/files/10710656) was already published. GitHub marks alpha and beta as prereleases. The tag supplies the packaged TOC version. For new releases, both sites receive the validated ZIP. The CurseForge filename is `QuestFriendsForever_<tag>.zip`. Use the packaged asset on the GitHub release page to install QFF.

### Publishing setup

Generate an upload token in [CurseForge API Tokens](https://www.curseforge.com/account/api-tokens). In GitHub, open [Settings → Environments](https://github.com/f8al/QuestFriendsForever/settings/environments), select `curseforge-release`, and add the environment secret `CF_API_TOKEN`. The GitHub CLI also supports secure interactive entry:

```sh
gh secret set CF_API_TOKEN --env curseforge-release --repo f8al/QuestFriendsForever
```

Keep the environment restricted to version tags and limit creation of those tags to trusted release maintainers in the repository's tag ruleset. Keep native CurseForge webhook packaging unconfigured for project 1912633.

### Recovering an interrupted release

The publish job creates a GitHub draft before uploading to CurseForge. If the job fails after that point, check the CurseForge project files for the version, including pending files, before retrying. If CurseForge has already accepted the ZIP, verify the draft assets against the workflow artifact and publish the draft on GitHub. If you confirm the upload never reached CurseForge, delete the draft without deleting the tag and rerun the failed job. Check both sites before announcing the release.
