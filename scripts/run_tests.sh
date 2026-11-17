#!/bin/sh
# All the tests, in order of how quickly they fail.
#   scripts/run_tests.sh
set -e
root="$(cd "$(dirname "$0")/.." && pwd)"
cd "$root"
[ -n "$LUAU_BIN" ] || LUAU_BIN="$root/catlog/bin"
export LUAU_BIN
export DISCORD_TOKEN="${DISCORD_TOKEN:-test}"
echo "== bot logic (zips, splitting, names, replies)"
python3 tests/test_bot.py
echo
echo "== end-to-end .l and .detect, no Discord needed"
python3 tests/test_flow.py
echo
echo "== pasted code blocks"
python3 tests/test_code.py
echo
echo "== links and the fetch guards"
python3 tests/test_fetch.py
echo
echo "== what the user is allowed to see"
python3 tests/test_leaks.py
echo
echo "== security"
python3 tests/test_security.py
