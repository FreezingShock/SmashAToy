#!/usr/bin/env bash
# Runs every suite in tests/ at once and prints only what failed. Name suites to run just those:
#   bash tools/test.sh            bash tools/test.sh hud map
cd "$(dirname "$0")/.." || exit 1
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
if [ $# -eq 0 ]; then
	# helpers the suites share are not suites themselves
	set -- $(ls tests/*.luau | xargs -n1 basename | sed 's/\.luau$//' | grep -vxE 'mock|still|arcade|arsenal|saves|claw_player')
fi
export out
printf '%s\n' "$@" | xargs -P "$(getconf _NPROCESSORS_ONLN)" -I{} sh -c \
	'lune run tests/{} >"$out/{}" 2>&1 || { touch "$out/failed"; echo "FAILED {}"; tail -n 25 "$out/{}"; }'
[ -e "$out/failed" ] && exit 1
echo "OK: $# suites passed"
