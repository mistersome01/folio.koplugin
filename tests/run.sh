#!/bin/sh
# SPDX-License-Identifier: AGPL-3.0-only
set -eu
export FOLIO_PROJECT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${1:?Provide a KOReader runtime containing luajit and frontend}"
export KO_DYLD_PREFIX="${KO_DYLD_PREFIX-}"
export FOLIO_NO_PNG=1
unset FOLIO_FIXTURE FOLIO_READER_SHOTS
./luajit "$FOLIO_PROJECT/tests/entry.lua"
./luajit "$FOLIO_PROJECT/tests/books.lua"
FOLIO_NATIVE=1 ./luajit "$FOLIO_PROJECT/tests/books.lua"
for size in 320x568 568x320 390x844 844x390 620x810 930x1240 1240x930 1024x768 1440x1024 1860x2480 2480x1860
do
    w=${size%x*}
    h=${size#*x}
    for mode in light dark color mono auto
    do
        ./luajit "$FOLIO_PROJECT/tests/harness.lua" "$w" "$h" "$mode" all
        ./luajit "$FOLIO_PROJECT/tests/reader.lua" "$w" "$h" "$mode"
    done
done
for fixture in empty bare long
do
    for size in 320x568 568x320 390x844 930x1240 1240x930 1440x1024
    do
        for mode in light dark color mono
        do
            FOLIO_FIXTURE="$fixture" ./luajit "$FOLIO_PROJECT/tests/harness.lua" "${size%x*}" "${size#*x}" "$mode" all
        done
    done
done
echo "Folio verification passed"
