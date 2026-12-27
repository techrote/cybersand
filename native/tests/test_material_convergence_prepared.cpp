// Cumulative admission/persistence witness. These explicitly authored tuples
// exercise carrier preservation; unused state bits do not acquire new laws.
#include "cybersand/prepared_world.hpp"
#include "cybersand/megaflora.hpp"
#include "cybersand/precision_storage.hpp"

#include <array>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
namespace mf = megaflora;
namespace norm = normalization;
std::uint64_t checks = 0;

void require(bool ok, const char* reason) {
    ++checks;
    if (!ok) throw std::runtime_error(reason);
}

WorldConfig configuration(unsigned workers) {
    WorldConfig config;
    config.chunk_size = 32;
    config.activity_block_size = config.scheduling_core_size = 16;
    config.worker_threads = workers;
    config.parallel_job_threshold = 1;
    config.maximum_chunk_count = config.active_chunk_capacity = 256;
    config.active_core_capacity = 1024;
    return config;
}

norm::FinalSetupInput fixture() {
    norm::FinalSetupInput input;
    input.setup.seed = 7;
    input.setup.domain = {-96, -64, 256, 128};
    unsigned position = 0;
    for (unsigned id = 0; id < 310; ++id) {
        if (id == 10) continue;
        const int x = -80 + static_cast<int>(position % 28U) * 8;
        const int y = -48 + static_cast<int>(position / 28U) * 8;
        ++position;
        // Independent wall pockets prevent a neighbouring specimen's initial
        // resource/phase from being mistaken for the authored tuple of this ID.
        for (int dy = -1; dy <= 1; ++dy)
            for (int dx = -1; dx <= 1; ++dx)
                if (dx != 0 || dy != 0)
                    input.cells.push_back({x + dx, y + dy, Material::Wall, 0, 0, 200});
        const auto material = static_cast<Material>(id);
        const auto a = material == Material::Empty ? 0U :
            mf::is_flora(material) ? 65535U : material == Material::Water ? 255U : 173U;
        const auto b = material == Material::Empty || material == Material::Water ? 0U :
            mf::is_flora(material) ? mf::encode(mf::Role::Anchor, 4, 3) : 29U;
        input.cells.push_back({x, y, material, static_cast<std::uint16_t>(a),
            static_cast<std::uint8_t>(b), static_cast<std::int16_t>(201 + id)});
    }
    require(position == 309, "fixture did not cover every valid catalogue slot");
    return input;
}

void tuples(const World& world, const norm::FinalSetupInput& input) {
    unsigned botanical = 0, appended = 0;
    for (const auto& cell : input.cells) {
        require(world.stored_material(cell.x, cell.y) == cell.material,
                "prepared/restored material identity changed");
        require(world.stored_state_a(cell.x, cell.y) == cell.state_a &&
                    world.stored_state_b(cell.x, cell.y) == cell.state_b,
                "prepared/restored state register changed");
        require(world.stored_temperature(cell.x, cell.y) == cell.temperature,
                "prepared/restored native temperature changed");
        botanical += mf::is_flora(cell.material);
        appended += static_cast<unsigned>(cell.material) >= 132;
    }
    require(botanical == 31 && appended == 178,
            "fixture lost a botanical or appended material identity");
}

void exact(const World& expected, const World& actual, bool after_native_tick = true) {
    require(!expected.has_failed() && !actual.has_failed(), "native owner failed");
    // The historical legacy hash includes a non-authoritative chunk quiet
    // summary. Fresh inactive chunks start at zero; CYPS reconstruction uses
    // the canonical sleep value. Native finish_tick makes both canonical.
    // Initial persistence binds exact physical state and saved bytes below;
    // every executed tick must additionally retain the full legacy hash.
    if (after_native_tick)
        require(expected.state_hash() == actual.state_hash(), "complete native state changed");
    require(expected.physical_state_hash() == actual.physical_state_hash(),
            "stored tuple/epoch/activity state changed");
    require(expected.quantity_ledger() == actual.quantity_ledger(),
            "native quantity accounting changed");
    require(expected.save_physical_state() == actual.save_physical_state(),
            "supported complete persistence bytes changed");
}

void prepared_and_restored(const norm::FinalSetupInput& input) {
    auto result = std::make_unique<PreparedWorldBuilder::Result>(
        PreparedWorldBuilder::prepare(configuration(1), input, norm::NormalizationOptIn::None));
    if (const auto* refusal = std::get_if<ConstructionRefusal>(result.get())) {
        const auto& policy = refusal->policy_refusal();
        throw std::runtime_error(policy ? policy->detail : "prepared World failed natively");
    }
    auto& prepared = std::get<PreparedWorld>(*result);
    require(!prepared.setup().normalization_receipt().has_value(),
            "ordinary cumulative fixture was silently normalized");
    auto reference = prepared.take_world();
    reference->set_simulation_region(RectI64{-96, -64, 256, 128});
    tuples(*reference, input);
    const auto original = reference->save_physical_state();
    std::vector<std::unique_ptr<World>> restored;
    std::array<unsigned, 4> observed{};
    constexpr std::array<unsigned, 4> workers{1, 2, 4, 6};
    for (auto count : workers) {
        auto world = World::restore_physical_state(configuration(count), original);
        tuples(*world, input);
        exact(*reference, *world, false);
        restored.push_back(std::move(world));
    }
    // Cross literal epoch rollover while restoring each worker owner again at
    // the boundary. The restored owners deliberately have empty derived caches.
    for (unsigned tick = 0; tick < 288; ++tick) {
        const auto expected = reference->tick();
        for (unsigned index = 0; index < restored.size(); ++index) {
            auto& world = restored[index];
            const auto actual = world->tick();
            observed[index] = std::max(observed[index], actual.worker_threads_observed);
            require(expected.tick == actual.tick && expected.visited_cells == actual.visited_cells &&
                        expected.moved_cells == actual.moved_cells &&
                        expected.active_blocks_after == actual.active_blocks_after,
                    "prepared/restored worker trajectory changed");
            exact(*reference, *world);
            if (tick == 254 || tick == 255 || tick == 256) {
                world = World::restore_physical_state(configuration(workers[index]),
                                                       world->save_physical_state());
                exact(*reference, *world);
            }
        }
    }
    for (unsigned index = 0; index < workers.size(); ++index)
        std::cout << "CONVERGENCE_PREPARED workers=" << workers[index]
                  << " observed=" << observed[index]
                  << " state=" << restored[index]->state_hash()
                  << " physical=" << restored[index]->physical_state_hash() << '\n';
}

void refusal_preserves_authority(const norm::FinalSetupInput& input) {
    World live(configuration(1));
    live.set(1, 1, Material::BroadOak);
    const auto retained = live.save_physical_state();
    const auto refused = [&](norm::FinalSetupInput invalid, const char* reason) {
        auto result = PreparedWorldBuilder::prepare(configuration(1), invalid,
                                                     norm::NormalizationOptIn::None);
        require(std::holds_alternative<ConstructionRefusal>(result), reason);
        const auto& refusal = std::get<ConstructionRefusal>(result);
        require(refusal.outcome_kind() == ConstructionOutcomeKind::PolicyOrSetupRefused &&
                    refusal.policy_refusal() &&
                    refusal.policy_refusal()->code == LiquidPolicyRefusalCode::MalformedPolicy,
                "malformed tuple was misclassified as a native failure");
        require(live.save_physical_state() == retained,
                "failed candidate admission changed retained live authority");
    };
    for (unsigned id = 0; id < kMaterialCapacity; ++id) {
        if (valid_material(static_cast<std::uint16_t>(id))) continue;
        auto invalid = input;
        invalid.cells.back().material = static_cast<Material>(id);
        refused(std::move(invalid), "reserved or unassigned material admitted");
    }
    // The high byte belongs to defined provenance or botanical payloads. It
    // cannot silently enlarge an ordinary material's state or a Water policy.
    for (const auto material : {Material::Sand, Material::NanoFeed, Material::NutrientVein}) {
        auto invalid = input;
        invalid.cells.back().material = material;
        invalid.cells.back().state_a = 256;
        refused(std::move(invalid), "ordinary material gained botanical high-byte state");
    }
    auto invalid = input;
    invalid.cells.push_back(invalid.cells.front());
    refused(std::move(invalid), "duplicate authored tuple admitted");
}
} // namespace

int main() {
    try {
        static_assert(sizeof(cybersand::detail::PrecisionStorage) == 8);
        const auto input = fixture();
        prepared_and_restored(input);
        refusal_preserves_authority(input);
        std::cout << "CONVERGENCE_PREPARED PASS checks=" << checks
                  << " slots=310 valid=309 invalid=10 additions=178 species=31 cell_bytes=8\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "CONVERGENCE_PREPARED FAIL checks=" << checks
                  << " reason=" << error.what() << '\n';
        return 1;
    }
}
