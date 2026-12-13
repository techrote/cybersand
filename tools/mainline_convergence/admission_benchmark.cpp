// Bounded native-only builder timings. This does not measure graphical admission.
// The Mixed2048 cells reproduce tools/wb800_admission/hash_bench.cpp.
#include "cybersand/prepared_world.hpp"
#include "cybersand/material_rules.hpp"
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

#ifndef CYBERSAND_BENCH_SOURCE
#define CYBERSAND_BENCH_SOURCE "unspecified"
#endif

using namespace cybersand;
using Clock = std::chrono::steady_clock;

static normalization::FinalSetupInput fixture(int side, bool dense) {
    normalization::FinalSetupInput input;
    input.setup.kind = setup::SetupKind::MicroScenario;
    input.setup.definition_schema = 2;
    input.setup.definition_digest.emplace();
    input.setup.domain = {0, 0, static_cast<std::uint32_t>(side), static_cast<std::uint32_t>(side)};
    input.setup.coverage = setup::SetupCoverage::RegisteredDefinitionAndPayload;
    std::vector<Material> map(static_cast<std::size_t>(side) * side, Material::Empty);
    const auto box = [&](int x, int y, int w, int h, Material m) {
        for (int yy = y; yy < y + h; ++yy) for (int xx = x; xx < x + w; ++xx)
            map[static_cast<std::size_t>(yy) * side + xx] = m;
    };
    if (dense) {
        const Material materials[] = {Material::Stone, Material::Sand, Material::Wall, Material::Water};
        for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x)
            if (((x / 97) + (y / 61)) % 5 == 0 || y > side - 348 || x < 40 || x > side - 40)
                map[static_cast<std::size_t>(y) * side + x] = materials[(x / 53 + y / 41) % 4];
    } else if (side == 2048) {
        const auto wall = static_cast<Material>(58);
        box(0, side - 16, side, 16, wall); box(0, 0, 16, side, wall); box(side - 16, 0, 16, side, wall);
        box(32, side - 240, 112, 224, Material::Water); box(160, side - 80, 144, 64, Material::Water);
        box(320, side - 48, side - 336, 32, Material::Water); box(256, side - 112, 8, 96, wall);
        box(112, side - 272, 112, 8, wall); box(768, side - 192, 192, 176, Material::Sand);
        box(1104, side - 256, 16, 240, wall); box(1120, side - 224, 224, 208, Material::Water);
        for (int dy = -40; dy <= 40; ++dy) {
            const int half = static_cast<int>(std::floor(std::sqrt(double(40 * 40 - dy * dy))));
            for (int x = 600 - half; x <= 600 + half; ++x)
                map[static_cast<std::size_t>(900 + dy) * side + x] = Material::Water;
        }
    } else {
        box(0, side - 8, side, 8, Material::Wall);
        box(0, 0, 8, side, Material::Wall); box(side - 8, 0, 8, side, Material::Wall);
        box(8, side / 2, side / 2 - 8, side / 2 - 8, Material::Water);
        box(side / 2, side - 64, side / 4, 56, Material::Sand);
    }
    for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x) {
        const auto material = map[static_cast<std::size_t>(y) * side + x];
        if (material == Material::Empty) continue;
        const auto& descriptor = MaterialRules::descriptor(material);
        input.cells.push_back({x, y, material,
            static_cast<std::uint16_t>(material == Material::Water ? 255U : descriptor.initial_state_a),
            descriptor.initial_state_b, input.ambient_temperature});
    }
    return input;
}

int main(int argc, char** argv) {
    const int samples = argc > 1 ? std::atoi(argv[1]) : 7;
    const int workers = argc > 2 ? std::atoi(argv[2]) : 1;
    if (samples < 1 || samples > 101 || workers < 1 || workers > 16) return 2;
    for (const auto& name : {"mixed2048-current", "mixed2048-wave", "wave512", "dense2048-wave"}) {
        const std::string label(name);
        const int side = label == "wave512" ? 512 : 2048;
        const bool wave = label != "mixed2048-current";
        const auto input = fixture(side, label == "dense2048-wave");
        auto config = std::make_unique<WorldConfig>();
        config->maximum_chunk_count = static_cast<std::size_t>(side / config->chunk_size + 2) *
                                      static_cast<std::size_t>(side / config->chunk_size + 2);
        config->initial_chunk_reserve = std::min(config->initial_chunk_reserve, config->maximum_chunk_count);
        config->active_chunk_capacity = config->maximum_chunk_count;
        config->worker_threads = static_cast<std::uint32_t>(workers);
        config->wave_flow.enabled = wave;
        normalization::PreparationLimits limits;
        limits.maximum_side = static_cast<std::uint32_t>(side);
        limits.maximum_cells = static_cast<std::size_t>(side) * side;
        for (int sample = 0; sample < samples; ++sample) {
            PreparationTiming timing;
            const auto start = Clock::now();
            auto result = std::make_unique<PreparedWorldBuilder::Result>(PreparedWorldBuilder::prepare(
                *config, input, normalization::NormalizationOptIn::None, limits, &timing));
            const auto end = Clock::now();
            const auto* prepared = std::get_if<PreparedWorld>(result.get());
            if (!prepared) {
                const auto& refusal = std::get<ConstructionRefusal>(*result);
                const auto reason = refusal.policy_refusal() ? refusal.policy_refusal()->detail
                                                             : std::string(refusal.failure_detail());
                std::fprintf(stderr, "%s: %s\n", name, reason.c_str());
                return 1;
            }
            const auto physical = prepared->world().physical_state_hash();
            const auto state = prepared->world().state_hash();
            const auto total = std::chrono::duration_cast<std::chrono::microseconds>(end - start).count();
            std::printf("{\"source\":\"%s\",\"fixture\":\"%s\",\"scope\":\"native-builder-only\","
                        "\"workers\":%d,\"sample\":%d,\"cells\":%zu,\"total_us\":%lld,"
                        "\"setup_us\":%lld,\"install_us\":%lld,\"capture_us\":%lld,\"ledger_us\":%lld,"
                        "\"physical_hash\":\"%016llx\",\"state_hash\":\"%016llx\"}\n",
                CYBERSAND_BENCH_SOURCE, name, workers, sample, input.cells.size(),
                static_cast<long long>(total), static_cast<long long>(timing.setup_us),
                static_cast<long long>(timing.install_us), static_cast<long long>(timing.capture_us),
                static_cast<long long>(timing.ledger_us), static_cast<unsigned long long>(physical),
                static_cast<unsigned long long>(state));
            std::fflush(stdout);
        }
    }
}
