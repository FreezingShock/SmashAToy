# Integration

Merging thread branches, the docs, the checks and repo tooling.

**Read:** [threads](../guides/threads.md), [improvement](../improvement.md); [engine tests](../guides/engine-tests.md) when the `engine` run fails

**Check:** `python3 tools/check_docs.py`, `rojo build -o /tmp/SmashAToy.rbxlx`, and the suites of whatever you merged. GitHub runs all of them on every pull request and after every merge.

## Rules

- The ruleset on GitHub needs a run named exactly `checks`, and `tools/publish/publish.py` looks for the same name. In `.github/workflows/checks.yml` it is the last job, which passes only when all others did. Keep the name.
- Any thread may edit its own area card, add its own `tests/<feature>.luau`, and add a stand-in to `tests/mock.luau`.
- `.gitattributes` keeps both sides when branches add lines to a card, the decisions or the Studio status. That works in a local merge, not on GitHub's page, so merge `integration` locally.

## Lessons

- GitHub runs the suites in ten shares (`SHARD=2/10 bash tools/test.sh`), evened out by `tests/times.txt`. Shares far apart? `python3 tools/test_times.py <run id>`.
- A push whose files a pull request's run already passed skips the suites (the `tested-<tree>` note); `checks` still passes on that commit, so publishing works. Any difference runs everything.
- The longest suite sets the floor for every run. Cut one that passes 3 minutes: the `split` list in `tools/test.sh` and `tests/part.luau`. A part must set up what it needs, not inherit it (`claw` part 3 did: the machine's tier).
- A suite that stops half way, waiting, exits clean and looked passed: PR 480 was green on GitHub that way. The mock now fails when the suite itself waits. A suite that is suddenly fast is a warning sign.
- In tests, change a shared module through `Mock.require`; `Mock.run` returns a separate copy.
- The mock calls its own instance methods before a service stand-in, so `CollectionService:AddTag` and `instance:AddTag` share one function there.
- Before the cards were split, one UI card owned over 40 files and was edited in 38 commits, and its conflicts held up at least three pull requests in one night.
- A script that can start a publish or an upload must not be tried "to see it refuse". Test the refusal in `test_publish.py`; `status.py` only reads for this reason.
- Cloud sessions can't write commit statuses or read a repo's environments and secrets (the proxy refuses), but can start a `workflow_dispatch` workflow.

## Gaps

- `src/shared/Economy.luau` and `src/server/World.luau` are still edited by nearly every feature: [hub-files](../guides/hub-files.md).
- The "Smash a Toy" name search on Roblox and in the USPTO database is not confirmed as done.

## Files

| File | Job |
|---|---|
| `default.project.json` | What Rojo syncs where |
| `rokit.toml` | Pinned tool versions |
| `tests/` | One suite per file; `mock.luau` is the stand-in engine |
| `tools/test.sh` | Runs the suites at once and prints only failures |
| `tools/test_times.py` | Rewrites `tests/times.txt` from a GitHub run |
| `tools/publish/` | Publishes a tested commit to Roblox; `status.py` says what is next ([guide](../guides/publishing.md)) |
| `tools/engine/`, `tests/engine.luau` | The tests GitHub runs in Roblox's own engine; the suite runs them on the stand-in ([guide](../guides/engine-tests.md)) |
| `tools/upload/` | Uploads models, pictures and sounds from `art/` ([guide](../guides/uploading.md)) |
| `tools/check_docs.py` | Fails when the docs drift from the code |
| `tools/dump_models.luau`, `tools/dump_props.luau` | Model, weapon and trait-painted toy specs as JSON, for the renderers |
| `.github/` | CI and the pull request template |
| `.claude/` | Skills, path rules, Studio permissions |
| `docs/` | These files |
| `CLAUDE.md` | Where every session starts |
