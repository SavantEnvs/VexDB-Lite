#!/usr/bin/env bash
#
# mayhem/build.sh — build this repo's fuzz harness(es). EDIT per repo.
#
# Runs inside the commit image (mayhem/Dockerfile) as `mayhem` in /mayhem. The base image
# (ghcr.io/savantenvs/base) already exports the build contract — use these, don't redefine:
#   CC, CXX             stock clang / clang++
#   LIB_FUZZING_ENGINE  -fsanitize=fuzzer   (link into each harness that has a LLVMFuzzer entry)
#   SANITIZER_FLAGS     -fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer
#                       (ASan + UBSan, both set to HALT — so Mayhem catches memory AND UB defects)
#   DEBUG_FLAGS         -g -gdwarf-3   (DWARF debug info — always on for fuzz/standalone builds,
#                       independent of the sanitizer off-switch; DWARF version must be < 4)
#   RUST_DEBUG_FLAGS    -C debuginfo=2 -C force-frame-pointers=yes -C llvm-args=-gdwarf-3
#                       (thread through RUSTFLAGS on every cargo-fuzz build)
#   GO_DEBUG_FLAGS      -gcflags=all=-N -l
#                       (thread through go build / go-fuzz-build so the linked ELF keeps symbols)
#   SRC                 /mayhem (the repo source)
#
# Contract: build EVERYTHING here — one runnable binary per fuzz harness, AND the project's test
# suite (so mayhem/test.sh only has to RUN it, never compile). Keep it ADDITIVE (build upstream as
# upstream documents; don't edit upstream files). IMPORTANT: build the PROJECT ITSELF with
# $SANITIZER_FLAGS and $DEBUG_FLAGS (not just the harness) so the fuzzed code is instrumented
# AND carries DWARF < 4 symbols — otherwise ASan/UBSan only see the harness, not the library
# you're trying to find bugs in, and backtraces won't resolve project source lines. Build the TEST
# suite with the project's NORMAL flags (a clean, independent build) so test.sh stays an honest
# functional oracle and won't false-fail on benign UB. Leave the test binary/runner where test.sh
# expects it.
set -euo pipefail

# clang rejects SOURCE_DATE_EPOCH='' (empty) — it must be unset or a valid integer.
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH

# Build knobs come from the ENVIRONMENT (overridable), with sane defaults — no if-statements,
# just parameter-expansion fallbacks. Default sanitizers are the base's ASan+UBSan (halting); override
# per build via the Dockerfile's `--build-arg SANITIZER_FLAGS="..."`.
# NB: SANITIZER_FLAGS uses `=` (no colon) on purpose — `=` only fills when the var is UNSET, so an
# explicit EMPTY value (`--build-arg SANITIZER_FLAGS=`) is honored and builds with NO sanitizers
# (useful when you want the program's natural crash / full backtrace, not an ASan report). The other
# knobs use `:=` (default on empty too). MAYHEM_JOBS sets build parallelism (falls back to nproc).
: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
# DEBUG_FLAGS carries DWARF debug info INDEPENDENTLY of the sanitizer off-switch (so an empty
# SANITIZER_FLAGS still yields DWARF symbols). DWARF MUST be < 4 (Mayhem triage can't read >=4); clang-19's
# plain `-g` emits DWARF-5, so `-gdwarf-3` is explicit. Apply $DEBUG_FLAGS to the fuzz/harness/standalone
# builds (NOT the test/oracle build). Rust/Go carry the same intent via their language flags below.
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${RUST_DEBUG_FLAGS:=-C debuginfo=2 -C force-frame-pointers=yes -C llvm-args=-gdwarf-3}"
: "${GO_DEBUG_FLAGS:=-gcflags=all=-N -l}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
# COVERAGE_FLAGS: empty by default → no effect on the normal oracle build. Set it via the Dockerfile's
# `--build-arg COVERAGE_FLAGS="-fprofile-instr-generate -fcoverage-mapping"` to instrument the TEST
# build for source-coverage measurement (how much of the project the test suite actually exercises —
# a quality signal for the oracle; complements the anti-reward-hack sabotage check). APPEND it to the
# test build's compile+link flags in step 3 (NOT the fuzz build); after `test.sh` runs, merge with
# `llvm-profdata` and report with `llvm-cov`. Empty value is honored (`=`, not `:=`).
: "${COVERAGE_FLAGS=}"
export SANITIZER_FLAGS DEBUG_FLAGS RUST_DEBUG_FLAGS GO_DEBUG_FLAGS CC CXX LIB_FUZZING_ENGINE MAYHEM_JOBS COVERAGE_FLAGS

cd "$SRC"

# Pinned third-party inputs baked into the image by mayhem/Dockerfile (SPEC §6.2 item 19).
SQLITE_DEP=/opt/toolchains/deps/sqlite-amalgamation-3450300/src
BOOST_INC=/opt/toolchains/deps/boost-preprocessor-1.83.0/include
OUT="$SRC/build/mayhem-bin"
mkdir -p "$OUT"

# Upstream's CMake expects the amalgamation in the (gitignored) vexdb_sqlite/third_party/sqlite, where
# vendor_sqlite.sh would download it; recreate it from the in-image copy on every run (git clean
# removes it) and let upstream's own checker verify the pinned SHA-256s offline.
mkdir -p vexdb_sqlite/third_party/sqlite
for f in sqlite3.c sqlite3.h sqlite3ext.h shell.c; do
  cmp -s "$SQLITE_DEP/$f" "vexdb_sqlite/third_party/sqlite/$f" || cp "$SQLITE_DEP/$f" vexdb_sqlite/third_party/sqlite/
done
bash vexdb_sqlite/vendor_sqlite.sh --check

COMMON_CMAKE=(-DVEXFS_ENABLE_POSTGRESQL=OFF -DVEXDB_USE_CCACHE=OFF -DVEXDB_BOOST_INC="$BOOST_INC"
              -DCMAKE_BUILD_TYPE=Release)

# 1) The extension itself (vexdb_lite_static: GRAPH_INDEX vtab, graph/PQ/RaBitQ kernels, VexFS),
#    sanitized + SanCov-instrumented. Release flags are overridden to -O1 so asserts stay on (no -DNDEBUG).
FUZZ_FLAGS="$SANITIZER_FLAGS $DEBUG_FLAGS -fsanitize=fuzzer-no-link"
cmake -S vexdb_sqlite -B build/mayhem-fuzz "${COMMON_CMAKE[@]}" -DVEXDB_SQLITE_BUILD_TESTS=OFF \
  -DCMAKE_C_FLAGS="$FUZZ_FLAGS" -DCMAKE_CXX_FLAGS="$FUZZ_FLAGS" \
  -DCMAKE_C_FLAGS_RELEASE="-O1" -DCMAKE_CXX_FLAGS_RELEASE="-O1"
cmake --build build/mayhem-fuzz -j"$MAYHEM_JOBS" --target vexdb_lite_static vexfs_runtime

# SQLite itself is a third-party dependency: compiled once, without sanitizers or coverage, with the
# same options upstream's sqlite3_amalg uses.
SQLITE_O="$SRC/build/mayhem-fuzz/sqlite3_uninstrumented.o"
if [ ! -f "$SQLITE_O" ] || [ "$SQLITE_DEP/sqlite3.c" -nt "$SQLITE_O" ]; then
  $CC -O1 $DEBUG_FLAGS -DSQLITE_ENABLE_LOAD_EXTENSION=1 -DSQLITE_ENABLE_FTS5=1 -DSQLITE_THREADSAFE=1 \
    -c "$SQLITE_DEP/sqlite3.c" -o "$SQLITE_O.tmp" && mv "$SQLITE_O.tmp" "$SQLITE_O"
fi

# 2) Harnesses: libFuzzer binary + run-once standalone reproducer each.
H="$SRC/mayhem/harnesses"
INC=(-I"$H" -Ivexdb_sqlite/include -I"$SQLITE_DEP" -Iagent_files/cli -Iagent_files/mount/common/include)
DEFS=(-DVEXDB_SQLITE_CORE=1 -DPG_VEXDB_TARGET_SQLITE)
LIBS=("$SRC/build/mayhem-fuzz/libvexdb_lite_static.a" "$SQLITE_O" -lpthread -ldl -lm)
$CXX $SANITIZER_FLAGS $DEBUG_FLAGS -c "$SRC/mayhem/lsan_off.cc" -o "$OUT/lsan_off.o"
$CC $SANITIZER_FLAGS $DEBUG_FLAGS -c "$STANDALONE_FUZZ_MAIN" -o "$OUT/standalone_main.o"

build_harness() {  # name source [extra args...]
  local name="$1" src="$2"; shift 2
  $CXX -std=c++17 $FUZZ_FLAGS "${DEFS[@]}" "${INC[@]}" "$@" -c "$H/$src" -o "$OUT/$name.o"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS $LIB_FUZZING_ENGINE "$OUT/$name.o" "${EXTRA_OBJS[@]}" \
    "$OUT/lsan_off.o" "${LIBS[@]}" -o "$OUT/$name"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS "$OUT/standalone_main.o" "$OUT/$name.o" "${EXTRA_OBJS[@]}" \
    "$OUT/lsan_off.o" "${LIBS[@]}" -o "$OUT/$name-standalone"
}

EXTRA_OBJS=()
build_harness fuzz_sql         fuzz_sql.cc
build_harness fuzz_vexfs_sql   fuzz_sql.cc -DVEXFS_PRELUDE
build_harness fuzz_graph_ops   fuzz_graph_ops.cc
build_harness fuzz_graph_db    fuzz_dbfile.cc -DDBFILE_GRAPH_ONLY
build_harness fuzz_vexfs_db    fuzz_dbfile.cc -DDBFILE_VEXFS_ONLY
# The archive reader lives in the CLI's sources (not in the libraries): compile it with the harness,
# instrumented, PostgreSQL support off (VEXFS_HAVE_LIBPQ undefined) as in a libpq-less build.
$CXX -std=c++17 $FUZZ_FLAGS "${DEFS[@]}" "${INC[@]}" -c agent_files/cli/vexfs_archive.cpp \
  -o "$OUT/vexfs_archive.o"
EXTRA_OBJS=("$OUT/vexfs_archive.o")
build_harness fuzz_vexfs_archive fuzz_vexfs_archive.cc
# The mount runtime C ABI (what the FUSE/FSKit/NFS front-ends call) is its own static library.
EXTRA_OBJS=("$SRC/build/mayhem-fuzz/libvexfs_runtime.a")
build_harness fuzz_mount_ops fuzz_mount_ops.cc

# 3) Upstream's own test suite, NORMAL flags: everything `build_sqlite.sh test` runs — the 14 test
#    binaries, the loadable vexdb_lite.so (legacy fixture + spec suite) and the vexfs/vexdb CLIs (CLI
#    smoke scripts). `all` is exactly that set here: vexfs-fuse needs libfuse3 (absent) and
#    vexfs_pg_runtime_smoke needs libpq (VEXFS_ENABLE_POSTGRESQL=OFF), so CMake leaves both out.
cmake -S vexdb_sqlite -B build/mayhem-test "${COMMON_CMAKE[@]}" -DVEXDB_SQLITE_BUILD_TESTS=ON \
  -DCMAKE_C_FLAGS="$COVERAGE_FLAGS" -DCMAKE_CXX_FLAGS="$COVERAGE_FLAGS"
cmake --build build/mayhem-test -j"$MAYHEM_JOBS"
