# Parallel threads

How several Claude threads work on this repo without waiting for or overwriting each other.

## Roles

| Role | How many | Job |
|---|---|---|
| Builder | Many | One area card each. Builds, tests, merges its own finished pull request |
| Integrator | One | Keeps `integration` healthy: watches the checks after each merge, fixes what broke, merges stacked or contested branches, picks the commit to publish |
| Studio runner | One | The only thread on Nate's computer. Looks at what waits in `docs/studio/` and reports |

## Before starting

1. One thread, one area, one branch. Two tasks in the same area run one after the other.
2. Branch from `integration`. `main` only takes `integration` when Nate asks.
3. Files outside your area: the **Files** table in the cards says who owns them (`grep -l "<file>" docs/areas/*.md`). Ask the owner before a large edit, and before making something others may need too (an icon, a rig, a folder).

## While working

- Put new things in new files: a module, `tests/<feature>.luau`, `src/shared/StudioChecks/<feature>.luau`, `docs/studio/<feature>.md`. New files never conflict. The plan for the files everyone still edits: [hub-files](hub-files.md).
- In a shared file, add a line. Don't reword, re-wrap or re-order what is there.
- Small pull requests merge the same hour. Split a big job into parts that each leave the game working.
- Need a number or choice another area owns? Ask that thread and apply it yourself. Never push to another thread's branch.
- Merge `integration` locally, early and often. Cards, `studio-status.md` and `docs/memory/` merge by keeping both sides (`.gitattributes`), which GitHub's page does not do. Read the result and delete doubled lines.

## Merging

`integration` only takes pull requests, and the `checks` run must be green. A run that a newer push replaced shows as cancelled: it is not a failure, and nothing needs doing. Builders merge their own, so no one waits in a queue (skill `handoff`).

Leave it to the integrator, with a message, when:

- the branch contains another unmerged branch, or another must land first;
- a conflict is in code you do not own and the owner has not answered;
- it changes the save format, the workflow in `.github/`, or how a build is published;
- Nate has yet to say yes to something in it. Keep that one a draft.

Use a merge commit when branches contain each other's commits; squash otherwise.

### The freeze before a publish

While a build waits to be published, nobody else merges into `integration`, or untested work slips into it. The sign is an open pull request with the label `publish-freeze`. Look right before you merge or turn on auto-merge:

```
gh api "repos/FreezingShock/SmashAToy/issues?state=open&labels=publish-freeze" --jq '.[].html_url'
```

- Prints a link: frozen. Leave your pull request ready, auto-merge off, and carry on with other work.
- Prints nothing: merge.

The integrator sets the label on the build's own pull request, and turns off auto-merge on the others in the same step. Merging that pull request lifts the freeze by itself, because it is no longer open: the publish uses that one commit, and what lands later waits for the next build. If the build needs a fix after that, its fix gets the label. Only the integrator removes it early.

## Studio

Reach the Studio runner through the coordinator, one message per build, not per feature: your `docs/studio/` file is already its list. Only its pictures of real Studio count as seen; call every other picture a "preview". Whether two threads can share Studio: [studio guide](studio.md#more-than-one-studio).
