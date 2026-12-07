// Structured GRAPH_INDEX session driven only through SQL: the first bytes pick the table options
// (dimension, metric, quantizer, memory mode, graph degree, brute-force threshold, memory limit),
// the rest is a sequence of operations — INSERT / UPDATE / DELETE with float32-blob vectors from the
// input, KNN queries, SAVEPOINT / ROLLBACK TO / RELEASE, and close+reopen of the on-disk database
// (which persists and reloads the graph, PQ and RaBitQ blobs through graph_bridge).
#include <vector>

#include "fuzz_common.h"

namespace {

struct Reader {
    const uint8_t *p;
    size_t n;
    uint8_t u8() { if (!n) return 0; n--; return *p++; }
    bool more() const { return n > 0; }
};

const char *kMetric[] = {"l2", "cosine", "ip"};
const char *kQuant[] = {"none", "pq", "rabitq"};
const char *kMode[] = {"full", "compact"};

void Step(sqlite3_stmt *st) {
    for (int i = 0; i < 64 && sqlite3_step(st) == SQLITE_ROW; i++) {
        sqlite3_column_int64(st, 0);
        if (sqlite3_column_count(st) > 1) sqlite3_column_double(st, 1);
    }
    sqlite3_reset(st);
}

}  // namespace

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (size < 8 || size > 8192) return -1;
    static const std::string path = fuzz::ScratchPath("_ops.db");
    fuzz::RemoveDb(path);
    Reader r{data, size};
    int dim = 1 + r.u8() % 16;
    const char *metric = kMetric[r.u8() % 3];
    const char *quant = kQuant[r.u8() % 3];
    const char *mode = kMode[r.u8() % 2];
    int m = 2 + r.u8() % 15;
    int bft = r.u8() % 4 == 0 ? 0 : r.u8() % 32;
    int pq_m = 1 + r.u8() % dim;
    uint8_t memlimit = r.u8();

    std::string create = "CREATE VIRTUAL TABLE t USING GRAPH_INDEX(v FLOAT[" + std::to_string(dim) +
                         "], metric=" + metric + ", quantizer=" + quant + ", memory_mode=" + mode +
                         ", m=" + std::to_string(m) + ", brute_force_threshold=" + std::to_string(bft);
    if (quant[0] == 'p') create += ", pq_m=" + std::to_string(pq_m);
    if (memlimit & 1) create += ", graph_memory_limit=" + std::to_string((1 + (memlimit >> 1)) * 1024);
    create += ")";

    fuzz::Budget budget{50000};
    sqlite3 *db = fuzz::Open(path.c_str(), &budget);
    if (!db) return 0;
    if (sqlite3_exec(db, create.c_str(), nullptr, nullptr, nullptr) != SQLITE_OK) {
        sqlite3_close(db);
        fuzz::RemoveDb(path);
        return 0;
    }
    std::vector<float> vec(dim);
    int depth = 0;
    for (int ops = 0; r.more() && ops < 256 && db; ops++) {
        uint8_t op = r.u8() % 9;
        int64_t rowid = 1 + r.u8() % 64;
        for (int i = 0; i < dim; i++) vec[i] = (float)(int8_t)r.u8() / 16.0f;
        sqlite3_stmt *st = nullptr;
        const char *sql = nullptr;
        switch (op) {
            case 0: case 1: sql = "INSERT OR REPLACE INTO t(rowid, v) VALUES (?1, ?2)"; break;
            case 2: sql = "UPDATE t SET v = ?2 WHERE rowid = ?1"; break;
            case 3: sql = "DELETE FROM t WHERE rowid = ?1"; break;
            case 4: sql = "SELECT rowid, distance FROM t WHERE v MATCH ?2 AND k = ?1"; break;
            case 5: sql = "SELECT rowid, distance FROM t WHERE v MATCH ?2 AND k = ?1 LIMIT 3 OFFSET 1"; break;
            case 6:
                if (depth < 4) { fuzz::Exec(db, "SAVEPOINT sp" + std::to_string(depth)); depth++; }
                continue;
            case 7:
                if (depth > 0) {
                    depth--;
                    fuzz::Exec(db, ((rowid & 1) ? "ROLLBACK TO sp" : "RELEASE sp") + std::to_string(depth));
                    if (rowid & 1) fuzz::Exec(db, "RELEASE sp" + std::to_string(depth));
                }
                continue;
            case 8:
                // Close and reopen: the graph is persisted, then rebuilt from its blobs.
                while (depth > 0) { depth--; fuzz::Exec(db, "RELEASE sp" + std::to_string(depth)); }
                sqlite3_close(db);
                db = fuzz::Open(path.c_str(), &budget);
                continue;
        }
        if (sqlite3_prepare_v2(db, sql, -1, &st, nullptr) == SQLITE_OK) {
            sqlite3_bind_int64(st, 1, op >= 4 ? 1 + rowid % 16 : rowid);
            if (sqlite3_bind_parameter_count(st) >= 2)
                sqlite3_bind_blob(st, 2, vec.data(), (int)(dim * sizeof(float)), SQLITE_TRANSIENT);
            Step(st);
        }
        sqlite3_finalize(st);
    }
    if (db) sqlite3_close(db);
    fuzz::RemoveDb(path);
    return 0;
}
