// Synthetic process/compilation behavior for the MSVC batch contract only.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#include <windows.h>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <fstream>
#include <string>
int main(int argc, char** argv) {
    const char* selected = std::getenv("CYBERSAND_MSVC_PROTOCOL_CASE");
    const std::string mode = selected ? selected : "";
    char self[MAX_PATH];
    if (!GetModuleFileNameA(nullptr, self, MAX_PATH)) return 8;
    if (std::filesystem::path(self).filename().string() == "cl.exe") {
        std::string output;
        for (int i = 1; i < argc; ++i)
            if (std::string(argv[i]).rfind("/Fe:", 0) == 0) output = std::string(argv[i]).substr(4);
        if (output.empty()) return 9;
        std::ofstream("build/mock_compiler_commands.txt", std::ios::app) << output << "\n";
        if (mode == "compiler-negative") ExitProcess(0xC00000FD);
        std::filesystem::create_directories(std::filesystem::path(output).parent_path());
        if (!CopyFileA(self, output.c_str(), FALSE)) return 8;
        return 0;
    }
    if (mode == "negative") ExitProcess(0xC00000FD);
    if (mode == "positive") return 7;
    std::puts("[pass] synthetic protocol fixture");
    if (mode == "partial") return 0;
    if (mode != "no-oracle")
        std::puts("physical hash oracle: 3 direct World comparisons, 40663 oracle-checked production hashes so far");
    std::puts("1 tests passed");
    if (mode != "no-oracle")
        std::puts("physical hash oracle: 43592 production hashes compared with the per-byte oracle in this run, 0 differences");
    return 0;
}
