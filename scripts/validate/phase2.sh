#!/usr/bin/env bash
# Gate 2: MinIO + Lakekeeper + Trino smoke test (creates and cleans up smoke_test).
set -uo pipefail
fail=0
T() { kubectl -n warehouse exec deploy/trino-coordinator -- trino --execute "$1" 2>&1; }
chk() { if "${@:2}" >/dev/null 2>&1; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }

for ns in storage warehouse; do
  bad=$(kubectl -n $ns get pods --no-headers | grep -v -E "Completed" | awk '$2 !~ /^([0-9]+)\/\1$/ || $3!="Running"' | wc -l | tr -d ' ')
  [ "$bad" = "0" ] && echo "ok   pods ready in $ns" || { echo "FAIL pods not ready in $ns"; fail=1; }
done

T "DROP TABLE IF EXISTS iceberg.smoke_test.t" >/dev/null; T "DROP SCHEMA IF EXISTS iceberg.smoke_test" >/dev/null
chk "create schema" bash -c "$(declare -f T); T 'CREATE SCHEMA iceberg.smoke_test' | grep -q 'CREATE SCHEMA'"
chk "create table"  bash -c "$(declare -f T); T 'CREATE TABLE iceberg.smoke_test.t (id integer, name varchar)' | grep -q 'CREATE TABLE'"
chk "insert row"    bash -c "$(declare -f T); T \"INSERT INTO iceberg.smoke_test.t VALUES (1,'hello')\" | grep -q 'INSERT: 1 row'"
chk "read back"     bash -c "$(declare -f T); T 'SELECT name FROM iceberg.smoke_test.t' | grep -q hello"
T "DROP TABLE iceberg.smoke_test.t" >/dev/null; T "DROP SCHEMA iceberg.smoke_test" >/dev/null
[ $fail -eq 0 ] && echo "GATE 2 PASSED" || { echo "GATE 2 FAILED"; exit 1; }
