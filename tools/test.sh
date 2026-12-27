#!/usr/bin/env bash
# Runs the suites in tests/ side by side; prints what failed and the slowest five.
#   bash tools/test.sh              every suite: about 25 minutes on 4 cores, so leave that to GitHub
#   bash tools/test.sh hud map      only these: what your area card names
#   SHARD=2/10 bash tools/test.sh   the second of ten even shares, as GitHub runs them
# A slow suite is cut into parts that run side by side (the split list, tests/part.luau). Shares are
# evened out by tests/times.txt; tools/test_times.py rewrites that from a GitHub run.
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
# suites cut into parts, name:parts. tests/part.luau puts every piece in exactly one of them
split="breaking:4 claw:3 combat_cam:2"
if [ $# -eq 0 ]; then
	# helpers the suites share are not suites themselves
	set -- $(ls tests/*.luau | xargs -n1 basename | sed 's/\.luau$//' | grep -vxE "mock|part|still|arcade|arsenal|saves|claw_player|trip")
fi
names=""
for name in "$@"; do
	parts=1
	for one in $split; do
		[ "${one%:*}" = "$name" ] && parts=${one#*:}
	done
	if [ "$parts" = 1 ]; then
		names="$names $name"
	else
		for i in $(seq "$parts"); do
			names="$names $name#$i/$parts"
		done
	fi
done
# longest first, each into the share with the least so far; a suite with no time yet counts as 60s
set -- $(printf '%s\n' $names | awk -v share="${SHARD%/*}" -v shares="${SHARD#*/}" '
	BEGIN { while ((getline line < "tests/times.txt") > 0) { split(line, f, " "); seconds[f[2]] = f[1] } }
	{ print (($0 in seconds) ? seconds[$0] : 60), $0 }' | sort -k1,1nr -k2 | awk -v share="${SHARD%/*}" -v shares="${SHARD#*/}" '
	shares == "" { print $2; next }
	{ least = 1; for (i = 2; i <= shares; i++) if (load[i] < load[least]) least = i
	  load[least] += $1; if (least == share) print $2 }')
[ $# -gt 0 ] || { echo "No suites to run"; exit 1; }
# a new cloud session has no Lune: without this every suite reports FAILED
if ! command -v lune >/dev/null && [ "$(uname -sm)" = "Linux x86_64" ]; then
	tools="${XDG_CACHE_HOME:-$HOME/.cache}/smash-tools"
	if [ ! -x "$tools/lune" ]; then
		mkdir -p "$tools"
		curl -sSfL --retry 3 -o "$tools/lune.zip" https://github.com/lune-org/lune/releases/download/v0.11.2/lune-0.11.2-linux-x86_64.zip &&
			python3 -m zipfile -e "$tools/lune.zip" "$tools" && chmod +x "$tools/lune"
	fi
	export PATH="$tools:$PATH"
fi
command -v lune >/dev/null || { echo "Lune is missing: docs/guides/setup.md"; exit 1; }
export out
printf '%s\n' "$@" | xargs -P "$(getconf _NPROCESSORS_ONLN)" -I{} bash -c \
	'name="{}"; suite="${name%%#*}"; part=""; [ "$suite" = "$name" ] || part="${name#*#}"; log="$out/${name//\//_}"
	SECONDS=0; PART="$part" lune run "tests/$suite" >"$log" 2>&1 || { touch "$out/failed"; echo "FAILED $name"; tail -n 25 "$log"; }; echo "$SECONDS $name" >>"$out/times"'
# tools/test_times.py reads these from GitHub's logs
[ -z "$GITHUB_ACTIONS" ] || sed 's/^/time: /' "$out/times"
echo "slowest: $(sort -rn "$out/times" | head -5 | awk '{printf "%s %ss  ", $2, $1}')"
[ -e "$out/failed" ] && exit 1
echo "OK: $# suites passed"
