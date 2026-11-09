#!/usr/bin/env bash
# playwright-mcp-test.sh — the wrapper starts an exact @playwright/mcp version,
# so a session start neither fetches the registry for @latest nor changes the
# server's version under running sessions.
# Usage: bash ~/scripts/tests/playwright-mcp-test.sh
set -euo pipefail

wrapper="$HOME/scripts/bin/playwright-mcp"
fails=0
fail() { echo "FAIL: $*"; fails=$((fails + 1)); }

pin=$(grep -oE '@playwright/mcp@[0-9]+\.[0-9]+\.[0-9]+' "$wrapper" | head -1 | cut -d@ -f3 || true)
[ -n "$pin" ] || fail "the wrapper does not pin an exact @playwright/mcp version"
if grep -q '@playwright/mcp@latest' "$wrapper"; then
	fail "the wrapper still starts @latest"
fi
if [ -n "$pin" ]; then
	out=$("$wrapper" --version 2>/dev/null) || fail "the wrapper exits non-zero on --version"
	[ "${out:-}" = "Version $pin" ] || fail "--version printed '${out:-}', not 'Version $pin'"
fi

[ "$fails" -eq 0 ] && echo "playwright-mcp-test: ok" || exit 1
