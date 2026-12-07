// Drives the vexfs_mount_* runtime C ABI (agent_files/mount/common/include/vexfs_runtime_io.h),
// the layer the FUSE / FSKit / NFS front-ends call with filesystem-client requests. Each input
// opens a session on a fresh scratch database, then decodes into a sequence of mount calls with
// fuzzed paths, offsets, lengths, data, xattr names/values and ACL JSON.
#include <algorithm>
#include <vector>

#include "fuzz_common.h"
#include "vexfs_runtime_io.h"

namespace {

struct Reader {
    const uint8_t *p;
    size_t n;
    uint8_t u8() { if (!n) return 0; n--; return *p++; }
    uint32_t u16() { return u8() | (uint32_t(u8()) << 8); }
    // A length-prefixed byte string (max 255).
    std::string str() {
        size_t len = u8();
        if (len > n) len = n;
        std::string s(reinterpret_cast<const char *>(p), len);
        p += len; n -= len;
        return s;
    }
};

const char *const kPaths[] = {"/", "/a", "/a/b", "/a/f.txt", "/a/b/g.bin", "/h", "/a/../h", "/l"};

std::string Path(Reader &r) {
    uint8_t sel = r.u8();
    if (sel & 0x80) {
        std::string s = r.str();
        s.erase(std::remove(s.begin(), s.end(), '\0'), s.end());
        return s;
    }
    return kPaths[sel % (sizeof(kPaths) / sizeof(kPaths[0]))];
}

void Free(vexfs_mount_bytes &b) {
    vexfs_mount_free(b.data);
    b = {};
}

int64_t InodeOf(vexfs_mount_session *s, const std::string &path) {
    vexfs_mount_bytes j{};
    vexfs_mount_error e{};
    int64_t ino = 0;
    if (vexfs_mount_stat(s, path.c_str(), &j, &e) == VEXFS_MOUNT_OK && j.data) {
        std::string t(static_cast<const char *>(j.data), j.size);
        size_t k = t.find("\"inode\":");
        if (k != std::string::npos) ino = atoll(t.c_str() + k + 8);
    }
    Free(j);
    return ino;
}

}  // namespace

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    if (size > 8192) return 0;
    static const std::string path = fuzz::ScratchPath(".mount.db");
    fuzz::RemoveDb(path);

    vexfs_mount_config config{};
    config.abi_version = VEXFS_RUNTIME_ABI_VERSION;
    config.backend = VEXFS_RUNTIME_BACKEND_SQLITE;
    config.connection = path.c_str();
    config.workspace = "default";
    config.principal = "local";
    config.operation_timeout_ms = 1000;
    vexfs_mount_error e{};
    vexfs_mount_session *s = nullptr;
    if (vexfs_mount_session_open(&config, &s, &e) != VEXFS_MOUNT_OK || !s) {
        fuzz::RemoveDb(path);
        return 0;
    }

    Reader r{data, size};
    std::vector<std::string> handles;
    for (int step = 0; step < 48 && r.n; step++) {
        vexfs_mount_bytes out{};
        int64_t v = 0;
        const std::string rq = "rq-" + std::to_string(step);
        e = {};
        switch (r.u8() % 24) {
        case 0: vexfs_mount_mkdir(s, Path(r).c_str(), &e); break;
        case 1: { std::string p = Path(r); vexfs_mount_create(s, p.c_str(), (r.u8() & 1) ? "dir" : "file", r.u16(), &e); break; }
        case 2: { std::string p = Path(r), d = r.str(); vexfs_mount_write_file(s, p.c_str(), d.data(), d.size(), &v, &e); break; }
        case 3: { std::string p = Path(r); uint64_t off = r.u16(); std::string d = r.str();
                  vexfs_mount_write_file_range(s, p.c_str(), off, d.data(), d.size(), rq.c_str(), "data", &v, &e); break; }
        case 4: { std::string p = Path(r); vexfs_mount_read_file(s, p.c_str(), &out, &e); break; }
        case 5: { std::string p = Path(r); uint64_t off = r.u16(), len = r.u16();
                  vexfs_mount_read_file_range(s, p.c_str(), off, len, &out, &e); break; }
        case 6: vexfs_mount_stat(s, Path(r).c_str(), &out, &e); break;
        case 7: vexfs_mount_list(s, Path(r).c_str(), &out, &e); break;
        case 8: { std::string a = Path(r), b = Path(r); vexfs_mount_rename(s, a.c_str(), b.c_str(), r.u8() & 1, &e); break; }
        case 9: { std::string a = Path(r), b = Path(r); vexfs_mount_move(s, a.c_str(), b.c_str(), &e); break; }
        case 10: { std::string p = Path(r); vexfs_mount_remove(s, p.c_str(), r.u8() & 1, &e); break; }
        case 11: { std::string p = Path(r), t = r.str(); vexfs_mount_symlink(s, p.c_str(), t.data(), t.size(), &e); break; }
        case 12: { std::string a = Path(r), b = Path(r); vexfs_mount_link(s, a.c_str(), b.c_str(), &e); break; }
        case 13: { int64_t ino = InodeOf(s, Path(r)); std::string n = r.str(), val = r.str();
                   vexfs_mount_xattr_set(s, ino, n.c_str(), val.data(), val.size(), r.u8() % 4, &e);
                   vexfs_mount_xattr_get(s, ino, n.c_str(), &out, &e); Free(out);
                   vexfs_mount_xattr_list(s, ino, &out, &e); break; }
        case 14: { int64_t ino = InodeOf(s, Path(r)); std::string j = r.str();
                   vexfs_mount_acl_set(s, ino, j.data(), j.size(), &e);
                   vexfs_mount_acl_get(s, ino, &out, &e); break; }
        case 15: { int64_t ino = InodeOf(s, Path(r)); vexfs_mount_set_mode(s, ino, r.u16(), &e);
                   vexfs_mount_readlink(s, ino, &out, &e); Free(out);
                   vexfs_mount_path_for_inode(s, ino, &out, &e); break; }
        case 16: { int64_t ino = InodeOf(s, Path(r)); std::string d = r.str();
                   vexfs_mount_append_file(s, ino, d.data(), d.size(), &v, &e); break; }
        case 17: { std::string p = Path(r); uint32_t mode = r.u16();
                   if (vexfs_mount_handle_create(s, p.c_str(), mode, rq.c_str(), &out, &e) == VEXFS_MOUNT_OK && out.data)
                       handles.emplace_back(static_cast<const char *>(out.data), out.size);
                   break; }
        case 18: { std::string p = Path(r); const char *fl = (r.u8() & 1) ? "rw" : "r";
                   if (vexfs_mount_handle_open(s, p.c_str(), fl, rq.c_str(), &out, &e) == VEXFS_MOUNT_OK && out.data)
                       handles.emplace_back(static_cast<const char *>(out.data), out.size);
                   break; }
        case 19: if (!handles.empty()) { const std::string &h = handles[r.u8() % handles.size()];
                     uint64_t off = r.u16(); std::string d = r.str();
                     vexfs_mount_handle_stage_write(s, h.c_str(), off, d.data(), d.size(), rq.c_str(), &v, &e); }
                 break;
        case 20: if (!handles.empty()) { const std::string &h = handles[r.u8() % handles.size()];
                     uint64_t off = r.u16(), len = r.u16();
                     vexfs_mount_handle_read(s, h.c_str(), off, len, &out, &e); Free(out);
                     vexfs_mount_handle_truncate(s, h.c_str(), r.u16(), rq.c_str(), &v, &e); }
                 break;
        case 21: if (!handles.empty()) { const std::string &h = handles[r.u8() % handles.size()];
                     int64_t ver = 0;
                     vexfs_mount_handle_publish(s, h.c_str(), r.u8(), "data", rq.c_str(), &ver, &e); }
                 break;
        case 22: if (!handles.empty()) { size_t i = r.u8() % handles.size();
                     vexfs_mount_handle_close(s, handles[i].c_str(), r.u8() & 1, rq.c_str(), &out, &e);
                     handles.erase(handles.begin() + i); }
                 break;
        default: { int64_t pub = 0; vexfs_mount_synchronize(s, rq.c_str(), &pub, &e);
                   vexfs_mount_list_versioned(s, Path(r).c_str(), &out, &e); break; }
        }
        Free(out);
    }
    vexfs_mount_session_close(s);
    fuzz::RemoveDb(path);
    return 0;
}
