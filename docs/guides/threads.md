# Parallel threads

How several Claude threads work on this repo without overwriting each other.

## Roles

| Role | How many | Job |
|---|---|---|
| Integrator | One | Owns the base branch, merges other branches, runs every check |
| Studio runner | One | The only thread on Nate's computer. Syncs, playtests, reports |
| Builder | Many | One area card each |

## Before starting

1. One thread, one area, one branch. Two tasks in the same area run one after the other.
2. Branch from `integration`, the shared build that everything merges into and that is playtested. `main` only takes `integration` when Nate asks.
3. Say which files you will touch outside your area. The area card's **Owns** line settles who owns what.

## While working

- Prefer a new module plus a few lines in a shared file over a long edit to it. The busiest files are `src/server/init.server.luau`, `src/shared/Economy.luau` and `tests/run.luau`.
- Need a number or choice that another area owns? Ask that thread for the value and apply it yourself. Do not push to another thread's branch.
- Lessons and gaps go in your own area card, so two retros rarely touch one file. `decisions.md`, `lessons.md` and `roadmap.md` merge by keeping both sides (`.gitattributes`); the integrator removes duplicates.
- New retro file per task, never edit another's.

## Handoff to the integrator

Run `/handoff`. The message holds:

- Branch and head commit
- What changed, in two or three lines
- Checks run and their results
- What is untested, especially in Studio
- Anything that needs Nate

Before handing off, merge the latest `integration` into your branch, fix your own conflicts and get the checks green. Point the pull request at `integration`.

`integration` only takes pull requests, and the `checks` run must pass (ruleset on GitHub). The integrator turns on auto-merge for green pull requests, checks the combined build after each group, and tells the Studio runner what to pull. Use merge commits for branches that contain each other's commits; squash is fine for work branched fresh from `integration`.

## The Studio runner

Other threads may not be able to message it directly; send it through the coordinator. It reports errors to the integrator with the exact Output text and the file it points at.
