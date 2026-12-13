#include "cybersand/mechanical_terrain.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <iostream>
#include <map>
#include <memory>
#include <stdexcept>
#include <string>
#include <tuple>
#include <vector>

namespace {
using namespace cybersand;
using Terrain = MechanicalTerrain;
using Tuple = std::tuple<std::uint16_t, std::uint16_t, std::uint8_t, std::int16_t>;
using Inventory = std::map<Tuple, std::uint32_t>;
constexpr RectI64 kBounds{0, 0, 256, 128};
std::uint64_t checks = 0;
std::vector<double> command_usec;
std::uint64_t command_count = 0;
std::uint64_t transfer_count = 0;

void require(bool value, const char* label) {
    ++checks;
    if (!value) throw std::runtime_error(label);
}

std::unique_ptr<World> fresh() {
    WorldConfig config;
    config.worker_threads = 1;
    config.initial_chunk_reserve = 16;
    config.maximum_chunk_count = 16;
    config.active_chunk_capacity = 16;
    config.active_core_capacity = 64;
    auto world = std::make_unique<World>(config);
    world->reserve_temperature_region(kBounds);
    world->configure_transient_obstacles(kBounds);
    world->set_simulation_region(kBounds);
    return world;
}

Tuple tuple(const Terrain::Parcel& parcel) {
    return {static_cast<std::uint16_t>(parcel.material), parcel.state_a,
        parcel.state_b, parcel.temperature};
}

Inventory inventory(const World& world, const Terrain& terrain) {
    Inventory result;
    for (std::int64_t y = 0; y < kBounds.height; ++y)
        for (std::int64_t x = 0; x < kBounds.width; ++x) {
            const auto material = world.stored_material(x, y);
            if (material == Material::Empty || MaterialRules::is_hard_surface(material)) continue;
            ++result[{static_cast<std::uint16_t>(material), world.stored_state_a(x, y),
                world.stored_state_b(x, y), world.stored_temperature(x, y)}];
        }
    for (std::size_t id = 0; id < Terrain::kBuckets; ++id) {
        const auto& cargo = terrain.cargo(id);
        for (std::size_t index = 0; index < cargo.count; ++index)
            ++result[tuple(cargo.cells[index])];
    }
    return result;
}

std::uint64_t total_cargo(const Terrain& terrain) {
    std::uint64_t result = 0;
    for (std::size_t id = 0; id < Terrain::kBuckets; ++id) result += terrain.cargo(id).count;
    return result;
}

Terrain::Command command(Terrain::Kind kind, int x, int y, unsigned bucket = 0) {
    Terrain::Command out;
    out.kind = kind;
    out.x = x;
    out.y = y;
    out.radius = 0;
    out.maximum_cells = 1;
    out.bucket = bucket;
    return out;
}

Terrain::Result apply(Terrain& terrain, World& world, const Terrain::Command& request) {
    const auto started = std::chrono::steady_clock::now();
    const auto result = terrain.apply(world, kBounds, request);
    const auto elapsed = std::chrono::duration<double, std::micro>(
        std::chrono::steady_clock::now() - started).count();
    command_usec.push_back(elapsed);
    ++command_count;
    transfer_count += result.moved + result.collected + result.released;
    require(result.scanned <= 625, "every native command has a bounded spatial scan");
    require(result.moved + result.collected + result.released <= Terrain::kMaximumCells,
        "every native command respects its global transfer ceiling");
    return result;
}

void heterogeneous_reconstruction() {
    auto world = fresh();
    auto terrain = std::make_unique<Terrain>();
    std::vector<Material> species;
    for (std::size_t id = 0; id < kMaterialDefinitions.size(); ++id) {
        const auto material = static_cast<Material>(id);
        if (Terrain::cargo_material(material)) species.push_back(material);
    }
    require(species.size() >= 3, "several genuine powder species admitted");
    for (unsigned index = 0; index < 512; ++index) {
        const auto material = species[index % species.size()];
        const auto x = 16 + static_cast<int>(index % 32);
        const auto y = 16 + static_cast<int>(index / 32);
        const auto a = static_cast<std::uint16_t>((index * 17U) & 255U);
        const auto b = static_cast<std::uint8_t>((index * 29U) & 255U);
        const auto temperature = static_cast<std::int16_t>(
            -18'000 + static_cast<int>(index) * 67);
        require(world->set_cell_state(x, y, material, a, b), "heterogeneous exact tuple authored");
        world->set_temperature(x, y, temperature);
    }
    const auto initial = inventory(*world, *terrain);
    std::uint64_t removed = 0;
    for (unsigned index = 0; index < 512; ++index) {
        const auto result = apply(*terrain, *world, command(Terrain::Kind::Collect,
            16 + static_cast<int>(index % 32), 16 + static_cast<int>(index / 32), index % 8));
        require(result.accepted && result.collected == 1, "real tuple enters its independent bucket");
        removed += result.collected;
        require(total_cargo(*terrain) == removed, "all eight cargo owners preserve exact removal accounting");
        if (index % 64 == 0)
            require(inventory(*world, *terrain) == initial, "all state and heat tuples conserved during loading");
    }
    for (std::size_t id = 0; id < Terrain::kBuckets; ++id)
        require(terrain->cargo(id).count == 64, "independent buckets contain exactly their own load");
    require(inventory(*world, *terrain) == initial, "loaded complete tuple multiset equals original");

    const auto bytes = world->save_physical_state();
    auto candidate_world = World::restore_physical_state(world->config(), bytes);
    auto candidate_cargo = std::make_unique<Terrain>();
    for (std::size_t id = 0; id < Terrain::kBuckets; ++id) {
        const auto& cargo = terrain->cargo(id);
        for (std::size_t index = 0; index < cargo.count; ++index)
            require(candidate_cargo->restore_parcel(id, cargo.cells[index]),
                "fresh cargo owner accepts complete typed native tuples");
    }
    require(inventory(*candidate_world, *candidate_cargo) == initial,
        "fresh native and cargo owners reconstruct exact material, state and temperature");
    require(candidate_world->physical_state_hash() == world->physical_state_hash(),
        "cargo reconstruction does not duplicate or edit saved World authority");
    world = std::move(candidate_world);
    terrain = std::move(candidate_cargo);
    world->configure_transient_obstacles(kBounds);
    world->reserve_temperature_region(kBounds);
    std::uint64_t deposited = 0;
    for (unsigned index = 0; index < 512; ++index) {
        const auto x = 128 + static_cast<int>(index % 32);
        const auto y = 16 + static_cast<int>(index / 32);
        if (index % 37 == 0) {
            require(world->set_transient_obstacle(x, y, 1), "foreign payload mask authored");
            const auto denied = apply(*terrain, *world, command(Terrain::Kind::Release, x, y, index % 8));
            require(denied.released == 0 && denied.blocked == 1, "foreign body prevents cargo deposit");
            require(removed == total_cargo(*terrain) + deposited, "masked deposit cannot lose payload");
            world->clear_transient_obstacles();
        }
        const auto result = apply(*terrain, *world, command(Terrain::Kind::Release, x, y, index % 8));
        require(result.accepted && result.released == 1, "unmasked destination takes native cargo once");
        deposited += result.released;
        require(removed == total_cargo(*terrain) + deposited, "removed equals carried plus deposited throughout unload");
    }
    require(terrain->empty() && removed == deposited, "complete multi-machine load returns to terrain");
    require(inventory(*world, *terrain) == initial,
        "reconstruction and unload preserve every original material/state/thermal tuple");
    std::cout << "MACHINERY_CUSTODY species=" << species.size()
              << " parcels=" << removed << " buckets=8 thermal_min=-18000 thermal_max=16237"
              << " exact_multiset=1\n";
}

void bounded_pushes_and_impenetrable_paths() {
    constexpr std::array<std::pair<int, int>, 8> directions{{
        {1, 0}, {-1, 0}, {0, 1}, {0, -1}, {1, 1}, {1, -1}, {-1, 1}, {-1, -1}}};
    for (const auto& [dx, dy] : directions) {
        auto world = fresh();
        auto terrain = std::make_unique<Terrain>();
        for (int y = 46; y <= 54; ++y) for (int x = 46; x <= 54; ++x) {
            require(world->set_cell_state(x, y, Material::Sand,
                static_cast<std::uint16_t>((x + y * 3) & 255), static_cast<std::uint8_t>(x)),
                "directional witness tuple authored");
            world->set_temperature(x, y, static_cast<std::int16_t>(x * 71 - y * 33));
        }
        const auto initial = inventory(*world, *terrain);
        auto push = command(Terrain::Kind::Push, 50, 50);
        push.radius = 6;
        push.reach = 12;
        push.maximum_cells = 64;
        push.dx = dx;
        push.dy = dy;
        for (unsigned pass = 0; pass < 12; ++pass) {
            const auto result = apply(*terrain, *world, push);
            require(result.accepted, "finite direction admitted");
            require(inventory(*world, *terrain) == initial, "bulk pushing preserves independent exact inventory");
        }
        require(terrain->empty(), "blade pushing creates no concealed cargo owner");
    }
    auto world = fresh();
    auto terrain = std::make_unique<Terrain>();
    require(world->set_cell_state(40, 40, Material::Sand, 91, 73), "occlusion source authored");
    world->set_temperature(40, 40, -32'768);
    const auto initial = inventory(*world, *terrain);
    for (const auto& [dx, dy] : directions) {
        auto push = command(Terrain::Kind::Push, 40, 40);
        push.dx = dx;
        push.dy = dy;
        push.reach = 12;
        world->set(40 + dx, 40 + dy, Material::Wall);
        require(apply(*terrain, *world, push).moved == 0, "hard path cannot be crossed");
        world->set(40 + dx, 40 + dy, Material::Empty);
        if (dx != 0 && dy != 0) {
            world->set(40 + dx, 40, Material::Wall);
            require(apply(*terrain, *world, push).moved == 0, "diagonal wall corner cannot be crossed");
            world->set(40 + dx, 40, Material::Empty);
        }
        require(inventory(*world, *terrain) == initial, "blocked path leaves exact source state untouched");
    }
}

void failure_and_capacity_are_non_destructive() {
    auto world = fresh();
    auto terrain = std::make_unique<Terrain>();
    for (int y = 20; y < 45; ++y) for (int x = 20; x < 90; ++x)
        world->set(x, y, (x & 1) != 0 ? Material::Sand : Material::Salt);
    const auto initial = inventory(*world, *terrain);
    for (unsigned index = 0; index < 12; ++index) {
        auto collect = command(Terrain::Kind::Collect, index < 6 ? 32 : 72, 32);
        collect.radius = 12;
        collect.maximum_cells = 64;
        (void)apply(*terrain, *world, collect);
    }
    require(terrain->cargo(0).count == 512, "bucket reaches exact native capacity");
    require(inventory(*world, *terrain) == initial, "full bucket never destroys excess terrain");
    const auto physical_before = world->physical_state_hash();
    auto malformed = command(Terrain::Kind::Collect, 32, 32);
    malformed.maximum_cells = 65;
    require(!apply(*terrain, *world, malformed).accepted, "oversized transfer refused");
    malformed.maximum_cells = 1;
    malformed.radius = 13;
    require(!apply(*terrain, *world, malformed).accepted, "oversized footprint refused");
    malformed.radius = 0;
    malformed.bucket = 8;
    require(!apply(*terrain, *world, malformed).accepted, "foreign cargo slot refused");
    require(world->physical_state_hash() == physical_before, "invalid commands preserve physical World identity");
    require(inventory(*world, *terrain) == initial, "invalid commands preserve material and cargo identity");
    world->quarantine_external_coupling();
    const auto after_failure = apply(*terrain, *world, command(Terrain::Kind::Release, 180, 40));
    require(!after_failure.accepted && std::string(after_failure.reason) == "world_failed",
        "failed owner refuses release instead of pretending material was deposited");
    require(terrain->cargo(0).count == 512, "quarantine retains captured native material");
}

void lifecycle_soak() {
    std::uint64_t ticks = 0;
    std::uint64_t moves = 0;
    for (unsigned lifetime = 0; lifetime < 24; ++lifetime) {
        auto world = fresh();
        auto terrain = std::make_unique<Terrain>();
        for (int x = 1; x < 255; ++x) world->set(x, 120, Material::Wall);
        for (int y = 0; y < 120; ++y) {
            world->set(1, y, Material::Wall);
            world->set(254, y, Material::Wall);
        }
        for (int y = 80; y < 90; ++y)
            for (int x = 64; x < 96; ++x) world->set(x, y, Material::Sand);
        for (unsigned step = 0; step < 100; ++step) {
            if (step % 5 == 0) {
                auto collect = command(Terrain::Kind::Collect, 80, step < 35 ? 90 : 117,
                    lifetime % 8);
                collect.radius = 4;
                collect.maximum_cells = 8;
                moves += apply(*terrain, *world, collect).collected;
                auto release = command(Terrain::Kind::Release, 130, 70, lifetime % 8);
                release.radius = 4;
                release.maximum_cells = 8;
                moves += apply(*terrain, *world, release).released;
            }
            (void)world->tick();
            ++ticks;
            require(!world->has_failed(), "native material/cargo lifetime remains healthy");
        }
        std::uint64_t cells = total_cargo(*terrain);
        for (std::int64_t y = 0; y < kBounds.height; ++y)
            for (std::int64_t x = 0; x < kBounds.width; ++x)
                cells += world->stored_material(x, y) == Material::Sand;
        require(cells == 320, "each completed lifetime accounts for all sand in World plus cargo");
    }
    require(ticks == 2400 && moves > 0, "soak performs actual simulation and custody work");
    std::cout << "MACHINERY_LIFETIMES owners=24 native_ticks=" << ticks
              << " material_transfers=" << moves << " zero_unaccounted_grains=1\n";
}

double percentile(double rank) {
    const auto index = static_cast<std::size_t>(std::ceil(rank * static_cast<double>(command_usec.size())));
    return command_usec[std::min(command_usec.size() - 1, index == 0 ? 0 : index - 1)];
}
}

int main() {
    try {
        heterogeneous_reconstruction();
        bounded_pushes_and_impenetrable_paths();
        failure_and_capacity_are_non_destructive();
        lifecycle_soak();
        std::sort(command_usec.begin(), command_usec.end());
        std::cout << "MACHINERY_EXCAVATION_NATIVE_RESULT {\"suite\":\"machinery-excavation-native-v1\","
                  << "\"checks\":" << checks << ",\"failures\":[],\"native_commands\":" << command_count
                  << ",\"transfers\":" << transfer_count << ",\"p50_usec\":" << percentile(0.50)
                  << ",\"p95_usec\":" << percentile(0.95) << ",\"p99_usec\":" << percentile(0.99)
                  << ",\"max_usec\":" << command_usec.back()
                  << ",\"timing_scope\":\"native transfer only; no Rapier solver timing\","
                  << "\"owner_physically_qualified\":false}\n";
        return 0;
    } catch (const std::exception& error) {
        std::cerr << "MACHINERY_EXCAVATION_NATIVE_FAIL checks=" << checks
                  << " reason=" << error.what() << '\n';
        return 1;
    }
}
