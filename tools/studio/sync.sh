#!/usr/bin/env bash
# One command before a Studio test: pull, build to catch project errors, and make sure Rojo is serving.
#   bash tools/studio/sync.sh            pull the current branch
#   bash tools/studio/sync.sh <branch>   switch to that branch and pull it
set -euo pipefail
cd "$(dirname "$0")/../.."

# the changelog is rebuilt below, so yesterday's build of it is not a change to keep
changelog=src/shared/ChangelogData.luau
git ls-files --error-unmatch "$changelog" >/dev/null 2>&1 && git checkout -q -- "$changelog"

if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
	echo "Uncommitted changes. Commit or stash them first:" >&2
	git status --short --untracked-files=no >&2
	exit 1
fi
branch="${1:-$(git rev-parse --abbrev-ref HEAD)}"
git fetch -q origin "$branch"
git checkout -q "$branch"
git pull -q --ff-only origin "$branch"

# the in-game changelog, from the history just pulled
versions="Changelog not rebuilt: no Python on this computer"
for python in python3 python py; do
	if "$python" -c "" >/dev/null 2>&1; then
		versions="$("$python" tools/changelog/build.py)" || versions="Rebuilding the changelog failed; run tools/changelog/build.py to see why"
		break
	fi
done

# Rokit's Rojo first: an older npm rojo can sit earlier on PATH.
rojo="rojo"
for candidate in "$HOME/.rokit/bin/rojo.exe" "$HOME/.rokit/bin/rojo"; do
	if [ -x "$candidate" ]; then rojo="$candidate"; break; fi
done
mkdir -p build
"$rojo" build -o build/check.rbxlx >/dev/null

# our own port, from the project file: Rojo's default 34872 belongs to whatever else is open on this computer
port="$(sed -n 's/.*"servePort": *\([0-9]*\).*/\1/p' default.project.json)"
port="${port:-34872}"
if (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; then
	serving="rojo serve was already running (restart it if it serves another folder)"
else
	nohup "$rojo" serve >build/rojo-serve.log 2>&1 &
	serving="started rojo serve, log in build/rojo-serve.log"
fi
sounds="$(bash tools/studio/sounds.sh)" || sounds="Copying the sounds failed; run tools/studio/sounds.sh to see why"

echo "OK: $branch at $(git log -1 --format='%h %s')"
echo "$serving"
echo "$sounds"
echo "$versions"
echo "Next: connect the Rojo plugin to port $port, then follow .claude/skills/studio-check/SKILL.md"
echo "Stop rojo serve when the test is over."
