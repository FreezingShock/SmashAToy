#!/usr/bin/env bash
# Runs the suites in tests/ side by side; prints what failed and the slowest five.
#   bash tools/test.sh              every suite: about 25 minutes on 4 cores, so leave that to GitHub
#   bash tools/test.sh hud map      only these: what your area card names
#   SHARD=2/6 bash tools/test.sh    the second of six equal shares, as GitHub runs them
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
if [ $# -eq 0 ]; then
	# slowest first: each share gets its part of them, and none runs on alone at the end.
	# Add a suite here when "slowest" keeps naming it.
	slow="claw combat_cam arsenal_1 arsenal_2 crew_yield dice bags delivery claw_machines away crew devkit run gear_stands free_shots guide_trail shop admin combos builds"
	# helpers the suites share are not suites themselves
	set -- $slow $(ls tests/*.luau | xargs -n1 basename | sed 's/\.luau$//' | grep -vxE "mock|still|arcade|arsenal|saves|claw_player|trip|${slow// /|}")
	if [ -n "$SHARD" ]; then
		set -- $(printf '%s\n' "$@" | awk -v i="${SHARD%/*}" -v n="${SHARD#*/}" 'NR % n == i % n')
	fi
fi
[ $# -gt 0 ] || { echo "No suites to run"; exit 1; }
export out
printf '%s\n' "$@" | xargs -P "$(getconf _NPROCESSORS_ONLN)" -I{} bash -c \
	'SECONDS=0; lune run tests/{} >"$out/{}" 2>&1 || { touch "$out/failed"; echo "FAILED {}"; tail -n 25 "$out/{}"; }; echo "$SECONDS {}" >>"$out/times"'
echo "slowest: $(sort -rn "$out/times" | head -5 | awk '{printf "%s %ss  ", $2, $1}')"
[ -e "$out/failed" ] && exit 1
echo "OK: $# suites passed"
