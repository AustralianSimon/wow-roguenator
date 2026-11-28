#!/usr/bin/env bash
# The fallback runner (tests/run.lua) has a hard-coded spec list. Make sure
# it matches the *_spec.lua files busted discovers, so neither runner
# silently skips a spec.
set -euo pipefail

status=0
while IFS= read -r spec; do
    grep -qF "\"$spec\"" tests/run.lua || {
        echo "::error file=tests/run.lua::$spec is not listed in tests/run.lua"
        status=1
    }
done < <(find tests -name '*_spec.lua' -type f | sort)

while IFS= read -r spec; do
    [ -f "$spec" ] || {
        echo "::error file=tests/run.lua::tests/run.lua lists $spec, which does not exist"
        status=1
    }
done < <(grep -oE '"tests/[^"]+_spec\.lua"' tests/run.lua | tr -d '"')

[ "$status" -eq 0 ] && echo "Spec list OK"
exit "$status"
