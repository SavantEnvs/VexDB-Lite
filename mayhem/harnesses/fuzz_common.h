// Shared helpers for the VexDB-Lite SQLite-edition harnesses.
#pragma once
#include <sqlite3.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <string>

#include "vexdb_sqlite.h"

namespace fuzz {

// Deny ATTACH/DETACH: an attached file would be created in the cwd and survive into the next
// input (each input's result must depend only on that input). Everything else is allowed.
static int Authorizer(void *, int action, const char *, const char *, const char *, const char *) {
    if (action == SQLITE_ATTACH || action == SQLITE_DETACH) return SQLITE_DENY;
    return SQLITE_OK;
}

// Deterministic VM-op budget (not wall-clock): stops recursive CTEs etc. from looping forever,
// the same bound OSS-Fuzz's own sqlite harness uses.
struct Budget { long ops; };
static int Progress(void *p) {
    Budget *b = static_cast<Budget *>(p);
    return --b->ops <= 0;
}

// Bound values an input can make huge (zeroblob(1e9), FLOAT[65535] x many rows).
static void Harden(sqlite3 *db, Budget *budget) {
    sqlite3_limit(db, SQLITE_LIMIT_LENGTH, 1 << 20);
    sqlite3_limit(db, SQLITE_LIMIT_SQL_LENGTH, 1 << 17);
    sqlite3_limit(db, SQLITE_LIMIT_ATTACHED, 0);
    sqlite3_set_authorizer(db, Authorizer, nullptr);
    sqlite3_progress_handler(db, 100, Progress, budget);
}

// Opens `path`, registers the extension exactly like an application linking the static form does.
static sqlite3 *Open(const char *path, Budget *budget) {
    sqlite3 *db = nullptr;
    if (sqlite3_open_v2(path, &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, nullptr) != SQLITE_OK) {
        sqlite3_close(db);
        return nullptr;
    }
    if (vexdb_sqlite_register(db) != SQLITE_OK) {
        sqlite3_close(db);
        return nullptr;
    }
    Harden(db, budget);
    return db;
}

// A per-process scratch file under $TMPDIR (default /tmp), rewritten for each input.
static std::string ScratchPath(const char *suffix) {
    const char *tmp = getenv("TMPDIR");
    std::string p = std::string(tmp && *tmp ? tmp : "/tmp") + "/vexdb_fuzz_" +
                    std::to_string((long)getpid()) + suffix;
    return p;
}

static void RemoveDb(const std::string &p) {
    unlink(p.c_str());
    unlink((p + "-journal").c_str());
    unlink((p + "-wal").c_str());
    unlink((p + "-shm").c_str());
}

static bool WriteFile(const std::string &p, const uint8_t *data, size_t size) {
    FILE *f = fopen(p.c_str(), "wb");
    if (!f) return false;
    bool ok = fwrite(data, 1, size, f) == size;
    return fclose(f) == 0 && ok;
}

static void Exec(sqlite3 *db, const std::string &sql) {
    sqlite3_exec(db, sql.c_str(), nullptr, nullptr, nullptr);
}

}  // namespace fuzz
