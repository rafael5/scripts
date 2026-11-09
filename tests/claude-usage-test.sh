#!/usr/bin/env bash
# claude-usage-test.sh — the token report counts each API call once and costs a
# screenshot as an image, not as its base64 text. Both traps were measured on
# 2026-11-09: summing every transcript line counted 27.6B input tokens for a
# true 12.0B, and char/4 made screenshots look like 57% of all context.
# Usage: bash ~/scripts/tests/claude-usage-test.sh
set -euo pipefail

root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
fails=0
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }
usage() { # input cache_read output
	printf '{"input_tokens":%s,"cache_creation_input_tokens":0,"cache_read_input_tokens":%s,"output_tokens":%s}' "$1" "$2" "$3"
}

# One session: call m1 at 100k context is logged as TWO lines (a text block and
# a tool_use block) carrying the same usage; it reads a screenshot. Call m2 at
# 250k runs a grep that returns 4,000 characters. Call m3 at 300k ends it.
mkdir -p "$root/-home-rafael-alpha" "$root/-home-rafael-old"
grep_out=$(printf 'x%.0s' $(seq 4000))
cat >"$root/-home-rafael-alpha/s1.jsonl" <<EOF
{"type":"assistant","message":{"id":"m1","content":[{"type":"text","text":"looking"}],"usage":$(usage 1000 99000 10)}}
{"type":"assistant","message":{"id":"m1","content":[{"type":"tool_use","id":"t1","name":"Read","input":{"file_path":"/tmp/shot.png"}}],"usage":$(usage 1000 99000 10)}}
{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t1","content":[{"type":"image","source":{"type":"base64","data":"$(printf 'A%.0s' $(seq 40000))"}}]}]}}
{"type":"assistant","message":{"id":"m2","content":[{"type":"tool_use","id":"t2","name":"Bash","input":{"command":"grep -rn foo ."}}],"usage":$(usage 0 250000 20)}}
{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"t2","content":"$grep_out"}]}}
{"type":"assistant","message":{"id":"m3","content":[{"type":"text","text":"done"}],"usage":$(usage 0 300000 30)}}
EOF
# A session older than the window must not be counted.
cat >"$root/-home-rafael-old/s0.jsonl" <<EOF
{"type":"assistant","message":{"id":"z1","content":[],"usage":$(usage 0 900000 5)}}
EOF
touch -d '100 days ago' "$root/-home-rafael-old/s0.jsonl"

out=$("$HOME/scripts/bin/claude-usage" --root "$root" --days 45) || fail "exits non-zero on a valid window"
echo "$out" | grep -Eq '^sessions +1$' || fail "the 100-day-old session is counted"
echo "$out" | grep -Eq '^API calls +3$' || fail "a call logged as two lines is counted twice"
echo "$out" | grep -Eq '^input tokens +650,000$' || fail "input is not 100k + 250k + 300k"
echo "$out" | grep -Eq '^output tokens +60$' || fail "output is not 10 + 20 + 30"
echo "$out" | grep -Eq '^input above 200k +85%$' || fail "share above 200k is not 550k of 650k"
echo "$out" | grep -Eq '^start-up context +100,000$' || fail "start-up context is not the first call's 100k"
# The screenshot stays in context for 2 more calls at ~1,500 tokens: 3,000.
# The grep's 1,000 tokens stay for 1 more call: 1,000. So 75% / 25%.
echo "$out" | grep -Eq '^ +75% +Read image$' || fail "the screenshot is not costed as an image (75% of rent)"
echo "$out" | grep -Eq '^ +25% +Bash grep/find$' || fail "the grep result is not 25% of rent"
echo "$out" | grep -Eq '^ +100% +alpha$' || fail "input by project does not name alpha"

# Fail closed: no transcripts in the window is said out loud, never a zero report.
if "$HOME/scripts/bin/claude-usage" --root "$root" --days 0 >/dev/null 2>&1; then
	fail "an empty window exits 0"
fi
if "$HOME/scripts/bin/claude-usage" --root "$root/missing" >/dev/null 2>&1; then
	fail "a missing transcripts folder exits 0"
fi

[ "$fails" -eq 0 ] && echo "claude-usage-test: ok" || exit 1
