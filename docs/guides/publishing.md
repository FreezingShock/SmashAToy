# Publishing

How a build reaches players without Alt+P: the `publish` workflow on GitHub builds one commit with Rojo and sends it to Roblox ([place publishing API](https://create.roblox.com/docs/cloud/guides/usage-place-publishing)).

It works: the first publish was version 23, on 2026-12-24. Its key is in the `publish` environment.

## The rule (Nate, 2026-12-24)

A build may go live without asking once GitHub's tests and its Studio check have both passed. Say what went live afterwards. A push or a merge never publishes. Still ask Nate first about anything on `main` and anything sold for Robux.

## Publish a build

`python3 tools/publish/status.py` says what is live, which commit is next, what is in it and what still stops it. When nothing does, it prints the command for step 2. It only reads.

1. The Studio runner passes a commit of `integration` in Studio, then records it:
   `gh api -X POST repos/FreezingShock/SmashAToy/actions/workflows/studio-check.yml/dispatches -f ref=integration -f "inputs[commit]=<full commit id>" -f "inputs[result]=success" -f "inputs[seen]=<what was checked>"`
   Record only the exact commit that was synced and played, and only what was seen. A fail is `failure`.
2. Start the run, on GitHub under Actions, publish, Run workflow (branch `integration`), or:
   `gh api -X POST repos/FreezingShock/SmashAToy/actions/workflows/publish.yml/dispatches -f ref=integration -f "inputs[commit]=<full commit id>"`
3. Read the run's summary: the new version, the one before, the commit. It also tags the commit `published/v<number>`.

Give `live_version` from Version History when you can; without it the summary shows the last version this workflow knows of. Version numbers skip: every save and autosave in Studio, and every restore, makes a version too, published or not. That is the likely reason 18 was followed by 23; the "published saves" filter in Version History would show it.

The run refuses a commit that is not on `integration`, lacks a passed `checks` run or `studio-check`, is older than the live one (tick `rollback`), has no place settings in `default.project.json` (anything from before 2026-12-24), has an older save format, or changes `src/shared/StoreIds.luau` (tick `robux_ok` only after Nate approves).

If it says the outcome is unknown, look at Version History before running it again.

## The changelog

The run rebuilds the in-game list from the commit's history, so publish a merge commit on `integration`. Each merged pull request that touched the game is one line, its title. Title one `Internal: ...` to keep it from players, or add it to `hide` in `tools/changelog/releases.json`.

## What it changes, and what it doesn't

- The whole place file is replaced by what `rojo build` makes from the commit. Anything that lives only in Studio is lost.
- Game settings on the Creator Hub (name, icon, passes, max players, security, questionnaire) are not in the file and stay.
- Running servers keep the old build until they empty. New servers get the new one. The workflow does not restart them.
- To move players off old servers now: the Creator Hub, the game, Configure, Server Management, restart outdated servers ([Roblox docs](https://create.roblox.com/docs/projects/update-experiences)). Do this after a change of `Rules.VERSION`: an old server cannot open a newer save, so it turns that player away with "please join again" and leaves the save untouched.
- Open Cloud can do the same (`restartServers`), but needs `universe:write` on the key, which it does not have.
- The API does not update places holding unions, `SurfaceAppearance`, `EditableMesh`, `EditableImage` or `BaseWrap`. Publish those from Studio.
- A Studio window left open on the place still holds its old copy. Alt+P there would put it back over the new version, so sync or reopen Studio first.
- After publishing by hand, tag the commit so the run knows what is live:
  `gh api repos/FreezingShock/SmashAToy/git/refs -f ref=refs/tags/published/v<number> -f sha=<full commit id>`

## Place settings

A build from GitHub has only what the repo says, so lighting, sky, streaming, respawn time, camera zoom and chat version are set in `default.project.json`. Change them there, not in Studio. `src/server/Lights.luau` still owns the lighting numbers it sets. Max players stays on the Creator Hub.

## Roll back

Note the earlier version number first: the run summary has it, and Version History shows which versions were published.

**Never go back past a change of `Rules.VERSION`** (`src/shared/Rules.luau`). Players who saved on the newer build could not join. Fix forward instead.

- **From GitHub:** run the workflow with the earlier commit (its `published/v<number>` tag) and tick `rollback`. It needs a `studio-check` on that commit. Version 18 and earlier were published by hand and can only be restored from Roblox.
- **From Roblox** ([docs](https://create.roblox.com/docs/projects/version-history)): Studio, Window, Version History, the three dots on the earlier version, Open Local Copy, then File, Save to Roblox As over the game's place, then File, Publish. Restoring alone does not publish.

Then restart servers from the game's page on the Creator Hub if the bad build must go at once.

## Setting up the key (Nate, once)

Never paste the key into chat, a file or code.

**Roblox**

1. Open [API keys](https://create.roblox.com/dashboard/credentials?activeTab=ApiKeysTab), signed in as your own account, with your own account selected rather than the group.
2. Create API Key. Name: `smash-a-toy-publish`.
3. Access Permissions, Select API System: `universe`. Turn **Restrict by Experience off**: the game is group-owned, and a personal key's experience search cannot pick it. Operation: `publish`. Add nothing else. The key then reaches every game your account can publish, your own and any group's, including ones made later ([Roblox docs](https://create.roblox.com/docs/cloud/auth/api-keys)). Your account needs permission to publish this game in the group, and the key must be yours, not the group's: group keys cannot be given the publish permission.
4. Security: leave IP restriction off, since GitHub's addresses change. If an address is required, enter `0.0.0.0/0`. No expiry date.
5. Save & Generate key, then copy it. Keep the tab open until step 10.

**GitHub**

6. Open [the repo's environments](https://github.com/FreezingShock/SmashAToy/settings/environments), New environment, name it `publish`, Configure environment.
7. Deployment branches and tags: choose Selected branches and tags, Add deployment branch or tag rule, type `integration`, Add rule.
8. Leave Required reviewers off, or every publish waits for your click.
9. Environment secrets, Add environment secret. Name: `ROBLOX_PUBLISH_KEY`.
10. Paste the key as the value, Add secret.

Roblox switches off a key unused for 60 days; turn Enable Key off and on again. To cut off publishing at once, delete the key on Roblox.

## Who can reach the key

Only the `publish` job reads it, only from the `publish` environment on `integration`, and that job runs no code from the commit being published. The workflow runs only for FreezingShock, and pull requests and forks cannot start it. Anyone who can merge into `integration` can change the workflow, so keep write access to yourself.

The key is not limited to this game (step 3): if it leaked, every game your account can publish is exposed. Delete it on Roblox at once. Roblox's docs suggest a separate account with access to only this group if you want it narrower.

## The live place was compared

On 2026-12-24 a saved copy of version 17 was compared with the `rojo build` output, instance by instance and property by property. What differed and matters is now in `default.project.json`. Left out on purpose: the template's spawn pad (`World.luau` removes it), the Bloom, color correction, sun rays and haze that `Lights.luau` switches off, empty Terrain, and Studio's own bookkeeping.

A sync into Studio cannot set some of these settings, so a normal Studio check does not test them. To check what a publish ships, `rojo build -o SmashAToy.rbxlx`, open that file and press Play.

Repeat the comparison after changing place settings in Studio.
