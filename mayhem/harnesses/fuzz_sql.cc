// Runs the input as an SQL script against an in-memory database with the VexDB-Lite extension
// registered (GRAPH_INDEX virtual table, vexdb_* and vexfs_* functions). With VEXFS_PRELUDE the
// database first gets a VexFS schema and a workspace 'w', so vexfs_* calls reach the file layer.
#include "fuzz_common.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (size > (1 << 16)) return -1;
    std::string sql(reinterpret_cast<const char *>(data), size);
    fuzz::Budget budget{20000};
    sqlite3 *db = fuzz::Open(":memory:", &budget);
    if (!db) return 0;
#ifdef VEXFS_PRELUDE
    fuzz::Exec(db, "SELECT vexfs_init(); SELECT vexfs_workspace_create('w');");
#endif
    sqlite3_exec(db, sql.c_str(), nullptr, nullptr, nullptr);
    sqlite3_close(db);
    return 0;
}
