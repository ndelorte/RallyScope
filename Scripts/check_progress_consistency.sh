#!/bin/bash
# Catches the exact kind of documentation drift the hardening sprint (see
# docs/progress.md §12) was asked to guard against: docs/progress.md
# claiming a test count that the actual test files no longer back up.
# Not part of the app build — a manual/CI sanity check for the docs
# themselves.
#
# Usage: Scripts/check_progress_consistency.sh
set -euo pipefail
cd "$(dirname "$0")/.."

fail=0

count_tests() {
    grep -rho 'func test[A-Za-z0-9_]*(' "$1" 2>/dev/null | sort -u | wc -l | tr -d ' '
}

core_actual=$(count_tests "Packages/RallyScopeCore/Tests/RallyScopeCoreTests")
app_unit_actual=$(count_tests "App/RallyScopeTests")
app_ui_actual=$(count_tests "App/RallyScopeUITests")

check_count() {
    local label="$1" actual="$2" claimed_pattern="$3"
    local claimed
    claimed=$(grep -oE "$claimed_pattern" docs/progress.md | grep -oE '[0-9]+' | head -1 || true)
    if [ -z "$claimed" ]; then
        echo "WARN: could not find a claimed count for $label in docs/progress.md (pattern: $claimed_pattern)"
        return
    fi
    if [ "$claimed" != "$actual" ]; then
        echo "FAIL: docs/progress.md claims $claimed $label test(s) but $actual actually exist in the source"
        fail=1
    else
        echo "OK: $label test count matches ($actual)"
    fi
}

check_count "RallyScopeCore" "$core_actual" '[0-9]+ \(`swift test`\)'
check_count "App/RallyScopeTests" "$app_unit_actual" 'App/RallyScopeTests`: [0-9]+'
check_count "App/RallyScopeUITests" "$app_ui_actual" 'App/RallyScopeUITests`: [0-9]+'

# Known items that must never be simultaneously described as done (in
# SESSION 3 / DONE) and as an open gap (in NOT DONE / KNOWN FAILURES) —
# this exact contradiction (walkover UI entry point) was found and fixed
# during hardening-sprint §12.
not_done_section=$(awk '/^## NOT DONE/,/^## DECISIONS/' docs/progress.md)
known_failures_section=$(awk '/^## KNOWN FAILURES/,/^## NEXT STEP/' docs/progress.md)
for phrase in "walkover UI entry point" "doubles was not separately walked through"; do
    if echo "$not_done_section$known_failures_section" | grep -qi "$phrase"; then
        echo "FAIL: '$phrase' is listed as an open gap (NOT DONE / KNOWN FAILURES) but is documented as completed elsewhere"
        fail=1
    fi
done

exit $fail
