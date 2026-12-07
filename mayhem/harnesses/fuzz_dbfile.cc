// Opens the input as a SQLite database file (one an application would receive) with the
// extension registered, then uses what it holds the way an application would (built twice:
// -DDBFILE_GRAPH_ONLY = fuzz_graph_db, -DDBFILE_VEXFS_ONLY = fuzz_vexfs_db):
//  - every GRAPH_INDEX table (persisted graph / PQ / RaBitQ blobs): KNN query, scan, INSERT, DELETE;
//  - every VexFS workspace: vexfs_check, vexfs_list, vexfs_find, vexfs_read of listed paths,
//    vexfs_history, vexfs_snapshot_list, vexfs_grep.
#include <vector>

#include "fuzz_common.h"

namespace {

std::vector<std::string> Column(sqlite3 *db, const char *sql) {
    std::vector<std::string> out;
    sqlite3_stmt *st = nullptr;
    if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) != SQLITE_OK) return out;
    while (out.size() < 8 && sqlite3_step(st) == SQLITE_ROW) {
        const unsigned char *t = sqlite3_column_text(st, 0);
        int n = sqlite3_column_bytes(st, 0);
        out.emplace_back(t ? std::string(reinterpret_cast<const char *>(t), n) : std::string());
    }
    sqlite3_finalize(st);
    return out;
}

std::string Quote(const std::string &s) {
    char *q = sqlite3_mprintf("%Q", s.c_str());
    std::string r = q ? q : "NULL";
    sqlite3_free(q);
    return r;
}

std::string Ident(const std::string &s) {
    char *q = sqlite3_mprintf("\"%w\"", s.c_str());
    std::string r = q ? q : "\"\"";
    sqlite3_free(q);
    return r;
}

// Dimension from the table's own declaration "... FLOAT[n] ..." (what the vtab parses too).
int DimOf(const std::string &create) {
    size_t p = create.find("FLOAT[");
    if (p == std::string::npos) p = create.find("float[");
    if (p == std::string::npos) return 4;
    int d = atoi(create.c_str() + p + 6);
    return d > 0 && d <= 256 ? d : 4;
}

void DrainAll(sqlite3 *db, const std::string &sql) {
    sqlite3_stmt *st = nullptr;
    if (sqlite3_prepare_v2(db, sql.c_str(), -1, &st, nullptr) != SQLITE_OK) return;
    for (int i = 0; i < 64 && sqlite3_step(st) == SQLITE_ROW; i++) {
        for (int c = 0; c < sqlite3_column_count(st); c++) sqlite3_column_text(st, c);
    }
    sqlite3_finalize(st);
}

}  // namespace

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    static const std::string path = fuzz::ScratchPath(".db");
    fuzz::RemoveDb(path);
    if (!fuzz::WriteFile(path, data, size)) return 0;
    fuzz::Budget budget{50000};
    sqlite3 *db = fuzz::Open(path.c_str(), &budget);
    if (db) {
#ifndef DBFILE_VEXFS_ONLY
        std::vector<std::string> names = Column(db,
            "SELECT name FROM sqlite_master WHERE type='table' AND sql LIKE '%USING%GRAPH_INDEX%'");
        for (const std::string &name : names) {
            std::vector<std::string> sqls =
                Column(db, ("SELECT sql FROM sqlite_master WHERE name=" + Quote(name)).c_str());
            int dim = DimOf(sqls.empty() ? std::string() : sqls[0]);
            std::string vec = "[";
            for (int i = 0; i < dim; i++) vec += (i ? ",0.5" : "0.5");
            vec += "]";
            std::string t = Ident(name);
            DrainAll(db, "SELECT rowid FROM " + t + " WHERE rowid > 0 LIMIT 8");
            DrainAll(db, "SELECT * FROM " + t + " LIMIT 8");
            std::vector<std::string> cols = Column(db, ("SELECT name FROM pragma_table_info(" +
                                                        Quote(name) + ") LIMIT 1").c_str());
            std::string vcol = cols.empty() ? "embedding" : cols[0];
            DrainAll(db, "SELECT rowid, distance FROM " + t + " WHERE " + Ident(vcol) + " MATCH " +
                             Quote(vec) + " AND k = 5");
            fuzz::Exec(db, "INSERT INTO " + t + "(rowid, " + Ident(vcol) + ") VALUES (987654321, " +
                               Quote(vec) + ")");
            DrainAll(db, "SELECT rowid, distance FROM " + t + " WHERE " + Ident(vcol) + " MATCH " +
                             Quote(vec) + " AND k = 3");
            fuzz::Exec(db, "DELETE FROM " + t + " WHERE rowid = 987654321");
        }
#endif
#ifndef DBFILE_GRAPH_ONLY
        std::vector<std::string> ws = Column(db, "SELECT name FROM _vexfs_workspaces LIMIT 4");
        for (const std::string &w : ws) {
            std::string q = Quote(w);
            DrainAll(db, "SELECT vexfs_check(" + q + ", 1)");
            DrainAll(db, "SELECT vexfs_list(" + q + ", '/')");
            DrainAll(db, "SELECT vexfs_find(" + q + ", '/', '*', NULL, NULL, NULL, NULL, NULL, NULL, 16)");
            DrainAll(db, "SELECT vexfs_history(" + q + ", '/')");
            DrainAll(db, "SELECT vexfs_snapshot_list(" + q + ")");
            DrainAll(db, "SELECT vexfs_grep(" + q + ", '/', 'a', 0, 16)");
            DrainAll(db, "SELECT vexfs_workspace_log(" + q + ", 0, 16)");
            std::vector<std::string> paths = Column(db,
                ("SELECT coalesce(json_extract(value, '$.path'), value) FROM json_each(vexfs_find(" + q +
                 ", '/', '*', 'file', NULL, NULL, NULL, NULL, NULL, 16)) LIMIT 4").c_str());
            for (const std::string &p : paths) {
                DrainAll(db, "SELECT vexfs_read(" + q + ", " + Quote(p) + ")");
                DrainAll(db, "SELECT vexfs_stat(" + q + ", " + Quote(p) + ")");
            }
        }
#endif
        sqlite3_close(db);
    }
    fuzz::RemoveDb(path);
    return 0;
}
