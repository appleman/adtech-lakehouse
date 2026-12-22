#!/usr/bin/env bash
# Gate 3: source Postgres is logical + seeded.
set -uo pipefail
fail=0
Q() { kubectl -n source exec postgres-0 -- psql -U adtech -d adtech -At -c "$1" 2>&1; }

[ "$(Q 'SHOW wal_level')" = "logical" ] && echo "ok   wal_level=logical" || { echo "FAIL wal_level"; fail=1; }
c=$(Q 'SELECT count(*) FROM campaigns');   [ "${c:-0}" -ge 50 ]    && echo "ok   campaigns=$c"   || { echo "FAIL campaigns=$c"; fail=1; }
i=$(Q 'SELECT count(*) FROM impressions'); [ "${i:-0}" -ge 10000 ] && echo "ok   impressions=$i" || { echo "FAIL impressions=$i"; fail=1; }
echo "info clicks=$(Q 'SELECT count(*) FROM clicks') conversions=$(Q 'SELECT count(*) FROM conversions')"
[ $fail -eq 0 ] && echo "GATE 3 PASSED" || { echo "GATE 3 FAILED"; exit 1; }
