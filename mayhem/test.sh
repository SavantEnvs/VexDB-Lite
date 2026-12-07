#!/usr/bin/env bash
#
# mayhem/test.sh — RUN this repo's OWN functional test suite (already built by mayhem/build.sh).
# exit 0 = pass. EDIT per repo. PATCH-grade oracle: after an agent patches the source, the grader
# rebuilds (build.sh) then runs this. DELETE this file if the repo has no meaningful tests.
#
# IMPORTANT:
#  * Must assert BEHAVIOR/OUTPUT, not just exit status. The oracle has to check asserted values /
#    golden-output diffs / known-answer results — so a PATCH that "fixes" a bug by making the program
#    exit(0) (or any no-op) FAILS here. Running inputs and checking only "exit 0 / didn't crash" is
#    NOT a functional test (it's trivially reward-hackable) — use the project's real assertion suite.
#  * Do NOT build here — mayhem/build.sh already compiled the test suite (with the project's normal
#    flags). This script only RUNS the pre-built tests and reports counts. If the test runner is
#    missing, that's a build.sh bug — fail loudly rather than silently rebuilding.
#  * REQUIRED OUTPUT — a CTRF (https://ctrf.io) summary so Mayhem/the PATCH grader reads the counts:
#      - writes a CTRF JSON report to ${CTRF_REPORT:-$SRC/ctrf-report.json}, and
#      - prints a one-line `CTRF {...}` marker to stdout (same JSON, compact).
#    Only `results.summary` (with tests/passed/failed/pending/skipped/other) is required.
#    Use the emit_ctrf helper below; it computes tests = passed+failed+skipped and sets the exit
#    code (0 iff failed==0). Map your framework's output to passed/failed/skipped.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${MAYHEM_JOBS:=$(nproc)}"   # build parallelism; env-overridable, falls back to nproc (use -j"$MAYHEM_JOBS")
cd "$SRC"

# emit_ctrf <tool> <passed> <failed> [skipped] [pending] [other]
# Writes a CTRF report (file + stdout `CTRF {...}` marker) and returns non-zero iff failed>0.
emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

# Upstream's own suite: everything `build_sqlite.sh test` runs (the CI entry point), built by
# mayhem/build.sh with normal flags. Each program/script checks known answers itself (KNN rowids +
# distances, CRUD counts, persistence after reopen, VexFS round-trips, runtime C ABI results, CLI
# JSON output) and prints its success line only when every check held; a test passes only if it
# exits 0 AND printed that line. Left out, as CMake leaves them unbuilt here: vexfs-fuse (needs
# libfuse3 + a FUSE device; upstream also runs it only if built) and vexfs_pg_runtime_smoke (needs a
# PostgreSQL server; PostgreSQL support is off).
BIN="$SRC/build/mayhem-test"
EXT="$BIN/vexdb_lite.so"
export TMPDIR="$(mktemp -d)"
passed=0; failed=0

check() {  # check <name> <expected success line (substring)> <command...>
  local name="$1" want="$2"; shift 2
  if [ ! -e "$1" ] && [ ! -e "${2:-/nonexistent}" ]; then
    echo "MISSING $1 (mayhem/build.sh should have built it)" >&2
    failed=$((failed + 1)); return
  fi
  local out rc
  out="$( (cd "$TMPDIR" && "$@") 2>&1)"; rc=$?
  if [ "$rc" -eq 0 ] && grep -qF -- "$want" <<<"$out"; then
    echo "PASS $name"; passed=$((passed + 1))
  else
    echo "FAIL $name (rc=$rc)"; echo "$out" | tail -20; failed=$((failed + 1))
  fi
}

check build_memory_budget_test "Build memory budget: parsing, overflow, old default and independent budget passed" \
  "$BIN/build_memory_budget_test"
check sqlite_record_reader_test "SQLite record reader: values, rowid0, replacement, expired BLOB" \
  "$BIN/sqlite_record_reader_test"
check m0_static_smoke "M0 STATIC SMOKE: PASS" "$BIN/m0_static_smoke"
check m1_distance_smoke "M1 DISTANCE SMOKE: PASS" "$BIN/m1_distance_smoke"
check entry_lock_contract "PASS entry snapshots release locks" "$BIN/entry_lock_contract"
check simd_dispatch_smoke "RaBitQ SIMD dispatch smoke passed" "$BIN/simd_dispatch_smoke"
check m2_vtab_smoke "M2 VTAB SMOKE: PASS" "$BIN/m2_vtab_smoke"
check m3_hnsw_smoke "M3 HNSW SMOKE: PASS" "$BIN/m3_hnsw_smoke"
check m3p_parallel_smoke "M3+ PARALLEL SMOKE: PASS" "$BIN/m3p_parallel_smoke"
check legacy_fixture_test "SQLite legacy graph v3 PQ/RaBitQ fixture: PASS" \
  python3 "$SRC/vexdb_sqlite/test/legacy_fixture_test.py" "$EXT" \
  "$SRC/vexdb_sqlite/test/fixtures/sqlite_quantizer_legacy_v3.db.gz"
check vexfs_static_smoke "VEXFS STATIC SMOKE: PASS" "$BIN/vexfs_static_smoke"
check vexfs_runtime_smoke "VEXFS RUNTIME SMOKE: PASS" "$BIN/vexfs_runtime_smoke"
check vexfs_platform_linux_smoke "VEXFS PLATFORM STUB SMOKE: PASS" "$BIN/vexfs_platform_linux_smoke"
check vexfs_platform_windows_smoke "VEXFS PLATFORM STUB SMOKE: PASS" "$BIN/vexfs_platform_windows_smoke"
check vexfs_platform_registry_smoke "VEXFS MOUNT REGISTRY SMOKE: PASS" "$BIN/vexfs_platform_registry_smoke"
check vexfs_cli_smoke "VEXFS CLI SMOKE: PASS" \
  bash "$SRC/agent_files/cli/test/vexfs_cli_smoke.sh" "$BIN/vexfs"
check vexdb_unified_smoke "VEXDB UNIFIED CLI SMOKE: PASS" \
  bash "$SRC/agent_files/cli/test/vexdb_unified_smoke.sh" "$BIN/vexdb"

# The SQL spec suite (tests/spec, rendered to build/spec/sqlite and diffed against expected output):
# each spec counts as one test. The runner prints "sqlite spec: N passed, M failed".
if [ -f "$EXT" ]; then
  spec_out="$(cd "$SRC" && VEXDB_SQLITE_EXTENSION="$EXT" bash tests/spec/_lib/docker/run_sqlite.sh 2>&1)"
  spec_rc=$?
  echo "$spec_out" | tail -5
  [ "$spec_rc" -eq 0 ] || cat "$SRC"/build/spec/sqlite/results/*.diff 2>/dev/null | head -60
  if [[ "$spec_out" =~ sqlite\ spec:\ ([0-9]+)\ passed,\ ([0-9]+)\ failed ]] \
     && [ $(( BASH_REMATCH[1] + BASH_REMATCH[2] )) -gt 0 ]; then
    passed=$((passed + BASH_REMATCH[1])); failed=$((failed + BASH_REMATCH[2]))
    [ "$spec_rc" -eq 0 ] || [ "${BASH_REMATCH[2]}" -gt 0 ] || failed=$((failed + 1))
  else
    echo "FAIL spec suite (rc=$spec_rc, no summary line)"; failed=$((failed + 1))
  fi
else
  echo "MISSING $EXT (mayhem/build.sh should have built it)" >&2; failed=$((failed + 1))
fi

rm -rf "$TMPDIR"
emit_ctrf "vexdb-sqlite-suite" "$passed" "$failed" 0
