#!/usr/bin/env bash
# engine-container-guard-test.sh — the host guard also enforces the org guard's
# gold-engine rules outside ~/vista-forge, even for a command carrying a
# `stack-exempt:` marker. The commands below are only TEXT fed to the hook on
# stdin; none is ever executed.
# Usage: bash ~/scripts/tests/engine-container-guard-test.sh
set -euo pipefail

guard=$HOME/scripts/lib/engine-container-guard.sh
org=$HOME/vista-forge
empty=$(mktemp -d)
errfile=$(mktemp)
trap 'rm -rf "$empty" "$errfile"' EXIT
fails=0
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }

# run_guard CWD COMMAND [FORGE_ROOT] -> sets rc, stderr in $errfile
run_guard() {
	local payload
	payload=$(python3 -c 'import json,sys; print(json.dumps({"cwd": sys.argv[1], "tool_input": {"command": sys.argv[2]}}))' "$1" "$2")
	rc=0
	if [ -n "${3:-}" ]; then
		printf '%s' "$payload" | FORGE_ROOT=$3 bash "$guard" 2>"$errfile" || rc=$?
	else
		printf '%s' "$payload" | bash "$guard" 2>"$errfile" || rc=$?
	fi
}

# check WANT CWD COMMAND
check() {
	run_guard "$2" "$3"
	[ "$rc" -eq "$1" ] || fail "cwd=$2 cmd=[$3]: want rc $1, got $rc"
}

check 2 /tmp 'docker rm -f vehu'
check 2 /tmp 'docker exec vehu ls /tmp # stack-exempt: a look'
check 2 /tmp "m-ydb exec --container vehu 'w 1'"
check 2 /tmp 'sed -i s/true/false/ ~/.config/m/instances.toml'
check 2 /tmp 'docker compose -p foia stop'
check 0 /tmp 'docker exec m-test-engine ls /tmp # stack-exempt: probe'
check 2 /tmp 'docker exec m-test-engine ls /tmp'
check 0 /tmp 'ls -la'
check 0 /tmp 'docker stop vehu-practice'
check 0 "$org/m-cli" 'docker rm -f vehu'

# Org guard missing: say so out loud and carry on with the host rule.
run_guard /tmp 'docker rm -f vehu' "$empty"
[ "$rc" -eq 0 ] || fail "missing org guard: want rc 0, got $rc"
grep -q 'gold rules SKIPPED' "$errfile" || fail "missing org guard: stderr lacks 'gold rules SKIPPED'"

[ "$fails" -eq 0 ] && echo "engine-container-guard-test: ok" || exit 1
