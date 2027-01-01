#pragma once

#include <algorithm>
#include <cstdint>
#include <string>
#include <vector>

#if defined(_WIN32)
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <windows.h>
// Windows compatibility macros must not rewrite Godot's near/far identifiers.
#undef near
#undef far
#elif defined(__linux__) && !defined(__EMSCRIPTEN__)
#include <cstdio>
#include <fstream>
#include <set>
#endif

namespace cybersand::host {

// Cores with their own execution units, or 0 where the host does not say.
// Read once per World construction; nothing here changes how threads run.
inline std::uint32_t physical_core_count() {
#if defined(_WIN32)
    DWORD bytes = 0;
    GetLogicalProcessorInformationEx(RelationProcessorCore, nullptr, &bytes);
    if (GetLastError() != ERROR_INSUFFICIENT_BUFFER || bytes == 0) return 0;
    std::vector<std::uint8_t> storage(bytes);
    if (!GetLogicalProcessorInformationEx(RelationProcessorCore,
            reinterpret_cast<PSYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX>(storage.data()), &bytes)) return 0;
    std::uint32_t cores = 0;
    for (DWORD at = 0; at < bytes;) {
        const auto* core = reinterpret_cast<const SYSTEM_LOGICAL_PROCESSOR_INFORMATION_EX*>(storage.data() + at);
        if (core->Size == 0) return 0;
        ++cores;
        at += core->Size;
    }
    return cores;
#elif defined(__linux__) && !defined(__EMSCRIPTEN__)
    // Threads of one core name the same siblings.
    std::set<std::string> cores;
    for (std::uint32_t cpu = 0; cpu < 1024U; ++cpu) {
        // Avoid the newer libstdc++ string replacement ABI in path concatenation.
        char path[96];
        std::snprintf(path, sizeof(path), "/sys/devices/system/cpu/cpu%u/topology/thread_siblings_list",
                      static_cast<unsigned>(cpu));
        std::ifstream list(path);
        std::string siblings;
        if (!std::getline(list, siblings)) {
            if (cpu != 0U) break;
            return 0;
        }
        cores.insert(siblings);
    }
    return static_cast<std::uint32_t>(cores.size());
#else
    return 0;
#endif
}

// Workers for a host with this many logical processors and physical cores
// (0: not reported, taken as two threads a core). Small hosts keep the counts
// they always had. On 6C/12T keep a worker per core: larger pools
// improved rooms but competed with frame work on mixed scenes.
// Above six cores the extra third is an extrapolation, capped at 24.
constexpr std::uint32_t kMaximumAutoWorkers = 24;
constexpr std::uint32_t auto_worker_threads(std::uint32_t logical, std::uint32_t physical) noexcept {
    if (logical < 4U) return 2U;
    if (logical < 12U) return 4U;
    const auto cores = physical == 0U ? logical / 2U : std::clamp(physical, logical / 2U, logical);
    if (cores == 6U) return cores;
    return std::min({cores + cores / 3U, logical - 2U, kMaximumAutoWorkers});
}

}  // namespace cybersand::host
