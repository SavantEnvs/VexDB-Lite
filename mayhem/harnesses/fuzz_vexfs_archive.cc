// A `.vexfs` archive package (what `vexdb fs archive verify` / `vexdb fs import` read): the input is
// written to a file, verified with vexfs_cli::VerifyArchive, then imported into a fresh database
// with vexfs_cli::ImportArchive. Both report a bad package by throwing std::exception.
#include <exception>

#include "fuzz_common.h"
#include "vexfs_archive.h"

extern "C" int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size) {
    static const std::string pkg = fuzz::ScratchPath(".vexfs");
    static const std::string dbp = fuzz::ScratchPath("_import.db");
    fuzz::RemoveDb(pkg);
    fuzz::RemoveDb(dbp);
    if (!fuzz::WriteFile(pkg, data, size)) return 0;
    try {
        vexfs_cli::VerifyArchive(pkg);
    } catch (const std::exception &) {
    }
    try {
        vexfs_cli::ImportArchive(dbp, "w", pkg);
    } catch (const std::exception &) {
    }
    fuzz::RemoveDb(pkg);
    fuzz::RemoveDb(dbp);
    return 0;
}
