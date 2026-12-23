#!/usr/bin/env bash
# Runs the "Stage plugin files" step from deploy-to-wporg.yml against fixture plugins and checks the staged files.
# Usage: scripts/test_stage_distignore.sh .github/workflows/deploy-to-wporg.yml
set -uo pipefail
YML=$1; T=$(mktemp -d); fail=0
# The run block of the "Stage plugin files" step: lines after its "run: |", until the next step.
awk '/- name: Stage plugin files/{f=1} f&&/run: \|/{r=1; next} r&&/^      - name:/{exit} r{sub(/^          /,""); print}' "$YML" > $T/stage.sh
[ -s $T/stage.sh ] || { echo "could not find the stage step"; exit 2; }
mk() { mkdir -p "$1"/{app,vendor/x,tests,docs,.wordpress-org,.github}; touch "$1"/{plugin.php,app/a.php,vendor/x/v.php,tests/t.php,docs/d.md,.wordpress-org/icon.png,.github/w.yml,.gitignore}; }
run() { ( cd "$1" && RUNNER_TEMP=$2 GITHUB_OUTPUT=$2/out PLUGIN_ROOT=. ASSETS_DIR=.wordpress-org bash $T/stage.sh ) >/dev/null 2>&1 || { echo "FAIL stage step errored in $1"; fail=1; }; (cd $2/plugin-stage && find . -mindepth 1 | sort); }
ok() { if [ "$1" = "$2" ]; then echo "ok   $3"; else echo "FAIL $3"; echo "  want: $1"; echo "  got:  $2"; fail=1; fi; }
# With .distignore
mk $T/p1; printf '# comment\n/tests\n/docs\n' > $T/p1/.distignore; mkdir -p $T/r1
got=$(run $T/p1 $T/r1 | tr '\n' ' ')
ok "./app ./app/a.php ./plugin.php ./vendor ./vendor/x ./vendor/x/v.php " "$got" "distignore: tests, docs and .distignore left out"
# Without .distignore: same as before (tests and docs shipped)
mk $T/p2; mkdir -p $T/r2
got=$(run $T/p2 $T/r2 | tr '\n' ' ')
ok "./app ./app/a.php ./docs ./docs/d.md ./plugin.php ./tests ./tests/t.php ./vendor ./vendor/x ./vendor/x/v.php " "$got" "no distignore: unchanged behaviour"
# A nested dir named tests inside app must survive an anchored /tests
mk $T/p3; mkdir -p $T/p3/app/tests; touch $T/p3/app/tests/keep.php; printf '/tests\n' > $T/p3/.distignore; mkdir -p $T/r3
got=$(run $T/p3 $T/r3 | grep -c 'app/tests/keep.php')
ok "1" "$got" "anchored entry keeps app/tests"
rm -rf $T; exit $fail
