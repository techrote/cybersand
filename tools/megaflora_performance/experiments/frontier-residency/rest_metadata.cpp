// Development diagnostic for resident metadata traversal. This synthetic
// workload is not a replacement for any registered material or forest window.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"

#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>

using namespace cybersand;

int main(int argc, char** argv) {
    try {
        if (argc != 4) throw std::invalid_argument("usage: rest_metadata OUTPUT wall|botanical CHUNKS");
        const std::filesystem::path output = argv[1];
        const std::string mode = argv[2];
        std::size_t used = 0;
        const auto count = std::stoul(argv[3], &used);
        if (used != std::string(argv[3]).size() || count < 1 || count > 512 ||
            (mode != "wall" && mode != "botanical")) throw std::invalid_argument("invalid fixture");
        if (std::filesystem::exists(output)) throw std::invalid_argument("output must be new");
        std::filesystem::create_directories(output);

        WorldConfig config;
        config.worker_threads = 1;
        config.sleep_after_quiet_ticks = 90;
        config.maximum_chunk_count = count + 512;
        config.active_chunk_capacity = count + 512;
        config.active_core_capacity = 8192;
        World world(config);
        // Exactly count resident 128-square chunks; at most the admitted
        // 8,388,608 authored cells. Source/write halos are counted separately.
        for (unsigned long i = 0; i < count; ++i) {
            const auto x = static_cast<std::int64_t>(i % 64) * 128;
            const auto y = static_cast<std::int64_t>(i / 64) * 128;
            world.reserve_region({x, y, 128, 128});
            world.set(x + 64, y + 65, Material::Wall);
            if (mode == "botanical" && !world.set_cell_state(x + 64, y + 64,
                    Material::BroadOak, 0,
                    megaflora::encode(megaflora::Role::Anchor, 0, 0)))
                throw std::runtime_error("anchor admission failed");
        }
        const auto reserved_before = world.current_resident_storage_bytes();
        for (unsigned i = 0; i < 512; ++i) (void)world.tick();
        if (world.active_chunk_count() != 0) throw std::runtime_error("fixture did not rest");
        std::ofstream ticks(output / "ticks.csv");
        ticks << "tick,native_ns,wrap,visited,moved,active\n";
        std::uint64_t native_ns = 0;
        constexpr unsigned samples = 16384;
        for (unsigned i = 0; i < samples; ++i) {
            const auto start = std::chrono::steady_clock::now();
            const auto stats = world.tick();
            const auto elapsed = static_cast<std::uint64_t>(
                std::chrono::duration_cast<std::chrono::nanoseconds>(
                    std::chrono::steady_clock::now() - start).count());
            native_ns += elapsed;
            if (stats.visited_cells || stats.moved_cells || stats.active_chunks_after)
                throw std::runtime_error("rest window unexpectedly performed material work");
            ticks << stats.tick << ',' << elapsed << ',' << ((stats.tick - 1) % 255 == 0)
                  << ',' << stats.visited_cells << ',' << stats.moved_cells << ','
                  << stats.active_chunks_after << '\n';
        }
        std::ofstream summary(output / "summary.json");
        summary << "{\"mode\":\"" << mode << "\",\"requested_chunks\":" << count
                << ",\"resident_chunks\":" << world.chunk_count()
                << ",\"resident_cell_bytes\":" << world.resident_cell_bytes()
                << ",\"initial_owned_storage\":" << reserved_before
                << ",\"rested_owned_storage\":" << world.current_resident_storage_bytes()
                << ",\"reservation_estimate\":" << world.current_resident_reservation_bytes()
                << ",\"samples\":" << samples << ",\"native_ns\":" << native_ns
                << ",\"content_hash\":" << world.content_hash()
                << ",\"physical_hash\":" << world.physical_state_hash()
                << ",\"registered_gate\":false}\n";
        if (!ticks || !summary) throw std::runtime_error("output write failed");
        std::cout << "rest metadata diagnostic passed; " << samples << " ticks\n";
    } catch (const std::exception& error) {
        std::cerr << error.what() << '\n';
        return 1;
    }
}
