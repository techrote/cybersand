#include "cybersand/object_shard_coordinator.hpp"
#include "cybersand/object_shard_microfragment.hpp"
#include "cybersand/object_shard_m4_mutable_adapter.hpp"
#include "cybersand/object_shard_contact.hpp"
#include "cybersand/object_shard_native_contact.hpp"
#include "cybersand/object_shard_mutation.hpp"
#include "cybersand/material_lifecycle.hpp"
#include "cybersand/megaflora.hpp"
#include "../../tools/objectshard_m5/native_debris/world_lane.hpp"

#include <algorithm>
#include <memory>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <limits>
#include <stdexcept>
#include <string_view>
#include <vector>
#include <thread>

// Test-only friend seam. These mutations execute real World APIs while command
// admission is paused, modelling an erroneous/stale external owner. Production
// callers have no mutable World access through Coordinator.
namespace cybersand::object_shard {
struct MutationJournalTestAccess {
    static void generations(MutationJournal& journal,std::uint64_t material,std::uint64_t topology) {
        journal.revision_=material;journal.topology_revision_=topology;
    }
};
struct CoordinatorTestAccess {
    static void force_support_reaction_mode_for_desync_test(Coordinator& c,std::uint8_t mode) {
        c.support_reaction_mode_=mode;
    }
    static std::uint64_t micro_domain_scans(const Coordinator& c) { return c.micro_domain_full_scans_; }
    static std::uint64_t micro_domain_hits(const Coordinator& c) { return c.micro_domain_cache_hits_; }
    static Bounds acid_scan_bounds(const Coordinator& coordinator) { return coordinator.acid_scan_bounds(); }
    static World& world(Coordinator& coordinator) { return *coordinator.world_; }
    static Registry& registry(Coordinator& coordinator) { return coordinator.registry_; }
    static BodyView* body(Coordinator& coordinator,Handle handle) { return coordinator.body(handle); }
    static RestCertificate& rest_certificate(Coordinator& coordinator,std::size_t i) { return coordinator.rest_certificates_[i]; }
    static std::span<const Exposure> exposures(const Coordinator& coordinator) { return coordinator.exposures_; }
    static std::uint64_t next_exposure(const Coordinator& coordinator) { return coordinator.next_exposure_; }
    static auto remove_exposure_capacity(Coordinator& coordinator) {
        decltype(coordinator.exposures_) previous;
        previous.swap(coordinator.exposures_);return previous;
    }
    static std::size_t ingress_fences(const Coordinator& coordinator) { return coordinator.ingress_fences_.size(); }
    static bool pocket_fenced(const Coordinator& coordinator,Handle handle,std::uint32_t cell) {
        return coordinator.pocket_fenced(handle,cell);
    }
    static void remove_ingress_history_capacity(Coordinator& coordinator) {
        decltype(coordinator.ingress_fences_) empty;
        coordinator.ingress_fences_.swap(empty);
    }
    static auto restrict_ingress_history_capacity(Coordinator& coordinator) {
        auto bounded=coordinator.ingress_fences_;
        bounded.swap(coordinator.ingress_fences_);return bounded;
    }
    template<class T> static void restore_ingress_history_capacity(Coordinator& coordinator,T& previous) {
        coordinator.ingress_fences_.swap(previous);
    }
    static auto remove_relocation_capacity(Coordinator& coordinator) {
        decltype(coordinator.relocations_) previous;
        previous.swap(coordinator.relocations_);
        return previous;
    }
    static auto remove_shard_occupancy_capacity(Coordinator& coordinator) {
        decltype(coordinator.shard_occupancy_) previous;
        previous.swap(coordinator.shard_occupancy_);return previous;
    }
    template<class T> static void restore_shard_occupancy_capacity(Coordinator& coordinator,T& previous) {
        coordinator.shard_occupancy_.swap(previous);
    }
    static World::TransientCompositionReceipt composition(const Coordinator& coordinator) {
        return coordinator.accepted_composition_;
    }
    static void force_dense_overlap_scratch(Coordinator& coordinator) {
        coordinator.reserved_destinations_dense_=true;
        coordinator.ingress_exclusion_dense_=true;
    }
    static void remove_overlap_scratch_tracking_capacity(Coordinator& coordinator) {
        decltype(coordinator.reserved_destination_indices_) reserved;
        decltype(coordinator.ingress_exclusion_indices_) ingress;
        coordinator.reserved_destination_indices_.swap(reserved);
        coordinator.ingress_exclusion_indices_.swap(ingress);
    }
    template<class T> static void restore_relocation_capacity(Coordinator& coordinator, T& previous) {
        coordinator.relocations_.swap(previous);
    }
};
}

namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
std::uint64_t checks{}, failures{};
void check(bool pass, const char* description, int line) {
    ++checks;
    if (!pass) { ++failures; std::fprintf(stderr, "FAIL %d: %s\n", line, description); }
}
#define CHECK(expression) check((expression), #expression, __LINE__)

Payload empty() { return {Material::Empty, 0, 0, 200}; }
Config small_config() {
    Config config;
    config.scenario = 0;
    config.world_bounds = {0, 0, 128, 96};
    return config;
}
void make_supported(Coordinator& coordinator, std::int64_t x = 30, std::int64_t y = 30,
        Material material = Material::Wood, std::uint8_t burn = 0) {
    for (int row = 0; row < 3; ++row) for (int column = 0; column < 3; ++column)
        CHECK(coordinator.edit(x + column, y + row,
            {material, static_cast<std::uint16_t>(170 + row * 3 + column), burn,
             static_cast<std::int16_t>(400 + row * 3 + column)}).outcome == Outcome::Accepted);
    for (int column = 0; column < 3; ++column)
        CHECK(coordinator.edit(x + column, y + 3, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
}
void erase_support(Coordinator& coordinator, std::int64_t x = 30, std::int64_t y = 30) {
    for (int column = 0; column < 3; ++column)
        CHECK(coordinator.edit(x + column, y + 3, empty()).outcome == Outcome::Accepted);
}
Result discover(Coordinator& coordinator) {
    Result result;
    // Initial discovery and a deliberately tiny budget can span many calls.
    // This is a work limit per call, never an implicit component-size limit.
    const auto maximum_attempts = 3 * coordinator.config().world_bounds.area() /
        coordinator.config().discovery_budget + 128;
    for (unsigned attempt = 0; attempt < maximum_attempts; ++attempt) {
        result = coordinator.prepare_next();
        if (result.outcome == Outcome::Accepted) return result;
        if (result.outcome != Outcome::Busy && result.outcome != Outcome::Anchored) break;
    }
    std::fprintf(stderr, "Discovery result: %s (%s)\n", outcome_name(result.outcome), result.detail);
    return result;
}
Acknowledgement ack_for(Coordinator& coordinator, AckKind kind) {
    const auto snapshot = coordinator.snapshot();
    const auto& promotion = snapshot.promotion;
    const auto* shard = coordinator.registry().find(promotion.shard);
    CHECK(promotion.present && shard != nullptr);
    if (!shard) return {};
    const auto& geometry = shard->geometry();
    return {promotion.shard, promotion.transaction, promotion.shard.generation,
        promotion.payload_digest, geometry.revision, geometry.mask_digest,
        geometry.shape_digest, kind, kind == AckKind::TerrainInstalled ? promotion.terrain : std::span<const TerrainReceipt>{}};
}
bool activate(Coordinator& coordinator, Handle expected) {
    for (const auto kind : {AckKind::PhysicsReserved, AckKind::TerrainInstalled, AckKind::BodyActivated}) {
        const auto ack = ack_for(coordinator, kind);
        CHECK(ack.shard == expected);
        const auto result = coordinator.acknowledge(ack);
        CHECK(result.outcome == Outcome::Accepted);
        if (result.outcome != Outcome::Accepted) return false;
    }
    CHECK(!coordinator.paused());
    const auto* shard = coordinator.registry().find(expected);
    CHECK(shard != nullptr && shard->phase() == Phase::Active && shard->owns_inventory());
    return shard != nullptr && shard->phase() == Phase::Active;
}
std::vector<PoseSample> next_poses(Coordinator& coordinator) {
    std::vector<PoseSample> poses;
    for (const auto& body : coordinator.snapshot().bodies) if (body.has_body) {
        poses.push_back(body.pose);
        ++poses.back().pose_serial;
    }
    return poses;
}
std::uint64_t world_population(Coordinator& coordinator, Material material) {
    return coordinator.world().quantity_ledger().material_cells[static_cast<std::uint8_t>(material)];
}
std::uint64_t owned_population(Coordinator& coordinator, Material material) {
    auto count = world_population(coordinator, material);
    for (const auto& shard : coordinator.registry().shards()) if (shard.owns_inventory())
        for (std::size_t at = 0; at < shard.area(); ++at)
            count += shard.occupied(at) && shard.payload(at).material == material;
    for (const auto& atom:coordinator.registry().fragment_hold().inventory())
        count+=atom.payload.material==material;
    for (const auto& micro:coordinator.registry().microfragments()) for (const auto& atom:micro.inventory())
        count+=atom.payload.material==material;
    return count;
}
void check_population_balance(Coordinator& coordinator) {
    const auto& accounting = coordinator.accounting();
    auto actual = coordinator.world().quantity_ledger().material_cells;
    for (const auto& shard : coordinator.registry().shards()) if (shard.owns_inventory())
        for (std::size_t at = 0; at < shard.area(); ++at) if (shard.occupied(at))
            ++actual[static_cast<std::uint8_t>(shard.payload(at).material)];
    for (const auto& atom:coordinator.registry().fragment_hold().inventory())
        ++actual[static_cast<std::uint8_t>(atom.payload.material)];
    for (const auto& micro:coordinator.registry().microfragments()) for (const auto& atom:micro.inventory())
        ++actual[static_cast<std::uint8_t>(atom.payload.material)];
    bool balanced = true;
    for (std::size_t index = 1; index < kQuantityMaterialSlots; ++index) {
        const auto expected = static_cast<std::int64_t>(accounting.setup_created[index]) +
            static_cast<std::int64_t>(accounting.authored_created[index]) -
            static_cast<std::int64_t>(accounting.authored_destroyed[index]) +
            accounting.world_tick_delta[index] + static_cast<std::int64_t>(accounting.created[index]) -
            static_cast<std::int64_t>(accounting.destroyed[index]) -
            static_cast<std::int64_t>(accounting.expired[index]) -
            static_cast<std::int64_t>(accounting.reset_disposed[index]);
        if (static_cast<std::int64_t>(actual[index]) != expected) {
            balanced = false;
            std::fprintf(stderr, "Population imbalance material %zu: actual %llu, accounted %lld\n", index,
                static_cast<unsigned long long>(actual[index]), static_cast<long long>(expected));
        }
    }
    CHECK(balanced);
}
Acknowledgement geometry_ack(Coordinator& coordinator, Handle handle, AckKind kind = AckKind::GeometryInstalled) {
    const auto* shard = coordinator.registry().find(handle);
    CHECK(shard != nullptr);
    for (const auto& body : coordinator.snapshot().bodies) if (body.shard == handle) {
        const auto& geometry = shard->geometry();
        return {handle, body.transaction, body.body_generation, shard->payload_digest(),
            geometry.revision, geometry.mask_digest, geometry.shape_digest, kind, {}};
    }
    CHECK(false);
    return {};
}
void install_geometry(Coordinator& coordinator) {
    std::vector<Handle> pending;
    for (const auto& body : coordinator.snapshot().bodies)
        if (body.geometry_pending) pending.push_back(body.shard);
    for (const auto handle : pending) {
        const auto* shard = coordinator.registry().find(handle);
        CHECK(shard != nullptr);
        const auto kind = shard->counts().structural == 0 ? AckKind::BodyRetired : AckKind::GeometryInstalled;
        CHECK(coordinator.acknowledge(geometry_ack(coordinator, handle, kind)).outcome == Outcome::Accepted);
    }
}
void sleeping_step(Coordinator& coordinator) {
    auto poses = next_poses(coordinator);
    for (auto& pose : poses) pose.sleeping = true;
    CHECK(coordinator.step(poses).outcome == Outcome::Accepted);
    install_geometry(coordinator);
}
TransferRequest transfer_request(Coordinator& coordinator, Handle handle, std::uint32_t cell,
        std::int64_t world_x, std::int64_t world_y, Payload expected) {
    const auto* shard = coordinator.registry().find(handle);
    CHECK(shard != nullptr && cell < shard->area());
    for (const auto& body : coordinator.snapshot().bodies) if (body.shard == handle) {
        TransferRequest request{handle, coordinator.next_transaction(), body.body_generation,
            shard->geometry().revision, body.pose.pose_serial, cell, shard->schedule(cell).incarnation,
            world_x, world_y, expected};
        request.world_witness = coordinator.world_witness(world_x, world_y);
        return request;
    }
    CHECK(false);
    return {};
}
Handle single_wood(Coordinator& coordinator, int x, int y, std::uint8_t burn) {
    CHECK(coordinator.edit(x, y, {Material::Wood, 77, burn, 510}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(x, y + 1, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(x, y + 1, empty()).outcome == Outcome::Accepted);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome == Outcome::Accepted) CHECK(activate(coordinator, prepared.shard));
    return prepared.shard;
}
Handle open_pocket(Coordinator& coordinator, int clear_width = 1, int center = 31) {
    const int left = center - clear_width / 2 - 1, right = left + clear_width + 1;
    for (int x : {left, right})
        CHECK(coordinator.edit(x, 31, {Material::Wood, 0, 0, 200}).outcome == Outcome::Accepted);
    for (int x = left; x <= right; ++x)
        CHECK(coordinator.edit(x, 32, {Material::Wood, 0, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(center, 33, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(center, 33, empty()).outcome == Outcome::Accepted);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome == Outcome::Accepted) CHECK(activate(coordinator, prepared.shard));
    return prepared.shard;
}

void finite_coordinate_configuration() {
    for (const auto value : {std::numeric_limits<std::int64_t>::min(),
                            std::numeric_limits<std::int64_t>::max(),
                            std::int64_t{-262145}, std::int64_t{262144}}) {
        for (const bool x_axis : {true, false}) {
            auto config = small_config();
            if (x_axis) config.world_bounds.x = value;
            else config.world_bounds.y = value;
            bool refused = false;
            try { Coordinator coordinator(config); }
            catch (const std::invalid_argument&) { refused = true; }
            CHECK(refused);
        }
    }
    for (const bool negative : {false, true}) {
        auto config = small_config();
        config.world_bounds.x = negative ? -262144 : 262144 - config.world_bounds.width;
        config.world_bounds.y = negative ? -262144 : 262144 - config.world_bounds.height;
        Coordinator coordinator(config);
        CHECK(coordinator.step().outcome == Outcome::Accepted);
        CHECK(!coordinator.world().has_failed());
    }
}

void ordinary_support_loss_and_exact_capture() {
    auto config = small_config(); config.world_bounds = {-64, -64, 128, 128};
    Coordinator coordinator(config);
    make_supported(coordinator, -1, -1);
    for (unsigned i = 0; i < 16; ++i) {
        const auto anchored = coordinator.prepare_next();
        CHECK(anchored.outcome == Outcome::Busy || anchored.outcome == Outcome::Anchored);
        CHECK(!coordinator.snapshot().promotion.present);
    }
    erase_support(coordinator, -1, -1);
    const auto before = coordinator.world().quantity_ledger();
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(coordinator.paused());
    const auto* shard = coordinator.registry().find(prepared.shard);
    CHECK(shard && !shard->owns_inventory());
    CHECK(coordinator.registry().inventory_counts().total() == 0);
    CHECK(shard->counts().structural == 9);
    CHECK(shard->geometry().shapes.size() == 1);
    const auto bounds = shard->bounds();
    CHECK(bounds.x == -2 && bounds.y == -2 && bounds.width == 5 && bounds.height == 5);
    std::array<Payload, 9> expected{};
    for (int y = 0; y < 3; ++y) for (int x = 0; x < 3; ++x) {
        const auto index = static_cast<std::size_t>(y * 3 + x);
        expected[index] = coordinator.inspect_world(x - 1, y - 1);
        CHECK(shard->payload(static_cast<std::size_t>(y + 1) * 5 + x + 1) == expected[index]);
    }
    CHECK(coordinator.edit(70, 70, empty()).outcome == Outcome::Fenced);
    const auto tick = coordinator.world().completed_tick_index();
    CHECK(coordinator.step().outcome == Outcome::Fenced);
    CHECK(coordinator.world().completed_tick_index() == tick);
    if (!activate(coordinator, prepared.shard)) return;
    CHECK(coordinator.registry().inventory_counts().structural == 9);
    CHECK(world_population(coordinator, Material::Wood) == 0);
    const auto after = coordinator.world().quantity_ledger();
    CHECK(after.water_visible == before.water_visible && after.water_overfill == before.water_overfill);
    CHECK(after.kinds == before.kinds); // Non-Water ownership transfer is not a Water sink.
    CHECK(coordinator.accounting().promoted[static_cast<std::uint8_t>(Material::Wood)] == 9);
    for (int y = 0; y < 3; ++y) for (int x = 0; x < 3; ++x) {
        CHECK(coordinator.inspect_world(x - 1, y - 1).material == Material::Empty);
        CHECK(coordinator.world().transient_obstacle_at(x - 1, y - 1) != 0);
        CHECK(shard->payload(static_cast<std::size_t>(y + 1) * 5 + x + 1) == expected[static_cast<std::size_t>(y * 3 + x)]);
    }
    auto poses = next_poses(coordinator);
    CHECK(poses.size() == 1);
    poses[0].x += 0.25; poses[0].rotation += 0.01;
    CHECK(coordinator.step(poses).outcome == Outcome::Accepted);
    CHECK(coordinator.world().completed_tick_index() == tick + 1);
    CHECK(shard->bounds() == bounds);
    CHECK(shard->counts().structural == 9);
}

void state_temperature_and_aba_refuse() {
    for (unsigned mutation = 0; mutation < 5; ++mutation) {
        Coordinator coordinator(small_config());
        make_supported(coordinator); erase_support(coordinator);
        const auto prepared = discover(coordinator);
        CHECK(prepared.outcome == Outcome::Accepted);
        if (prepared.outcome != Outcome::Accepted) continue;
        const auto original = coordinator.inspect_world(31, 31);
        auto& world = CoordinatorTestAccess::world(coordinator);
        if (mutation == 0) CHECK(world.set_cell_state(31, 31, Material::Wood, original.state_a + 1, original.state_b));
        if (mutation == 1) CHECK(world.set_cell_state(31, 31, Material::Wood, original.state_a, 3));
        if (mutation == 2) world.set_temperature(31, 31, original.temperature + 1);
        if (mutation == 3) {
            CHECK(world.set_cell_state(31, 31, Material::RedBrick, 0, 0));
            CHECK(world.set_cell_state(31, 31, Material::Wood, original.state_a, original.state_b));
            CHECK(coordinator.inspect_world(31, 31) == original);
        }
        if (mutation == 4) {
            world.set_temperature(31, 31, original.temperature + 1);
            world.set_temperature(31, 31, original.temperature);
            CHECK(coordinator.inspect_world(31, 31) == original);
        }
        const auto refused = coordinator.acknowledge(ack_for(coordinator, AckKind::PhysicsReserved));
        CHECK(refused.outcome == Outcome::Stale);
        CHECK(coordinator.registry().inventory_counts().total() == 0);
        CHECK(world_population(coordinator, Material::Wood) == 9);
        CHECK(coordinator.cancel(prepared.transaction).outcome == Outcome::Cancelled);
        CHECK(!coordinator.paused());
    }
}

void pending_event_and_malformed_receipts() {
    Coordinator coordinator(small_config());
    make_supported(coordinator); erase_support(coordinator);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    const auto valid = ack_for(coordinator, AckKind::PhysicsReserved);
    auto wrong = valid; wrong.kind = static_cast<AckKind>(255);
    CHECK(coordinator.acknowledge(wrong).outcome == Outcome::Invalid);
    wrong = valid; ++wrong.shard.generation;
    CHECK(coordinator.acknowledge(wrong).outcome == Outcome::Stale);
    wrong = valid; ++wrong.body_generation;
    CHECK(coordinator.acknowledge(wrong).outcome == Outcome::Stale);
    wrong = valid; ++wrong.payload_digest;
    CHECK(coordinator.acknowledge(wrong).outcome == Outcome::Stale);
    wrong = valid; ++wrong.shape_digest;
    CHECK(coordinator.acknowledge(wrong).outcome == Outcome::Stale);
    CHECK(coordinator.acknowledge(ack_for(coordinator, AckKind::BodyActivated)).outcome == Outcome::Stale);
    CHECK(coordinator.acknowledge(ack_for(coordinator, AckKind::TerrainInstalled)).outcome == Outcome::Stale);
    CHECK(CoordinatorTestAccess::world(coordinator).queue_explosion(31, 31, 2));
    CHECK(coordinator.acknowledge(valid).outcome == Outcome::Stale);
    CHECK(world_population(coordinator, Material::Wood) == 9);
    CHECK(coordinator.registry().inventory_counts().total() == 0);
    CHECK(coordinator.cancel(prepared.transaction).outcome == Outcome::Cancelled);

    Coordinator before_prepare(small_config());
    make_supported(before_prepare); erase_support(before_prepare);
    CHECK(CoordinatorTestAccess::world(before_prepare).queue_explosion(31, 31, 2));
    const auto event_refusal = discover(before_prepare);
    CHECK(event_refusal.outcome == Outcome::PendingEvent);
    CHECK(world_population(before_prepare, Material::Wood) == 9);
    CHECK(before_prepare.registry().inventory_counts().total() == 0);
}

void installed_receipts_and_chemistry_fence() {
    Coordinator coordinator(small_config());
    make_supported(coordinator, 30, 30, Material::Wood, 39); erase_support(coordinator);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    const auto reservation = ack_for(coordinator, AckKind::PhysicsReserved);
    CHECK(coordinator.acknowledge(reservation).outcome == Outcome::Accepted);
    auto* shard = coordinator.registry().find(prepared.shard);
    CHECK(shard->phase() == Phase::CommittedInactive);
    const auto digest = shard->payload_digest();
    const auto tick = coordinator.world().completed_tick_index();
    for (unsigned delay = 0; delay < 8; ++delay) CHECK(coordinator.step().outcome == Outcome::Fenced);
    CHECK(shard->payload_digest() == digest && coordinator.world().completed_tick_index() == tick);
    CHECK(coordinator.acknowledge(reservation).outcome == Outcome::Accepted);
    CHECK(coordinator.registry().inventory_counts().structural == 9);
    CHECK(coordinator.accounting().promoted[static_cast<std::uint8_t>(Material::Wood)] == 9);
    CHECK(coordinator.acknowledge(ack_for(coordinator, AckKind::BodyActivated)).outcome == Outcome::Stale);
    auto terrain = ack_for(coordinator, AckKind::TerrainInstalled);
    std::vector<TerrainReceipt> corrupted(terrain.terrain.begin(), terrain.terrain.end());
    CHECK(!corrupted.empty());
    ++corrupted[0].digest;
    auto wrong = terrain; wrong.terrain = corrupted;
    CHECK(coordinator.acknowledge(wrong).outcome == Outcome::Stale);
    wrong = terrain; wrong.terrain = {};
    CHECK(coordinator.acknowledge(wrong).outcome == Outcome::Stale);
    CHECK(shard->phase() == Phase::CommittedInactive);
    terrain = ack_for(coordinator, AckKind::TerrainInstalled);
    CHECK(coordinator.acknowledge(terrain).outcome == Outcome::Accepted);
    CHECK(shard->phase() == Phase::ReadyToActivate);
    CHECK(!shard->chemistry_allowed());
    CHECK(coordinator.world().transient_obstacle_at(31, 31) != 0); // Applied mask, not queued receipt.
    CHECK(coordinator.step().outcome == Outcome::Fenced);
    CHECK(shard->payload_digest() == digest);
    const auto activation = ack_for(coordinator, AckKind::BodyActivated);
    CHECK(coordinator.acknowledge(activation).outcome == Outcome::Accepted);
    CHECK(shard->phase() == Phase::Active && shard->chemistry_allowed());
    CHECK(coordinator.acknowledge(activation).outcome == Outcome::Accepted);
    CHECK(coordinator.acknowledge(reservation).outcome == Outcome::Accepted);
    CHECK(coordinator.registry().inventory_counts().structural == 9);
    auto stale = activation; ++stale.geometry_revision;
    CHECK(coordinator.acknowledge(stale).outcome != Outcome::Accepted);
}

void cancellation_reset_and_old_control() {
    Coordinator coordinator(small_config());
    make_supported(coordinator); erase_support(coordinator);
    auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    const auto before = coordinator.inspect_world(31, 31);
    const auto old_ack = ack_for(coordinator, AckKind::PhysicsReserved);
    CHECK(coordinator.cancel(prepared.transaction).outcome == Outcome::Cancelled);
    CHECK(coordinator.cancel(prepared.transaction).outcome == Outcome::Cancelled);
    CHECK(coordinator.inspect_world(31, 31) == before);
    CHECK(coordinator.registry().inventory_counts().total() == 0);
    CHECK(coordinator.acknowledge(old_ack).outcome != Outcome::Accepted);
    const auto old_transaction = prepared.transaction;
    const auto first_disposed = coordinator.accounting().reset_disposed[static_cast<std::uint8_t>(Material::Wood)];
    const auto first_owned = owned_population(coordinator, Material::Wood);
    CHECK(coordinator.reset(0, 12).outcome == Outcome::Accepted);
    CHECK(coordinator.accounting().reset_disposed[static_cast<std::uint8_t>(Material::Wood)] == first_disposed + first_owned);
    make_supported(coordinator); erase_support(coordinator);
    prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(prepared.transaction != old_transaction);
    CHECK(coordinator.cancel(old_transaction).outcome == Outcome::Expired);
    CHECK(coordinator.snapshot().promotion.present);
    CHECK(coordinator.acknowledge(old_ack).outcome == Outcome::Retired);
    CHECK(coordinator.acknowledge(ack_for(coordinator, AckKind::PhysicsReserved)).outcome == Outcome::Accepted);
    CHECK(coordinator.cancel(prepared.transaction).outcome == Outcome::Quarantined);
    CHECK(coordinator.snapshot().quarantined);
    CHECK(coordinator.registry().inventory_counts().structural == 9);
    CHECK(world_population(coordinator, Material::Wood) == 0);
    CHECK(coordinator.step().outcome == Outcome::Quarantined);
    const auto second_disposed = coordinator.accounting().reset_disposed[static_cast<std::uint8_t>(Material::Wood)];
    const auto second_owned = owned_population(coordinator, Material::Wood);
    CHECK(coordinator.reset(0, 13).outcome == Outcome::Accepted);
    CHECK(coordinator.accounting().reset_disposed[static_cast<std::uint8_t>(Material::Wood)] == second_disposed + second_owned);
    CHECK(coordinator.registry().find(prepared.shard) == nullptr);
    CHECK(coordinator.registry().inventory_counts().total() == 0);
}

void capacities_epoch_wrap_and_three_owners() {
    auto limited = small_config(); limited.limits.max_area = 16; limited.limits.max_total_area = 48;
    Coordinator capacity(limited);
    make_supported(capacity); erase_support(capacity);
    CHECK(discover(capacity).outcome == Outcome::Capacity); // Nine cells need a 25-cell bbox+port ring.
    CHECK(world_population(capacity, Material::Wood) == 9);
    CHECK(capacity.registry().inventory_counts().total() == 0);

    auto small_discovery = small_config(); small_discovery.discovery_budget = 4;
    Coordinator incomplete(small_discovery);
    make_supported(incomplete); erase_support(incomplete);
    const auto resumed=discover(incomplete);
    CHECK(resumed.outcome == Outcome::Accepted);
    CHECK(incomplete.snapshot().admission.work_peak<=small_discovery.discovery_budget);
    CHECK(world_population(incomplete, Material::Wood) == 9);
    CHECK(incomplete.registry().inventory_counts().total() == 0);
    if (resumed.outcome==Outcome::Accepted) CHECK(incomplete.cancel(resumed.transaction).outcome==Outcome::Cancelled);

    Coordinator coordinator(small_config());
    for (unsigned i = 0; i < 255; ++i) CHECK(coordinator.step().outcome == Outcome::Accepted);
    CHECK(coordinator.world().completed_tick_index() >= 256);
    for (int x : {20, 50, 80}) { make_supported(coordinator, x, 30); erase_support(coordinator, x, 30); }
    std::array<Handle, 3> handles{};
    for (auto& handle : handles) {
        const auto prepared = discover(coordinator);
        CHECK(prepared.outcome == Outcome::Accepted);
        if (prepared.outcome != Outcome::Accepted) return;
        handle = prepared.shard;
        CHECK(activate(coordinator, handle));
        const auto* shard = coordinator.registry().find(handle);
        CHECK(shard->captured_tick() >= 256);
        for (std::size_t index = 0; index < shard->area(); ++index) if (shard->occupied(index))
            CHECK(shard->schedule(index).next_due_tick > shard->captured_tick());
    }
    CHECK(handles[0].id != handles[1].id && handles[1].id != handles[2].id);
    CHECK(coordinator.registry().inventory_counts().structural == 27);
    CHECK(world_population(coordinator, Material::Wood) == 0);
    const auto tick = coordinator.world().completed_tick_index();
    CHECK(coordinator.step().outcome == Outcome::Stale); // All live bodies must be represented.
    CHECK(coordinator.world().completed_tick_index() == tick);
    auto poses = next_poses(coordinator);
    CHECK(poses.size() == 3);
    auto duplicate = poses; duplicate[1] = duplicate[0];
    CHECK(coordinator.step(duplicate).outcome == Outcome::Invalid);
    auto fast = poses; fast[0].x += 10;
    CHECK(coordinator.step(fast).outcome == Outcome::Unsupported);
    CHECK(coordinator.world().completed_tick_index() == tick);
    CHECK(coordinator.step(poses).outcome == Outcome::Accepted);
    CHECK(coordinator.world().completed_tick_index() == tick + 1);
    CHECK(coordinator.step(poses).outcome == Outcome::Stale); // Pose serial replay.
}

void pose_refusal_keeps_pose_and_mask_coherent() {
    Coordinator coordinator(small_config());
    make_supported(coordinator, 2, 30); erase_support(coordinator, 2, 30);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(activate(coordinator, prepared.shard));
    auto poses = next_poses(coordinator);
    const auto before = poses[0];
    const auto tick = coordinator.world().completed_tick_index();
    // This admitted translation has valid identity, but resulting occupancy is
    // outside the resident Lab. The new pose must not partly commit.
    poses[0].x -= 2.5;
    const auto refusal = coordinator.step(poses);
    CHECK(refusal.outcome == Outcome::NotResident || refusal.outcome == Outcome::Quarantined);
    CHECK(coordinator.world().completed_tick_index() == tick);
    if (refusal.outcome != Outcome::Quarantined) {
        for (const auto& body : coordinator.snapshot().bodies) if (body.has_body) {
            CHECK(body.pose.x == before.x && body.pose.y == before.y &&
                body.pose.rotation == before.rotation && body.pose.pose_serial + 1 == before.pose_serial);
        }
    }
    CHECK(coordinator.registry().inventory_counts().structural == 9);
    CHECK(coordinator.world().transient_obstacle_at(2, 30) != 0);
}

void disjoint_shapes_can_share_a_raster_cell() {
    Coordinator coordinator(small_config());
    for (int x : {10, 12}) {
        CHECK(coordinator.edit(x, 30, {Material::Wood, 0, 0, 200}).outcome == Outcome::Accepted);
        CHECK(coordinator.edit(x, 31, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
        CHECK(coordinator.edit(x, 31, empty()).outcome == Outcome::Accepted);
    }
    for (unsigned i = 0; i < 2; ++i) {
        const auto prepared = discover(coordinator);
        CHECK(prepared.outcome == Outcome::Accepted);
        if (prepared.outcome != Outcome::Accepted) return;
        CHECK(activate(coordinator, prepared.shard));
    }
    auto poses = next_poses(coordinator);
    CHECK(poses.size() == 2);
    for (auto& pose : poses) {
        const auto* shard = coordinator.registry().find(pose.shard);
        // Unit squares [10.2,11.2] and [11.8,12.8] have a physical gap of .6,
        // while both legitimately contribute to native raster cell 11.
        pose.x += shard->bounds().x == 9 ? .2 : -.2;
    }
    CHECK(coordinator.step(poses).outcome == Outcome::Accepted);
    CHECK(coordinator.world().transient_obstacle_at(11, 30) != 0);
    CHECK(coordinator.registry().inventory_counts().structural == 2);
    CHECK(world_population(coordinator, Material::Wood) == 0);
    CHECK(coordinator.accounting().promoted[static_cast<std::uint8_t>(Material::Wood)] == 2);
}

// Single-worker chunk geometry can leave a short final activity block.
// An offset strain block may also include cells from four different chunks.
void partial_chunk_strain_and_still_mask() {
    WorldConfig config;
    config.backend=SimulationBackend::SerialInPlace;config.worker_threads=1;
    config.chunk_size=30;config.activity_block_size=16;
    World world(config);
    const RectI64 region{1,1,64,64};
    world.reserve_region(region);world.set_simulation_region(region);
    world.configure_transient_obstacles(region,true);
    world.set(30,26,Material::RedBrick);world.set(26,30,Material::Sand);
    world.set(30,30,Material::Acid);
    std::array<Material,64> cells{};
    const auto verify=[&](float extra) {
        const auto weight=world.strain_block(25,25,cells);
        float loose=0;
        for (int j=0;j<8;++j) for (int i=0;i<8;++i) {
            const auto expected=world.stored_material(25+i,25+j);
            CHECK(cells[static_cast<std::size_t>(j*8+i)]==expected);
            loose+=kStrain.loose[static_cast<std::uint16_t>(expected)];
        }
        CHECK(weight==loose+extra);
    };
    verify(0.F); // Top-left chunk is still empty.
    world.set(26,26,Material::SteelPlate);
    const std::array mask{World::TransientCompositionCell{29,29,2}};
    const std::array<std::uint8_t,1> still{1};
    for (int pass=0;pass<2;++pass) {
        const auto receipt=world.compose_transient_obstacles({},mask,2,true,still);
        CHECK(world.transient_composition_current(receipt));
        CHECK(world.transient_obstacle_at(29,29)==2);
        verify(1.F);
    }
    CHECK(world.transient_composition_current(world.compose_transient_obstacles({},{},2,true)));
    CHECK(!world.transient_obstacle_at(29,29));
    verify(0.F);
}

// Two disjoint pieces share a carrier at the edge of a 64-bit mask word.
// Moving the earlier owner away must expose the other, with unrelated words
// untouched. Returning must restore the original owner in slot order.
void sparse_mask_keeps_overlapping_owners() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);
    const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
    (void)owner.tick();
    Coordinator c(owner,small_config());
    for (int x:{62,64,96}) {
        const int side=x==96 ? 4 : 1;
        for (int y=30;y<30+side;++y) for (int i=x;i<x+side;++i)
            CHECK(c.edit(i,y,{Material::SteelPlate}).outcome==Outcome::Accepted);
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
    }
    const auto a=owner.transient_obstacle_at(62,30),b=owner.transient_obstacle_at(64,30);
    const auto remote=owner.transient_obstacle_at(96,30);
    CHECK(a && b && a<b && remote>b);
    const auto initial=c.metrics().raster_patch_passes;
    bool first=true;
    for (const auto dx:{.25,-.25,.25}) {
        auto poses=next_poses(c);
        CHECK(poses.size()==3);
        if (poses.size()!=3) return;
        poses[0].x+=dx;
        if (first) {poses[1].x-=.25;first=false;}
        CHECK(c.accept_motion(poses).outcome==Outcome::Accepted);
        CHECK(owner.transient_obstacle_at(63,30)==(dx>0. ? a : b));
        CHECK(owner.transient_obstacle_at(64,30)==b && owner.transient_obstacle_at(96,30)==remote);
    }
    CHECK(c.metrics().raster_patch_passes>=initial+3U);
    check_population_balance(c);
}

void one_mutation_discovers_every_disconnected_component() {
    Coordinator coordinator(small_config());
    for (const auto point : std::array<std::array<int, 2>, 4>{{{30, 30}, {29, 30}, {31, 30}, {30, 29}}})
        CHECK(coordinator.edit(point[0], point[1], {Material::Wood, 0, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(30, 31, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    // Consume all authoring dirty seeds while the single component is anchored.
    for (unsigned i = 0; i < 32; ++i) {
        const auto result = coordinator.prepare_next();
        CHECK(result.outcome == Outcome::Busy || result.outcome == Outcome::Anchored);
    }
    CHECK(coordinator.edit(30, 30, empty()).outcome == Outcome::Accepted);
    for (unsigned i = 0; i < 3; ++i) {
        const auto prepared = discover(coordinator);
        CHECK(prepared.outcome == Outcome::Accepted);
        if (prepared.outcome != Outcome::Accepted) return;
        CHECK(coordinator.registry().find(prepared.shard)->counts().structural == 1);
        CHECK(activate(coordinator, prepared.shard));
    }
    CHECK(world_population(coordinator, Material::Wood) == 0);
    CHECK(coordinator.registry().inventory_counts().structural == 3);
}

// OBJECTSHARD-M4-CHEMISTRY-001: one actual Acid kernel opportunity with
// transport blocked and identical target material in the two ownership domains.
// This is a deliberately red continuity assertion on the frozen native source;
// it is not a Rapier contact claim and must not be inverted to accept the gap.
void acid_wood_ownership_continuity() {
    namespace chemistry = material_lifecycle;
    constexpr std::int64_t x=31, y=31;
    constexpr auto acid_index=static_cast<std::uint8_t>(Material::Acid);
    constexpr auto wood_index=static_cast<std::uint8_t>(Material::Wood);
    const Payload wood{Material::Wood,71,0,200};
    const Payload wall{Material::Wall,0,0,200};
    for (const bool active : {false,true}) for (const std::uint16_t strength : {24,48,255}) {
        Coordinator c(small_config());
        CHECK(c.edit(x,y,wood).outcome==Outcome::Accepted);
        Handle h{};
        if (active) {
            const auto prepared=discover(c);
            CHECK(prepared.outcome==Outcome::Accepted);
            if (prepared.outcome!=Outcome::Accepted) return;
            h=prepared.shard;
            if (!activate(c,h)) return;
            CHECK(c.world().transient_obstacle_at(x,y)!=0);
            CHECK(c.inspect_world(x,y).material==Material::Empty);
        }
        // Same Wall pocket in both cases. The upper Wall grounds ordinary
        // Wood without becoming an Acid neighbour; active Wood owns its body.
        CHECK(c.edit(x,y-1,wall).outcome==Outcome::Accepted);
        CHECK(c.edit(x-1,y+1,wall).outcome==Outcome::Accepted);
        CHECK(c.edit(x+1,y+1,wall).outcome==Outcome::Accepted);
        for (int dx=-1;dx<=1;++dx)
            CHECK(c.edit(x+dx,y+2,wall).outcome==Outcome::Accepted);
        auto selected=c.world().completed_tick_index()+1;
        const auto deadline=selected+512;
        for (;selected<deadline;++selected) {
            if (!chemistry::lane_due(selected,x,y+1,2,191)) continue;
            const auto offset=chemistry::kNeighbours[chemistry::random(selected,x,y+1,40)%8];
            if (offset.x==0 && offset.y==-1) break;
        }
        CHECK(selected<deadline);
        if (selected==deadline) return;
        while (c.world().completed_tick_index()+1<selected) {
            auto p=next_poses(c);
            for (auto& pose:p) pose.sleeping=true;
            if (c.step(p).outcome!=Outcome::Accepted) { CHECK(false); return; }
        }
        const Payload acid{Material::Acid,strength,0,200};
        CHECK(c.edit(x,y+1,acid).outcome==Outcome::Accepted);
        CHECK(c.inspect_world(x,y+1)==acid);
        const auto before_wood=owned_population(c,Material::Wood);
        const auto before_acid=owned_population(c,Material::Acid);
        const auto before_wall=owned_population(c,Material::Wall);
        const auto before_authored_wood=c.accounting().authored_destroyed[wood_index];
        const auto before_authored_acid=c.accounting().authored_destroyed[acid_index];
        CHECK(before_wood==1 && before_acid==1);
        auto p=next_poses(c);
        for (auto& pose:p) pose.sleeping=true;
        CHECK(c.step(p).outcome==Outcome::Accepted);
        CHECK(c.world().completed_tick_index()==selected);
        const auto actual=c.inspect_world(x,y+1);
        const auto after_wood=owned_population(c,Material::Wood);
        const auto after_acid=owned_population(c,Material::Acid);
        const auto expected_strength=static_cast<std::uint16_t>(strength>24 ? strength-24 : 0);
        std::printf("ACID_OWNERSHIP mode=%s tick=%llu wood=%llu->%llu acid_cells=%llu->%llu strength=%u->%u material=%u expected_strength=%u\n",
            active ? "detached_sleeping_value_pose" : "grounded",
            static_cast<unsigned long long>(selected),static_cast<unsigned long long>(before_wood),
            static_cast<unsigned long long>(after_wood),static_cast<unsigned long long>(before_acid),
            static_cast<unsigned long long>(after_acid),static_cast<unsigned>(strength),
            static_cast<unsigned>(actual.state_a),static_cast<unsigned>(actual.material),
            static_cast<unsigned>(expected_strength));
        std::fflush(stdout);
        CHECK(after_wood==before_wood-1);
        CHECK(actual.material==(expected_strength ? Material::Acid : Material::Empty));
        CHECK(actual.state_a==expected_strength && actual.state_b==0);
        CHECK(after_acid==(expected_strength ? 1U : 0U));
        CHECK(owned_population(c,Material::Wall)==before_wall);
        CHECK(c.accounting().authored_destroyed[wood_index]==before_authored_wood);
        CHECK(c.accounting().authored_destroyed[acid_index]==before_authored_acid);
        check_population_balance(c);
        if (active && after_wood==0) {
            // Empty structural geometry uses the existing receipt contract.
            install_geometry(c);
            CHECK(c.registry().inventory_counts().structural==0);
        }
        const auto tick=c.world().completed_tick_index();
        CHECK(c.step(next_poses(c)).outcome==Outcome::Accepted);
        CHECK(c.world().completed_tick_index()==tick+1);
        check_population_balance(c);
    }
}

// The exact retained lower-neck coordinates missed their first native lanes.
// Sleeping is an optimization, not permission to lose a pending reaction.
void acid_grounded_missed_lane_retains_native_deadline() {
    for (bool phased:{false,true}) {
        WorldConfig wc;
        wc.backend=phased ? SimulationBackend::PhasedInPlace : SimulationBackend::SerialInPlace;
        wc.worker_threads=phased ? 4U : 1U;wc.parallel_job_threshold=1;
        wc.maximum_chunk_count=128;wc.wave_flow.enabled=phased;wc.wave_flow.substeps=2;
        World w(wc);const RectI64 region{0,0,512,512};
        w.reserve_region(region);w.reserve_temperature_region(region);w.set_simulation_region(region);
        for (int y=443;y<464;++y) for (int x=249;x<256;++x) w.set(x,y,Material::Wall);
        w.set(251,442,Material::Wall);w.set(249,442,Material::Wood);
        for (int x=232;x<250;++x) w.set(x,441,Material::Wood);
        (void)w.tick();w.set(250,442,Material::Acid);
        std::uint64_t first=0;
        for (unsigned i=0;i<160;++i) {
            (void)w.tick();
            if (!first && w.stored_material(249,442)!=Material::Wood) first=w.completed_tick_index();
        }
        CHECK(first==42);
        CHECK(w.completed_tick_index()==161);
        CHECK(w.quantity_ledger().material_cells[static_cast<unsigned>(Material::Wood)]==17);
        // The surviving source can flow beyond the simulation viewport.
        CHECK(w.quantity_ledger().material_cells[static_cast<unsigned>(Material::Acid)]==1);
        unsigned acid_cells=0,acid_strength=0;
        for (int y=-128;y<640;++y) for (int x=-128;x<640;++x)
            if (w.stored_material(x,y)==Material::Acid) {++acid_cells;acid_strength+=w.stored_state_a(x,y);}
        CHECK(acid_cells==1&&acid_strength==207);
        CHECK(w.quantity_ledger().material_cells[static_cast<unsigned>(Material::Wall)]==148);
        std::printf("ACID_GROUNDED_DEADLINE backend=%s first_neck_loss=%llu ticks=%llu\n",phased?"phased-wave":"serial",
            static_cast<unsigned long long>(first),static_cast<unsigned long long>(w.completed_tick_index()));
    }
}

void acid_attached_owner_cuts_and_fragment_handoff() {
    namespace chemistry=material_lifecycle;
    WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
    wc.backend=SimulationBackend::PhasedInPlace;wc.worker_threads=4;wc.parallel_job_threshold=1;
    wc.maximum_chunk_count=128;wc.wave_flow.enabled=true;wc.wave_flow.substeps=2;
    World world(wc);const RectI64 domain{0,0,128,96};
    world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
    world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
    Coordinator c(world,small_config());
    const Payload wood{Material::Wood,71,0,200},wall{Material::Wall,0,0,200};
    const auto put=[&](int x,int y,Payload payload){return c.edit(x,y,payload).outcome==Outcome::Accepted;};
    for (int x=30;x<=32;++x) CHECK(put(x,31,wood));
    const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
    auto moving=next_poses(c);moving[0].x+=2;moving[0].vx=2;moving[0].sleeping=false;
    CHECK(c.accept_motion(moving).outcome==Outcome::Accepted);
    CHECK(world.transient_obstacle_at(33,31)>=Coordinator::kFirstMutableBodyId);
    // Source below the centre bridge: no lateral, down or diagonal escape.
    CHECK(put(32,32,wall));CHECK(put(34,32,wall));
    for (int x=32;x<=34;++x) CHECK(put(x,33,wall));
    const auto step=[&](bool sleeping) {
        auto p=next_poses(c);for(auto& b:p)b.sleeping=sleeping;
        if(c.accept_motion(p).outcome!=Outcome::Accepted) return false;
        if(c.begin_owner_world_tick().outcome!=Outcome::Accepted) return false;
        (void)world.tick();
        return c.after_owner_world_tick().outcome==Outcome::Accepted;
    };
    const auto select=[&](int sx,int sy,int dx,int dy) {
        auto t=world.completed_tick_index()+1;const auto end=t+512;
        for(;t<end;++t) {
            const auto off=chemistry::kNeighbours[chemistry::random(t,sx,sy,40)%8];
            if(chemistry::lane_due(t,sx,sy,2,191)&&off.x==dx&&off.y==dy)break;
        }
        return t<end?t:0;
    };
    const auto reach=[&](std::uint64_t t,bool sleeping) {
        if(!t)return false;
        while(world.completed_tick_index()+1<t)if(!step(sleeping))return false;
        return true;
    };
    const auto acid_index=static_cast<unsigned>(Material::Acid),wood_index=static_cast<unsigned>(Material::Wood);
    const auto authored_wood=c.accounting().authored_destroyed[wood_index];
    // Deliberate source ABA at the exclusive owner boundary. The completed
    // tick actually offered the exact sample, but the source identity changed.
    auto t=select(33,32,0,-1);CHECK(reach(t,false));
    CHECK(put(33,32,{Material::Acid,24,0,200}));
    auto p=next_poses(c);CHECK(c.accept_motion(p).outcome==Outcome::Accepted);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);(void)world.tick();
    CHECK(world.set_cell_state(33,32,Material::Acid,48,0));
    CHECK(world.set_cell_state(33,32,Material::Acid,24,0));
    CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(owned_population(c,Material::Wood)==3&&c.inspect_world(33,32).state_a==24);
    CHECK(c.after_owner_world_tick().outcome==Outcome::Stale);
    check_population_balance(c);
    // Fresh deterministic opportunity: consume exactly one source and bridge.
    // The missed-lane deadline allows the real native tick to cut earlier than
    // our next selected centre sample if it instead samples a side cell, so
    // explicitly remove the stale source and author a fresh one at the lane.
    CHECK(put(33,32,empty()));t=select(33,32,0,-1);CHECK(reach(t,true));
    CHECK(put(33,32,{Material::Acid,24,0,200}));CHECK(step(true));
    CHECK(world.completed_tick_index()==t);
    CHECK(owned_population(c,Material::Wood)==2&&owned_population(c,Material::Acid)==0);
    CHECK(c.accounting().destroyed[wood_index]==1&&c.accounting().destroyed[acid_index]==1);
    auto* parent=c.registry().find(prepared.shard);
    CHECK(parent&&parent->geometry().islands==2&&parent->counts().structural==2);
    CHECK(c.paused());install_geometry(c);CHECK(!c.paused());check_population_balance(c);
    // Existing staged fragment ownership protocol, no authored structural cut.
    const auto child_receipt=c.prepare_next();CHECK(child_receipt.outcome==Outcome::Accepted);
    if(child_receipt.outcome!=Outcome::Accepted)return;
    CHECK(c.snapshot(false).promotion.source_parent==prepared.shard);
    CHECK(c.acknowledge(ack_for(c,AckKind::PhysicsReserved)).outcome==Outcome::Accepted);
    CHECK(c.acknowledge(ack_for(c,AckKind::TerrainInstalled)).outcome==Outcome::Accepted);
    install_geometry(c);
    CHECK(c.acknowledge(ack_for(c,AckKind::BodyActivated)).outcome==Outcome::Accepted);
    CHECK(c.m4_owner_readback().active_count==2);
    CHECK(owned_population(c,Material::Wood)==2&&c.accounting().authored_destroyed[wood_index]==authored_wood);
    check_population_balance(c);
    // Repeated independent chemistry after ownership/generation handoff.
    // Real Wall pockets protect the Acid from transport, not the target.
    for (int x:{32,34}) {
        CHECK(put(x-1,30,wall));CHECK(put(x+1,30,wall));
        CHECK(put(x-1,31,wall));CHECK(put(x+1,31,wall));
        CHECK(put(x,29,wall));
        const auto before=owned_population(c,Material::Wood);
        t=select(x,30,0,1);CHECK(reach(t,true));
        CHECK(put(x,30,{Material::Acid,24,0,200}));CHECK(step(true));
        CHECK(owned_population(c,Material::Wood)==before-1&&owned_population(c,Material::Acid)==0);
        install_geometry(c);CHECK(!c.paused());check_population_balance(c);
    }
    CHECK(owned_population(c,Material::Wood)==0&&c.accounting().destroyed[wood_index]==3);
    CHECK(c.accounting().destroyed[acid_index]==3&&c.accounting().authored_destroyed[wood_index]==authored_wood);
    const auto final_tick=world.completed_tick_index();CHECK(step(true));CHECK(world.completed_tick_index()==final_tick+1);
    check_population_balance(c);
    std::printf("ACID_ATTACHED_FRAGMENT cuts=3 actual_fragments=%llu stale_source_aba_refused=true final_tick=%llu\n",
        static_cast<unsigned long long>(c.metrics().fragments),static_cast<unsigned long long>(world.completed_tick_index()));
}

// The actual native Lava kernel ignites before it moves and does not consume
// Lava. This attached-World oracle compares identical selected opportunities
// across grounded and installed coherent ownership, not a new thermal law.
void lava_wood_ownership_continuity() {
    namespace chemistry=material_lifecycle;
    constexpr std::int64_t x=31,y=31;
    for (const bool phased:{false,true}) for (const bool detached:{false,true})
        for (const bool falling:{false,true}) for (const std::int16_t temperature:{200,1200}) {
        WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
        wc.backend=phased ? SimulationBackend::PhasedInPlace : SimulationBackend::SerialInPlace;
        wc.worker_threads=phased ? 4U : 1U;wc.parallel_job_threshold=1;
        wc.maximum_chunk_count=128;wc.wave_flow.enabled=phased;wc.wave_flow.substeps=2;
        World world(wc);const RectI64 domain{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
        Coordinator c(world,small_config());
        const Payload wood{Material::Wood,71,0,900},wall{Material::Wall,0,0,200};
        CHECK(c.edit(x,y,wood).outcome==Outcome::Accepted);
        Handle handle{};
        if (detached) {
            const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
            if (prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
            handle=prepared.shard;
        }
        CHECK(c.edit(x,y-1,wall).outcome==Outcome::Accepted);
        if (!falling) {
            CHECK(c.edit(x-1,y+1,wall).outcome==Outcome::Accepted);
            CHECK(c.edit(x+1,y+1,wall).outcome==Outcome::Accepted);
            for (int dx=-1;dx<=1;++dx) CHECK(c.edit(x+dx,y+2,wall).outcome==Outcome::Accepted);
        }
        const auto step=[&] {
            auto poses=next_poses(c);for(auto& pose:poses)pose.sleeping=true;
            if(c.accept_motion(poses).outcome!=Outcome::Accepted ||
                c.begin_owner_world_tick().outcome!=Outcome::Accepted)return false;
            (void)world.tick();return c.after_owner_world_tick().outcome==Outcome::Accepted;
        };
        auto selected=world.completed_tick_index()+1;const auto deadline=selected+512;
        for(;selected<deadline;++selected) {
            const auto offset=chemistry::kNeighbours[chemistry::random(selected,x,y+1,20)%8];
            if(chemistry::lane_due(selected,x,y+1,4,190) && offset.x==0 && offset.y==-1)break;
        }
        CHECK(selected<deadline);if(selected==deadline)return;
        while(world.completed_tick_index()+1<selected) {const auto progressed=step();CHECK(progressed);if(!progressed)return;}
        CHECK(c.edit(x,y+1,{Material::Lava,0,0,temperature}).outcome==Outcome::Accepted);
        const auto before_wall=owned_population(c,Material::Wall);
        const auto before_wood=owned_population(c,Material::Wood);
        const auto before_lava=owned_population(c,Material::Lava);
        const auto authored=c.accounting().authored_destroyed;
        CHECK(step());CHECK(world.completed_tick_index()==selected);
        Payload actual=c.inspect_world(x,y);
        if(detached) {
            const auto* shard=c.registry().find(handle);CHECK(shard!=nullptr);if(!shard)return;
            const auto bounds=shard->bounds();
            const auto cell=static_cast<std::size_t>(y-bounds.y)*bounds.width+static_cast<std::size_t>(x-bounds.x);
            actual=shard->payload(cell);
        }
        const auto source=c.inspect_world(x,y+(falling?2:1));
        std::printf("LAVA_OWNERSHIP backend=%s ownership=%s movement=%s temperature=%d tick=%llu burn=%u source=%u/%d\n",
            phased?"phased-wave":"serial",detached?"detached":"grounded",falling?"falling":"trapped",
            static_cast<int>(temperature),static_cast<unsigned long long>(selected),static_cast<unsigned>(actual.state_b),
            static_cast<unsigned>(source.material),static_cast<int>(source.temperature));
        CHECK(actual.material==Material::Wood && actual.state_a==71 && actual.state_b==material_lifecycle::fuel_profile(Material::Wood).burn && actual.temperature==900);
        CHECK(source.material==Material::Lava && source.temperature==temperature);
        CHECK(owned_population(c,Material::Lava)==before_lava && before_lava==1);
        CHECK(owned_population(c,Material::Wood)==before_wood && before_wood==1);
        CHECK(owned_population(c,Material::Wall)==before_wall);
        CHECK(c.accounting().authored_destroyed==authored);
        CHECK(c.after_owner_world_tick().outcome==Outcome::Stale);
        check_population_balance(c);
    }
}

// A legitimate burn-state write must not stale a later Acid opportunity on
// the same owner. Both offers below come from the actual selected World lanes;
// isolated source pockets prevent Acid/Lava pair consumption or transport.
void simultaneous_lava_and_acid_preserve_owner_transactions() {
    namespace chemistry=material_lifecycle;
    constexpr std::int64_t x=26,wood_bottom=31,lava_y=32;
    for(const bool phased:{false,true}) for(const bool detached:{false,true})
        for(const bool same_cell:{false,true}) {
        WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
        wc.backend=phased?SimulationBackend::PhasedInPlace:SimulationBackend::SerialInPlace;
        wc.worker_threads=phased?4U:1U;wc.parallel_job_threshold=1;wc.maximum_chunk_count=128;
        wc.wave_flow.enabled=phased;wc.wave_flow.substeps=2;
        World world(wc);const RectI64 domain{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
        Coordinator c(world,small_config());
        const auto wood_top=same_cell?wood_bottom:wood_bottom-2;
        const auto acid_y=wood_top-1;
        const Payload wood{Material::Wood,71,0,900},wall{Material::Wall,0,0,200};
        for(auto y=wood_top;y<=wood_bottom;++y)CHECK(c.edit(x,y,wood).outcome==Outcome::Accepted);
        Handle handle{};
        if(detached) {
            const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
            if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
            handle=prepared.shard;
        }
        for(const auto sy:{acid_y,lava_y}) for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx) {
            if(!dx && (!dy || (sy+dy>=wood_top && sy+dy<=wood_bottom)))continue;
            CHECK(c.edit(x+dx,sy+dy,wall).outcome==Outcome::Accepted);
        }
        const auto step=[&] {
            auto poses=next_poses(c);for(auto& pose:poses)pose.sleeping=true;
            if(c.accept_motion(poses).outcome!=Outcome::Accepted ||
                c.begin_owner_world_tick().outcome!=Outcome::Accepted)return false;
            (void)world.tick();return c.after_owner_world_tick().outcome==Outcome::Accepted;
        };
        auto selected=world.completed_tick_index()+1;const auto end=selected+1024;
        for(;selected<end;++selected) {
            const auto acid=chemistry::kNeighbours[chemistry::random(selected,x,acid_y,40)%8];
            const auto lava=chemistry::kNeighbours[chemistry::random(selected,x,lava_y,20)%8];
            if(chemistry::lane_due(selected,x,acid_y,2,191) && acid.x==0 && acid.y==1 &&
                chemistry::lane_due(selected,x,lava_y,4,190) && lava.x==0 && lava.y==-1)break;
        }
        CHECK(selected<end);if(selected==end)return;
        while(world.completed_tick_index()+1<selected) {const auto progressed=step();CHECK(progressed);if(!progressed)return;}
        CHECK(c.edit(x,acid_y,{Material::Acid,48,0,400}).outcome==Outcome::Accepted);
        CHECK(c.edit(x,lava_y,{Material::Lava,0,0,1200}).outcome==Outcome::Accepted);
        const auto before_wood=owned_population(c,Material::Wood);
        const auto before_wall=owned_population(c,Material::Wall);
        const auto authored=c.accounting().authored_destroyed;
        CHECK(step());CHECK(world.completed_tick_index()==selected);
        CHECK(owned_population(c,Material::Wood)==before_wood-1);
        CHECK(c.inspect_world(x,acid_y)==Payload(Material::Acid,24,0,400));
        CHECK(c.inspect_world(x,lava_y)==Payload(Material::Lava,0,0,1200));
        CHECK(owned_population(c,Material::Lava)==1 && owned_population(c,Material::Acid)==1);
        CHECK(owned_population(c,Material::Wall)==before_wall);
        CHECK(c.accounting().authored_destroyed==authored);
        if(!same_cell) {
            auto survivor=c.inspect_world(x,wood_bottom);
            if(detached) {
                const auto* shard=c.registry().find(handle);CHECK(shard!=nullptr);if(!shard)return;
                const auto bounds=shard->bounds();
                const auto at=static_cast<std::size_t>(wood_bottom-bounds.y)*bounds.width+
                    static_cast<std::size_t>(x-bounds.x);
                survivor=shard->payload(at);
            }
            CHECK(survivor==Payload(Material::Wood,71,material_lifecycle::fuel_profile(Material::Wood).burn,900));
        }
        if(detached)CHECK(c.accounting().external_ignitions==1);
        CHECK(c.after_owner_world_tick().outcome==Outcome::Stale);
        if(c.paused())install_geometry(c);
        check_population_balance(c);
        std::printf("MIXED_LAVA_ACID backend=%s ownership=%s target=%s tick=%llu wood=%llu->%llu acid_strength=48->24 lava=1\n",
            phased?"phased-wave":"serial",detached?"detached":"grounded",same_cell?"same-cell":"same-owner-distinct-cells",
            static_cast<unsigned long long>(selected),static_cast<unsigned long long>(before_wood),
            static_cast<unsigned long long>(owned_population(c,Material::Wood)));
    }
}

void acid_opportunity_slots_are_one_shot_and_generation_fenced() {
    MutationJournal journal(0,0,2,2);
    journal.begin_acid_tick(7,Coordinator::kFirstMutableBodyId);
    CHECK(!journal.acid_mask_candidate(1,7));
    CHECK(journal.acid_mask_candidate(Coordinator::kFirstMutableBodyId,7));
    journal.stage_acid(0,0,6,3);CHECK(journal.take_acid(0,0,7)==0);
    journal.stage_acid(0,0,7,3);CHECK(journal.take_acid(0,0,7)==4);CHECK(journal.take_acid(0,0,7)==0);
    journal.stage_acid(0,0,7,5);journal.invalidate_acid(0,0);CHECK(journal.take_acid(0,0,7)==0);
    journal.stage_acid(1,1,7,2);journal.invalidate_all();CHECK(journal.take_acid(1,1,7)==0);
    journal.begin_acid_tick(8,Coordinator::kFirstMutableBodyId);CHECK(journal.take_acid(1,1,8)==0);
    journal.stage_acid(0,0,8,8);CHECK(journal.take_acid(0,0,8)==0);
}

void acid_contact_scan_preserves_row_major_source_debits() {
    namespace chemistry=material_lifecycle;
    for(const bool phased:{false,true})for(const bool horizontal:{false,true})for(const bool decoy_first:{false,true}) {
        WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
        wc.backend=phased?SimulationBackend::PhasedInPlace:SimulationBackend::SerialInPlace;
        wc.worker_threads=phased?4U:1U;wc.parallel_job_threshold=1;wc.maximum_chunk_count=128;
        wc.wave_flow.enabled=phased;wc.wave_flow.substeps=2;
        World world(wc);const RectI64 domain{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
        Coordinator c(world,small_config());
        CHECK(CoordinatorTestAccess::acid_scan_bounds(c).area()==0);
        const std::int64_t x=horizontal?25:27,y=31;
        const auto dx=horizontal?1:0,dy=horizontal?0:1;
        const Payload wood{Material::Wood,71,0,900},wall{Material::Wall,0,0,200};
        const auto promote=[&](std::int64_t px,std::int64_t py) {
            CHECK(c.edit(px,py,wood).outcome==Outcome::Accepted);
            const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
            if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return Handle{};
            return prepared.shard;
        };
        Handle target{},decoy{};
        if(decoy_first) {decoy=promote(x+3*dx,y+3*dy);target=promote(x,y);}
        else {target=promote(x,y);decoy=promote(x+3*dx,y+3*dy);}
        if(!target.id || !decoy.id)return;
        // The decoy's contact envelope includes only the later source. An
        // incorrect per-body scan would let it debit that source before the
        // earlier source whenever the decoy occupies the first body slot.
        const std::array<std::array<std::int64_t,2>,2> sources{{{x-dx,y-dy},{x+dx,y+dy}}};
        for(const auto source:sources)for(int oy=-1;oy<=1;++oy)for(int ox=-1;ox<=1;++ox) {
            const auto px=source[0]+ox,py=source[1]+oy;
            if((!ox&&!oy) || (px==x&&py==y))continue;
            CHECK(c.edit(px,py,wall).outcome==Outcome::Accepted);
        }
        const auto scan=CoordinatorTestAccess::acid_scan_bounds(c);
        CHECK(scan.area()>0 && scan.area()<c.config().world_bounds.area());
        for(const auto source:sources)
            CHECK(source[0]>=scan.x && source[1]>=scan.y && source[0]<scan.x+scan.width && source[1]<scan.y+scan.height);
        const auto step=[&] {
            auto poses=next_poses(c);for(auto& pose:poses)pose.sleeping=true;
            if(c.accept_motion(poses).outcome!=Outcome::Accepted ||
                c.begin_owner_world_tick().outcome!=Outcome::Accepted)return false;
            (void)world.tick();return c.after_owner_world_tick().outcome==Outcome::Accepted;
        };
        auto selected=world.completed_tick_index()+1;const auto end=selected+1024;
        for(;selected<end;++selected) {
            bool offered=true;
            for(const auto source:sources) {
                const auto offset=chemistry::kNeighbours[chemistry::random(selected,source[0],source[1],40)%8];
                offered=offered && chemistry::lane_due(selected,source[0],source[1],2,191) &&
                    source[0]+offset.x==x && source[1]+offset.y==y;
            }
            if(offered)break;
        }
        CHECK(selected<end);if(selected==end)return;
        while(world.completed_tick_index()+1<selected) {const auto progressed=step();CHECK(progressed);if(!progressed)return;}
        CHECK(c.edit(sources[0][0],sources[0][1],{Material::Acid,48,0,220}).outcome==Outcome::Accepted);
        CHECK(c.edit(sources[1][0],sources[1][1],{Material::Acid,72,0,330}).outcome==Outcome::Accepted);
        const auto authored=c.accounting().authored_destroyed;
        CHECK(step());CHECK(world.completed_tick_index()==selected);
        CHECK(c.inspect_world(sources[0][0],sources[0][1])==Payload(Material::Acid,24,0,220));
        CHECK(c.inspect_world(sources[1][0],sources[1][1])==Payload(Material::Acid,72,0,330));
        CHECK(owned_population(c,Material::Wood)==1 && owned_population(c,Material::Acid)==2);
        CHECK(c.registry().find(target)->counts().structural==0 && c.registry().find(decoy)->counts().structural==1);
        CHECK(c.accounting().destroyed[static_cast<unsigned>(Material::Wood)]==1 && c.accounting().authored_destroyed==authored);
        install_geometry(c);check_population_balance(c);
        // Bounds are a conservative work hint. Invalid poses use the original
        // dense scan, while clipped non-intersecting/absent owners do no work.
        auto* body=CoordinatorTestAccess::body(c,decoy);const auto pose=body->pose;
        body->pose.rotation=std::numeric_limits<double>::quiet_NaN();
        CHECK(CoordinatorTestAccess::acid_scan_bounds(c)==c.config().world_bounds);
        body->pose=pose;body->pose.x=-2;body->pose.y=-2;
        const auto clipped=CoordinatorTestAccess::acid_scan_bounds(c);
        CHECK(clipped.x==0 && clipped.y==0 && clipped.width>0 && clipped.height>0);
        body->pose.x=-20;body->pose.y=-20;CHECK(CoordinatorTestAccess::acid_scan_bounds(c).area()==0);
        body->pose=pose;
        std::uint64_t digest=1469598103934665603ULL;
        const auto word=[&](std::uint64_t value){for(unsigned i=0;i<8;++i){digest^=(value>>(i*8))&255U;digest*=1099511628211ULL;}};
        const auto payload=[&](Payload value){word(static_cast<unsigned>(value.material));word(value.state_a);word(value.state_b);word(static_cast<std::uint16_t>(value.temperature));};
        for(std::int64_t py=domain.y;py<domain.y+domain.height;++py)
            for(std::int64_t px=domain.x;px<domain.x+domain.width;++px)payload(c.inspect_world(px,py));
        for(const auto& shard:c.registry().shards())if(shard.owns_inventory()) {
            word(shard.handle().id);word(shard.handle().generation);word(shard.material_revision());word(shard.geometry().revision);
            word(shard.geometry().mask_digest);word(shard.geometry().shape_digest);
            for(std::size_t at=0;at<shard.area();++at){payload(shard.payload(at));word(static_cast<unsigned>(shard.role(at)));word(shard.schedule(at).incarnation);}
        }
        const auto& account=c.accounting();
        for(std::size_t at=1;at<kQuantityMaterialSlots;++at) {
            word(account.authored_created[at]);word(account.authored_destroyed[at]);word(account.destroyed[at]);
            word(account.promoted[at]);word(static_cast<std::uint64_t>(account.world_tick_delta[at]));
        }
        std::printf("ACID_ROW_MAJOR backend=%s axis=%s decoy_first=%s tick=%llu first_strength=%u later_strength=%u receipt_digest=%016llx scan_cells=%llu\n",
            phased?"phased-wave":"serial",horizontal?"horizontal":"vertical",decoy_first?"true":"false",
            static_cast<unsigned long long>(selected),static_cast<unsigned>(c.inspect_world(sources[0][0],sources[0][1]).state_a),
            static_cast<unsigned>(c.inspect_world(sources[1][0],sources[1][1]).state_a),
            static_cast<unsigned long long>(digest),static_cast<unsigned long long>(scan.area()));
    }
}

void lava_observation_fences_and_inert_controls() {
    namespace chemistry=material_lifecycle;
    constexpr std::int64_t x=31,y=31;
    enum class Control {Fresh,PayloadABA,TargetABA,BodyGeneration,MaskRecomposition,SourceRetired,Inert};
    for(const bool phased:{false,true}) for(const auto control:{Control::Fresh,Control::PayloadABA,
        Control::TargetABA,Control::BodyGeneration,Control::MaskRecomposition,Control::SourceRetired,Control::Inert}) {
        WorldConfig wc;wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
        wc.backend=phased?SimulationBackend::PhasedInPlace:SimulationBackend::SerialInPlace;
        wc.worker_threads=phased?4U:1U;wc.parallel_job_threshold=1;wc.maximum_chunk_count=128;
        wc.wave_flow.enabled=phased;wc.wave_flow.substeps=2;
        World world(wc);const RectI64 domain{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
        Coordinator c(world,small_config());
        const Payload material{control==Control::Inert?Material::RedBrick:Material::Wood,71,0,900};
        const Payload wall{Material::Wall,0,0,200};
        CHECK(c.edit(x,y,material).outcome==Outcome::Accepted);
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard))return;
        auto* shard=CoordinatorTestAccess::registry(c).find(prepared.shard);
        const auto bounds=shard->bounds();
        const auto cell=static_cast<std::size_t>(y-bounds.y)*bounds.width+static_cast<std::size_t>(x-bounds.x);
        CHECK(c.edit(x,y-1,wall).outcome==Outcome::Accepted);
        CHECK(c.edit(x-1,y+1,wall).outcome==Outcome::Accepted);
        CHECK(c.edit(x+1,y+1,wall).outcome==Outcome::Accepted);
        for(int dx=-1;dx<=1;++dx)CHECK(c.edit(x+dx,y+2,wall).outcome==Outcome::Accepted);
        const auto begin_step=[&] {
            auto poses=next_poses(c);for(auto& pose:poses)pose.sleeping=true;
            if(c.accept_motion(poses).outcome!=Outcome::Accepted ||
                c.begin_owner_world_tick().outcome!=Outcome::Accepted)return false;
            (void)world.tick();return true;
        };
        auto selected=world.completed_tick_index()+1;const auto end=selected+512;
        for(;selected<end;++selected) {
            const auto offset=chemistry::kNeighbours[chemistry::random(selected,x,y+1,20)%8];
            if(chemistry::lane_due(selected,x,y+1,4,190) && offset.x==0 && offset.y==-1)break;
        }
        CHECK(selected<end);if(selected==end)return;
        while(world.completed_tick_index()+1<selected) {
            CHECK(begin_step());CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
        }
        CHECK(c.edit(x,y+1,{Material::Lava,0,0,1200}).outcome==Outcome::Accepted);
        const auto incarnation=shard->schedule(cell).incarnation;
        CHECK(begin_step());
        // These deliberate invalid owner writes occur after the actual World
        // opportunity, before the exclusive native owner consumes its receipt.
        if(control==Control::PayloadABA) {
            auto changed=material;++changed.state_a;
            CHECK(shard->set_cell(cell,changed,Role::Structural,selected)==Outcome::Accepted);
            CHECK(shard->set_cell(cell,material,Role::Structural,selected)==Outcome::Accepted);
        } else if(control==Control::TargetABA) {
            CHECK(shard->set_cell(cell,{Material::Empty,0,0,900},Role::Empty,selected)==Outcome::Accepted);
            CHECK(shard->set_cell(cell,material,Role::Structural,selected)==Outcome::Accepted);
            CHECK(shard->schedule(cell).incarnation>incarnation);
        } else if(control==Control::BodyGeneration) {
            ++CoordinatorTestAccess::body(c,prepared.shard)->body_generation;
        } else if(control==Control::MaskRecomposition) {
            const auto mask=world.transient_obstacle_at(x,y);CHECK(mask>=Coordinator::kFirstMutableBodyId);
            (void)world.set_transient_obstacle(x,y,mask);
            CHECK(world.transient_obstacle_at(x,y)==mask);
        } else if(control==Control::SourceRetired) {
            // A non-consuming ignition has already happened. Legitimate source
            // retirement cannot undo it or cause Lava to be silently recreated.
            CHECK(world.set_cell_state(x,y+1,Material::Empty,0,0));
        }
        CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
        const bool ignited=control==Control::Fresh || control==Control::SourceRetired;
        const auto actual=shard->payload(cell);
        CHECK(actual.material==material.material && actual.state_a==71 && actual.temperature==900);
        CHECK(actual.state_b==(ignited?material_lifecycle::fuel_profile(Material::Wood).burn:0));
        CHECK(c.accounting().external_ignitions==(ignited?1U:0U));
        CHECK(owned_population(c,Material::Lava)==(control==Control::SourceRetired?0U:1U));
        CHECK(c.after_owner_world_tick().outcome==Outcome::Stale);
        if(c.paused())install_geometry(c);
        check_population_balance(c);
    }
    MutationJournal journal(0,0,2,2);
    journal.begin_lava_tick(7,Coordinator::kFirstMutableBodyId);
    CHECK(!journal.lava_mask_candidate(1,7));
    CHECK(journal.lava_mask_candidate(Coordinator::kFirstMutableBodyId,7));
    journal.stage_lava(0,0,6,3);CHECK(journal.take_lava(0,0,7)==0);
    journal.stage_lava(0,0,7,3);CHECK(journal.take_lava(0,0,7)==4);CHECK(journal.take_lava(0,0,7)==0);
    journal.stage_lava(1,1,7,4);journal.end_owner_chemistry_tick();CHECK(journal.take_lava(1,1,7)==0);
    journal.begin_lava_tick(8,Coordinator::kFirstMutableBodyId);CHECK(journal.take_lava(1,1,8)==0);
    journal.stage_lava(0,0,8,8);CHECK(journal.take_lava(0,0,8)==0);
    journal.stage_lava(0,0,8,2);journal.invalidate_all();CHECK(journal.take_lava(0,0,8)==0);
}

void burning_world_capture_continues_while_sleeping_and_moving() {
    namespace chemistry = material_lifecycle;
    Coordinator coordinator(small_config());
    constexpr std::int64_t x = 31, y = 31;
    CHECK(coordinator.edit(x, y, {Material::Wood, 219, 5, 654}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(x, y + 1, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    // These are actual World opportunities before promotion, not an authored
    // countdown substituted after the transfer.
    for (unsigned i = 0; i < 2; ++i) CHECK(coordinator.step().outcome == Outcome::Accepted);
    const auto captured = coordinator.inspect_world(x, y);
    CHECK(captured.material == Material::Wood && captured.state_b == 4);
    CHECK(captured.state_a == 219 && captured.temperature == 654);
    CHECK(coordinator.edit(x, y + 1, empty()).outcome == Outcome::Accepted);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(activate(coordinator, prepared.shard));
    const auto* shard = coordinator.registry().find(prepared.shard);
    const auto stable_bounds = shard->bounds();
    constexpr std::size_t cell = 4; // Centre of the tight one-cell payload plus port ring.
    CHECK(shard->payload(cell) == captured);
    auto expected = captured;
    for (unsigned i = 0; i < 12 && expected.material == Material::Wood; ++i) {
        const auto next_tick = coordinator.world().completed_tick_index() + 1;
        auto transition = chemistry::combustible(expected.material, expected.state_a,
            expected.state_b, chemistry::lane_due(next_tick, x, y, 2, 191), false);
        // The last step is terrain's own: one cell in eight leaves Ash, by the same draw.
        if (transition.write && transition.material == Material::Empty &&
            chemistry::random(next_tick, x, y, 15) < chemistry::fuel_profile(Material::Wood).ash) transition.material = Material::Ash;
        if (transition.write) expected = {transition.material, transition.state_a, transition.state_b, expected.temperature};
        auto poses = next_poses(coordinator);
        CHECK(poses.size() == 1);
        poses[0].sleeping = true;
        poses[0].x += .15; poses[0].rotation += .01;
        CHECK(coordinator.step(poses).outcome == Outcome::Accepted);
        CHECK(coordinator.world().completed_tick_index() == next_tick);
        CHECK(shard->payload(cell) == expected);
        CHECK(shard->bounds() == stable_bounds); // Motion does not reseed logical lanes.
        install_geometry(coordinator);
    }
    CHECK(expected.material == Material::Empty || expected.material == Material::Ash);
    CHECK(shard->counts().structural == 0);
    CHECK(coordinator.accounting().destroyed[static_cast<std::uint8_t>(Material::Wood)] == 1);
    CHECK(coordinator.accounting().created[static_cast<std::uint8_t>(Material::Smoke)] == 0);
    CHECK(coordinator.accounting().created[static_cast<std::uint8_t>(Material::Fire)] == 0);
}

void blocked_product_lifetime_and_draining_inventory() {
    auto config = small_config(); config.transfer_budget = 0;
    Coordinator coordinator(config);
    constexpr int x = 31, y = 31;
    CHECK(coordinator.edit(x, y, {Material::Wood, 77, 8, 510}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(x, y + 1, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(x, y + 1, empty()).outcome == Outcome::Accepted);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(activate(coordinator, prepared.shard));
    // Actual resident occupied destinations prevent output. The product must
    // still occupy one spatial local carrier; it is not an outbox copy.
    for (int dy = -4; dy <= 4; ++dy) for (int dx = -4; dx <= 4; ++dx)
        if (dx || dy) CHECK(coordinator.edit(x + dx, y + dy, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    const auto* shard = coordinator.registry().find(prepared.shard);
    for (unsigned i = 0; i < 3 && shard->counts().products == 0; ++i) sleeping_step(coordinator);
    CHECK(shard->counts().products == 1);
    std::size_t product = shard->area();
    for (std::size_t at = 0; at < shard->area(); ++at) if (shard->role(at) == Role::Product) product = at;
    CHECK(product < shard->area());
    if (product >= shard->area()) return;
    constexpr unsigned life = material_lifecycle::kWoodFireLifetime;
    CHECK(shard->payload(product).material == Material::Fire && shard->payload(product).state_a == life);
    CHECK(shard->schedule(product).birth_tick == coordinator.world().completed_tick_index());
    CHECK(shard->schedule(product).next_due_tick > shard->schedule(product).birth_tick);
    const auto birth = shard->schedule(product).birth_tick;
    const auto incarnation = shard->schedule(product).incarnation;
    for (unsigned tick = 1; tick <= life; ++tick) {
        sleeping_step(coordinator);
        CHECK(shard->counts().products == 1);
        CHECK(shard->occupied(product) && !shard->structural(product));
        CHECK(coordinator.world().completed_tick_index() == birth + tick);
        if (tick < life) {
            CHECK(shard->payload(product).material == Material::Fire);
            CHECK(shard->payload(product).state_a == life - tick);
            CHECK(shard->schedule(product).incarnation == incarnation);
        }
    }
    CHECK(shard->payload(product).material == Material::Smoke);
    CHECK(shard->payload(product).state_a == material_lifecycle::kSpentFlameSmoke);
    CHECK(shard->schedule(product).incarnation != incarnation);
    CHECK(shard->counts().structural == 0 && shard->phase() == Phase::Draining);
    CHECK(shard->owns_inventory() && shard->counts().products == 1);
    CHECK(coordinator.accounting().created[static_cast<std::uint8_t>(Material::Fire)] == 1);
    CHECK(coordinator.accounting().destroyed[static_cast<std::uint8_t>(Material::Fire)] == 1);
    CHECK(coordinator.accounting().created[static_cast<std::uint8_t>(Material::Smoke)] == 1);
    CHECK(coordinator.accounting().destroyed[static_cast<std::uint8_t>(Material::Wood)] == 1);
    CHECK(coordinator.accounting().emitted[static_cast<std::uint8_t>(Material::Fire)] == 0);
    CHECK(world_population(coordinator, Material::Fire) == 0);
    CHECK(world_population(coordinator, Material::Smoke) == 0);
}

void chemistry_perforates_geometry_beyond_eight_shapes() {
    Coordinator coordinator(small_config());
    std::uint32_t removed = 0;
    for (int y = 30; y < 45; ++y) for (int x = 30; x < 45; ++x) {
        const bool hole = x == 37 || (x > 30 && x < 44 && y > 30 && y < 44 && x % 2 == 0 && y % 2 == 0);
        removed += hole;
        CHECK(coordinator.edit(x, y, {Material::Wood, 0, static_cast<std::uint8_t>(hole ? 1 : 0), 200}).outcome == Outcome::Accepted);
    }
    for (int x = 30; x < 45; ++x)
        CHECK(coordinator.edit(x, 45, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    for (int x = 30; x < 45; ++x) CHECK(coordinator.edit(x, 45, empty()).outcome == Outcome::Accepted);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(activate(coordinator, prepared.shard));
    const auto* shard = coordinator.registry().find(prepared.shard);
    const auto origin = shard->bounds();
    for (unsigned tick = 0; tick < 2; ++tick) {
        const auto obsolete = geometry_ack(coordinator, prepared.shard);
        CHECK(coordinator.step(next_poses(coordinator)).outcome == Outcome::Accepted);
        CHECK(coordinator.paused());
        const auto now = coordinator.world().completed_tick_index();
        CHECK(coordinator.acknowledge(obsolete).outcome == Outcome::Stale);
        CHECK(coordinator.step(next_poses(coordinator)).outcome == Outcome::Fenced);
        CHECK(coordinator.world().completed_tick_index() == now);
        install_geometry(coordinator);
    }
    CHECK(shard->counts().structural == 225 - removed);
    CHECK(shard->geometry().shapes.size() > 8);
    CHECK(shard->geometry().split_pending && shard->geometry().islands == 2);
    CHECK(shard->geometry().mass.mass == 225 - removed);
    CHECK(shard->bounds() == origin);
    CHECK(shard->chemistry_allowed());
    std::vector<unsigned> cover(shard->area());
    for (const auto& shape : shard->geometry().shapes)
        for (unsigned y = shape.y; y < shape.y + shape.height; ++y)
            for (unsigned x = shape.x; x < shape.x + shape.width; ++x)
                ++cover[static_cast<std::size_t>(y) * origin.width + x];
    for (std::size_t at = 0; at < shard->area(); ++at)
        CHECK(cover[at] == static_cast<unsigned>(shard->structural(at)));
    const std::uint32_t surviving_cell = origin.width + 1;
    CHECK(coordinator.ignite_shard(prepared.shard, surviving_cell).outcome == Outcome::Accepted);
    sleeping_step(coordinator); sleeping_step(coordinator);
    CHECK(shard->payload(surviving_cell).material == Material::Wood);
    CHECK(shard->payload(surviving_cell).state_b < 240); // Split-pending does not freeze burning.
}

void authentic_fire_output_world_smoke_and_receipt_retirement() {
    auto config = small_config(); config.transfer_budget = 0;
    Coordinator coordinator(config);
    const auto handle = single_wood(coordinator, 31, 31, 8);
    const auto* shard = coordinator.registry().find(handle);
    CHECK(shard != nullptr);
    if (!shard) return;
    for (unsigned i = 0; i < 3 && shard->counts().products == 0; ++i) sleeping_step(coordinator);
    std::uint32_t product = static_cast<std::uint32_t>(shard->area());
    for (std::uint32_t at = 0; at < shard->area(); ++at)
        if (shard->payload(at).material == Material::Fire) product = at;
    CHECK(product < shard->area());
    if (product >= shard->area()) return;
    const auto payload = shard->payload(product);
    CHECK(payload.material == Material::Fire && payload.state_a == material_lifecycle::kWoodFireLifetime);
    const auto bounds = shard->bounds();
    const auto wx = bounds.x + product % bounds.width, wy = bounds.y + product / bounds.width;
    CHECK(coordinator.edit(wx, wy, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    const auto blocked = transfer_request(coordinator, handle, product, wx, wy, payload);
    CHECK(coordinator.emit(blocked).outcome == Outcome::DestinationUnavailable);
    CHECK(shard->payload(product) == payload && shard->counts().products == 1);
    CHECK(coordinator.accounting().emitted[static_cast<std::uint8_t>(Material::Fire)] == 0);
    CHECK(coordinator.edit(wx, wy, empty()).outcome == Outcome::Accepted);
    // A prior refusal stays terminal even after its destination becomes empty.
    CHECK(coordinator.emit(blocked).outcome == Outcome::DestinationUnavailable);
    CHECK(coordinator.inspect_world(wx, wy).material == Material::Empty);
    auto delivered = transfer_request(coordinator, handle, product, wx, wy, payload);
    auto future = delivered; future.sequence += 17;
    const auto sequence = coordinator.next_transaction();
    CHECK(coordinator.emit(future).outcome == Outcome::Stale);
    CHECK(coordinator.next_transaction() == sequence);
    CHECK(coordinator.emit(delivered).outcome == Outcome::Accepted);
    CHECK(coordinator.inspect_world(wx, wy) == payload);
    CHECK(shard->role(product) == Role::Empty && !shard->occupied(product));
    CHECK(coordinator.accounting().emitted[static_cast<std::uint8_t>(Material::Fire)] == 1);
    CHECK(world_population(coordinator, Material::Fire) == 1);
    CHECK(coordinator.emit(delivered).outcome == Outcome::Accepted);
    CHECK(world_population(coordinator, Material::Fire) == 1);
    check_population_balance(coordinator);
    auto altered = delivered; --altered.expected.state_a;
    CHECK(coordinator.emit(altered).outcome == Outcome::Stale);
    bool world_smoke = false;
    for (unsigned tick = 0; tick < material_lifecycle::kWoodFireLifetime + 8U && !world_smoke; ++tick) {
        sleeping_step(coordinator);
        world_smoke = world_population(coordinator, Material::Smoke) != 0;
    }
    CHECK(world_smoke);
    CHECK(coordinator.accounting().created[static_cast<std::uint8_t>(Material::Smoke)] == 0);
    check_population_balance(coordinator);
    const auto population = coordinator.world().quantity_ledger().material_cells;
    // Evict detailed receipts; the monotonic retired sequence may not reopen.
    for (unsigned i = 0; i < 80; ++i) {
        auto refused = delivered; refused.sequence = coordinator.next_transaction();
        ++refused.capability_version;
        CHECK(coordinator.emit(refused).outcome != Outcome::Accepted);
    }
    CHECK(coordinator.emit(delivered).outcome == Outcome::Expired);
    CHECK(coordinator.world().quantity_ledger().material_cells == population);
    CHECK(coordinator.reset(0, 1).outcome == Outcome::Accepted);
    CHECK(coordinator.emit(delivered).outcome == Outcome::Retired);
    check_population_balance(coordinator);
}

void real_falling_sand_ingress_aba_and_destroyed_pocket() {
    auto config = small_config(); config.transfer_budget = 0;
    Coordinator coordinator(config);
    const auto handle = open_pocket(coordinator);
    auto* shard = CoordinatorTestAccess::registry(coordinator).find(handle);
    CHECK(shard != nullptr);
    if (!shard) return;
    const auto bounds = shard->bounds();
    const auto pocket = static_cast<std::uint32_t>((31 - bounds.y) * bounds.width + 31 - bounds.x);
    CHECK(shard->role(pocket) == Role::Empty);
    const auto geometry_before = shard->geometry();
    CHECK(coordinator.edit(31, 27, {Material::Sand, 213, 217, -470}).outcome == Outcome::Accepted);
    bool arrived = false;
    for (unsigned step = 0; step < 16 && !arrived; ++step) {
        sleeping_step(coordinator);
        arrived = coordinator.inspect_world(31, 31).material == Material::Sand;
    }
    CHECK(arrived);
    CHECK(coordinator.inspect_world(31, 27).material == Material::Empty);
    if (!arrived) return;
    const auto payload = coordinator.inspect_world(31, 31);
    CHECK(payload.temperature == -470);
    auto unsupported = transfer_request(coordinator, handle, pocket, 31, 31, payload);
    unsupported.expected.material = Material::Water;
    CHECK(coordinator.ingest(unsupported).outcome == Outcome::Unsupported);
    CHECK(coordinator.inspect_world(31, 31) == payload && shard->counts().cargo == 0);
    const auto stale = transfer_request(coordinator, handle, pocket, 31, 31, payload);
    auto& world = CoordinatorTestAccess::world(coordinator);
    CHECK(world.set_cell_state(31, 31, Material::Dust, 0, 0));
    CHECK(world.set_cell_state(31, 31, Material::Sand, payload.state_a, payload.state_b));
    world.set_temperature(31, 31, payload.temperature);
    CHECK(coordinator.inspect_world(31, 31) == payload);
    CHECK(coordinator.ingest(stale).outcome == Outcome::Stale);
    CHECK(world_population(coordinator, Material::Sand) == 1 && shard->counts().cargo == 0);
    const auto request = transfer_request(coordinator, handle, pocket, 31, 31, payload);
    CHECK(coordinator.ingest(request).outcome == Outcome::Accepted);
    CHECK(coordinator.inspect_world(31, 31).material == Material::Empty);
    CHECK(shard->payload(pocket) == payload && shard->role(pocket) == Role::Cargo);
    CHECK(!shard->structural(pocket) && shard->counts().structural == 5 && shard->counts().cargo == 1);
    CHECK(coordinator.accounting().ingested[static_cast<std::uint8_t>(Material::Sand)] == 1);
    CHECK(coordinator.ingest(request).outcome == Outcome::Accepted);
    CHECK(shard->counts().cargo == 1 && world_population(coordinator, Material::Sand) == 0);
    check_population_balance(coordinator);
    sleeping_step(coordinator);
    CHECK(shard->geometry().mass.mass == 6);
    CHECK(shard->geometry().mask_digest == geometry_before.mask_digest);
    CHECK(shard->geometry().shape_digest != geometry_before.shape_digest); // Mass is bound to the receipt.
    CHECK(coordinator.world().transient_obstacle_at(31, 31) != 0); // Cargo reserves native occupancy.
    // A deterministic material-state fixture makes the next real combustion
    // opportunities consume the retainers. The Sand is never a structural bond.
    const auto tick = coordinator.world().completed_tick_index();
    for (std::uint32_t at = 0; at < shard->area(); ++at) if (shard->structural(at)) {
        auto burning = shard->payload(at); burning.state_b = 1;
        CHECK(shard->set_cell(at, burning, Role::Structural, tick) == Outcome::Accepted);
    }
    sleeping_step(coordinator); sleeping_step(coordinator);
    CHECK(shard->counts().structural == 0 && shard->counts().cargo == 1);
    CHECK(shard->phase() == Phase::Draining && shard->owns_inventory());
    CHECK(shard->payload(pocket) == payload);
    sleeping_step(coordinator); // Retired body mask is now absent; release anchor remains.
    CHECK(coordinator.world().transient_obstacle_at(31, 31) == 0);
    CHECK(coordinator.edit(31, 31, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    auto release = transfer_request(coordinator, handle, pocket, 31, 31, payload);
    CHECK(coordinator.emit(release).outcome == Outcome::DestinationUnavailable);
    CHECK(shard->payload(pocket) == payload);
    CHECK(coordinator.edit(31, 31, empty()).outcome == Outcome::Accepted);
    release = transfer_request(coordinator, handle, pocket, 31, 31, payload);
    CHECK(coordinator.emit(release).outcome == Outcome::Accepted);
    CHECK(coordinator.inspect_world(31, 31) == payload && shard->counts().cargo == 0);
    CHECK(coordinator.accounting().emitted[static_cast<std::uint8_t>(Material::Sand)] == 1);
    CHECK(coordinator.emit(release).outcome == Outcome::Accepted);
    CHECK(world_population(coordinator, Material::Sand) == 1);
    check_population_balance(coordinator);
}

void wide_rotated_pocket_admits_real_falling_sand() {
    Coordinator coordinator(small_config());
    const auto handle = open_pocket(coordinator, 3);
    const auto* shard = coordinator.registry().find(handle);
    CHECK(shard != nullptr);
    if (!shard) return;
    auto poses = next_poses(coordinator);
    poses[0].x += .13; poses[0].y += .07; poses[0].rotation = .01;
    CHECK(coordinator.step(poses).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(31, 27, {Material::Sand, 213, 217, -470}).outcome == Outcome::Accepted);
    Payload at_aperture{};
    bool observed_world_arrival = false;
    for (unsigned tick = 0; tick < 16 && shard->counts().cargo == 0; ++tick) {
        sleeping_step(coordinator);
        const auto source = coordinator.inspect_world(31, 31);
        if (source.material == Material::Sand) {at_aperture = source; observed_world_arrival = true;}
    }
    CHECK(observed_world_arrival);
    CHECK(shard->counts().cargo == 1);
    CHECK(coordinator.accounting().ingested[static_cast<std::uint8_t>(Material::Sand)] == 1);
    CHECK(world_population(coordinator, Material::Sand) == 0);
    for (std::size_t at = 0; at < shard->area(); ++at) if (shard->role(at) == Role::Cargo) {
        CHECK(shard->payload(at) == at_aperture);
        CHECK(!shard->structural(at));
    }
    CHECK(shard->geometry().mass.mass == 8); // Seven retainers and one actual grain.
}

void overlap_relocation_cannot_create_a_pocket_entry_witness() {
    Coordinator coordinator(small_config());
    const auto handle = open_pocket(coordinator, 3);
    const auto* shard = coordinator.registry().find(handle);
    CHECK(shard != nullptr);
    if (!shard) return;
    const auto before = next_poses(coordinator)[0];
    std::array<std::pair<int, int>, 256> origins{};
    std::array<Outcome, 256> entry_outcomes{};
    unsigned next_identity = 1;
    for (int y = 27; y <= 36; ++y) for (int x = 25; x <= 38; ++x) {
        if (coordinator.world().transient_obstacle_at(x, y) || (y == 31 && x >= 30 && x <= 32)) continue;
        CHECK(coordinator.edit(x, y, {Material::Sand, static_cast<std::uint16_t>(next_identity), 217, -470}).outcome
            == Outcome::Accepted);
        origins[next_identity++] = {x, y};
    }
    auto after = next_poses(coordinator);
    after[0].x += .25;
    for (unsigned id = 1; id < next_identity; ++id) {
        const auto [x, y] = origins[id];
        entry_outcomes[id] = contact::sand_pocket_witness(*shard,
            {before.x, before.y, before.rotation}, {after[0].x, after[0].y, after[0].rotation},
            {x + .5, y + .5}).outcome;
    }
    // Mechanical overlap resolution is conservative World relocation, never
    // permission to create ingress through a retaining side/floor. Preserve
    // each original World source witness before any relocation can erase it.
    CHECK(coordinator.step(after).outcome == Outcome::Accepted);
    for (std::size_t at = 0; at < shard->area(); ++at) if (shard->role(at) == Role::Cargo) {
        const auto payload = shard->payload(at);
        CHECK(payload.state_a > 0 && payload.state_a < next_identity);
        if (payload.state_a > 0 && payload.state_a < next_identity)
            CHECK(entry_outcomes[payload.state_a] == Outcome::Accepted);
        CHECK(payload.state_b == 217 && payload.temperature == -470);
    }
    CHECK(owned_population(coordinator, Material::Sand) == next_identity - 1);
    check_population_balance(coordinator);
}

void side_entry_refusal_cannot_be_laundered_by_a_stationary_pose() {
    for (const bool reset : {false, true}) {
        Coordinator coordinator(small_config());
        auto handle = open_pocket(coordinator);
        const Shard* shard = coordinator.registry().find(handle);
        CHECK(shard != nullptr);
        if (!shard) return;
        auto right = next_poses(coordinator); right[0].x += 2;
        CHECK(coordinator.step(right).outcome == Outcome::Accepted);
        CHECK(coordinator.edit(31, 31, {Material::Sand, 213, 217, -470}).outcome == Outcome::Accepted);
        const auto original_witness = coordinator.world_witness(31, 31);
        auto left = next_poses(coordinator); left[0].x -= 2;
        CHECK(coordinator.step(left).outcome == Outcome::Accepted);
        CHECK(shard->counts().cargo == 0);
        // If swept collision relocated the grain and ordinary World transport
        // admitted it through the aperture afterward, that is legitimate. If
        // the exact World carrier never moved, "already inside" cannot erase
        // its known invalid entry on the next stationary pose.
        const bool unchanged_enclosure = coordinator.inspect_world(31, 31).material == Material::Sand &&
            coordinator.world_witness(31, 31) == original_witness;
        for (unsigned tick = 0; tick < 4; ++tick) {
            sleeping_step(coordinator);
            CHECK(!unchanged_enclosure || shard->counts().cargo == 0);
            CHECK(CoordinatorTestAccess::ingress_fences(coordinator) <= 1);
        }
        CHECK(world_population(coordinator, Material::Sand) + shard->counts().cargo == 1);
        check_population_balance(coordinator);
        if (reset) {
            const auto retired_handle=handle;
            CHECK(coordinator.reset(0, 18).outcome == Outcome::Accepted);
            CHECK(CoordinatorTestAccess::ingress_fences(coordinator) == 0);
            handle = open_pocket(coordinator);
            shard = coordinator.registry().find(handle);
            CHECK(handle.id>retired_handle.id && handle.session>retired_handle.session);
            const auto pocket=static_cast<std::uint32_t>((31-shard->bounds().y)*shard->bounds().width+31-shard->bounds().x);
            CHECK(!CoordinatorTestAccess::pocket_fenced(coordinator,handle,pocket));
            CHECK(CoordinatorTestAccess::pocket_fenced(coordinator,retired_handle,pocket));
            auto stale=handle;++stale.generation;
            CHECK(CoordinatorTestAccess::pocket_fenced(coordinator,stale,pocket));
            stale=handle;++stale.session;
            CHECK(CoordinatorTestAccess::pocket_fenced(coordinator,stale,pocket));
        } else {
            CHECK(coordinator.edit(31, 31, empty()).outcome == Outcome::Accepted);
            sleeping_step(coordinator); // An actually empty aperture clears its history.
            CHECK(CoordinatorTestAccess::ingress_fences(coordinator) == 0);
        }
        CHECK(coordinator.edit(31, 27, {Material::Sand, 137, 41, 315}).outcome == Outcome::Accepted);
        for (unsigned tick = 0; tick < 16 && shard->counts().cargo == 0; ++tick) sleeping_step(coordinator);
        CHECK(shard->counts().cargo == 1 && world_population(coordinator, Material::Sand) == 0);
        check_population_balance(coordinator);
    }
}

void segmented_motion_preserves_invalid_pocket_entry_until_semantic_ingress() {
    Coordinator coordinator(small_config());
    const auto handle=open_pocket(coordinator);
    const auto* shard=coordinator.registry().find(handle);CHECK(shard!=nullptr);
    if (!shard) return;
    const auto tick=coordinator.world().completed_tick_index();
    auto right=next_poses(coordinator);right[0].x+=2;
    CHECK(coordinator.accept_motion(right).outcome==Outcome::Accepted);
    CHECK(coordinator.edit(31,31,{Material::Sand,213,217,-470}).outcome==Outcome::Accepted);
    const auto source=coordinator.world_witness(31,31);
    auto left=next_poses(coordinator);left[0].x-=2;
    const auto contact_ns_before=coordinator.metrics().contact_ns;
    CHECK(coordinator.accept_motion(left).outcome==Outcome::Accepted);
    CHECK(coordinator.metrics().contact_ns>contact_ns_before);
    CHECK(coordinator.world().completed_tick_index()==tick);
    CHECK(shard->counts().cargo==0);
    CHECK(coordinator.inspect_world(31,31).material==Material::Sand);
    CHECK(coordinator.world_witness(31,31)==source);
    CHECK(CoordinatorTestAccess::ingress_fences(coordinator)==1);
    // Several accepted no-advance pose segments cannot relabel a known side
    // entry as a legitimate stationary "already inside" carrier on next tick.
    for (unsigned segment=0;segment<3;++segment) {
        CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome==Outcome::Accepted);
        CHECK(coordinator.world().completed_tick_index()==tick);
        CHECK(shard->counts().cargo==0);
        CHECK(CoordinatorTestAccess::ingress_fences(coordinator)==1);
    }
    sleeping_step(coordinator);
    CHECK(shard->counts().cargo==0);
    CHECK(world_population(coordinator,Material::Sand)==1);
    CHECK(CoordinatorTestAccess::ingress_fences(coordinator)==1);
    check_population_balance(coordinator);
    CHECK(coordinator.edit(31,31,empty()).outcome==Outcome::Accepted);
    CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome==Outcome::Accepted);
    CHECK(CoordinatorTestAccess::ingress_fences(coordinator)==0);
}

void refused_motion_preserves_existing_invalid_entry_history() {
    Coordinator coordinator(small_config());
    const auto handle=open_pocket(coordinator);
    const auto* shard=coordinator.registry().find(handle);
    CHECK(shard!=nullptr);
    if (!shard) return;
    auto right=next_poses(coordinator);right[0].x+=2;
    CHECK(coordinator.accept_motion(right).outcome==Outcome::Accepted);
    const Payload sand{Material::Sand,213,217,-470};
    CHECK(coordinator.edit(31,31,sand).outcome==Outcome::Accepted);
    auto left=next_poses(coordinator);left[0].x-=2;
    CHECK(coordinator.accept_motion(left).outcome==Outcome::Accepted);
    CHECK(CoordinatorTestAccess::ingress_fences(coordinator)==1);
    const auto witness=coordinator.world_witness(31,31);
    const auto original=coordinator.snapshot().bodies[0].pose;
    const auto tick=coordinator.world().completed_tick_index();
    CHECK(coordinator.edit(34,31,{Material::Sand,71,0,200}).outcome==Outcome::Accepted);
    auto capacity=CoordinatorTestAccess::remove_relocation_capacity(coordinator);
    right=next_poses(coordinator);right[0].x+=2;
    // The proposed aperture is clear, but another grain blocks the proposed
    // collider and forces precommit refusal. A discarded pose cannot erase
    // the old aperture's still-applicable side-entry history.
    CHECK(coordinator.accept_motion(right).outcome==Outcome::Capacity);
    CHECK(coordinator.world().completed_tick_index()==tick);
    CHECK(coordinator.snapshot().bodies[0].pose.x==original.x);
    CHECK(coordinator.snapshot().bodies[0].pose.pose_serial==original.pose_serial);
    CHECK(coordinator.inspect_world(31,31)==sand && coordinator.world_witness(31,31)==witness);
    CHECK(CoordinatorTestAccess::ingress_fences(coordinator)==1);
    CoordinatorTestAccess::restore_relocation_capacity(coordinator,capacity);
    CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome==Outcome::Accepted);
    CHECK(coordinator.step(next_poses(coordinator)).outcome==Outcome::Accepted);
    CHECK(shard->counts().cargo==0);
    CHECK(CoordinatorTestAccess::ingress_fences(coordinator)==1);
    CHECK(world_population(coordinator,Material::Sand)==2);
    check_population_balance(coordinator);
}

void injected_ingress_history_capacity_keeps_inventory_and_reset_live() {
    Coordinator coordinator(small_config());
    const auto handle = open_pocket(coordinator);
    auto right = next_poses(coordinator); right[0].x += 2;
    CHECK(coordinator.step(right).outcome == Outcome::Accepted);
    const Payload sand{Material::Sand, 213, 217, -470};
    CHECK(coordinator.edit(31, 31, sand).outcome == Outcome::Accepted);
    CoordinatorTestAccess::remove_ingress_history_capacity(coordinator);
    const auto tick = coordinator.world().completed_tick_index();
    auto left = next_poses(coordinator); left[0].x -= 2;
    CHECK(coordinator.step(left).outcome == Outcome::Quarantined);
    CHECK(coordinator.world().completed_tick_index() == tick);
    CHECK(coordinator.inspect_world(31, 31) == sand);
    CHECK(coordinator.registry().find(handle)->counts().cargo == 0);
    CHECK(coordinator.registry().find(handle)->counts().structural == 5);
    check_population_balance(coordinator);
    CHECK(coordinator.reset(0, 19).outcome == Outcome::Accepted);
    CHECK(coordinator.registry().find(handle) == nullptr);
    CHECK(!coordinator.snapshot().quarantined);
    check_population_balance(coordinator);
}

void zero_automatic_budget_cannot_bypass_history_through_public_ingress() {
    auto config = small_config(); config.transfer_budget = 0;
    Coordinator coordinator(config);
    const auto handle = open_pocket(coordinator);
    const auto* shard = coordinator.registry().find(handle);
    CHECK(shard != nullptr);
    if (!shard) return;
    const auto bounds = shard->bounds();
    const auto pocket = static_cast<std::uint32_t>((31 - bounds.y) * bounds.width + 31 - bounds.x);
    auto right = next_poses(coordinator); right[0].x += 2;
    CHECK(coordinator.step(right).outcome == Outcome::Accepted);
    const Payload sand{Material::Sand, 213, 217, -470};
    CHECK(coordinator.edit(31, 31, sand).outcome == Outcome::Accepted);
    auto left = next_poses(coordinator); left[0].x -= 2;
    CHECK(coordinator.step(left).outcome == Outcome::Accepted);
    sleeping_step(coordinator);
    CHECK(shard->counts().cargo == 0 && coordinator.inspect_world(31, 31) == sand);
    const auto request = transfer_request(coordinator, handle, pocket, 31, 31, sand);
    CHECK(coordinator.ingest(request).outcome == Outcome::Fenced);
    CHECK(shard->counts().cargo == 0 && coordinator.inspect_world(31, 31) == sand);
    CHECK(coordinator.ingest(request).outcome == Outcome::Fenced);
    check_population_balance(coordinator);
    CHECK(coordinator.edit(31, 31, empty()).outcome == Outcome::Accepted);
    sleeping_step(coordinator);
    CHECK(CoordinatorTestAccess::ingress_fences(coordinator) == 0);
    CHECK(coordinator.edit(31, 27, sand).outcome == Outcome::Accepted);
    for (unsigned tick = 0; tick < 16 && coordinator.inspect_world(31, 31).material != Material::Sand; ++tick)
        sleeping_step(coordinator);
    CHECK(coordinator.inspect_world(31, 31).material == Material::Sand);
    const auto fresh = transfer_request(coordinator, handle, pocket, 31, 31, coordinator.inspect_world(31, 31));
    CHECK(coordinator.ingest(fresh).outcome == Outcome::Accepted);
    CHECK(shard->counts().cargo == 1 && world_population(coordinator, Material::Sand) == 0);
    check_population_balance(coordinator);
}

void exhausted_transfer_budget_still_records_later_body_entry_history() {
    auto config = small_config(); config.transfer_budget = 1;
    Coordinator coordinator(config);
    const auto first_handle = open_pocket(coordinator, 1, 31);
    const auto second_handle = open_pocket(coordinator, 1, 71);
    const auto* first = coordinator.registry().find(first_handle);
    const auto* second = coordinator.registry().find(second_handle);
    CHECK(first && second);
    if (!first || !second) return;
    auto right = next_poses(coordinator);
    for (auto& pose : right) if (pose.shard == second_handle) pose.x += 2;
    CHECK(coordinator.step(right).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(31, 27, {Material::Sand, 213, 217, -470}).outcome == Outcome::Accepted);
    for (unsigned tick = 0; tick < 16 && coordinator.inspect_world(31, 31).material != Material::Sand; ++tick)
        sleeping_step(coordinator);
    CHECK(coordinator.inspect_world(31, 31).material == Material::Sand && first->counts().cargo == 0);
    CHECK(coordinator.edit(71, 31, {Material::Sand, 213, 217, -470}).outcome == Outcome::Accepted);
    const auto witness = coordinator.world_witness(71, 31);
    auto left = next_poses(coordinator);
    for (auto& pose : left) if (pose.shard == second_handle) pose.x -= 2;
    CHECK(coordinator.step(left).outcome == Outcome::Accepted);
    CHECK(first->counts().cargo == 1 && second->counts().cargo == 0);
    const bool unchanged_enclosure = coordinator.inspect_world(71, 31).material == Material::Sand &&
        coordinator.world_witness(71, 31) == witness;
    install_geometry(coordinator); sleeping_step(coordinator);
    CHECK(!unchanged_enclosure || second->counts().cargo == 0);
    CHECK(world_population(coordinator, Material::Sand) + first->counts().cargo + second->counts().cargo == 2);
    CHECK(CoordinatorTestAccess::ingress_fences(coordinator) <= 1);
    check_population_balance(coordinator);
}

void historical_water_exposure_survives_geometry_and_rejects_replacement() {
    namespace chemistry = material_lifecycle;
    for (const bool replace_cell : {false, true}) {
        auto config = small_config(); config.transfer_budget = 0;
        Coordinator coordinator(config);
        constexpr int y = 31;
        int x = 20;
        while (x < 60 && !(chemistry::lane_phase(x, y, 2, 191) == 1 &&
                          chemistry::lane_phase(x + 1, y, 2, 191) == 0)) ++x;
        CHECK(x < 60);
        CHECK(coordinator.edit(x, y, {Material::Wood, 177, 11, 520}).outcome == Outcome::Accepted);
        CHECK(coordinator.edit(x + 1, y, {Material::Wood, 0, 1, 200}).outcome == Outcome::Accepted);
        CHECK(coordinator.edit(x, y + 1, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
        CHECK(coordinator.edit(x, y + 1, empty()).outcome == Outcome::Accepted);
        const auto prepared = discover(coordinator);
        CHECK(prepared.outcome == Outcome::Accepted);
        if (prepared.outcome != Outcome::Accepted) return;
        CHECK(activate(coordinator, prepared.shard));
        auto* shard = CoordinatorTestAccess::registry(coordinator).find(prepared.shard);
        const auto bounds = shard->bounds();
        const auto target = static_cast<std::uint32_t>((y - bounds.y) * bounds.width + x - bounds.x);
        const auto incarnation = shard->schedule(target).incarnation;
        const auto original_geometry = shard->geometry().revision;
        CHECK(coordinator.edit(x - 1, y - 1, {Material::Water, 255, 0, 200}).outcome == Outcome::Accepted);
        const auto quantity = coordinator.world().quantity_ledger().water_visible;
        CHECK(coordinator.step(next_poses(coordinator)).outcome == Outcome::Accepted);
        CHECK(shard->payload(target).state_b == 11); // Contact arrived on the off-lane tick.
        CHECK(shard->geometry().revision > original_geometry);
        CHECK(coordinator.accounting().accepted_exposures >= 1 && coordinator.accounting().consumed_exposures == 0);
        CHECK(!CoordinatorTestAccess::exposures(coordinator).empty());
        CHECK(CoordinatorTestAccess::exposures(coordinator).front().geometry_revision == original_geometry);
        install_geometry(coordinator);
        if (replace_cell) {
            // The same historical fact may not act on a replacement owner.
            const auto wb = coordinator.config().world_bounds;
            for (auto wy = wb.y; wy < wb.y + wb.height; ++wy)
                for (auto wx = wb.x; wx < wb.x + wb.width; ++wx)
                    if (coordinator.inspect_world(wx, wy).material == Material::Water)
                        CHECK(coordinator.edit(wx, wy, empty()).outcome == Outcome::Accepted);
            CHECK(shard->set_cell(target, shard->payload(target), Role::Structural,
                coordinator.world().completed_tick_index(), true) == Outcome::Accepted);
            CHECK(shard->schedule(target).incarnation != incarnation);
        }
        auto departed = next_poses(coordinator);
        departed[0].x += 3.0;
        CHECK(coordinator.step(departed).outcome == Outcome::Accepted);
        if (replace_cell) {
            CHECK(shard->payload(target).state_b == 10);
            CHECK(coordinator.accounting().extinguished == 0 && coordinator.accounting().consumed_exposures == 0);
        } else {
            CHECK(shard->payload(target).state_b == 0);
            CHECK(shard->payload(target).state_a == 177 && shard->payload(target).temperature == 520);
            // Ten steps from the end it had burnt far enough to stay as char, like a beam in place.
            CHECK(shard->payload(target).material == Material::CharredTimber);
            CHECK(shard->schedule(target).incarnation != incarnation);
            CHECK(coordinator.accounting().extinguished == 1 && coordinator.accounting().consumed_exposures == 1);
            CHECK(coordinator.world().quantity_ledger().water_visible == quantity);
            bool current_water = false;
            for (int dy = -1; dy <= 1; ++dy) for (int dx = -1; dx <= 1; ++dx)
                current_water = current_water || coordinator.inspect_world(x + 3 + dx, y + dy).material == Material::Water;
            CHECK(!current_water); // The valid earlier exposure survived departure.
            CHECK(coordinator.ignite_shard(prepared.shard, target).outcome == Outcome::Accepted);
            auto further = next_poses(coordinator); further[0].x += 3.0;
            CHECK(coordinator.step(further).outcome == Outcome::Accepted);
            install_geometry(coordinator);
            sleeping_step(coordinator);
            CHECK(shard->payload(target).state_b > 0 && shard->payload(target).state_b < 240);
            CHECK(coordinator.accounting().consumed_exposures == 1); // No stale replay after re-ignition.
        }
    }
}

void exposure_capacity_refuses_without_partial_pose_or_clock() {
    auto config = small_config(); config.exposure_capacity = 1;
    Coordinator coordinator(config);
    make_supported(coordinator, 30, 30, Material::Wood, 11); erase_support(coordinator);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(activate(coordinator, prepared.shard));
    for (int x = 30; x <= 32; ++x)
        CHECK(coordinator.edit(x, 29, {Material::Water, 255, 0, 200}).outcome == Outcome::Accepted);
    auto poses = next_poses(coordinator);
    const auto previous = poses[0];
    poses[0].x += .25;
    const auto tick = coordinator.world().completed_tick_index();
    const auto inventory = coordinator.registry().find(prepared.shard)->payload_digest();
    CHECK(coordinator.step(poses).outcome == Outcome::Capacity);
    CHECK(coordinator.world().completed_tick_index() == tick);
    CHECK(coordinator.registry().find(prepared.shard)->payload_digest() == inventory);
    CHECK(CoordinatorTestAccess::exposures(coordinator).empty());
    CHECK(coordinator.accounting().accepted_exposures == 0);
    CHECK(coordinator.metrics().exposure_overflows == 1);
    for (const auto& body : coordinator.snapshot().bodies) if (body.has_body)
        CHECK(body.pose.x == previous.x && body.pose.pose_serial + 1 == previous.pose_serial);
    CHECK(coordinator.reset(0, 4).outcome == Outcome::Accepted); // Control is live despite full data capacity.
}

void two_shards_contend_for_one_real_output_destination() {
    auto config = small_config(); config.transfer_budget = 0;
    Coordinator coordinator(config);
    const std::array<Handle, 2> handles{single_wood(coordinator, 30, 30, 8), single_wood(coordinator, 34, 30, 8)};
    sleeping_step(coordinator); sleeping_step(coordinator);
    std::array<std::uint32_t, 2> products{};
    std::array<std::array<std::int64_t, 2>, 2> ports{};
    for (unsigned i = 0; i < 2; ++i) {
        const auto* shard = coordinator.registry().find(handles[i]);
        CHECK(shard != nullptr && shard->counts().products == 1);
        if (!shard || shard->counts().products != 1) return;
        for (std::uint32_t at = 0; at < shard->area(); ++at)
            if (shard->role(at) == Role::Product) products[i] = at;
        const auto bounds = shard->bounds();
        ports[i] = {bounds.x + products[i] % bounds.width, bounds.y + products[i] / bounds.width};
    }
    const auto wx = (ports[0][0] + ports[1][0]) / 2, wy = (ports[0][1] + ports[1][1]) / 2;
    auto poses = next_poses(coordinator);
    for (auto& pose : poses) for (unsigned i = 0; i < 2; ++i) if (pose.shard == handles[i]) {
        // Adversarial admitted pose samples align the two nonstructural ports.
        // Inventory arbitration is under test; Rapier collision is a separate gate.
        pose.x += wx - ports[i][0]; pose.y += wy - ports[i][1];
    }
    CHECK(coordinator.step(poses).outcome == Outcome::Accepted);
    CHECK(coordinator.world().transient_obstacle_at(wx, wy) == 0);
    const auto* first = coordinator.registry().find(handles[0]);
    const auto* second = coordinator.registry().find(handles[1]);
    const auto second_payload = second->payload(products[1]);
    const auto first_request = transfer_request(coordinator, handles[0], products[0], wx, wy, first->payload(products[0]));
    CHECK(coordinator.emit(first_request).outcome == Outcome::Accepted);
    const auto second_request = transfer_request(coordinator, handles[1], products[1], wx, wy, second_payload);
    CHECK(coordinator.emit(second_request).outcome == Outcome::DestinationUnavailable);
    CHECK(first->counts().products == 0 && second->counts().products == 1);
    CHECK(second->payload(products[1]) == second_payload);
    CHECK(world_population(coordinator, Material::Fire) == 1);
    CHECK(coordinator.accounting().created[static_cast<std::uint8_t>(Material::Fire)] == 2);
    CHECK(coordinator.accounting().emitted[static_cast<std::uint8_t>(Material::Fire)] == 1);
    CHECK(coordinator.emit(second_request).outcome == Outcome::DestinationUnavailable);
    CHECK(second->counts().products + world_population(coordinator, Material::Fire) == 2);
}

void three_independent_burning_owners() {
    auto config = small_config(); config.transfer_budget = 0;
    Coordinator coordinator(config);
    std::array<Handle, 3> handles{};
    for (unsigned i = 0; i < 3; ++i) handles[i] = single_wood(coordinator, 20 + static_cast<int>(30 * i), 31,
        static_cast<std::uint8_t>(3 + 2 * i));
    CHECK(handles[0].id != handles[1].id && handles[1].id != handles[2].id);
    for (unsigned tick = 0; tick < 16; ++tick) sleeping_step(coordinator);
    // With no transfer budget Ash cannot leave, so it is all that may remain; it then crumbles.
    const auto ash = coordinator.accounting().created[static_cast<std::uint8_t>(Material::Ash)];
    CHECK(ash <= 3 && coordinator.registry().inventory_counts().total() == ash);
    if (ash != 0) for (unsigned tick = 0; tick < 640; ++tick) sleeping_step(coordinator);
    CHECK(coordinator.registry().inventory_counts().total() == 0);
    CHECK(coordinator.accounting().expired[static_cast<std::uint8_t>(Material::Ash)] == ash);
    CHECK(coordinator.accounting().promoted[static_cast<std::uint8_t>(Material::Wood)] == 3);
    CHECK(coordinator.accounting().destroyed[static_cast<std::uint8_t>(Material::Wood)] == 3);
    CHECK(coordinator.accounting().created[static_cast<std::uint8_t>(Material::Fire)] == 0);
    for (const auto handle : handles) CHECK(coordinator.registry().find(handle) == nullptr);
    check_population_balance(coordinator);
}

void population_accounting_covers_world_ticks_edits_transfers_and_resets() {
    Coordinator coordinator(small_config());
    check_population_balance(coordinator);
    CHECK(coordinator.edit(12,14,{Material::Water,0,0,200}).outcome==Outcome::Unsupported);
    CHECK(coordinator.inspect_world(12,14).material==Material::Empty);
    CHECK(coordinator.edit(12,14,{Material::Wood,17,0,410}).outcome==Outcome::Accepted);
    CHECK(coordinator.edit(12,14,{Material::Water,0,0,200}).outcome==Outcome::Unsupported);
    CHECK(coordinator.inspect_world(12,14)==(Payload{Material::Wood,17,0,410}));
    check_population_balance(coordinator);
    CHECK(coordinator.edit(12,14,empty()).outcome==Outcome::Accepted);
    CHECK(coordinator.edit(12, 15, {Material::Sand, 73, 14, -370}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(17, 15, {Material::Water, 255, 0, 200}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(40, 20, {Material::Wood, 55, 8, 510}).outcome == Outcome::Accepted);
    CHECK(coordinator.edit(40, 21, {Material::Wall, 0, 0, 200}).outcome == Outcome::Accepted);
    check_population_balance(coordinator);
    CHECK(coordinator.step().outcome == Outcome::Accepted);
    CHECK(coordinator.step().outcome == Outcome::Accepted);
    check_population_balance(coordinator);
    CHECK(coordinator.edit(40, 21, empty()).outcome == Outcome::Accepted);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    check_population_balance(coordinator); // Non-authoritative preparation counts once.
    CHECK(activate(coordinator, prepared.shard));
    check_population_balance(coordinator);
    for (unsigned tick = 0; tick < 40; ++tick) {
        sleeping_step(coordinator);
        check_population_balance(coordinator);
    }
    const auto water = coordinator.world().quantity_ledger().water_visible;
    const auto disposed_before = coordinator.accounting().reset_water_quanta;
    CHECK(coordinator.reset(0, 21).outcome == Outcome::Accepted);
    CHECK(coordinator.accounting().reset_water_quanta >= disposed_before + water);
    check_population_balance(coordinator);
}

void m4_same_world_promotion_and_exact_motion() {
    namespace gate = cybersand::object_shard::m4;
    Coordinator coordinator(small_config());
    World* const world = &cybersand::object_shard::CoordinatorTestAccess::world(coordinator);
    const auto initial = coordinator.snapshot();
    const gate::OwnerIdentity owner{11, 22, 33, initial.session, initial.world_incarnation};
    gate::MutableBodyGate adapter(*world, coordinator, owner);
    CHECK(adapter.initially_bound());
    CHECK(&coordinator.world() == world);
    CHECK(adapter.registered_bodies() == 0);
    const auto snapshot_time_before = coordinator.metrics().snapshot_ns;
    for (unsigned repeat = 0; repeat < 20; ++repeat) {
        const auto proof = coordinator.m4_owner_readback();
        CHECK(proof.world_available && proof.session == initial.session);
        CHECK(proof.tick == world->completed_tick_index());
        CHECK(proof.active_count == 0 && !proof.truncated);
    }
    // The fixed-size M4 proof must never rebuild the presentation snapshot.
    CHECK(coordinator.metrics().snapshot_ns == snapshot_time_before);
    gate::MotionTicket motion{};
    CHECK(adapter.issue_motion(*world, coordinator, owner, motion) == gate::Verdict::Fenced);
    CHECK(adapter.grant_completed_tick(*world, coordinator, owner, world->completed_tick_index()) == gate::Verdict::Stale);

    make_supported(coordinator);
    erase_support(coordinator);
    const auto before = owned_population(coordinator, Material::Wood);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(adapter.registered_bodies() == 0); // Preparation never owns a physical body.
    CHECK(activate(coordinator, prepared.shard));
    CHECK(owned_population(coordinator, Material::Wood) == before);
    CHECK(&coordinator.world() == world);

    gate::GeometryTicket installation{};
    CHECK(adapter.stage_geometry(*world, coordinator, owner, prepared.shard, installation) == gate::Verdict::Accepted);
    CHECK(adapter.registered_bodies() == 1);
    auto forged = installation;
    forged.body.mass += 1.;
    CHECK(adapter.acknowledge_geometry(*world, coordinator, owner, forged) == gate::Verdict::Stale);
    forged = installation;
    forged.body.inertia += 1.;
    CHECK(adapter.acknowledge_geometry(*world, coordinator, owner, forged) == gate::Verdict::Stale);
    forged = installation;
    ++forged.body.material_revision;
    CHECK(adapter.acknowledge_geometry(*world, coordinator, owner, forged) == gate::Verdict::Stale);
    forged = installation;
    ++forged.body.geometry_revision;
    CHECK(adapter.acknowledge_geometry(*world, coordinator, owner, forged) == gate::Verdict::Stale);
    CHECK(adapter.issue_motion(*world, coordinator, owner, motion) == gate::Verdict::Fenced);
    CHECK(adapter.acknowledge_geometry(*world, coordinator, owner, installation) == gate::Verdict::Accepted);
    CHECK(adapter.acknowledge_geometry(*world, coordinator, owner, installation) == gate::Verdict::Stale);
    gate::GeometryTicket duplicate{};
    CHECK(adapter.stage_geometry(*world, coordinator, owner, prepared.shard, duplicate) == gate::Verdict::Busy);
    CHECK(adapter.issue_motion(*world, coordinator, owner, motion) == gate::Verdict::Fenced);

    // The real coordinator advances exactly one semantic native tick.
    const auto before_tick = world->completed_tick_index();
    CHECK(coordinator.step(next_poses(coordinator)).outcome == Outcome::Accepted);
    CHECK(world->completed_tick_index() == before_tick + 1);
    CHECK(adapter.grant_completed_tick(*world, coordinator, owner, before_tick) == gate::Verdict::Stale);
    CHECK(adapter.grant_completed_tick(*world, coordinator, owner, before_tick + 1) == gate::Verdict::Accepted);
    CHECK(adapter.grant_completed_tick(*world, coordinator, owner, before_tick + 1) == gate::Verdict::Stale);
    CHECK(adapter.issue_motion(*world, coordinator, owner, motion) == gate::Verdict::Accepted);
    CHECK(motion.count == 1);
    CHECK(motion.completed_tick == before_tick + 1);
    CHECK(adapter.motion_outstanding());
    gate::MotionTicket second{};
    CHECK(adapter.issue_motion(*world, coordinator, owner, second) == gate::Verdict::Held);
    CHECK(adapter.grant_completed_tick(*world, coordinator, owner, before_tick + 1) == gate::Verdict::Held);
    CHECK(adapter.accept_applied_motion(*world, coordinator, owner, motion) == gate::Verdict::Stale);
    auto altered = motion;
    ++altered.bodies[0].pose_serial;
    CHECK(adapter.accept_applied_motion(*world, coordinator, owner, altered) == gate::Verdict::Stale);
    CHECK(adapter.motion_outstanding());
    // Only the real M3 native application changes the accepted serial.
    CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome == Outcome::Accepted);
    CHECK(adapter.accept_applied_motion(*world, coordinator, owner, motion) == gate::Verdict::Accepted);
    CHECK(!adapter.motion_outstanding());
    CHECK(adapter.accept_applied_motion(*world, coordinator, owner, motion) == gate::Verdict::Stale);
    CHECK(adapter.issue_motion(*world, coordinator, owner, second) == gate::Verdict::Accepted);
    CHECK(second.sequence > motion.sequence);
    CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome == Outcome::Accepted);
    CHECK(adapter.accept_applied_motion(*world, coordinator, owner, second) == gate::Verdict::Accepted);
    // The M3 bridge retains its original 16-segment physical interval cap.
    for (std::uint32_t segment = 2; segment < gate::kSegmentLimit; ++segment) {
        gate::MotionTicket accepted_segment{};
        CHECK(adapter.issue_motion(*world, coordinator, owner, accepted_segment) == gate::Verdict::Accepted);
        CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome == Outcome::Accepted);
        CHECK(adapter.accept_applied_motion(*world, coordinator, owner, accepted_segment) == gate::Verdict::Accepted);
    }
    gate::MotionTicket over_budget{};
    CHECK(adapter.issue_motion(*world, coordinator, owner, over_budget) == gate::Verdict::Capacity);
    CHECK(world->completed_tick_index() == before_tick + 1);

    // A real state-only Wood ignition increments material identity while
    // preserving collider geometry. It must re-ticket the material and
    // invalidate the old completed-tick motion permit.
    const auto* physical = coordinator.registry().find(prepared.shard);
    CHECK(physical != nullptr);
    if (!physical) return;
    std::uint32_t structural_cell = 0;
    for (; structural_cell < physical->area(); ++structural_cell)
        if (physical->structural(structural_cell)) break;
    CHECK(structural_cell < physical->area());
    if (structural_cell >= physical->area()) return;
    const auto geometry_before = physical->geometry().revision;
    const auto material_before = physical->material_revision();
    CHECK(coordinator.ignite_shard(prepared.shard, structural_cell).outcome == Outcome::Accepted);
    const auto* ignited = coordinator.registry().find(prepared.shard);
    CHECK(ignited && ignited->geometry().revision == geometry_before);
    CHECK(ignited && ignited->material_revision() > material_before);
    CHECK(adapter.issue_motion(*world, coordinator, owner, over_budget) == gate::Verdict::Fenced);
    gate::GeometryTicket state_only{};
    CHECK(adapter.stage_geometry(*world, coordinator, owner, prepared.shard, state_only) == gate::Verdict::Accepted);
    CHECK(state_only.body.geometry_revision == geometry_before);
    CHECK(state_only.body.material_revision > material_before);
    CHECK(adapter.acknowledge_geometry(*world, coordinator, owner, state_only) == gate::Verdict::Accepted);
    CHECK(adapter.issue_motion(*world, coordinator, owner, over_budget) == gate::Verdict::Fenced);
    CHECK(adapter.grant_completed_tick(*world, coordinator, owner, before_tick + 1) == gate::Verdict::Stale);
    CHECK(owned_population(coordinator, Material::Wood) == before);
    CHECK(adapter.release_when_empty(*world, coordinator, owner) == gate::Verdict::Held);
    CHECK(&coordinator.world() == world);
}

void m4_cancel_does_not_consume_world_and_replacement_fences() {
    namespace gate = cybersand::object_shard::m4;
    Coordinator coordinator(small_config());
    const auto initial = coordinator.snapshot();
    const gate::OwnerIdentity owner{10, 4, 9, initial.session, initial.world_incarnation};
    gate::MutableBodyGate adapter(cybersand::object_shard::CoordinatorTestAccess::world(coordinator), coordinator, owner);
    make_supported(coordinator);
    erase_support(coordinator);
    const auto before = owned_population(coordinator, Material::Wood);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    gate::GeometryTicket staged_not_active{};
    CHECK(adapter.stage_geometry(cybersand::object_shard::CoordinatorTestAccess::world(coordinator), coordinator,
              owner, prepared.shard, staged_not_active) == gate::Verdict::Fenced);
    CHECK(coordinator.cancel(prepared.transaction).outcome == Outcome::Cancelled);
    CHECK(owned_population(coordinator, Material::Wood) == before);
    CHECK(adapter.registered_bodies() == 0);
    CHECK(adapter.release_when_empty(cybersand::object_shard::CoordinatorTestAccess::world(coordinator), coordinator,
              owner) == gate::Verdict::Accepted);
    CHECK(!adapter.initially_bound());
    gate::GeometryTicket stale{};
    CHECK(adapter.stage_geometry(cybersand::object_shard::CoordinatorTestAccess::world(coordinator), coordinator,
              owner, prepared.shard, stale) == gate::Verdict::Retired);

    Coordinator another(small_config());
    const auto other_stamp = another.snapshot();
    const gate::OwnerIdentity other{10, 4, 10, other_stamp.session, other_stamp.world_incarnation};
    gate::MutableBodyGate isolated(cybersand::object_shard::CoordinatorTestAccess::world(another), another, other);
    CHECK(isolated.initially_bound());
    CHECK(isolated.grant_completed_tick(cybersand::object_shard::CoordinatorTestAccess::world(coordinator),
              coordinator, other, 1) == gate::Verdict::WrongWorld);
    gate::Verdict foreign = gate::Verdict::Accepted;
    std::size_t foreign_count = 99;
    bool foreign_bound = true;
    World& live_other_world = cybersand::object_shard::CoordinatorTestAccess::world(another);
    std::thread hostile([&] {
        gate::MotionTicket ignored{};
        foreign = isolated.issue_motion(live_other_world, another, other, ignored);
        foreign_count = isolated.registered_bodies();
        foreign_bound = isolated.initially_bound();
    });
    hostile.join();
    CHECK(foreign == gate::Verdict::WrongOwner);
    CHECK(foreign_count == 0 && !foreign_bound);
    CHECK(another.reset(0, 888).outcome == Outcome::Accepted);
    gate::MotionTicket after_reset{};
    CHECK(isolated.issue_motion(cybersand::object_shard::CoordinatorTestAccess::world(another), another,
              other, after_reset) == gate::Verdict::WrongWorld);
}

void m4_exclusive_mutable_capacity_refuses_fourth_real_owner() {
    namespace gate = cybersand::object_shard::m4;
    Config config = small_config();
    config.limits.max_shards = 4;
    Coordinator coordinator(config);
    const auto native_stamp = coordinator.snapshot();
    const gate::OwnerIdentity owner{17, 21, 31, native_stamp.session, native_stamp.world_incarnation};
    gate::MutableBodyGate adapter(cybersand::object_shard::CoordinatorTestAccess::world(coordinator), coordinator, owner);
    CHECK(adapter.initially_bound());
    constexpr std::array<std::int64_t, 4> columns{{16, 42, 68, 94}};
    for (auto x : columns) {
        make_supported(coordinator, x, 30);
        erase_support(coordinator, x, 30);
    }
    for (std::size_t i = 0; i < columns.size(); ++i) {
        const auto prepared = discover(coordinator);
        CHECK(prepared.outcome == Outcome::Accepted);
        if (prepared.outcome != Outcome::Accepted) break;
        CHECK(activate(coordinator, prepared.shard));
        const auto proof = coordinator.m4_owner_readback();
        CHECK(proof.active_count == i + 1);
        CHECK(proof.truncated == (i >= OwnerReadback::kBodySlots));
        gate::GeometryTicket ticket{};
        const auto outcome = adapter.stage_geometry(cybersand::object_shard::CoordinatorTestAccess::world(coordinator),
            coordinator, owner, prepared.shard, ticket);
        CHECK(outcome == (i < gate::kBodyLimit ? gate::Verdict::Accepted : gate::Verdict::Capacity));
        if (outcome == gate::Verdict::Accepted)
            CHECK(adapter.acknowledge_geometry(cybersand::object_shard::CoordinatorTestAccess::world(coordinator),
                coordinator, owner, ticket) == gate::Verdict::Accepted);
    }
    CHECK(adapter.registered_bodies() == gate::kBodyLimit);
    gate::MotionTicket denied{};
    CHECK(adapter.issue_motion(cybersand::object_shard::CoordinatorTestAccess::world(coordinator),
        coordinator, owner, denied) == gate::Verdict::Fenced);
}


void m4_partial_physics_commit_is_still_exclusive_material() {
    namespace gate = cybersand::object_shard::m4;
    Coordinator coordinator(small_config());
    const auto initial = coordinator.snapshot();
    const gate::OwnerIdentity owner{31, 37, 41, initial.session, initial.world_incarnation};
    gate::MutableBodyGate adapter(cybersand::object_shard::CoordinatorTestAccess::world(coordinator), coordinator, owner);
    make_supported(coordinator);
    erase_support(coordinator);
    const auto before = owned_population(coordinator, Material::Wood);
    const auto prepared = discover(coordinator);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    const auto reserve_receipt = ack_for(coordinator, AckKind::PhysicsReserved);
    CHECK(coordinator.acknowledge(reserve_receipt).outcome == Outcome::Accepted);
    CHECK(owned_population(coordinator, Material::Wood) == before);
    const auto* captured = coordinator.registry().find(prepared.shard);
    CHECK(captured && captured->owns_inventory());
    CHECK(captured && captured->phase() == Phase::CommittedInactive);
    gate::GeometryTicket blocked{};
    CHECK(adapter.stage_geometry(cybersand::object_shard::CoordinatorTestAccess::world(coordinator),
        coordinator, owner, prepared.shard, blocked) == gate::Verdict::Fenced);
    CHECK(coordinator.cancel(prepared.transaction).outcome == Outcome::Quarantined);
    CHECK(owned_population(coordinator, Material::Wood) == before);
    CHECK(adapter.release_when_empty(cybersand::object_shard::CoordinatorTestAccess::world(coordinator),
        coordinator, owner) == gate::Verdict::Held);
    CHECK(coordinator.reset(0, 426).outcome == Outcome::Accepted);
    CHECK(coordinator.accounting().reset_disposed[static_cast<std::uint8_t>(Material::Wood)] >= before);
    CHECK(owned_population(coordinator, Material::Wood) == 0);
    gate::MotionTicket old{};
    CHECK(adapter.issue_motion(cybersand::object_shard::CoordinatorTestAccess::world(coordinator),
        coordinator, owner, old) == gate::Verdict::WrongWorld);
    CHECK(adapter.registered_bodies() == 0);
}

} // namespace

// M4 native arbitration runs against the real World field, not a mock mask.
// The ordinary GCR and mutable shard domain must submit one combined owner
// publication. Rejected composition cannot clear or perturb an active mask.
void m4_composed_transient_collision_is_atomic() {
    using Cell = World::TransientCompositionCell;
    using Outcome = World::TransientCompositionOutcome;
    World world;
    world.configure_transient_obstacles({0, 0, 64, 64}, true);
    const std::array<Cell, 2> gcr{{{5, 6, 1}, {8, 6, 2}}};
    const std::array<Cell, 2> shards{{{6, 6, 62}, {9, 6, 63}}};
    const auto initial_tick = world.completed_tick_index();
    const auto applied = world.compose_transient_obstacles(gcr, shards, 62);
    CHECK(applied.outcome == Outcome::Applied);
    CHECK(applied.revision == 1 && applied.completed_tick == initial_tick);
    CHECK(applied.gcr_cells == 2 && applied.shard_cells == 2);
    CHECK(world.transient_composition_current(applied));
    CHECK(world.transient_obstacle_at(5, 6) == 1 && world.transient_obstacle_at(8, 6) == 2);
    CHECK(world.transient_obstacle_at(6, 6) == 62 && world.transient_obstacle_at(9, 6) == 63);
    // Cross-domain occupation of one cell is prohibited even if both source
    // lists individually satisfy strict ordering and valid ID partitions.
    const std::array<Cell, 1> overlap{{{5, 6, 62}}};
    const auto rejected = world.compose_transient_obstacles(gcr, overlap, 62);
    CHECK(rejected.outcome == Outcome::Overlap && rejected.revision == applied.revision);
    CHECK(world.transient_obstacle_at(5, 6) == 1 && world.transient_obstacle_at(6, 6) == 62);
    CHECK(!world.transient_composition_current(applied));
    CHECK(!world.has_failed());
    const std::array<Cell, 1> bad_domain{{{10, 6, 62}}};
    const auto invalid = world.compose_transient_obstacles(bad_domain, shards, 62);
    CHECK(invalid.outcome == Outcome::Invalid && invalid.revision == applied.revision);
    CHECK(world.transient_obstacle_at(9, 6) == 63);
    CHECK(!world.transient_composition_current(applied));
    const std::array<Cell, 2> duplicate{{{5, 6, 1}, {5, 6, 2}}};
    CHECK(world.compose_transient_obstacles(duplicate, shards, 62).outcome == Outcome::Invalid);
    CHECK(world.transient_obstacle_at(5, 6) == 1);
    const auto cleared = world.compose_transient_obstacles({}, {}, 62);
    CHECK(cleared.outcome == Outcome::Applied && cleared.revision == 2);
    CHECK(world.transient_obstacle_at(5, 6) == 0 && world.transient_obstacle_at(9, 6) == 0);
    CHECK(world.transient_composition_current(cleared));
    CHECK(world.set_transient_obstacle(20, 8, 1));
    CHECK(!world.transient_composition_current(cleared));
    // Executable negative: the still-unmodified Workbench GCR clear-and-
    // rebuild procedure erases any shard occupancy left by a prior publication.
    // Do not enable both producers until the owner switches to composition.
    const auto before_legacy = world.compose_transient_obstacles(gcr, shards, 62);
    CHECK(before_legacy.outcome == Outcome::Applied);
    world.clear_transient_obstacles();
    CHECK(world.set_transient_obstacle(5, 6, 1));
    CHECK(world.set_transient_obstacle(8, 6, 2));
    CHECK(world.transient_obstacle_at(6, 6) == 0 && world.transient_obstacle_at(9, 6) == 0);
    CHECK(!world.transient_composition_current(before_legacy));
    CHECK(!world.has_failed());
    // Two distinct World generations can issue the same numeric revision.
    // Never let the new owner accept a previous incarnation's receipt.
    World replacement;
    replacement.configure_transient_obstacles({0, 0, 64, 64}, true);
    const auto new_receipt = replacement.compose_transient_obstacles(gcr, shards, 62);
    CHECK(new_receipt.outcome == Outcome::Applied && new_receipt.revision == applied.revision);
    CHECK(new_receipt.world_token != applied.world_token);
    CHECK(!replacement.transient_composition_current(applied));
    CHECK(replacement.transient_composition_current(new_receipt));
}


// Positive owner-local proof: this is the exact same native World before and
// after authoritative transfer; only the external owner advances its tick.
// Rapier installation is a SEPARATE Godot integration gate, not asserted here.
void m4_attached_owner_one_world_native_material_and_mask() {
    using Cell = World::TransientCompositionCell;
    WorldConfig wc;
    wc.chunk_size = 32;
    wc.activity_block_size = 16;
    wc.scheduling_core_size = 32;
    wc.backend = SimulationBackend::SerialInPlace;
    wc.worker_threads = 1;
    World owner(wc);
    const RectI64 domain{0, 0, 128, 96};
    owner.reserve_region({-32, -32, 192, 160});
    owner.reserve_temperature_region({-32, -32, 192, 160});
    owner.set_simulation_region(domain);
    owner.configure_transient_obstacles(domain, true);
    (void)owner.tick();
    const auto created_tick = owner.completed_tick_index();
    Coordinator attached(owner, small_config());
    CHECK(attached.same_world_attached(owner));
    CHECK(&attached.world() == &owner);
    check_population_balance(attached);
    CHECK(owner.completed_tick_index() == created_tick);
    CHECK(attached.step().outcome == Outcome::Unsupported);
    CHECK(owner.completed_tick_index() == created_tick);
    make_supported(attached);
    erase_support(attached);
    check_population_balance(attached);
    CHECK(attached.begin_owner_world_tick().outcome == Outcome::Accepted);
    (void)owner.tick();
    CHECK(owner.completed_tick_index() == created_tick + 1);
    CHECK(attached.after_owner_world_tick().outcome == Outcome::Accepted);
    CHECK(attached.after_owner_world_tick().outcome == Outcome::Stale);
    CHECK(owner.completed_tick_index() == created_tick + 1);
    const auto wood_before = owned_population(attached, Material::Wood);
    CHECK(wood_before >= 9);
    const auto prepared = discover(attached);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome != Outcome::Accepted) return;
    CHECK(activate(attached, prepared.shard));
    CHECK(attached.same_world_attached(owner));
    CHECK(owned_population(attached, Material::Wood) == wood_before);
    CHECK(attached.registry().find(prepared.shard)->owns_inventory());
    check_population_balance(attached);
    const std::array<Cell, 1> immutable{{{6, 7, 1}}};
    CHECK(attached.set_immutable_occupancy(immutable).outcome == Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(6, 7) == 1);
    CHECK(owner.transient_obstacle_at(31, 31) >= Coordinator::kFirstMutableBodyId);
    auto poses = next_poses(attached);
    for (auto& pose: poses) { pose.y += 1.0; pose.pose_serial += 1; }
    CHECK(attached.accept_motion(poses).outcome == Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(6, 7) == 1);
    CHECK(owned_population(attached, Material::Wood) == wood_before);
    check_population_balance(attached);
    // Dynamic Water remains native World-owned and is not silently imported
    // into the shard's structural inventory.
    CHECK(attached.edit(60, 38, {Material::Water, 128, 0, 350}).outcome == Outcome::Accepted);
    const auto water_before = owned_population(attached, Material::Water);
    CHECK(water_before >= 1);
    const auto before_physics_tick = owner.completed_tick_index();
    CHECK(attached.begin_owner_world_tick().outcome == Outcome::Accepted);
    (void)owner.tick();
    poses = next_poses(attached);
    CHECK(attached.after_owner_world_tick(poses).outcome == Outcome::Accepted);
    CHECK(owner.completed_tick_index() == before_physics_tick + 1);
    CHECK(owned_population(attached, Material::Wood) == wood_before);
    check_population_balance(attached);
    CHECK(attached.reset(0, 55).outcome == Outcome::Unsupported);
    CHECK(attached.same_world_attached(owner));
    CHECK(owner.completed_tick_index() == before_physics_tick + 1);
}

void m4_conservative_contact_keeps_native_terrain_live() {
    namespace mf=megaflora;
    for (const unsigned workers:{1U,4U}) {
        WorldConfig wc;
        wc.worker_threads=workers;wc.parallel_job_threshold=1;
        wc.chunk_size=32;wc.activity_block_size=wc.scheduling_core_size=16;
        wc.sleep_after_quiet_ticks=4;
        World owner(wc);
        const RectI64 domain{0,0,128,96};
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
        owner.set(31,33,Material::Wall);
        CHECK(owner.set_cell_state(31,32,Material::BroadOak,0,mf::encode(mf::Role::Anchor,1,0)));
        CHECK(owner.set_cell_state(31,31,Material::BroadOak,0,mf::encode(mf::Role::Stem,4,0)));
        // The exact terminal foliage tuple retained by the original mixed
        // mature-BroadOak failure: downward parent, exhausted growth credit.
        CHECK(owner.set_cell_state(31,30,Material::BroadOak,0,229));
        for (unsigned tick=0;tick<16;++tick) (void)owner.tick();
        Coordinator attached(owner,small_config());
        CHECK(attached.edit(28,30,{Material::SteelPlate}).outcome==Outcome::Accepted);
        const auto promotion=discover(attached);CHECK(promotion.outcome==Outcome::Accepted);
        if (promotion.outcome!=Outcome::Accepted || !activate(attached,promotion.shard)) return;
        auto poses=next_poses(attached);poses[0].x+=2.25;
        CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
        CHECK(owner.transient_obstacle_at(31,30)==0);
        CHECK(owner.get(31,30)==Material::BroadOak);
        CHECK(owner.transient_obstacle_at(30,30)>=Coordinator::kFirstMutableBodyId);
        // Repeated stationary publications may not invent support loss while
        // the real native parent still exists, or mutate the retained tissue.
        const auto interval=[&] {
            const auto tick=owner.completed_tick_index();
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);
            (void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
            CHECK(owner.completed_tick_index()==tick+1);
            check_population_balance(attached);
        };
        for (unsigned tick=0;tick<16;++tick) {
            interval();
            CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Accepted);
            CHECK(attached.inspect_world(31,30)==(Payload{Material::BroadOak,0,229,200}));
        }
        CHECK(attached.edit(31,31,empty()).outcome==Outcome::Accepted);
        CHECK(attached.set_immutable_occupancy({}).outcome==Outcome::Accepted);
        const auto before=CoordinatorTestAccess::composition(attached);
        interval();
        // The original law, not a new damage model, retires unsupported leaf
        // tissue into one exact native Dust carrier in this one native tick.
        CHECK(owner.stored_material(31,30)==Material::Dust);
        CHECK(owned_population(attached,Material::BroadOak)==1);
        CHECK(owned_population(attached,Material::Dust)==1);
        CHECK(!owner.transient_composition_current(before));
        const auto reused=attached.metrics().composed_reuses;
        CHECK(attached.set_immutable_occupancy({}).outcome==Outcome::Accepted);
        CHECK(attached.metrics().composed_reuses==reused);
        CHECK(owner.transient_composition_current(CoordinatorTestAccess::composition(attached)));
        CHECK(owner.stored_material(31,30)==Material::Empty);
        CHECK(owner.transient_obstacle_at(31,30)>=Coordinator::kFirstMutableBodyId);
        CHECK(owned_population(attached,Material::Dust)==1);
        CHECK(owned_population(attached,Material::SteelPlate)==1);
        // Once terrain has retired the unchanged physical body must reserve
        // the cell again. Water cannot leak through a stale omitted mask.
        CHECK(attached.edit(31,29,{Material::Water,255,0,200}).outcome==Outcome::Accepted);
        for (unsigned tick=0;tick<16;++tick) {
            interval();
            CHECK(owner.stored_material(31,30)!=Material::Water);
            CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Accepted);
            CHECK(owner.transient_obstacle_at(31,30)>=Coordinator::kFirstMutableBodyId);
            CHECK(owner.water_quantity(domain)==255);
        }
        check_population_balance(attached);
    }
}

std::vector<ShardEditRequest> batch_witnesses(Coordinator& coordinator,Handle handle);

void layered_blast_retains_load_paths() {
    using M = Material;
    Coordinator c(small_config());
    const auto session=c.m4_owner_readback().session;
    const auto strike=[&](int x,ShardAction action) {
        const std::array<WorldEditTarget,1> cells{{
            {x,10,c.inspect_world(x,10),c.world_witness(x,10)}}};
        const auto result=c.act_on_world_batch(session,c.next_transaction(),
            c.world_material_revision(),cells,action);
        CHECK(result.result.outcome==Outcome::Accepted && result.stats.changed_cells==1);
        check_population_balance(c);
        return c.inspect_world(x,10).material;
    };
    CHECK(c.edit(10,10,{M::MeshConcrete}).outcome==Outcome::Accepted);
    CHECK(c.edit(11,10,{M::MeshConcrete}).outcome==Outcome::Accepted);
    CHECK(c.edit(12,10,{M::BlastLaminate}).outcome==Outcome::Accepted);
    CHECK(c.edit(13,10,{M::JacketCable}).outcome==Outcome::Accepted);
    CHECK(c.edit(14,10,{M::BlastLaminate}).outcome==Outcome::Accepted);
    CHECK(strike(10,ShardAction::Crumble)==M::BareMesh);
    CHECK(strike(11,ShardAction::Crumble)==M::Stone);
    CHECK(strike(12,ShardAction::Crumble)==M::RetainedGlass);
    CHECK(strike(13,ShardAction::Crumble)==M::CableCore);
    CHECK(strike(14,ShardAction::Erase)==M::Empty);
    CHECK(strike(10,ShardAction::Crumble)==M::Rust);
    CHECK(strike(12,ShardAction::Crumble)==M::Cullet);
    CHECK(strike(13,ShardAction::Crumble)==M::AlloyFilings);
}

void m5_witnessed_world_support_withdrawal_preserves_ordinary_custody() {
    const auto exercise=[](Coordinator& coordinator) {
        CHECK(coordinator.edit(31,30,{Material::Wall}).outcome==Outcome::Accepted);
        CHECK(coordinator.edit(28,30,{Material::Wood}).outcome==Outcome::Accepted);
        const auto promotion=discover(coordinator);
        CHECK(promotion.outcome==Outcome::Accepted);
        if (promotion.outcome!=Outcome::Accepted || !activate(coordinator,promotion.shard)) return;
        auto poses=next_poses(coordinator);poses[0].x+=2.25;
        CHECK(coordinator.accept_motion(poses).outcome==Outcome::Accepted);
        CHECK(coordinator.edit(31,30,empty()).outcome==Outcome::DestinationUnavailable);
        CHECK(coordinator.registry().find(promotion.shard)->payload(4).material==Material::Wood);
        CHECK(coordinator.edit(10,10,{Material::Wall}).outcome==Outcome::Accepted);
        CHECK(coordinator.edit(11,10,{Material::Water,255,0,200}).outcome==Outcome::Accepted);
        const auto tick=coordinator.world().completed_tick_index();
        const auto revision=coordinator.world_material_revision();
        const auto proof=coordinator.m4_owner_readback();
        const std::array<WorldEditTarget,2> invalid{{
            {10,10,coordinator.inspect_world(10,10),coordinator.world_witness(10,10)},
            {11,10,coordinator.inspect_world(11,10),coordinator.world_witness(11,10)}}};
        auto rejected=coordinator.remove_world_supports(proof.session,coordinator.next_transaction(),revision,invalid);
        CHECK(rejected.result.outcome==Outcome::Unsupported && rejected.stats.changed_cells==0);
        CHECK(coordinator.world_material_revision()==revision);
        const std::array<WorldEditTarget,2> supports{{
            {10,10,coordinator.inspect_world(10,10),coordinator.world_witness(10,10)},
            {31,30,coordinator.inspect_world(31,30),coordinator.world_witness(31,30)}}};
        const auto sequence=coordinator.next_transaction();
        const auto removed=coordinator.remove_world_supports(proof.session,sequence,revision,supports);
        CHECK(removed.result.outcome==Outcome::Accepted);
        CHECK(removed.stats.changed_cells==2 && removed.stats.removed_cells==2);
        CHECK(coordinator.inspect_world(31,30).material==Material::Empty);
        CHECK(coordinator.inspect_world(10,10).material==Material::Empty);
        CHECK(coordinator.registry().find(promotion.shard)->counts().structural==1);
        const auto replay=coordinator.remove_world_supports(proof.session,sequence,revision,supports);
        CHECK(replay.replayed && replay.stats.removed_cells==2);
        // An ordinary edit cannot replay the more specific withdrawal receipt.
        CHECK(coordinator.act_on_world_batch(proof.session,sequence,revision,supports,
            ShardAction::Erase).result.outcome==Outcome::Stale);
        const auto stale=coordinator.remove_world_supports(proof.session,coordinator.next_transaction(),revision,supports);
        CHECK(stale.result.outcome==Outcome::Stale && stale.stats.changed_cells==0);
        CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome==Outcome::Accepted);
        CHECK(coordinator.world().transient_obstacle_at(31,30)!=0);
        CHECK(coordinator.edit(31,30,{Material::Water,255,0,200}).outcome==Outcome::DestinationUnavailable);
        CHECK(coordinator.world().completed_tick_index()==tick);
        check_population_balance(coordinator);
    };
    Coordinator standalone(small_config());exercise(standalone);
    World owner;owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());exercise(attached);
}

void m4_retained_native_terrain_edits_keep_projected_custody() {
    const auto exercise=[](Coordinator& coordinator) {
        const auto initial_walls=owned_population(coordinator,Material::Wall);
        CHECK(coordinator.edit(31,30,{Material::Wall}).outcome==Outcome::Accepted);
        CHECK(coordinator.edit(28,30,{Material::Wood}).outcome==Outcome::Accepted);
        const auto promotion=discover(coordinator);
        CHECK(promotion.outcome==Outcome::Accepted);
        if (promotion.outcome!=Outcome::Accepted || !activate(coordinator,promotion.shard)) return;
        auto poses=next_poses(coordinator);poses[0].x+=2.25;
        CHECK(coordinator.accept_motion(poses).outcome==Outcome::Accepted);
        CHECK(coordinator.world().transient_obstacle_at(31,30)==0);
        CHECK(coordinator.world().get(31,30)==Material::Wall);
        CHECK(coordinator.registry().find(promotion.shard)->counts().structural==1);
        CHECK(owned_population(coordinator,Material::Wood)==1);
        CHECK(coordinator.edit(10,10,{Material::Wall}).outcome==Outcome::Accepted);
        const auto tick=coordinator.world().completed_tick_index();
        const auto revision=coordinator.world_material_revision();
        const auto witness=coordinator.world_witness(31,30);
        CHECK(coordinator.edit(31,30,empty()).outcome==Outcome::DestinationUnavailable);
        CHECK(coordinator.edit(31,30,{Material::Wall}).outcome==Outcome::DestinationUnavailable);
        CHECK(coordinator.edit(31,30,{Material::Water,255,0,200}).outcome==Outcome::DestinationUnavailable);
        const std::array<WorldEditTarget,2> batch{{
            {10,10,coordinator.inspect_world(10,10),coordinator.world_witness(10,10)},
            {31,30,coordinator.inspect_world(31,30),witness}}};
        const auto refusal=coordinator.act_on_world_batch(coordinator.m4_owner_readback().session,
            coordinator.next_transaction(),revision,batch,ShardAction::Erase);
        CHECK(refusal.result.outcome==Outcome::DestinationUnavailable && refusal.stats.changed_cells==0);
        CHECK(coordinator.world_material_revision()==revision && coordinator.world_witness(31,30)==witness);
        CHECK(coordinator.world().stored_material(10,10)==Material::Wall);
        CHECK(coordinator.world().stored_material(31,30)==Material::Wall);

        // A refused actual pose leaves a different scratch raster. Authoring
        // must still protect the accepted contact, without reserving the
        // attempted destination or requiring a whole-World scan per cell.
        CHECK(coordinator.edit(35,30,{Material::Water,255,0,200}).outcome==Outcome::Accepted);
        auto relocation_capacity=CoordinatorTestAccess::remove_relocation_capacity(coordinator);
        auto refused_pose=next_poses(coordinator);refused_pose[0].x+=4.0;
        CHECK(coordinator.accept_motion(refused_pose).outcome==Outcome::Capacity);
        CoordinatorTestAccess::restore_relocation_capacity(coordinator,relocation_capacity);
        CHECK(!coordinator.paused());
        CHECK(coordinator.edit(31,30,empty()).outcome==Outcome::DestinationUnavailable);
        CHECK(coordinator.edit(35,30,empty()).outcome==Outcome::Accepted);

        // Only accepted physical movement releases the original footprint.
        auto moved=next_poses(coordinator);moved[0].x+=4.0;
        CHECK(coordinator.accept_motion(moved).outcome==Outcome::Accepted);
        CHECK(coordinator.edit(31,30,empty()).outcome==Outcome::Accepted);
        auto returned=next_poses(coordinator);returned[0].x-=4.0;
        CHECK(coordinator.accept_motion(returned).outcome==Outcome::Accepted);
        CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome==Outcome::Accepted);
        CHECK(coordinator.world().stored_material(31,30)==Material::Empty);
        CHECK(coordinator.world().transient_obstacle_at(31,30)!=0);
        CHECK(coordinator.edit(31,30,{Material::Water,255,0,200}).outcome==Outcome::DestinationUnavailable);
        CHECK(coordinator.world().completed_tick_index()==tick);
        CHECK(owned_population(coordinator,Material::Wood)==1);
        CHECK(owned_population(coordinator,Material::Wall)==initial_walls+1);
        // Geometry retirement withdraws the accepted edit projection too.
        CHECK(coordinator.act_on_shard_batch(batch_witnesses(coordinator,promotion.shard),
            ShardAction::Erase).result.outcome==Outcome::Accepted);
        CHECK(coordinator.edit(31,30,{Material::Wall}).outcome==Outcome::Fenced);
        install_geometry(coordinator);
        CHECK(coordinator.edit(31,30,{Material::Wall}).outcome==Outcome::Accepted);
        CHECK(coordinator.m4_owner_readback().active_count==0);
        check_population_balance(coordinator);
    };
    Coordinator standalone(small_config());
    exercise(standalone);
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    exercise(attached);
}

void m4_native_hard_retirement_preserves_stationary_edit_custody() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    owner.set(31,31,Material::Wall);
    CHECK(owner.set_cell_state(31,30,Material::Wood,0,1));
    Coordinator attached(owner,small_config());
    for (const auto xy:std::array<std::pair<int,int>,3>{{{27,30},{28,30},{28,29}}})
        CHECK(attached.edit(xy.first,xy.second,{Material::SteelPlate}).outcome==Outcome::Accepted);
    const auto promotion=discover(attached);CHECK(promotion.outcome==Outcome::Accepted);
    if (promotion.outcome!=Outcome::Accepted || !activate(attached,promotion.shard)) return;
    CHECK(attached.registry().find(promotion.shard)->counts().structural==3);
    auto poses=next_poses(attached);poses[0].x+=2.25;
    CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(31,30)==0 && owner.stored_material(31,30)==Material::Wood);
    CHECK(attached.edit(31,30,empty()).outcome==Outcome::DestinationUnavailable);
    for (unsigned tick=0;tick<2;++tick) {
        CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);
        (void)owner.tick();
        CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
        // The native burn law can retire its own authoritative hard cell, but
        // host authoring cannot fill the body's footprint between intervals.
        CHECK(attached.edit(31,30,{Material::Water,255,0,200}).outcome==Outcome::DestinationUnavailable);
        CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Accepted);
    }
    CHECK(owner.stored_material(31,30)==Material::Empty);
    CHECK(owner.transient_obstacle_at(31,30)>=Coordinator::kFirstMutableBodyId);
    CHECK(owned_population(attached,Material::Wood)==0 && owned_population(attached,Material::SteelPlate)==3);
    check_population_balance(attached);
}

// A hanging sheet has no cells or collision in Play before physical release.
// Admission cannot debit the empty World or ignore an actor inside its box.
void foreground_release_uses_one_physical_reservation() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    const Bounds box{20,30,6,4};
    CHECK(attached.prepare_foreground(box,Material::Water).outcome==Outcome::Unsupported);
    CHECK(attached.prepare_foreground({0,20,4,4},Material::Wood).outcome==Outcome::NotResident);
    CHECK(attached.edit(25,33,{Material::Wall}).outcome==Outcome::Accepted);
    CHECK(attached.prepare_foreground(box,Material::Wood).outcome==Outcome::DestinationUnavailable);
    CHECK(owner.stored_material(25,33)==Material::Wall);
    CHECK(attached.edit(25,33,empty()).outcome==Outcome::Accepted);
    const std::array<World::TransientCompositionCell,1> actor{{{21,32,1}}};
    CHECK(attached.set_immutable_occupancy(actor).outcome==Outcome::Accepted);
    CHECK(attached.prepare_foreground(box,Material::Wood).outcome==Outcome::DestinationUnavailable);
    CHECK(attached.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    const auto before=attached.world_material_revision();
    const auto cancelled=attached.prepare_foreground(box,Material::Wood);
    CHECK(cancelled.outcome==Outcome::Accepted);
    CHECK(attached.prepare_foreground(box,Material::Wood).outcome==Outcome::Busy);
    CHECK(attached.cancel(cancelled.transaction).outcome==Outcome::Cancelled);
    CHECK(owned_population(attached,Material::Wood)==0);
    const auto staged=attached.prepare_foreground(box,Material::Wood);
    CHECK(staged.outcome==Outcome::Accepted);
    if (staged.outcome!=Outcome::Accepted || !activate(attached,staged.shard)) return;
    CHECK(attached.world_material_revision()==before);
    CHECK(world_population(attached,Material::Wood)==0);
    CHECK(owned_population(attached,Material::Wood)==24);
    CHECK(attached.registry().find(staged.shard)->geometry().mass.mass==24);
    CHECK(attached.m4_owner_readback().active_count==1);
    CHECK(attached.prepare_foreground(box,Material::Wood).outcome==Outcome::DestinationUnavailable);
    CHECK(owner.transient_obstacle_at(25,33)>=Coordinator::kFirstMutableBodyId);
    CHECK(owner.transient_obstacle_at(26,33)==0);
    check_population_balance(attached);
}

// An actor's conservative mask may cover the member it stands on. That contact
// must not keep a cut member from coming loose, and the shared cell keeps one
// owner on each side: the actor in the composed mask, the piece in inventory.
void member_comes_loose_under_a_standing_actor() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    CHECK(attached.edit(20,30,{Material::Wood}).outcome==Outcome::Accepted);
    const std::array<World::TransientCompositionCell,2> actor{{{20,29,1},{20,30,1}}};
    CHECK(attached.set_immutable_occupancy(actor).outcome==Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(20,30)==1);
    const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
    if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) return;
    CHECK(owner.stored_material(20,30)==Material::Empty && owner.transient_obstacle_at(20,30)==1);
    // Resting under the actor for several segments reuses the accepted plan.
    const auto before=attached.metrics().plan_reuses;
    for (int i=0;i<3;++i) CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Accepted);
    CHECK(attached.metrics().plan_reuses>=before+2);
    CHECK(attached.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(20,30)>1);
    check_population_balance(attached);
}

// A settled piece at any angle goes back to the World cell for cell. It stays
// where it was laid although nothing ties it down, liquid in its way moves into
// the cells its body gives up, and losing its support frees the whole piece.
void settled_piece_is_laid_at_any_angle_and_wakes_when_undermined() {
    for (const double lean:{0.,.12,-.21,.33,.6,1.5707963267948966+.18}) for (const bool wet:{false,true}) {
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
        (void)owner.tick();
        Coordinator attached(owner,small_config());
        const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        bool authored=true;
        for (int y=20;y<26;++y) for (int x=40;x<64;++x)
            authored=attached.edit(x,y,{x<52 ? Material::Wood : Material::RedBrick,static_cast<std::uint16_t>((x*7+y)%200),0,static_cast<std::int16_t>(200+x-y)}).outcome==Outcome::Accepted && authored;
        CHECK(authored);
        // Two alternating brick finishes. The state's low bit follows each
        // exact cell through rotation and displacement independently of paint.
        for (int y=20;y<26;++y) for (int x=52;x<64;++x)
            CHECK(owner.set_finish(x,y,static_cast<std::uint8_t>(50U+(owner.stored_state_a(x,y)&1U))));
        const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
        if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) continue;
        CHECK(owner.stored_finish(52,20)==0U);
        // Turn it in bounded steps, then build the ground up to it: living wood is
        // hard but never cohesive, so nothing here can tie the piece down.
        for (int step=0;step<16;++step) {
            auto poses=next_poses(attached);poses[0].rotation+=lean/16;poses[0].y+=1.;
            CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
        }
        auto rest=next_poses(attached);rest[0].vx=rest[0].vy=rest[0].angular_velocity=0;
        CHECK(attached.accept_motion(rest).outcome==Outcome::Accepted);
        std::array<int,128> floor{};floor.fill(0);
        for (int x=0;x<128;++x) for (int y=0;y<95;++y) if (owner.transient_obstacle_at(x,y)) floor[x]=y+1;
        for (int x=0;x<128;++x) if (floor[x]) for (int y=floor[x];y<96;++y)
            authored=attached.edit(x,y,{Material::GiantRedwood}).outcome==Outcome::Accepted && authored;
        if (wet) for (int y=20;y<90;++y) for (int x=34;x<100;++x)
            if (!owner.transient_obstacle_at(x,y) && owner.stored_material(x,y)==Material::Empty)
                authored=attached.edit(x,y,{Material::Water,amount,0,200}).outcome==Outcome::Accepted && authored;
        CHECK(authored);
        const auto wood=owned_population(attached,Material::Wood),brick=owned_population(attached,Material::RedBrick);
        const auto water=owner.quantity_ledger().material_cells[static_cast<std::size_t>(Material::Water)];
        const auto shown=attached.m4_owner_readback().bodies[0].pose;
        const auto staged=attached.act_on_shard(batch_witnesses(attached,loose.shard).front(),ShardAction::Lay);
        CHECK(staged.outcome==Outcome::Accepted);
        if (staged.outcome!=Outcome::Accepted) {std::fprintf(stderr,"Lay %g %d refused: %s\n",lean,wet,staged.detail);continue;}
        const auto ack=[&](AckKind kind) {
            const auto view=attached.snapshot(false).reabsorption;
            return Acknowledgement{view.shard,view.transaction,view.body_generation,view.payload_digest,
                view.geometry_revision,view.mask_digest,view.shape_digest,kind,
                kind==AckKind::ReabsorptionComplete ? view.terrain : std::span<const TerrainReceipt>{}};
        };
        CHECK(attached.acknowledge(ack(AckKind::ReabsorptionFrozen)).outcome==Outcome::Accepted);
        CHECK(attached.acknowledge(ack(AckKind::ReabsorptionComplete)).outcome==Outcome::Accepted);
        CHECK(attached.m4_owner_readback().active_count==0 && !attached.paused());
        CHECK(attached.metrics().laid_bodies==1 && attached.metrics().laid_cells==144);
        CHECK(world_population(attached,Material::Wood)==wood && world_population(attached,Material::RedBrick)==brick);
        CHECK(owner.quantity_ledger().material_cells[static_cast<std::size_t>(Material::Water)]==water);
        if (!wet) CHECK(attached.metrics().laid_displaced==0);
        // Every cell lies within its own turned square, two cells of play at most.
        const auto c=std::cos(shown.rotation),n=std::sin(shown.rotation);
        double furthest=0;
        for (int y=0;y<96;++y) for (int x=0;x<128;++x) {
            const auto m=owner.stored_material(x,y);
            if (m!=Material::Wood && m!=Material::RedBrick) continue;
            CHECK(owner.stored_finish(x,y)==(m==Material::RedBrick ? 50U+(owner.stored_state_a(x,y)&1U) : 0U));
            const auto dx=x+.5-shown.x,dy=y+.5-shown.y,lx=c*dx+n*dy,ly=-n*dx+c*dy;
            furthest=std::max({furthest,-lx,lx-26.,-ly,ly-8.});
        }
        CHECK(furthest<4.5);
        // Nothing ties it down, and still it waits.
        for (int i=0;i<4;++i) CHECK(discover(attached).outcome!=Outcome::Accepted);
        CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
        CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
        CHECK(attached.m4_owner_readback().active_count==0);
        // Take one cell out of it: what is left is one loose piece again.
        int cut_x=-1,cut_y=-1;
        for (int y=0;y<96 && cut_x<0;++y) for (int x=0;x<128 && cut_x<0;++x)
            if (owner.stored_material(x,y)==Material::Wood || owner.stored_material(x,y)==Material::RedBrick) {cut_x=x;cut_y=y;}
        CHECK(attached.edit(cut_x,cut_y,empty()).outcome==Outcome::Accepted);
        const auto woken=discover(attached);
        CHECK(woken.outcome==Outcome::Accepted);
        check_population_balance(attached);
    }
}

// A scrap becomes powder where it is, moving or not, one cell for one, and the
// books show what turned into what. A real piece is refused.
// A floor crushed between two others: with the limit raised it is ground up where
// it lies although its neighbours' masks cover its edges, one grain a cell.
void crushed_floor_becomes_rubble_between_its_neighbours() {
    for (const bool allowed:{false,true}) {
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
        (void)owner.tick();
        Coordinator attached(owner,small_config());
        if (allowed) attached.set_crumble_limit(4096);
        const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        bool authored=true;
        const auto slab=[&](int y,int h,Material m) {for (int j=y;j<y+h;++j) for (int x=40;x<88;++x) authored=attached.edit(x,j,{m}).outcome==Outcome::Accepted && authored;};
        slab(30,4,Material::Concrete);slab(36,3,Material::RedBrick);slab(48,3,Material::RedBrick);slab(53,4,Material::Concrete);
        for (int y=39;y<48;++y) for (int x:{40,41,42,85,86,87}) authored=attached.edit(x,y,{Material::PaintedSteel}).outcome==Outcome::Accepted && authored;
        for (int y=43;y<48;++y) for (int x=50;x<80;++x) authored=attached.edit(x,y,{Material::Water,amount,0,200}).outcome==Outcome::Accepted && authored;
        CHECK(authored);
        std::vector<Handle> bodies;
        for (int i=0;i<3;++i) {const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) return;bodies.push_back(loose.shard);}
        Handle room{};std::uint32_t cells=0;
        for (const auto handle:bodies) if (const auto n=attached.registry().find(handle)->counts().total();n>cells) {cells=n;room=handle;}
        // Press the neighbours against it, leaning, so all three share carriers.
        for (int step=0;step<4;++step) {
            auto poses=next_poses(attached);
            for (auto& pose:poses) {
                const bool middle=pose.shard==room,above=!middle && pose.y<34;
                pose.rotation+=.004;if (!middle) pose.y+=above ? .55 : -.55;
            }
            CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
        }
        const auto water=owner.quantity_ledger().material_cells[static_cast<std::size_t>(Material::Water)];
        const auto staged=attached.act_on_shard(batch_witnesses(attached,room).front(),ShardAction::Crumble);
        if (!allowed) {CHECK(staged.outcome==Outcome::Unsupported && !attached.paused());continue;}
        CHECK(staged.outcome==Outcome::Accepted);
        if (staged.outcome!=Outcome::Accepted) {std::fprintf(stderr,"Crush refused: %s\n",staged.detail);continue;}
        const auto ack=[&](AckKind kind) {
            const auto view=attached.snapshot(false).reabsorption;
            return Acknowledgement{view.shard,view.transaction,view.body_generation,view.payload_digest,
                view.geometry_revision,view.mask_digest,view.shape_digest,kind,
                kind==AckKind::ReabsorptionComplete ? view.terrain : std::span<const TerrainReceipt>{}};
        };
        CHECK(attached.acknowledge(ack(AckKind::ReabsorptionFrozen)).outcome==Outcome::Accepted);
        CHECK(attached.acknowledge(ack(AckKind::ReabsorptionComplete)).outcome==Outcome::Accepted);
        CHECK(attached.m4_owner_readback().active_count==2 && attached.metrics().crumbled_cells==cells);
        CHECK(world_population(attached,Material::Stone)==48*6 && world_population(attached,Material::Rust)==54);
        CHECK(owner.quantity_ledger().material_cells[static_cast<std::size_t>(Material::Water)]==water);
        // No grain under a neighbour, and none further than the reach from the floor.
        for (int y=0;y<96;++y) for (int x=0;x<128;++x) {
            const auto m=owner.stored_material(x,y);
            if (m==Material::Stone || m==Material::Rust) CHECK(owner.transient_obstacle_at(x,y)==0 && x>=26 && x<102 && y>=22 && y<65);
        }
        check_population_balance(attached);
        for (int i=0;i<12;++i) {
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
            CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Accepted);
        }
        CHECK(world_population(attached,Material::Stone)==48*6);
    }
}

// The World cells a piece covers are found row by row from its clearance map.
// They must be exactly those the square-by-square overlap test names, for a
// ragged piece with holes at every angle, also when its material changes.
void drawn_cells_are_exactly_the_overlapped_ones() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    bool authored=true;
    // Full rows and one full column hold it together; the rest has holes, and
    // two solid blocks give the clearance something to be deep in.
    const auto part=[](int x,int y) {
        return y%5==0 || x==0 || (x>=4 && x<13 && y<9) || (x>=20 && y>7) || ((x*x*3+y*7+x*y)%4!=0 && (y%5==1 || y%5==4));
    };
    for (int y=0;y<16;++y) for (int x=0;x<30;++x) if (part(x,y))
        authored=attached.edit(48+x,38+y,{Material::Concrete}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
    if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) return;
    std::uint32_t random=24;const auto roll=[&] {random=random*1664525U+1013904223U;return static_cast<double>(random>>8)/16777216.;};
    unsigned wrong=0,covered=0,refused=0;
    for (int step=0;step<320;++step) {
        if (step%40==39) { // Lose some cells: the map has to follow.
            auto cells=batch_witnesses(attached,loose.shard);cells.resize(1);
            CHECK(attached.act_on_shard_batch(cells,ShardAction::Erase).result.outcome==Outcome::Accepted);
            install_geometry(attached);
        }
        const auto* shard=attached.registry().find(loose.shard);
        auto poses=next_poses(attached);auto& pose=poses[0];
        const auto w=shard->bounds().width,h=shard->bounds().height;
        // Quarter turns land exactly on the grid; the others never do.
        if (step<8) pose.x+=step%2 ? .5 : 1.;
        else if (step<40) pose.rotation+=1.5707963267948966/16;
        else {pose.rotation+=.17*roll()-.03;pose.x+=roll()-.5;pose.y+=roll()-.5;}
        // Keep the middle of the piece in the middle of the World.
        const auto c=std::cos(pose.rotation),n=std::sin(pose.rotation);
        const auto mx=pose.x+c*w*.5-n*h*.5,my=pose.y+n*w*.5+c*h*.5;
        if (step>=8) {pose.x+=std::clamp(64.-mx,-.5,.5);pose.y+=std::clamp(48.-my,-.5,.5);}
        if (attached.accept_motion(poses).outcome!=Outcome::Accepted) {++refused;continue;}
        const auto shown=attached.m4_owner_readback().bodies[0].pose;
        std::array<std::uint8_t,128*96> expected{};
        const auto half=(std::abs(std::cos(shown.rotation))+std::abs(std::sin(shown.rotation)))*.5+.5;
        const auto cs=std::cos(shown.rotation),sn=std::sin(shown.rotation);
        for (std::size_t at=0;at<shard->area();++at) if (shard->structural(at)) {
            const auto lx=static_cast<double>(at%w)+.5,ly=static_cast<double>(at/w)+.5;
            const auto cx=shown.x+cs*lx-sn*ly,cy=shown.y+sn*lx+cs*ly;
            for (int y=static_cast<int>(cy)-2;y<=static_cast<int>(cy)+2;++y) for (int x=static_cast<int>(cx)-2;x<=static_cast<int>(cx)+2;++x) {
                const auto dx=x+.5-cx,dy=y+.5-cy;
                if (std::abs(dx)<half && std::abs(dy)<half && std::abs(dx*cs+dy*sn)<half && std::abs(-dx*sn+dy*cs)<half)
                    expected[static_cast<std::size_t>(y*128+x)]=1;
            }
        }
        for (int y=0;y<96;++y) for (int x=0;x<128;++x) {
            const bool drawn=owner.transient_obstacle_at(x,y)!=0;
            covered+=drawn;wrong+=drawn!=(expected[static_cast<std::size_t>(y*128+x)]!=0);
        }
    }
    CHECK(wrong==0);CHECK(refused==0 && covered>60000);
    if (wrong || refused || covered<=60000) std::fprintf(stderr,"Drawn cells: %u wrong, %u moves refused, %u covered\n",wrong,refused,covered);
    check_population_balance(attached);
}

// Two small losses on successive chemistry turns. The first has a path
// around it. The second severs a one-cell joint while the first is pending.
void last_joint_interrupts_coalesced_geometry() {
    for (const bool together:{false,true}) {
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
        (void)owner.tick();
        Coordinator attached(owner,small_config());attached.set_geometry_pace(8,together);
        for (int y=40;y<46;++y) for (int x=40;x<65;++x) if (x!=52 || y==42)
            CHECK(attached.edit(x,y,{Material::PaintedSteel}).outcome==Outcome::Accepted);
        const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
        if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) return;
        auto* shard=CoordinatorTestAccess::registry(attached).find(loose.shard);
        const auto bounds=shard->bounds();
        const auto revision=shard->geometry().revision;
        const auto bite=[&](int x,int y) {
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);
            (void)owner.tick();
            // Exercise the same live write as Acid at the owner boundary,
            // without depending on which neighbour the reactant selects.
            const auto at=static_cast<std::size_t>((y-bounds.y)*bounds.width+x-bounds.x);
            CHECK(shard->structural(at));
            CHECK(shard->set_cell(at,{},Role::Empty,owner.completed_tick_index())==Outcome::Accepted);
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
        };
        bite(44,42);
        CHECK(shard->geometry_dirty() && shard->geometry().revision==revision && !attached.paused());
        bite(52,42);
        CHECK(!shard->geometry_dirty() && shard->geometry().revision==revision+1 && attached.paused());
        CHECK(shard->geometry().split_pending && shard->geometry().islands==2);
        install_geometry(attached);
        CHECK(attached.prepare_next().outcome==Outcome::Accepted);
    }
}

// A piece in two islands with no body slot free stays one piece until there is.
// Losing a few more cells meanwhile must not turn its overdue split into a fault.
void overdue_split_waits_while_losses_share_a_shape() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    auto config=small_config();config.limits.max_shards=1;
    Coordinator attached(owner,config);attached.set_geometry_pace(8);
    bool authored=true;
    for (int y=40;y<46;++y) for (int x=40;x<64;++x) authored=attached.edit(x,y,{Material::PaintedSteel}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
    if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) return;
    for (int x=36;x<68;++x) for (int y:{37,38,48,49}) authored=attached.edit(x,y,{Material::BasaltColumns}).outcome==Outcome::Accepted && authored;
    for (int y=39;y<48;++y) for (int x=38;x<66;++x) if (!owner.transient_obstacle_at(x,y) && owner.stored_material(x,y)==Material::Empty)
        authored=attached.edit(x,y,{Material::Acid,255,0,200}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    auto cells=batch_witnesses(attached,loose.shard);
    const auto width=attached.registry().find(loose.shard)->bounds().width;
    std::erase_if(cells,[&](const auto& cell) {return cell.cell%width!=12;});
    CHECK(cells.size()==6 && attached.act_on_shard_batch(cells,ShardAction::Erase).result.outcome==Outcome::Accepted);
    install_geometry(attached);
    CHECK(attached.registry().find(loose.shard)->geometry().split_pending);
    unsigned refused=0;
    for (int tick=0;tick<60;++tick) {
        CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
        CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
        install_geometry(attached);
        refused+=attached.prepare_next().outcome==Outcome::Fenced;
    }
    CHECK(refused==0 && !attached.paused());
    CHECK(attached.registry().find(loose.shard)->counts().structural<138); // The Acid did eat into it.
    check_population_balance(attached);
}

// A sealed vessel full to the brim, moved by a third of a cell, covers a row of its own
// contents. By default that stops it; with venting on a rim escapes, once, and is booked.
void a_brim_full_vessel_moves_only_if_it_may_vent() {
    for (const auto inside:{Material::Sand,Material::Water,Material::Oil}) for (const bool vent:{false,true}) {
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
        (void)owner.tick();
        const auto amount=static_cast<std::uint16_t>(inside==Material::Water ? owner.config().water_experiment_policy.maximum() : 0);
        auto config=small_config();config.limits.max_area=16'384;
        Coordinator attached(owner,config);attached.set_keep_sides(true);attached.set_vent(vent);
        bool authored=true;
        for (int y=6;y<82;++y) for (int x=20;x<108;++x) { // Walls too thick to seep through.
            const bool shell=x<34 || x>=94 || y<20 || y>=68;
            authored=attached.edit(x,y,shell ? Payload{Material::SteelPlate} : Payload{inside,amount,0,200}).outcome==Outcome::Accepted && authored;
        }
        CHECK(authored);
        const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
        if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) continue;
        const auto held=[&] {return owner.quantity_ledger().material_cells[static_cast<std::size_t>(inside)];};
        const auto before=held();CHECK(before==60*48);
        auto poses=next_poses(attached);poses[0].y+=.35;
        CHECK((attached.accept_motion(poses).outcome==Outcome::Accepted)==vent);
        if (!vent) {CHECK(held()==before);continue;}
        const auto once=before-held();CHECK(once>0 && once<=60);CHECK(attached.metrics().vented_cells==once);
        for (int i=0;i<12;++i) {
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
            poses=next_poses(attached);poses[0].y+=.35;CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
        }
        CHECK(before-held()<=200);
        check_population_balance(attached);
    }
}

// Large pieces are painted, planned for and composed on the World's idle workers. What
// comes of it must not depend on how many there are, nor on pieces lying still between moves.
void large_pieces_fall_alike_on_one_worker_and_many() {
    std::array<std::unique_ptr<World>,2> owners;std::array<std::unique_ptr<Coordinator>,2> held;
    for (std::size_t n=0;n<2;++n) {
        WorldConfig wc;wc.backend=SimulationBackend::PhasedInPlace;wc.worker_threads=n==0 ? 1U : 4U;wc.parallel_job_threshold=1;
        wc.maximum_chunk_count=256;wc.active_chunk_capacity=256;wc.wave_flow.enabled=true;
        auto& owner=*(owners[n]=std::make_unique<World>(wc));
        owner.reserve_region({-64,-64,640,512});owner.reserve_temperature_region({-64,-64,640,512});
        owner.set_simulation_region(RectI64{0,0,512,384});owner.configure_transient_obstacles({0,0,512,384},true);
        (void)owner.tick();
        auto config=small_config();config.world_bounds={0,0,512,384};config.limits.max_shards=8;config.limits.max_area=65'536;config.limits.max_total_area=131'072;
        auto& attached=*(held[n]=std::make_unique<Coordinator>(owner,config));
        attached.set_keep_sides(true);attached.set_vent(true);
        bool authored=true;
        const auto put=[&](int x,int y,int w,int h,Payload m) {for (int j=y;j<y+h;++j) for (int i=x;i<x+w;++i) authored=attached.edit(i,j,m).outcome==Outcome::Accepted && authored;};
        put(0,376,512,8,{Material::Wall});put(0,200,8,176,{Material::Wall});put(504,200,8,176,{Material::Wall});
        const auto full=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        put(8,300,496,76,{Material::Water,full,0,200});
        put(180,250,20,30,{Material::Sand});
        put(20,40,220,120,{Material::SteelPlate});put(270,30,200,130,{Material::Concrete});
        CHECK(authored);
        for (int part=0;part<2;++part) {const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted && activate(attached,loose.shard));}
        CHECK(next_poses(attached).size()==2);
    }
    for (int tick=0;tick<90;++tick) {
        for (auto& attached:held) {
            auto poses=next_poses(*attached);
            if (tick<30 || (tick>=50 && tick<70)) for (std::size_t i=0;i<poses.size();++i) { // Twenty turns of lying still in between.
                poses[i].y+=2.5;poses[i].x+=i==0 ? .2 : -.15;poses[i].rotation+=i==0 ? .004 : -.003;
            }
            CHECK(attached->accept_motion(poses).outcome==Outcome::Accepted);
        }
        for (std::size_t n=0;n<2;++n) {
            CHECK(held[n]->begin_owner_world_tick().outcome==Outcome::Accepted);(void)owners[n]->tick();
            CHECK(held[n]->after_owner_world_tick().outcome==Outcome::Accepted);
        }
        CHECK(owners[0]->physical_state_hash()==owners[1]->physical_state_hash());
        CHECK(owners[0]->quantity_ledger().material_cells==owners[1]->quantity_ledger().material_cells);
        bool same=true;
        for (int y=0;y<384;y+=3) for (int x=0;x<512;x+=3) same=same && owners[0]->transient_obstacle_at(x,y)==owners[1]->transient_obstacle_at(x,y);
        CHECK(same);
    }
    CHECK(held[0]->metrics().relocated_cells>0 && held[0]->metrics().relocated_cells==held[1]->metrics().relocated_cells);
    CHECK(held[0]->metrics().vented_cells==held[1]->metrics().vented_cells);
    for (auto& attached:held) check_population_balance(*attached);
}

// Water beside a piece that has not moved comes to rest and is no longer solved, though the
// piece is put on the canvas anew every turn. Moving it by a cell stirs the Water again.
void a_still_piece_lets_water_rest() {
    WorldConfig wc;wc.wave_flow.enabled=true;wc.wave_flow.sleep_after=30;
    World owner(wc);
    owner.reserve_region({-64,-64,320,256});owner.reserve_temperature_region({-64,-64,320,256});
    owner.set_simulation_region(RectI64{0,0,192,128});owner.configure_transient_obstacles({0,0,192,128},true);
    (void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,192,128};
    Coordinator attached(owner,config);attached.set_vent(true);
    bool authored=true;
    const auto full=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
    const auto put=[&](int x,int y,int w,int h,Payload m) {for (int j=y;j<y+h;++j) for (int i=x;i<x+w;++i) authored=attached.edit(i,j,m).outcome==Outcome::Accepted && authored;};
    put(0,120,192,8,{Material::Wall});put(0,60,6,60,{Material::Wall});put(186,60,6,60,{Material::Wall});
    put(6,100,180,20,{Material::Water,full,0,200});put(80,70,16,8,{Material::SteelPlate});
    CHECK(authored);
    const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted && activate(attached,loose.shard));
    const auto run=[&](int ticks,double by) {
        for (int i=0;i<ticks;++i) {
            auto poses=next_poses(attached);poses[0].y+=by;CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
        }
    };
    CHECK(owner.set_wave_settling(60));
    run(26,1.0); // Down into the Water.
    CHECK(owner.wave_flow_diagnostics().last_solved_chunks>0);
    run(2500,0.0);
    CHECK(owner.wave_flow_diagnostics().last_solved_chunks==0);
    CHECK(owner.transient_obstacle_at(84,98)!=0);
    run(1,1.0);
    CHECK(owner.wave_flow_diagnostics().last_solved_chunks>0);
    check_population_balance(attached);
}

// But Lava resting against it goes on burning it. Nothing else keeps that Lava awake.
void a_still_piece_still_burns() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    bool authored=true;
    const auto put=[&](int x,int y,int w,int h,Material m) {for (int j=y;j<y+h;++j) for (int i=x;i<x+w;++i) authored=attached.edit(i,j,{m}).outcome==Outcome::Accepted && authored;};
    put(30,40,12,6,Material::Wood);
    CHECK(authored);
    const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted && activate(attached,loose.shard));
    put(20,46,40,2,Material::Wall);put(24,42,2,4,Material::Wall);put(26,42,4,4,Material::Lava); // Pressed against its side.
    CHECK(authored);
    int turns=0;
    while (attached.accounting().external_ignitions==0 && turns<1200) {
        CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Accepted);
        CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
        CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);++turns;
    }
    CHECK(attached.accounting().external_ignitions>0);
}

// Without the rule that everything hard may come loose, a bracket holds as fixed ground does,
// and what rests on it falls alone once it is cut free. With it the bracket comes too.
void older_maps_keep_their_fixed_materials() {
    for (const bool every:{false,true}) {
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
        const auto put=[&](int x,int y,int w,int h,Material m) {for (int j=y;j<y+h;++j) for (int i=x;i<x+w;++i) owner.set(i,j,m);};
        put(20,20,4,18,Material::WroughtIron);put(44,20,4,18,Material::WroughtIron); // Drawn hanging in the air.
        put(24,30,20,3,Material::SteelPlate);
        (void)owner.tick();
        auto config=small_config();config.every_solid=every;
        Coordinator attached(owner,config);
        const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted && activate(attached,loose.shard));
        CHECK(attached.registry().find(loose.shard)->bounds().width==(every ? 30 : 22)); // With a margin of a cell.
        CHECK((owner.stored_material(21,25)==Material::WroughtIron)==!every);
    }
}

// A search with a share takes several turns for something large, and finds the same part.
void a_long_search_is_shared_out() {
    for (const std::uint32_t share:{0U,600U}) {
        World owner;
        owner.reserve_region({-32,-32,256,192});owner.reserve_temperature_region({-32,-32,256,192});
        owner.set_simulation_region(RectI64{0,0,192,128});owner.configure_transient_obstacles({0,0,192,128},true);
        for (int y=8;y<100;++y) for (int x=40;x<140;++x) owner.set(x,y,Material::Concrete);
        for (int y=100;y<128;++y) for (int x=88;x<92;++x) owner.set(x,y,Material::Concrete); // Its one leg.
        (void)owner.tick();
        auto config=small_config();config.world_bounds={0,0,192,128};config.limits.max_area=16384;
        Coordinator attached(owner,config);
        attached.set_geometry_pace(8,true);attached.set_survey_share(share);
        for (int k=0;k<40 && attached.prepare_next().outcome==Outcome::Busy;++k) attached.survey_ahead();
        for (int x=88;x<92;++x) CHECK(attached.edit(x,110,empty()).outcome==Outcome::Accepted);
        int turns=0,waited=0;Result found{Outcome::Busy};
        while (found.outcome!=Outcome::Accepted && turns<60) {
            found=attached.prepare_next();
            if (found.outcome==Outcome::Accepted) break;
            waited+=std::string_view(found.detail).starts_with("Survey waits for the World");
            ++turns;CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);attached.survey_ahead();
        }
        if (found.outcome!=Outcome::Accepted) {CHECK(false);continue;}
        CHECK(turns<20 && (share==0 ? waited==0 : waited!=0));
        CHECK(attached.registry().find(found.shard)->counts().structural==100U*92U+4U*10U);
    }
}

// Finding room for what a piece pushes aside may cost only so much. Where matter may be lost
// for want of room the rest is lost then; anywhere else the motion is refused, as it was.
void a_search_that_costs_too_much_ends() {
    for (const bool vent:{false,true}) {
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
        (void)owner.tick();
        auto config=small_config();config.limits.max_area=16'384;config.relocation_probe_budget=400;
        Coordinator attached(owner,config);attached.set_keep_sides(true);attached.set_vent(vent);
        bool authored=true;
        for (int y=6;y<82;++y) for (int x=20;x<108;++x) {
            const bool shell=x<34 || x>=94 || y<20 || y>=68;
            authored=attached.edit(x,y,shell ? Payload{Material::SteelPlate} : Payload{Material::Oil,0,0,200}).outcome==Outcome::Accepted && authored;
        }
        const auto loose=discover(attached);CHECK(authored && loose.outcome==Outcome::Accepted);
        if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) continue;
        auto poses=next_poses(attached);poses[0].y+=.35;
        CHECK((attached.accept_motion(poses).outcome==Outcome::Accepted)==vent);
        if (vent) {CHECK(attached.metrics().vented_cells>0);check_population_balance(attached);}
    }
}

// Powder that catches fire quickly in one place is a burst there; a single spark is none,
// and without a limit nothing is counted at all.
void what_burns_too_fast_bursts() {
    for (const float at:{0.F,60.F}) {
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
        (void)owner.tick();
        Coordinator attached(owner,small_config());attached.set_burst(at);
        const auto turn=[&] {CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);};
        CHECK(attached.edit(10,10,{Material::Gunpowder}).outcome==Outcome::Accepted);
        CHECK(attached.edit(10,10,{Material::Fire,40,0,200}).outcome==Outcome::Accepted);
        CHECK(attached.take_bursts().empty());
        for (int y=70;y<76;++y) for (int x=80;x<88;++x) CHECK(attached.edit(x,y,{Material::Gunpowder}).outcome==Outcome::Accepted);
        for (int y=70;y<76;++y) for (int x=80;x<88;++x) CHECK(attached.edit(x,y,{Material::Fire,40,0,200}).outcome==Outcome::Accepted);
        const auto hot=attached.take_bursts();
        CHECK(hot.empty()==(at==0.F));
        if (!hot.empty()) CHECK(hot.front().x>=78 && hot.front().x<90 && hot.front().y>=68 && hot.front().y<78 && hot.front().heat>=60.F);
        turn();CHECK(attached.take_bursts().empty());
    }
}

// Glass that set in mid-air and a plug of lagging used to be fixed ground that had to
// be looked for. They are loose parts like any other now, so nothing is left to name,
// and what stands on the ground or grows is still not one.
void crumbs_on_nothing_are_loose_parts() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    bool authored=true;
    const auto put=[&](int x,int y,int w,int h,Material m) {for (int j=y;j<y+h;++j) for (int i=x;i<x+w;++i) authored=attached.edit(i,j,{m}).outcome==Outcome::Accepted && authored;};
    put(0,80,128,4,Material::Wall);
    put(20,20,1,1,Material::Glass);            // A drop.
    put(62,30,6,3,Material::Insulation);       // A plug, across a tile edge.
    put(40,79,2,1,Material::Glass);            // Stands on the ground.
    put(90,20,8,8,Material::GiantRedwood);     // Alive: it stays.
    put(100,50,3,2,Material::Concrete);        // A piece, not a crumb.
    put(20,60,1,1,Material::Glass);put(21,61,1,1,Material::Concrete); // Touches a piece at a corner.
    CHECK(authored);
    CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
    CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(attached.loose_specks(24).empty());
    (void)discover(attached);
    const auto census=attached.snapshot(false).admission;
    // The drop, the plug, the piece, and the two that only meet at a corner.
    CHECK(census.census_complete && census.eligible==5 && census.components==6 && census.unknown_boundary==1);
}

// Growth whose room has gone falls as a patch. Growth that still holds on stays, and
// so does growth in front of an anchor layer.
void unattached_growth_falls_and_rooted_growth_stays() {
    for (const int way:{0,1,2}) { // Off, falls, clings to a layer behind the left half.
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.set_simulation_region(RectI64{0,0,128,96});
        const auto put=[&](int x,int y,int w,int h,Material m) {for (int j=y;j<y+h;++j) for (int i=x;i<x+w;++i) owner.set(i,j,m);};
        put(0,80,128,4,Material::Wall);put(80,20,20,3,Material::Wall);
        put(20,20,9,4,Material::Plant);   // In the air, in front of the layer.
        put(104,20,9,4,Material::Plant);  // In the air, with nothing behind it.
        put(84,23,9,4,Material::Plant);   // Hangs from a ledge.
        put(50,76,9,4,Material::Plant);   // Stands on the ground.
        CHECK(owner.growth_fall()==0U);
        if (way>0) CHECK(owner.set_growth_fall(6));
        std::vector<std::uint8_t> layer(128U*96U);
        for (std::size_t at=0;at<layer.size();++at) layer[at]=at%128U<64U;
        CHECK(!owner.set_growth_anchor({0,0,64,96},layer));
        if (way==2) CHECK(owner.set_growth_anchor({0,0,128,96},layer));
        for (int i=0;i<40;++i) (void)owner.tick();
        const auto count=[&](int x,int y,int w,int h) {int n=0;for (int j=y;j<y+h;++j) for (int i=x;i<x+w;++i) n+=owner.stored_material(i,j)==Material::Plant;return n;};
        CHECK(way==1 ? count(16,16,18,40)==0 && count(16,70,18,10)>=30 : count(16,16,18,12)>=30);
        CHECK(way!=0 ? count(100,16,18,40)==0 && count(100,70,18,10)>=30 : count(100,16,18,12)>=30);
        CHECK(count(80,23,18,8)>=30 && count(46,72,18,8)>=30);
    }
}

// Crushed masonry runs like a powder. Stone that was built keeps standing.
void crushed_stone_slumps_and_built_stone_stands() {
    for (const auto state:{std::uint8_t{0},material_mechanical::kStoneRubble}) {
        World owner;
        owner.reserve_region({0,0,96,64});owner.set_simulation_region(RectI64{0,0,96,64});
        for (int x=0;x<96;++x) owner.set(x,60,Material::Wall);
        for (int y=36;y<60;++y) for (int x=46;x<49;++x) CHECK(owner.set_cell_state(x,y,Material::Stone,0,state));
        for (int i=0;i<120;++i) (void)owner.tick();
        int wide=0,tall=0,count=0;
        for (int x=0;x<96;++x) {int n=0;for (int y=0;y<60;++y) n+=owner.stored_material(x,y)==Material::Stone;count+=n;wide+=n>0;tall=std::max(tall,n);}
        CHECK(count==72);
        CHECK(state==0 ? wide==3 && tall==24 : wide>=9 && tall<=12);
    }
}

// A closed chamber half full of Lava falls faster than Lava does, and sways. What
// is in it stays in it, and what lies outside is pushed aside, not let in.
void a_falling_chamber_keeps_its_liquid() {
    for (const bool keep:{false,true}) for (const auto liquid:{Material::Lava,Material::Oil,Material::Sand}) {
        World owner;
        owner.reserve_region({-32,-32,320,448});owner.reserve_temperature_region({-32,-32,320,448});
        owner.set_simulation_region(RectI64{0,0,256,384});owner.configure_transient_obstacles({0,0,256,384},true);
        (void)owner.tick();
        auto config=small_config();config.world_bounds={0,0,256,384};
        Coordinator attached(owner,config);attached.set_keep_sides(keep);
        bool authored=true;
        for (int y=20;y<56;++y) for (int x=100;x<148;++x) {
            const bool wall=y<23 || y>=53 || x<103 || x>=145;
            if (wall) authored=attached.edit(x,y,{Material::PaintedSteel}).outcome==Outcome::Accepted && authored;
            else if (y>=34) authored=attached.edit(x,y,{liquid}).outcome==Outcome::Accepted && authored;
        }
        CHECK(authored);
        const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
        if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) return;
        const auto all=world_population(attached,liquid);CHECK(all==42*19);
        std::uint64_t escaped=0;
        for (int turn=0;turn<60;++turn) {
            for (int part=0;part<2;++part) {
                auto poses=next_poses(attached);
                poses[0].y+=std::min(2.6,.05*turn);poses[0].x+=turn%30<15 ? .5 : -.5;poses[0].rotation+=turn%40<20 ? .006 : -.006;
                CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
            }
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
            const auto pose=attached.m4_owner_readback().bodies[0].pose;const auto frame=contact::frame({pose.x,pose.y,pose.rotation});
            escaped=0;
            for (int y=0;y<384;++y) for (int x=0;x<256;++x) if (owner.stored_material(x,y)==liquid) {
                const auto local=contact::to_local(frame,{x+.5,y+.5});
                escaped+=local.x<1 || local.y<1 || local.x>=47 || local.y>=35;
            }
        }
        CHECK(world_population(attached,liquid)==all);
        if ((escaped==0)!=keep) std::printf("CHAMBER keep=%d liquid=%d escaped=%d sided=%d crowded=%d\n",int(keep),int(liquid),int(escaped),int(attached.metrics().sided_relocations),int(attached.metrics().crowded_relocations));
        CHECK(keep ? escaped==0 : escaped>0);
        if (keep) CHECK(attached.metrics().sided_relocations>200 && attached.metrics().crowded_relocations==0);
    }
}

// Pieces are drawn into the mask by the World's idle workers. One or many, the
// mask, the cells moved aside for it and every receipt are the same.
void workers_draw_the_same_mask() {
    std::array<std::uint64_t,2> marks{};
    for (std::size_t run=0;run<2;++run) {
        WorldConfig setup;setup.worker_threads=run==0 ? 1U : 4U;
        World owner(setup);
        owner.reserve_region({-32,-32,576,448});owner.reserve_temperature_region({-32,-32,576,448});
        owner.set_simulation_region(RectI64{0,0,512,384});owner.configure_transient_obstacles({0,0,512,384},true);
        (void)owner.tick();
        auto config=small_config();config.world_bounds={0,0,512,384};config.limits.max_shards=8;config.limits.max_total_area=32768;
        Coordinator attached(owner,config);
        bool authored=true;
        for (int n=0;n<8;++n) for (int y=0;y<30;++y) for (int x=0;x<100;++x)
            authored=attached.edit(20+(n%4)*120+x,60+(n/4)*120+y,{Material::Concrete}).outcome==Outcome::Accepted && authored;
        for (int y=40;y<340;y+=3) for (int x=4;x<508;x+=3) if (owner.stored_material(x,y)==Material::Empty)
            authored=attached.edit(x,y,{Material::Sand}).outcome==Outcome::Accepted && authored;
        CHECK(authored);
        for (int n=0;n<8;++n) {const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) return;}
        std::uint64_t mark=1469598103934665603ULL;
        const auto note=[&](std::uint64_t value) {mark=(mark^value)*1099511628211ULL;};
        for (int step=0;step<12;++step) {
            auto poses=next_poses(attached);
            for (std::size_t i=0;i<poses.size();++i) {poses[i].rotation+=.02+.003*static_cast<double>(i);poses[i].y+=.4;}
            CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
            for (int y=0;y<384;++y) for (int x=0;x<512;++x) note(owner.transient_obstacle_at(x,y)*256ULL+static_cast<std::uint64_t>(owner.stored_material(x,y)));
            note(attached.metrics().relocated_cells);
        }
        CHECK(attached.metrics().relocated_cells>100);
        marks[run]=mark;
    }
    CHECK(marks[0]==marks[1]);
}

void only_a_scrap_crumbles_and_every_cell_is_booked() {
    for (const bool large:{false,true}) {
        World owner;
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
        (void)owner.tick();
        Coordinator attached(owner,small_config());
        const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        const std::array<Material,4> made{Material::Concrete,Material::PaintedSteel,Material::DarkGlass,Material::Wood};
        const std::array<Material,4> left{Material::Stone,Material::Rust,Material::Cullet,Material::Ash};
        bool authored=true;
        for (int y=30;y<(large ? 40 : 32);++y) for (int x=40;x<48;++x)
            authored=attached.edit(x,y,{made[static_cast<std::size_t>(x-40)/2],0,0,320}).outcome==Outcome::Accepted && authored;
        for (int y=26;y<48;++y) for (int x=36;x<52;++x) if (owner.stored_material(x,y)==Material::Empty)
            authored=attached.edit(x,y,{Material::Water,amount,0,200}).outcome==Outcome::Accepted && authored;
        CHECK(authored);
        const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
        if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) continue;
        auto poses=next_poses(attached);poses[0].rotation+=.2;poses[0].y+=.6;poses[0].vy=90;
        CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
        const auto water=owner.quantity_ledger().material_cells[static_cast<std::size_t>(Material::Water)];
        const auto staged=attached.act_on_shard(batch_witnesses(attached,loose.shard).front(),ShardAction::Crumble);
        if (large) {CHECK(staged.outcome==Outcome::Unsupported && !attached.paused());continue;}
        CHECK(staged.outcome==Outcome::Accepted);
        if (staged.outcome!=Outcome::Accepted) continue;
        const auto ack=[&](AckKind kind) {
            const auto view=attached.snapshot(false).reabsorption;
            return Acknowledgement{view.shard,view.transaction,view.body_generation,view.payload_digest,
                view.geometry_revision,view.mask_digest,view.shape_digest,kind,
                kind==AckKind::ReabsorptionComplete ? view.terrain : std::span<const TerrainReceipt>{}};
        };
        CHECK(attached.acknowledge(ack(AckKind::ReabsorptionFrozen)).outcome==Outcome::Accepted);
        CHECK(attached.acknowledge(ack(AckKind::ReabsorptionComplete)).outcome==Outcome::Accepted);
        CHECK(attached.m4_owner_readback().active_count==0 && attached.metrics().crumbled_cells==16);
        for (std::size_t i=0;i<made.size();++i) CHECK(world_population(attached,made[i])==0 && world_population(attached,left[i])==4);
        CHECK(owner.quantity_ledger().material_cells[static_cast<std::size_t>(Material::Water)]==water);
        check_population_balance(attached);
        CHECK(discover(attached).outcome!=Outcome::Accepted);
        for (int i=0;i<20;++i) {
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
        }
        CHECK(world_population(attached,Material::Stone)==4 && world_population(attached,Material::Rust)==4);
    }
}

// A broken pane leaves many parts too small to be pieces. They turn to rubble together, a
// large one beside them does not, and every cell is accounted for.
void shards_too_small_for_a_body_go_at_once() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());attached.set_shed_limit(12);
    bool authored=true;
    for (int k=0;k<30;++k) for (int y=0;y<2;++y) for (int x=0;x<3;++x)
        authored=attached.edit(6+(k%10)*6+x,8+(k/10)*6+y,{Material::Glass,0,0,200}).outcome==Outcome::Accepted && authored;
    for (int y=60;y<70;++y) for (int x=30;x<60;++x) authored=attached.edit(x,y,{Material::Concrete,0,0,200}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    const auto large=discover(attached);CHECK(large.outcome==Outcome::Accepted && large.shard.id!=0); // The largest comes first, as ever.
    if (large.outcome!=Outcome::Accepted || !activate(attached,large.shard)) return;
    CHECK(world_population(attached,Material::Glass)==180);
    const auto shed=discover(attached);
    CHECK(shed.outcome==Outcome::Accepted && shed.shard.id==0 && world_population(attached,Material::Glass)==0);
    CHECK(attached.metrics().shed_islands==30 && attached.metrics().shed_cells==180);
    CHECK(attached.registry().find(large.shard)->counts().structural==300);
    check_population_balance(attached);
    CHECK(discover(attached).outcome!=Outcome::Accepted);
}

// A blast takes what is solid of a loose piece within its reach, turned as the piece is,
// and turns it to rubble cell for cell. Nothing else of the piece changes, and nothing is lost.
void a_blast_breaks_what_is_already_loose() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    bool authored=true;
    for (int y=30;y<40;++y) for (int x=30;x<70;++x) authored=attached.edit(x,y,{Material::Concrete,0,0,320}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    const auto loose=discover(attached);CHECK(loose.outcome==Outcome::Accepted);
    if (loose.outcome!=Outcome::Accepted || !activate(attached,loose.shard)) return;
    auto poses=next_poses(attached);poses[0].rotation+=.1;
    CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
    const auto pose=attached.m4_owner_readback().bodies[0].pose;
    const auto* shard=attached.registry().find(loose.shard);const auto bounds=shard->bounds();
    CHECK(attached.blast_pieces(pose.x-60,pose.y-60,5)==0 && attached.blast_pieces(pose.x,pose.y,0)==0);
    // The middle of the slab, wherever its turned frame has put it.
    const double lx=bounds.width/2.,ly=bounds.height/2.,cs=std::cos(pose.rotation),sn=std::sin(pose.rotation);
    std::uint32_t expected=0;
    for (std::uint32_t cell=0;cell<shard->area();++cell) {
        const auto dx=cell%bounds.width+.5-lx,dy=cell/bounds.width+.5-ly;expected+=shard->structural(cell) && dx*dx+dy*dy<=8.*8.;
    }
    const auto broken=attached.blast_pieces(pose.x+cs*lx-sn*ly,pose.y+sn*lx+cs*ly,8);
    CHECK(expected>120 && broken==expected && shard->counts().structural==400U-broken && shard->counts().products==broken);
    CHECK(shard->geometry().islands==2 && attached.m4_owner_readback().bodies[0].geometry_pending);
    CHECK(attached.blast_pieces(pose.x+cs*lx-sn*ly,pose.y+sn*lx+cs*ly,12)==0); // Physics has yet to take the first.
    CHECK(world_population(attached,Material::Concrete)==0);
    check_population_balance(attached);
    install_geometry(attached);
    for (int i=0;i<40;++i) {
        CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
        CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
    }
    check_population_balance(attached);
}

void m4_reabsorption_release_refusal_keeps_accepted_edit_custody() {
    World owner;
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(RectI64{0,0,128,96});owner.configure_transient_obstacles({0,0,128,96},true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    CHECK(attached.edit(20,30,{Material::Wood}).outcome==Outcome::Accepted);
    const auto returned=discover(attached);CHECK(returned.outcome==Outcome::Accepted);
    if (returned.outcome!=Outcome::Accepted || !activate(attached,returned.shard)) return;
    CHECK(attached.edit(28,30,{Material::SteelPlate}).outcome==Outcome::Accepted);
    const auto retained=discover(attached);CHECK(retained.outcome==Outcome::Accepted);
    if (retained.outcome!=Outcome::Accepted || !activate(attached,retained.shard)) return;
    CHECK(attached.edit(31,30,{Material::Wall}).outcome==Outcome::Accepted);
    auto poses=next_poses(attached);
    for (auto& pose:poses) if (pose.shard==retained.shard) pose.x+=2.25;
    CHECK(attached.accept_motion(poses).outcome==Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(31,30)==0 && owner.stored_material(31,30)==Material::Wall);
    const auto ack=[&](AckKind kind) {
        const auto view=attached.snapshot(false).reabsorption;
        return Acknowledgement{view.shard,view.transaction,view.body_generation,view.payload_digest,
            view.geometry_revision,view.mask_digest,view.shape_digest,kind,
            kind==AckKind::ReabsorptionComplete ? view.terrain : std::span<const TerrainReceipt>{}};
    };
    const auto prepare=[&] {
        return attached.act_on_shard(batch_witnesses(attached,returned.shard).front(),ShardAction::Reabsorb);
    };
    const auto first=prepare();CHECK(first.outcome==Outcome::Accepted);
    auto occupancy=CoordinatorTestAccess::remove_shard_occupancy_capacity(attached);
    // The proposed mask has omitted the returning body, then the other real
    // body exceeds the deliberately exhausted composition capacity. No native
    // write or successful physical withdrawal may replace accepted custody.
    CHECK(attached.acknowledge(ack(AckKind::ReabsorptionFrozen)).outcome==Outcome::Capacity);
    CHECK(!attached.snapshot(false).reabsorption.world_committed);
    CoordinatorTestAccess::restore_shard_occupancy_capacity(attached,occupancy);
    CHECK(attached.cancel(first.transaction).outcome==Outcome::Cancelled);
    CHECK(!attached.paused());
    CHECK(attached.edit(20,30,empty()).outcome==Outcome::DestinationUnavailable);
    CHECK(attached.edit(31,30,empty()).outcome==Outcome::DestinationUnavailable);
    CHECK(attached.edit(35,30,{Material::Sand}).outcome==Outcome::Accepted);
    CHECK(prepare().outcome==Outcome::Accepted);
    CHECK(attached.acknowledge(ack(AckKind::ReabsorptionFrozen)).outcome==Outcome::Accepted);
    CHECK(attached.acknowledge(ack(AckKind::ReabsorptionComplete)).outcome==Outcome::Accepted);
    CHECK(attached.edit(20,30,empty()).outcome==Outcome::Accepted);
    CHECK(attached.edit(31,30,empty()).outcome==Outcome::DestinationUnavailable);
    CHECK(attached.m4_owner_readback().active_count==1);
    check_population_balance(attached);
}

void m4_sparse_occupancy_matches_legacy_and_reuse_requires_fresh_witnesses() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);
    const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
    (void)owner.tick();
    Coordinator attached(owner,small_config()), legacy(small_config());
    for (auto* coordinator:{&attached,&legacy}) {
        make_supported(*coordinator);erase_support(*coordinator);
        const auto prepared=discover(*coordinator);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted) return;
        CHECK(activate(*coordinator,prepared.shard));
    }
    // The legacy path retains its full row-major mask scan. Compare the whole
    // actual native field through varied accepted physical poses, including
    // old cells that the sparse clear must retire after every rotation.
    for (int step=0;step<24;++step) {
        for (auto* coordinator:{&attached,&legacy}) {
            auto poses=next_poses(*coordinator);
            poses[0].x+=.43;poses[0].y+=.21;
            poses[0].rotation=.12*std::sin(static_cast<double>(step)*.4);
            CHECK(coordinator->accept_motion(poses).outcome==Outcome::Accepted);
        }
        bool identical=true;
        for (int y=0;y<96;++y) for (int x=0;x<128;++x)
            identical=identical && (owner.transient_obstacle_at(x,y)!=0)==
                (legacy.world().transient_obstacle_at(x,y)!=0);
        CHECK(identical);
        CHECK(owned_population(attached,Material::Wood)==owned_population(legacy,Material::Wood));
    }
    // Walk a rotated body partly over the resident edge. Refusal occurs
    // during raster construction after some cells have already been visited;
    // a subsequent valid pose must clear that scratch without ghost cells.
    bool edge_refused=false;
    for (int step=0;step<128 && !edge_refused;++step) {
        std::array<Outcome,2> outcomes{};std::size_t index=0;
        for (auto* coordinator:{&attached,&legacy}) {
            auto poses=next_poses(*coordinator);poses[0].x+=1.0;
            outcomes[index++]=coordinator->accept_motion(poses).outcome;
        }
        CHECK(outcomes[0]==outcomes[1]);
        CHECK(outcomes[0]==Outcome::Accepted || outcomes[0]==Outcome::NotResident);
        edge_refused=outcomes[0]==Outcome::NotResident;
    }
    CHECK(edge_refused && !attached.paused());
    for (auto* coordinator:{&attached,&legacy}) {
        auto poses=next_poses(*coordinator);poses[0].x-=1.0;poses[0].rotation=-poses[0].rotation;
        CHECK(coordinator->accept_motion(poses).outcome==Outcome::Accepted);
    }
    bool retry_identical=true;
    for (int y=0;y<96;++y) for (int x=0;x<128;++x)
        retry_identical=retry_identical && (owner.transient_obstacle_at(x,y)!=0)==
            (legacy.world().transient_obstacle_at(x,y)!=0);
    CHECK(retry_identical);
    using Cell=World::TransientCompositionCell;
    const std::array<Cell,1> gcr{{{5,6,1}}};
    CHECK(attached.set_immutable_occupancy(gcr).outcome==Outcome::Accepted);
    auto reused=attached.metrics().composed_reuses;
    const auto mask_cells=attached.metrics().mask_cells;
    CHECK(attached.set_immutable_occupancy(gcr).outcome==Outcome::Accepted);
    CHECK(attached.metrics().composed_reuses==reused+1 && attached.metrics().mask_cells==mask_cells);
    reused=attached.metrics().composed_reuses;
    // Legacy clear/set invalidates the actual World receipt even though the
    // immutable input and material revisions have not changed.
    owner.clear_transient_obstacles();CHECK(owner.set_transient_obstacle(5,6,1));
    CHECK(attached.set_immutable_occupancy(gcr).outcome==Outcome::Accepted);
    CHECK(attached.metrics().composed_reuses==reused);
    bool restored=true;
    for (int y=0;y<96;++y) for (int x=0;x<128;++x)
        if (legacy.world().transient_obstacle_at(x,y))
            restored=restored && owner.transient_obstacle_at(x,y)>=Coordinator::kFirstMutableBodyId;
    CHECK(restored);
    // A native World material edit forces renewed overlap validation even
    // though the exact GCR field and geometry remain unchanged.
    CHECK(attached.edit(70,30,{Material::Sand,91,37,270}).outcome==Outcome::Accepted);
    CHECK(attached.set_immutable_occupancy(gcr).outcome==Outcome::Accepted);
    CHECK(attached.metrics().composed_reuses==reused);
    CHECK(attached.set_immutable_occupancy(gcr).outcome==Outcome::Accepted);
    CHECK(attached.metrics().composed_reuses==++reused);
    CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
    CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(attached.set_immutable_occupancy(gcr).outcome==Outcome::Accepted);
    CHECK(attached.metrics().composed_reuses==reused);
    const std::array<Cell,1> moved{{{6,6,1}}};
    CHECK(attached.set_immutable_occupancy(moved).outcome==Outcome::Accepted);
    CHECK(attached.metrics().composed_reuses==reused);
    CHECK(owner.transient_obstacle_at(5,6)==0 && owner.transient_obstacle_at(6,6)==1);
    CHECK(attached.set_immutable_occupancy(moved).outcome==Outcome::Accepted);
    CHECK(attached.metrics().composed_reuses==reused+1);
    check_population_balance(attached);
}

void m4_sparse_overlap_scratch_matches_dense_pockets_and_refused_plans() {
    // The control explicitly clears both complete scratch fields before every
    // attempted transaction, preserving the prior dense implementation. The
    // same source samples and native material payloads exercise empty marks,
    // rotated pocket exclusion, material relocation and a refused partial plan.
    for (const bool exhausted:{false,true}) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        std::array<std::unique_ptr<World>,3> worlds;
        std::array<std::unique_ptr<Coordinator>,3> coordinators;
        auto config=small_config();
        if (exhausted) config.relocation_probe_budget=7;
        for (std::size_t index=0;index<coordinators.size();++index) {
            worlds[index]=std::make_unique<World>(wc);
            auto& world=*worlds[index];
            world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
            world.set_simulation_region(RectI64{0,0,128,96});world.configure_transient_obstacles({0,0,128,96},true);
            (void)world.tick();
            coordinators[index]=std::make_unique<Coordinator>(world,config);
            auto& coordinator=*coordinators[index];
            // A bounded tracking list may be unavailable without becoming a
            // new displacement-capacity failure: dense fallback must agree.
            if (index==2) CoordinatorTestAccess::remove_overlap_scratch_tracking_capacity(coordinator);
            if (exhausted) {
                make_supported(coordinator);erase_support(coordinator);
                const auto prepared=discover(coordinator);CHECK(prepared.outcome==Outcome::Accepted);
                if (prepared.outcome!=Outcome::Accepted) return;
                CHECK(activate(coordinator,prepared.shard));
                for (int x=28;x<36;++x)
                    CHECK(coordinator.edit(x,34,{Material::Sand,static_cast<std::uint16_t>(x),91,-471}).outcome==Outcome::Accepted);
            } else {
                CHECK(open_pocket(coordinator,3).id!=0);
                for (int y=27;y<38;++y) for (int x=25;x<41;++x) {
                    if (world.transient_obstacle_at(x,y) || (y==31 && x>=30 && x<=32)) continue;
                    CHECK(coordinator.edit(x,y,{Material::Sand,static_cast<std::uint16_t>(x+y),217,-470}).outcome==Outcome::Accepted);
                }
            }
        }
        std::uint64_t refusals=0;
        for (int step=0;step<24;++step) {
            std::array<Outcome,3> outcomes{};
            std::array<MotionDiagnostic,3> diagnostics{};
            for (std::size_t index=0;index<coordinators.size();++index) {
                auto& c=*coordinators[index];
                if (index==1) CoordinatorTestAccess::force_dense_overlap_scratch(c);
                const auto before=next_poses(c);
                auto attempted=before;
                attempted[0].x+=exhausted ? 0.0 : .16;
                attempted[0].y+=exhausted ? 1.5 : .11;
                attempted[0].rotation=exhausted ? 0.0 : .08*std::sin(step*.4);
                outcomes[index]=c.accept_motion(attempted).outcome;
                diagnostics[index]=c.motion_diagnostic();
                if (diagnostics[index].recoverable) {
                    auto corrected=before;
                    ++corrected[0].pose_serial;
                    corrected[0].vx=0;corrected[0].vy=0;corrected[0].angular_velocity=0;
                    corrected[0].sleeping=false;
                    if (index==1) CoordinatorTestAccess::force_dense_overlap_scratch(c);
                    CHECK(c.constrain_motion(corrected).outcome==Outcome::Accepted);
                    if (index==0) ++refusals;
                } else CHECK(outcomes[index]==Outcome::Accepted);
            }
            CHECK(outcomes[0]==outcomes[1] && outcomes[0]==outcomes[2]);
            for (std::size_t index=1;index<coordinators.size();++index) {
                CHECK(diagnostics[index].relocation_probes==diagnostics[0].relocation_probes);
                CHECK(diagnostics[index].planned_relocations==diagnostics[0].planned_relocations);
                CHECK(diagnostics[index].destination_reserved==diagnostics[0].destination_reserved);
                bool same=true;
                for (int y=0;y<96;++y) for (int x=0;x<128;++x)
                    same=same && coordinators[index]->inspect_world(x,y)==coordinators[0]->inspect_world(x,y)
                        && worlds[index]->transient_obstacle_at(x,y)==worlds[0]->transient_obstacle_at(x,y);
                CHECK(same);
                CHECK(worlds[index]->quantity_ledger().material_cells==worlds[0]->quantity_ledger().material_cells);
            }
        }
        if (exhausted) CHECK(refusals==24);
        else CHECK(coordinators[0]->metrics().relocated_sand_cells>0);
        CHECK(coordinators[0]->metrics().overlap_scratch_cleared_cells<coordinators[1]->metrics().overlap_scratch_cleared_cells);
        CHECK(coordinators[0]->metrics().overlap_scratch_dense_fallbacks==0);
        CHECK(coordinators[2]->metrics().overlap_scratch_dense_fallbacks>0);
        for (auto& c:coordinators) check_population_balance(*c);
    }
}

#include "test_object_shard_native_contact.inc"
#include "test_object_shard_contact_arrest.inc"
#include "test_object_shard_support_reaction.inc"
#include "test_object_shard_shared_wedge.inc"
#include "test_object_shard_supported_rest.inc"
#include "test_object_shard_rubble_coupling.inc"
#include "test_object_shard_displacement_block.inc"

void m5_protected_motion_claim_contact_is_recoverable_and_generation_safe() {
    World world;
    world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
    world.set_simulation_region(RectI64{0,0,128,96});world.configure_transient_obstacles({0,0,128,96},true);(void)world.tick();
    Coordinator c(world,small_config());
    make_supported(c);erase_support(c);
    const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
    if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
    const Payload first{Material::RedBrick,0,0,200};
    const Payload second{Material::RedBrick,0,0,200};
    CHECK(c.edit(34,30,first).outcome==Outcome::Accepted);
    CHECK(c.edit(34,31,second).outcome==Outcome::Accepted);
    std::array<ProtectedMotionClaim,2> claims{{{34,30,first,101},{34,31,second,102}}};
    auto stale=claims;++stale[0].payload.state_a;
    CHECK(c.set_protected_motion_claims(stale).outcome==Outcome::Stale);
    auto unordered=claims;std::swap(unordered[0],unordered[1]);
    CHECK(c.set_protected_motion_claims(unordered).outcome==Outcome::Stale);
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    const auto native_before=c.snapshot().bodies[0].pose;
    auto attempted=next_poses(c);CHECK(attempted.size()==1);
    if(attempted.size()!=1)return;
    attempted[0].x+=2.0;
    const auto refused=c.accept_motion(attempted);
    CHECK(refused.outcome==Outcome::DestinationUnavailable);
    const auto diagnostic=c.motion_diagnostic();
    CHECK(diagnostic.valid && diagnostic.recoverable && diagnostic.precommit_refusal &&
        diagnostic.occupancy_unchanged && !diagnostic.material_committed && !diagnostic.occupancy_committed &&
        std::string_view(diagnostic.stage)=="protected_motion_claim" &&
        std::string_view(diagnostic.predicate)=="live_native_motion_claim");
    CHECK(diagnostic.source_x==34 && diagnostic.source_y==30);
    CHECK(c.inspect_world(34,30)==first && c.inspect_world(34,31)==second);
    std::vector<PoseSample> corrected{native_before};
    corrected[0].pose_serial=attempted[0].pose_serial+1;
    corrected[0].vx=0;corrected[0].vy=0;corrected[0].angular_velocity=0;corrected[0].sleeping=false;
    CHECK(c.constrain_motion(corrected).outcome==Outcome::Accepted);
    CHECK(!c.motion_diagnostic().valid);
    CHECK(c.inspect_world(34,30)==first && c.inspect_world(34,31)==second);
    CHECK(c.set_protected_motion_claims({}).outcome==Outcome::Accepted);
    check_population_balance(c);
    std::printf("M5_PROTECTED_MOTION_CLAIM {\"stale_payload\":\"REJECTED\","
        "\"unordered_claims\":\"REJECTED\",\"simultaneous_contacts\":2,"
        "\"selected_contact\":[34,30],\"precommit\":true,"
        "\"material_committed\":false,\"occupancy_committed\":false,"
        "\"constraint\":\"Accepted\",\"material_preserved\":true}\n");
}

void m4_reabsorption_scratch_cannot_change_later_material_displacement() {
    // Reabsorption shares destination scratch with displacement. A refused
    // partial plan, cancelled plan and completed return/re-promotion must all
    // leave the same next transaction as the original full-clear implementation.
    for (const int disposition:{0,1,2}) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        std::array<std::unique_ptr<World>,2> worlds;
        std::array<std::unique_ptr<Coordinator>,2> coordinators;
        for (std::size_t index=0;index<coordinators.size();++index) {
            worlds[index]=std::make_unique<World>(wc);
            auto& world=*worlds[index];
            world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
            world.set_simulation_region(RectI64{0,0,128,96});world.configure_transient_obstacles({0,0,128,96},true);
            (void)world.tick();
            coordinators[index]=std::make_unique<Coordinator>(world,small_config());
            auto& c=*coordinators[index];
            make_supported(c);erase_support(c);
            const auto promotion=discover(c);CHECK(promotion.outcome==Outcome::Accepted);
            if (promotion.outcome!=Outcome::Accepted) return;
            CHECK(activate(c,promotion.shard));
            const auto* shard=c.registry().find(promotion.shard);
            const auto pose=c.m4_owner_readback().bodies[0].pose;
            const ShardEditRequest request{promotion.shard,c.next_transaction(),pose.body_generation,
                shard->geometry().revision,pose.pose_serial,shard->material_revision(),0,
                shard->schedule(0).incarnation,shard->payload(0)};
            if (disposition==0) {
                // The final cell refuses only after eight preceding real
                // destinations were inspected and marked by native authoring.
                const std::array<World::TransientCompositionCell,1> obstacle{{{32,32,1}}};
                CHECK(c.set_immutable_occupancy(obstacle).outcome==Outcome::Accepted);
            }
            const auto digest=shard->payload_digest();
            const auto prepared=c.act_on_shard(request,ShardAction::Reabsorb);
            CHECK(prepared.outcome==(disposition ? Outcome::Accepted : Outcome::DestinationUnavailable));
            if (disposition==1) CHECK(c.cancel(prepared.transaction).outcome==Outcome::Cancelled);
            else if (disposition==0) CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
            else {
                for (const auto kind:{AckKind::ReabsorptionFrozen,AckKind::ReabsorptionComplete}) {
                    const auto view=c.snapshot(false).reabsorption;
                    const Acknowledgement ack{view.shard,view.transaction,view.body_generation,view.payload_digest,
                        view.geometry_revision,view.mask_digest,view.shape_digest,kind,
                        kind==AckKind::ReabsorptionComplete ? view.terrain : std::span<const TerrainReceipt>{}};
                    CHECK(c.acknowledge(ack).outcome==Outcome::Accepted);
                }
                CHECK(c.registry().find(promotion.shard)==nullptr && c.m4_owner_readback().active_count==0);
                CHECK(world_population(c,Material::Wood)==9 && owned_population(c,Material::Wood)==9);
                check_population_balance(c);
                const auto again=discover(c);CHECK(again.outcome==Outcome::Accepted);
                if (again.outcome!=Outcome::Accepted) return;
                CHECK(again.shard!=promotion.shard && activate(c,again.shard));
                shard=c.registry().find(again.shard);
            }
            CHECK(!c.paused() && shard->payload_digest()==digest && shard->counts().total()==9);
            CHECK(world_population(c,Material::Wood)==0);
            for (int y=30;y<33;++y)
                CHECK(c.edit(33,y,{Material::Sand,static_cast<std::uint16_t>(y),91,-471}).outcome==Outcome::Accepted);
            if (index==1) CoordinatorTestAccess::force_dense_overlap_scratch(c);
            auto next=next_poses(c);next[0].x+=1;
            CHECK(c.accept_motion(next).outcome==Outcome::Accepted);
            CHECK(c.metrics().relocated_sand_cells==3);
            CHECK(world_population(c,Material::Sand)==3 && owned_population(c,Material::Wood)==9);
            check_population_balance(c);
        }
        bool same=true;
        for (int y=0;y<96;++y) for (int x=0;x<128;++x)
            same=same && coordinators[0]->inspect_world(x,y)==coordinators[1]->inspect_world(x,y)
                && worlds[0]->transient_obstacle_at(x,y)==worlds[1]->transient_obstacle_at(x,y);
        CHECK(same);
        CHECK(coordinators[0]->metrics().relocation_probes==coordinators[1]->metrics().relocation_probes);
        for (int y=30;y<33;++y)
            CHECK(coordinators[0]->inspect_world(30,y)==(Payload{Material::Sand,static_cast<std::uint16_t>(y),91,-471}));
        std::printf("M4_REABSORPTION_SCRATCH {\"disposition\":%d,\"same_native_world\":%s,\"sparse_probes\":%llu,\"dense_probes\":%llu}\n",
            disposition,same ? "true" : "false",
            static_cast<unsigned long long>(coordinators[0]->metrics().relocation_probes),
            static_cast<unsigned long long>(coordinators[1]->metrics().relocation_probes));
    }
}

void m4_attached_displacement_crosses_original_mixed_pool_with_exact_inventory() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);
    const RectI64 domain{0,0,512,512};
    owner.reserve_region({-32,-32,576,576});owner.reserve_temperature_region({-32,-32,576,576});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
    (void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,512,512};
    config.limits.max_shards=16;config.limits.max_area=16384;config.limits.max_total_area=65536;
    config.limits.max_shapes=512;
    Coordinator attached(owner,config);
    const auto box=[&](int x,int y,int width,int height,Material material) {
        bool admitted=true;
        const auto amount=material==Material::Water ? owner.config().water_experiment_policy.maximum() : 0;
        for (int row=0;row<height;++row) for (int column=0;column<width;++column)
            admitted=attached.edit(x+column,y+row,{material,static_cast<std::uint16_t>(amount),0,200}).outcome==Outcome::Accepted && admitted;
        CHECK(admitted);
    };
    // Same facade, supports and 136x22 Water over 136x12 Sand as the ordinary
    // mixed Workbench preset; no thinner substitute population is admitted.
    box(0,464,512,48,Material::Wall);box(0,0,3,512,Material::Wall);box(509,0,3,512,Material::Wall);
    box(120,244,96,8,Material::RedBrick);
    box(120,252,8,112,Material::Wood);box(208,252,8,112,Material::Wood);
    for (const int y:{276,308,340,360}) box(120,y,96,4,Material::RedBrick);
    box(164,252,6,108,Material::Wood);
    for (const int x:{138,194}) box(x,364,4,100,Material::Wall);
    box(108,452,136,12,Material::Sand);box(108,430,136,22,Material::Water);
    box(104,430,4,34,Material::Wall);box(244,430,4,34,Material::Wall);
    for (const int x:{137,193}) box(x,366,6,98,Material::Empty);
    const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(attached,prepared.shard));
    const auto wood=owned_population(attached,Material::Wood);
    const auto sand=owned_population(attached,Material::Sand);
    const auto starting=owner.quantity_ledger();
    const auto water=starting.water_visible+starting.water_overfill+starting.water_ballistic;
    bool completed=true;
    for (int step=0;step<77;++step) {
        const auto before=owner.quantity_ledger();
        auto poses=next_poses(attached);poses[0].y+=1.25;
        const auto accepted=attached.accept_motion(poses);
        CHECK(accepted.outcome==Outcome::Accepted);
        if (accepted.outcome!=Outcome::Accepted) {
            std::fprintf(stderr,"Mixed pool stopped at segment %d: %s (%s)\n",step,outcome_name(accepted.outcome),accepted.detail);
            completed=false;break;
        }
        const auto after=owner.quantity_ledger();
        CHECK(after.material_cells==before.material_cells);
        CHECK(after.water_visible==before.water_visible && after.water_overfill==before.water_overfill &&
            after.water_ballistic==before.water_ballistic);
        if (step%4==3) {
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
        }
    }
    CHECK(completed);
    CHECK(attached.metrics().relocated_water_cells>0 && attached.metrics().relocated_sand_cells>0);
    CHECK(attached.metrics().relocation_probe_limit_hits==0 && !attached.paused() && !owner.has_failed());
    CHECK(owned_population(attached,Material::Wood)==wood && owned_population(attached,Material::Sand)==sand);
    const auto final=owner.quantity_ledger();
    CHECK(final.water_visible+final.water_overfill+final.water_ballistic==water);
    check_population_balance(attached);
}

void m4_displacement_radius_and_work_refuse_before_any_material_move() {
    const auto exercise=[](bool limited_work) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        World owner(wc);
        const RectI64 domain{0,0,128,96};
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
        (void)owner.tick();
        auto config=small_config();
        if (limited_work) config.relocation_probe_budget=1;
        Coordinator attached(owner,config);
        const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        bool authored=true;
        if (!limited_work) {
            for (int y=0;y<96;++y) for (int x=0;x<128;++x)
                authored=attached.edit(x,y,{Material::Water,amount,0,200}).outcome==Outcome::Accepted && authored;
            // An Empty destination exists, but beyond the 64-cell seepage radius
            // and inside a closed box. The solver may not teleport to it.
            authored=attached.edit(100,30,empty()).outcome==Outcome::Accepted && authored;
            // The liquid is not connected to it either: a push through the
            // liquid may reach any distance, but never through a wall.
            for (int y=29;y<32;++y) for (int x=99;x<102;++x) if (x!=100 || y!=30)
                authored=attached.edit(x,y,{Material::Wall}).outcome==Outcome::Accepted && authored;
        }
        for (int y=30;y<33;++y) for (int x=30;x<33;++x)
            authored=attached.edit(x,y,{Material::Wood,47,0,231}).outcome==Outcome::Accepted && authored;
        if (limited_work) for (int x=30;x<33;++x)
            authored=attached.edit(x,34,{Material::Water,amount,0,200}).outcome==Outcome::Accepted && authored;
        CHECK(authored);
        const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted) return;
        CHECK(activate(attached,prepared.shard));
        std::vector<Payload> before;std::vector<std::uint16_t> mask;
        for (int y=0;y<96;++y) for (int x=0;x<128;++x) {
            before.push_back(attached.inspect_world(x,y));mask.push_back(owner.transient_obstacle_at(x,y));
        }
        const auto prior=attached.m4_owner_readback().bodies[0].pose;
        auto poses=next_poses(attached);
        poses[0].y+=limited_work ? 1.5 : .25;
        if (!limited_work) poses[0].x+=.25;
        const auto result=attached.accept_motion(poses);
        CHECK(result.outcome==(limited_work ? Outcome::Capacity : Outcome::DestinationUnavailable));
        const auto diagnostic=attached.motion_diagnostic();
        CHECK(diagnostic.valid && diagnostic.recoverable && diagnostic.precommit_refusal);
        CHECK(std::string_view(diagnostic.stage)=="displacement_plan");
        CHECK(std::string_view(diagnostic.predicate)==(limited_work ? "relocation_probe_budget" : "no_destination_within_radius"));
        CHECK(diagnostic.before.shard==prior.shard && diagnostic.attempted.shard==poses[0].shard);
        CHECK(diagnostic.before.pose_serial==prior.pose_serial && diagnostic.attempted.pose_serial==poses[0].pose_serial);
        CHECK(diagnostic.before.x==prior.x && diagnostic.before.y==prior.y);
        CHECK(diagnostic.attempted.x==poses[0].x && diagnostic.attempted.y==poses[0].y);
        CHECK(diagnostic.contact_rolled_back && diagnostic.poses_restored && diagnostic.occupancy_unchanged);
        CHECK(!diagnostic.composition_attempted && !diagnostic.material_committed && !diagnostic.occupancy_committed);
        CHECK(diagnostic.material_revision_before==diagnostic.material_revision_after &&
            diagnostic.semantic_tick_before==diagnostic.semantic_tick_after);
        CHECK(diagnostic.relocation_probes<=config.relocation_probe_budget);
        if (limited_work) CHECK(diagnostic.relocation_probes==1);
        const auto retained=attached.m4_owner_readback().bodies[0].pose;
        CHECK(retained.x==prior.x && retained.y==prior.y && retained.pose_serial==prior.pose_serial);
        bool unchanged=true;std::size_t at=0;
        for (int y=0;y<96;++y) for (int x=0;x<128;++x,++at)
            unchanged=unchanged && attached.inspect_world(x,y)==before[at] && owner.transient_obstacle_at(x,y)==mask[at];
        CHECK(unchanged && !owner.has_failed() && attached.paused());
        CHECK(diagnostic.contact_history_pending && !diagnostic.contact_history_blocked);
        CHECK(attached.metrics().relocated_cells==0 && attached.metrics().relocated_water_cells==0);
        CHECK(attached.metrics().relocation_probe_limit_hits==(limited_work ? 1U : 0U));
        if (limited_work) CHECK(attached.metrics().relocation_probes==1);
        check_population_balance(attached);
    };
    exercise(false);exercise(true);
    // Preserve the original laboratory contract behaviorally: a large Empty
    // escape region exists eleven cells from the entering material, but its
    // native solver still refuses beyond radius8 rather than adopting M4's
    // wider bounded displacement policy implicitly.
    Coordinator standalone(small_config());bool authored=true;
    for (int y=0;y<96;++y) for (int x=0;x<128;++x)
        authored=standalone.edit(x,y,{Material::Water,255,0,200}).outcome==Outcome::Accepted && authored;
    for (int y=24;y<40;++y) for (int x=44;x<52;++x)
        authored=standalone.edit(x,y,empty()).outcome==Outcome::Accepted && authored;
    for (int y=30;y<33;++y) for (int x=30;x<33;++x)
        authored=standalone.edit(x,y,{Material::Wood}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    const auto prepared=discover(standalone);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(standalone,prepared.shard));
    const auto original=standalone.m4_owner_readback().bodies[0].pose;
    auto poses=next_poses(standalone);poses[0].x+=.25;poses[0].y+=.25;
    CHECK(standalone.accept_motion(poses).outcome==Outcome::DestinationUnavailable);
    const auto retained=standalone.m4_owner_readback().bodies[0].pose;
    CHECK(retained.x==original.x && retained.y==original.y && retained.pose_serial==original.pose_serial);
    CHECK(standalone.metrics().relocated_cells==0 && !standalone.world().has_failed());
    check_population_balance(standalone);
}

// A body resting on the floor of a deep tank shifts by a fraction of a cell. It
// newly covers a column of liquid whose only room is the surface, further away
// than the seepage radius. The liquid it pushes is connected to that surface,
// so the surface rises and nothing else changes. Two liquids keep their order.
void deep_liquid_rises_when_a_sunk_body_shifts() {
    struct Case {Material lower,upper;int split;bool closed;};
    for (const auto& c:{Case{Material::Water,Material::Water,0,false},Case{Material::Oil,Material::Oil,0,false},
            Case{Material::Acid,Material::Acid,0,false},Case{Material::Water,Material::Oil,60,false},
            Case{Material::Water,Material::Water,0,true}}) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        World owner(wc);
        const RectI64 domain{0,0,128,160};
        owner.reserve_region({-32,-32,192,224});owner.reserve_temperature_region({-32,-32,192,224});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
        (void)owner.tick();
        auto config=small_config();config.world_bounds={0,0,128,160};
        Coordinator attached(owner,config);
        const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        const auto fill=[&](int x,int y,Material m) {
            return attached.edit(x,y,{m,static_cast<std::uint16_t>(m==Material::Water ? amount : m==Material::Wall ? 0 : 255),0,200}).outcome==Outcome::Accepted;
        };
        bool authored=true;
        for (int y=0;y<160;++y) for (const int x:{0,127}) authored=fill(x,y,Material::Wall) && authored;
        for (int x=1;x<127;++x) authored=fill(x,159,Material::Wall) && authored;
        if (c.closed) for (int x=1;x<127;++x) authored=fill(x,39,Material::Wall) && authored;
        for (int y=40;y<159;++y) for (int x=1;x<127;++x) if (x<50 || x>=62 || y<150)
            authored=fill(x,y,y<c.split ? c.upper : c.lower) && authored;
        for (int y=150;y<158;++y) for (int x=50;x<62;++x) authored=fill(x,y,Material::Wall) && authored;
        CHECK(authored);
        // The tank is Wall too, so only the loose block may be discovered.
        const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted) continue;
        CHECK(activate(attached,prepared.shard));
        const auto before=owner.quantity_ledger();
        const auto surface=[&](Material m) {
            int cells=0;for (int y=0;y<40;++y) for (int x=1;x<127;++x) cells+=owner.stored_material(x,y)==m;return cells;
        };
        // The boundary may bulge. A heavier cell on top of a lighter one means
        // that a parcel jumped through the layer above it.
        const auto inverted=[&]() {
            int cells=0;for (int y=0;y<158;++y) for (int x=1;x<127;++x)
                cells+=owner.stored_material(x,y)==c.lower && owner.stored_material(x,y+1)==c.upper;
            return cells;
        };
        auto poses=next_poses(attached);poses[0].x+=.25;poses[0].y+=.25;
        const auto result=attached.accept_motion(poses);
        if (c.closed) {
            // No way out at all: refused before anything moves, and cheaply.
            CHECK(result.outcome==Outcome::DestinationUnavailable);
            const auto refused=attached.motion_diagnostic();
            CHECK(refused.recoverable && refused.precommit_refusal && !refused.material_committed);
            CHECK(std::string_view(refused.predicate)=="no_destination_within_radius");
            CHECK(refused.relocation_probes<80'000);
            CHECK(owner.quantity_ledger().material_cells==before.material_cells);
            check_population_balance(attached);
            continue;
        }
        CHECK(result.outcome==Outcome::Accepted);
        if (result.outcome!=Outcome::Accepted) {
            std::fprintf(stderr,"Deep liquid %d refused: %s at %lld,%lld\n",static_cast<int>(c.lower),
                attached.motion_diagnostic().predicate,static_cast<long long>(attached.motion_diagnostic().source_x),
                static_cast<long long>(attached.motion_diagnostic().source_y));
            continue;
        }
        const auto after=owner.quantity_ledger();
        CHECK(after.material_cells==before.material_cells && after.water_visible==before.water_visible &&
            after.water_overfill==before.water_overfill);
        const auto& metrics=attached.metrics();
        CHECK(metrics.relief_searches>0 && metrics.relief_relocations>0 && metrics.relocation_probes<80'000);
        CHECK(surface(c.split ? c.upper : c.lower)>0);
        if (c.split) {
            // Water pushed from below stays below: oil rises, one layer each.
            CHECK(surface(c.lower)==0 && inverted()==0);
            CHECK(metrics.relief_relocations>=2);
        }
        check_population_balance(attached);
    }
}

// These are native transactions supplied with explicit pose samples, not Rapier
// replay claims. The Main-owned physical constraint and its actual reread have
// separate executable Godot witnesses. Here we prove the native precondition:
// even true carrier exhaustion has a completely unchanged authoritative state,
// and a later corrected sample cannot consume the rejected motion or a tick.
void m4_dense_refusal_boundary_is_repeatable_and_conservative() {
    for (const int population:{0,1,2}) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        World owner(wc);
        const RectI64 domain{0,0,128,96};
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
        (void)owner.tick();
        auto config=small_config();
        Coordinator attached(owner,config);
        const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        bool authored=true;
        for (int y=0;y<96;++y) for (int x=0;x<128;++x) {
            const auto material=population==1 || (population==2 && (x+y)%2) ? Material::Sand : Material::Water;
            authored=attached.edit(x,y,{material,static_cast<std::uint16_t>(material==Material::Water ? amount : 73),0,200}).outcome==Outcome::Accepted && authored;
        }
        // No Empty escape exists. Translation to a fractional raster must grow
        // the collision union; an integer translation later has equal capacity.
        for (int y=30;y<33;++y) for (int x=30;x<33;++x)
            authored=attached.edit(x,y,{Material::Wood,91,120,234}).outcome==Outcome::Accepted && authored;
        CHECK(authored);
        const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted) continue;
        CHECK(activate(attached,prepared.shard));
        const auto baseline=owner.quantity_ledger();
        const auto tick=owner.completed_tick_index();
        for (unsigned repetition=0;repetition<12;++repetition) {
            const auto previous=attached.m4_owner_readback().bodies[0].pose;
            const auto material_revision=attached.world_material_revision();
            const auto exposure_count=CoordinatorTestAccess::exposures(attached).size();
            const auto exposure_sequence=CoordinatorTestAccess::next_exposure(attached);
            const auto accepted_exposures=attached.accounting().accepted_exposures;
            auto attempt=next_poses(attached);attempt[0].x+=.25;attempt[0].y+=.25;
            CHECK(attached.accept_motion(attempt).outcome==Outcome::DestinationUnavailable);
            const auto refused=attached.motion_diagnostic();
            CHECK(refused.recoverable && refused.contact_rolled_back && refused.poses_restored);
            CHECK(std::string_view(refused.predicate)=="no_destination_within_radius");
            CHECK(refused.destination_occupied>0 && refused.destination_structural>0);
            CHECK(refused.material_revision_before==material_revision && refused.material_revision_after==material_revision);
            CHECK(CoordinatorTestAccess::exposures(attached).size()==exposure_count);
            CHECK(CoordinatorTestAccess::next_exposure(attached)==exposure_sequence);
            CHECK(attached.accounting().accepted_exposures==accepted_exposures);
            auto retained=attached.m4_owner_readback().bodies[0].pose;
            CHECK(retained.pose_serial==previous.pose_serial && retained.x==previous.x && retained.y==previous.y);
            // Explicitly represent a separately installed/read physical contact
            // correction using a NEW serial; the failed interval is never run
            // again, and the coordinator itself does not manufacture this pose.
            auto corrected=next_poses(attached);corrected[0].pose_serial=attempt[0].pose_serial+1;
            corrected[0].vx=0;corrected[0].vy=0;corrected[0].angular_velocity=0;
            CHECK(attached.constrain_motion(corrected).outcome==Outcome::Accepted);
            CHECK(!attached.motion_diagnostic().valid && !attached.motion_diagnostic().recoverable);
            retained=attached.m4_owner_readback().bodies[0].pose;
            CHECK(retained.pose_serial==corrected[0].pose_serial && retained.x==previous.x && retained.y==previous.y);
            CHECK(owner.completed_tick_index()==tick);
            // Ordinary motion with room in the previously vacated carrier band
            // still proceeds; recoverable exhaustion has not disabled this body.
            auto motion=next_poses(attached);motion[0].y+=repetition%2 ? -1.0 : 1.0;
            CHECK(attached.accept_motion(motion).outcome==Outcome::Accepted);
            const auto ledger=owner.quantity_ledger();
            CHECK(ledger.material_cells==baseline.material_cells);
            CHECK(ledger.water_visible==baseline.water_visible && ledger.water_overfill==baseline.water_overfill &&
                ledger.water_ballistic==baseline.water_ballistic);
            CHECK(!owner.has_failed() && !attached.paused());
            check_population_balance(attached);
        }
        // A stale composition receipt is a genuine owner violation. Even an
        // otherwise atomic destination failure must NOT authorize recovery.
        owner.clear_transient_obstacles();
        auto stale=next_poses(attached);stale[0].x+=.25;stale[0].y+=.25;
        CHECK(attached.accept_motion(stale).outcome==Outcome::DestinationUnavailable);
        CHECK(attached.motion_diagnostic().precommit_refusal && !attached.motion_diagnostic().recoverable);
        CHECK(!attached.motion_diagnostic().occupancy_unchanged);
        CHECK(attached.set_immutable_occupancy({}).outcome==Outcome::Accepted);
        std::printf("M4_RESILIENCE_NATIVE {\"population\":\"%s\",\"precommit_exhaustions\":12,\"explicit_corrections\":12,\"continued_integer_motions\":12,\"native_ticks_consumed\":0,\"stale_composition_recoverable\":false}\n",
            population==0 ? "Water" : population==1 ? "Sand" : "Mixed");
    }
}

void m4_constraint_keeps_actual_excursion_contacts_and_closes_capacity_failure() {
    namespace chemistry=material_lifecycle;
    for (const int mode:{0,1,2,3,4,5,6,7}) {
        const bool fire=mode==1 || mode==4 || mode==7, force_capacity=mode==2 || mode==5;
        const bool coupled=mode>=3 && mode<6, sequential_group=mode>=6;
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        World owner(wc);const RectI64 domain{0,0,128,96};
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
        if (fire) {
            // A vertical Fire target is outside both endpoint footprints, but
            // inside the third body's genuine submitted excursion.
            std::uint64_t selected=0;
            for (std::uint64_t tick=2;tick<10000;++tick) {
                const auto offset=chemistry::kNeighbours[chemistry::random(tick,82,41,10)%8];
                if (chemistry::lane_due(tick,82,41,120,10) && offset.x==0 && offset.y==-1) {selected=tick;break;}
            }
            CHECK(selected>0);if (!selected) continue;
            while (owner.completed_tick_index()+1<selected) (void)owner.tick();
        }
        auto config=small_config();config.relocation_probe_budget=1;
        Coordinator attached(owner,config);bool authored=true;
        for (const int origin:{30,50}) for (int y=27;y<36;++y) for (int x=origin-3;x<origin+6;++x)
            authored=attached.edit(x,y,{Material::Sand,73,0,200}).outcome==Outcome::Accepted && authored;
        for (const int origin:{30,50,80}) for (int y=0;y<(origin==80 ? 1 : 3);++y) for (int x=0;x<(origin==80 ? 1 : 3);++x)
            authored=attached.edit(origin+x,(origin==80 ? 40 : 30)+y,
                {Material::Wood,91,static_cast<std::uint8_t>(origin==80 && !fire ? 120 : 0),234}).outcome==Outcome::Accepted && authored;
        const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        authored=attached.edit(82,fire ? 41 : 40,{fire ? Material::Fire : Material::Water,
            static_cast<std::uint16_t>(fire ? 32 : amount),0,static_cast<std::int16_t>(fire ? 650 : 200)}).outcome==Outcome::Accepted && authored;
        CHECK(authored);bool ready=true;
        for (int n=0;n<3;++n) {
            const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
            if (prepared.outcome!=Outcome::Accepted || !activate(attached,prepared.shard)) {ready=false;break;}
        }
        if (!ready) continue;
        const auto tick=owner.completed_tick_index();const auto revision=attached.world_material_revision();
        const auto baseline=owner.quantity_ledger();const auto sequence=CoordinatorTestAccess::next_exposure(attached);
        auto actual=next_poses(attached);CHECK(actual.size()==3);if (actual.size()!=3) continue;
        const auto native_before=actual;
        const auto excursion_before=actual[2];
        actual[0].x+=.25;actual[0].y+=.25;actual[1].x+=.25;actual[1].y+=.25;actual[2].x+=4;
        std::printf("M4_CONTACT_EXCURSION_SETUP {\"mode\":%d,\"first\":[%g,%g],\"excursion_body\":[%g,%g],\"fire_cells\":%llu}\n",
            mode,actual[0].x,actual[0].y,excursion_before.x,excursion_before.y,
            static_cast<unsigned long long>(world_population(attached,Material::Fire)));
        // A stationary before/final sample cannot recreate the contact fact.
        for (const auto& pose:{excursion_before,actual[2]}) {
            const auto frame=contact::frame({pose.x,pose.y,pose.rotation});
            if (fire) {
                const auto offset=chemistry::kNeighbours[chemistry::random(tick+1,82,41,10)%8];
                const auto point=contact::to_local(frame,{82.5+offset.x,41.5+offset.y});CHECK(point.x<0 || point.x>=3);
            } else {
                bool overlap=false;
                for (std::uint16_t y=0;y<3;++y) for (std::uint16_t x=0;x<3;++x)
                    overlap=overlap || contact::cell_overlap(frame,x,y,82,40);
                CHECK(!overlap);
            }
        }
        CHECK(attached.accept_motion(actual).outcome==Outcome::Capacity);
        const auto proof=attached.motion_diagnostic();
        std::printf("M4_CONTACT_EXCURSION_HISTORY {\"mode\":%d,\"pending\":%s,\"exposures\":%u,\"predicate\":\"%s\"}\n",
            mode,proof.contact_history_pending ? "true" : "false",proof.contact_history_exposures,proof.predicate);
        CHECK(proof.recoverable && proof.contact_history_pending && proof.contact_history_exposures>0);
        CHECK(proof.shard==actual[0].shard && proof.contact_history_segments==1);
        CHECK(CoordinatorTestAccess::exposures(attached).empty() && attached.accounting().accepted_exposures==0);
        CHECK(CoordinatorTestAccess::next_exposure(attached)==sequence && attached.paused());
        CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Fenced);
        CHECK(attached.begin_owner_world_tick().outcome==Outcome::Fenced);
        CHECK(attached.edit(20,20,{Material::Water,amount,0,200}).outcome==Outcome::Fenced);
        auto corrected=actual;for (auto& pose:corrected) ++pose.pose_serial;
        corrected[0].x=proof.before.x;corrected[0].y=proof.before.y;corrected[0].rotation=proof.before.rotation;
        corrected[0].vx=0;corrected[0].vy=0;corrected[0].angular_velocity=0;corrected[0].sleeping=false;
        const std::array<std::uint64_t,2> members{actual[0].shard.id,actual[1].shard.id};
        if (coupled) {
            corrected[1].x=native_before[1].x;corrected[1].y=native_before[1].y;
            corrected[1].rotation=native_before[1].rotation;
            corrected[1].vx=0;corrected[1].vy=0;corrected[1].angular_velocity=0;corrected[1].sleeping=false;
            const auto invalid=[&](std::span<const PoseSample> values,std::span<const std::uint64_t> ids) {
                CHECK(attached.constrain_motion(values,MotionConstraintPolicy::PreviousNativePoseGroup,ids).outcome==Outcome::Fenced);
                const auto retained=attached.motion_diagnostic();
                CHECK(retained.contact_history_pending && !retained.contact_history_blocked &&
                    retained.contact_history_constrained_count==0 && retained.contact_history_segments==1);
                CHECK(CoordinatorTestAccess::exposures(attached).empty() &&
                    CoordinatorTestAccess::next_exposure(attached)==sequence);
                CHECK(owner.quantity_ledger()==baseline && owner.completed_tick_index()==tick &&
                    attached.world_material_revision()==revision);
            };
            const std::array<std::uint64_t,2> reversed{members[1],members[0]};
            const std::array<std::uint64_t,2> duplicate{members[0],members[0]};
            const std::array<std::uint64_t,2> missing_responsible{members[1],actual[2].shard.id};
            const std::array<std::uint64_t,2> foreign{members[0],UINT64_MAX};
            const std::array<std::uint64_t,1> singleton{members[0]};
            std::array<std::uint64_t,17> oversized{};
            for (std::size_t at=0;at<oversized.size();++at) oversized[at]=at+1;
            invalid(corrected,reversed);invalid(corrected,duplicate);invalid(corrected,missing_responsible);
            invalid(corrected,foreign);invalid(corrected,singleton);invalid(corrected,oversized);
            auto malformed=corrected;malformed[1].x+=.01;invalid(malformed,members);
            malformed=corrected;malformed[1].vx=1;invalid(malformed,members);
            malformed=corrected;malformed[2].x+=.01;invalid(malformed,members);
            malformed=corrected;malformed[2]=malformed[1];invalid(malformed,members);
            malformed=corrected;for (auto& pose:malformed) --pose.pose_serial;invalid(malformed,members);
            malformed.resize(OwnerReadback::kBodySlots+1);invalid(malformed,members);
            CHECK(attached.constrain_motion(corrected,MotionConstraintPolicy::PreviousNativePose,members).outcome==Outcome::Fenced);
            CHECK(attached.motion_diagnostic().contact_history_constrained_count==0);
        }
        const auto apply_constraint=[&] {
            return coupled ? attached.constrain_motion(corrected,MotionConstraintPolicy::PreviousNativePoseGroup,members) :
                attached.constrain_motion(corrected);
        };
        if (force_capacity) {
            auto capacity=CoordinatorTestAccess::remove_exposure_capacity(attached);
            CHECK(apply_constraint().outcome==Outcome::Capacity);
            const auto blocked=attached.motion_diagnostic();
            CHECK(blocked.contact_history_pending && blocked.contact_history_blocked && !blocked.recoverable);
            CHECK(blocked.contact_history_constrained_count==(coupled ? 2U : 1U));
            CHECK(CoordinatorTestAccess::exposures(attached).empty() && attached.accounting().accepted_exposures==0);
            CHECK(attached.paused() && attached.begin_owner_world_tick().outcome==Outcome::Fenced);
            CHECK(attached.accept_motion(corrected).outcome==Outcome::Fenced);
            CHECK(attached.constrain_motion(corrected).outcome==Outcome::Fenced);
            CHECK(owner.quantity_ledger().material_cells==baseline.material_cells);
            CHECK(owner.completed_tick_index()==tick && attached.world_material_revision()==revision);
            continue;
        }
        if (coupled) {
            CHECK(apply_constraint().outcome==Outcome::Accepted);
        } else {
            CHECK(attached.constrain_motion(corrected).outcome==Outcome::Capacity);
            const auto second=attached.motion_diagnostic();
            CHECK(second.recoverable && second.shard!=proof.shard && second.contact_history_segments==2);
            CHECK(second.contact_history_exposures==proof.contact_history_exposures);
            CHECK(CoordinatorTestAccess::exposures(attached).empty() && CoordinatorTestAccess::next_exposure(attached)==sequence);
            for (auto& pose:corrected) {
                ++pose.pose_serial;
                if (pose.shard==second.shard) {
                    pose.x=second.before.x;pose.y=second.before.y;pose.rotation=second.before.rotation;
                    pose.vx=0;pose.vy=0;pose.angular_velocity=0;pose.sleeping=false;
                }
            }
            if (sequential_group) {
                corrected[2].x=native_before[2].x;corrected[2].y=native_before[2].y;
                corrected[2].rotation=native_before[2].rotation;
                corrected[2].vx=0;corrected[2].vy=0;corrected[2].angular_velocity=0;corrected[2].sleeping=false;
                const std::array<std::uint64_t,2> final_group{actual[1].shard.id,actual[2].shard.id};
                CHECK(attached.constrain_motion(corrected,MotionConstraintPolicy::PreviousNativePoseGroup,final_group).outcome==Outcome::Accepted);
            } else CHECK(attached.constrain_motion(corrected).outcome==Outcome::Accepted);
        }
        const auto committed=attached.motion_diagnostic();
        CHECK(committed.contact_history_committed && !committed.contact_history_pending && !attached.paused());
        CHECK(committed.contact_history_exposures==proof.contact_history_exposures &&
            committed.contact_history_segments==(coupled ? 2U : 3U));
        CHECK(committed.contact_history_constrained_count==(sequential_group ? 3U : 2U) &&
            committed.contact_history_constrained_owners[0]==members[0] &&
            committed.contact_history_constrained_owners[1]==members[1]);
        if (sequential_group) CHECK(committed.contact_history_constrained_owners[2]==actual[2].shard.id);
        CHECK(committed.contact_history_origin_pose_serial==actual[0].pose_serial);
        CHECK(attached.accounting().accepted_exposures==proof.contact_history_exposures);
        CHECK(CoordinatorTestAccess::next_exposure(attached)==sequence+proof.contact_history_exposures);
        if (fire) CHECK(proof.contact_history_exposures==1);
        for (const auto& exposure:CoordinatorTestAccess::exposures(attached)) {
            CHECK(exposure.shard==actual[2].shard);
            CHECK(exposure.kind==(fire ? ExposureKind::FireIgnition : ExposureKind::WaterExtinction));
        }
        CHECK(owner.quantity_ledger().material_cells==baseline.material_cells);
        CHECK(owner.completed_tick_index()==tick && attached.world_material_revision()==revision);
        CHECK(attached.constrain_motion(corrected).outcome==Outcome::Fenced);
        CHECK(attached.constrain_motion(corrected,MotionConstraintPolicy::PreviousNativePoseGroup,members).outcome==Outcome::Fenced);
        for (int n=0;n<(fire ? 1 : 2);++n) {
            CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
            CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
        }
        CHECK(attached.accounting().consumed_exposures==proof.contact_history_exposures);
        if (fire) CHECK(attached.accounting().external_ignitions==1);
        else CHECK(attached.accounting().extinguished==proof.contact_history_exposures);
        check_population_balance(attached);
    }
}

void m4_sequential_constraints_keep_exact_responsible_body_and_one_history() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    Coordinator attached(owner,small_config());bool authored=true;
    const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
    for (int y=0;y<96;++y) for (int x=0;x<128;++x)
        authored=attached.edit(x,y,{Material::Water,amount,0,200}).outcome==Outcome::Accepted && authored;
    for (const int origin:{30,80}) for (int y=30;y<33;++y) for (int x=origin;x<origin+3;++x)
        authored=attached.edit(x,y,{Material::Wood,91,120,234}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    for (int n=0;n<2;++n) {
        const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted || !activate(attached,prepared.shard)) return;
    }
    const auto baseline=owner.quantity_ledger();const auto tick=owner.completed_tick_index();
    for (int repetition=0;repetition<12;++repetition) {
        auto actual=next_poses(attached);
        for (auto& pose:actual) {pose.x+=.25;pose.y+=.25;}
        // Alternate the first row-major refusal so cumulative membership must
        // be serialized in ID order rather than constraint arrival order.
        if (repetition%2) actual[0].y+=1.0;
        CHECK(attached.accept_motion(actual).outcome==Outcome::DestinationUnavailable);
        auto proof=attached.motion_diagnostic();const auto first=proof.shard;
        CHECK(proof.recoverable && proof.contact_history_segments==1);
        const auto origin_serial=proof.contact_history_origin_pose_serial;
        for (int correction=0;correction<2;++correction) {
            CHECK(correction==0 ? proof.shard==first : proof.shard!=first);
            bool matched=false;
            for (auto& pose:actual) {
                ++pose.pose_serial;
                if (pose.shard==proof.shard) {
                    matched=true;pose.x=proof.before.x;pose.y=proof.before.y;pose.rotation=proof.before.rotation;
                    pose.vx=0;pose.vy=0;pose.angular_velocity=0;pose.sleeping=false;
                }
            }
            CHECK(matched);
            const auto result=attached.constrain_motion(actual);
            CHECK(result.outcome==(correction==0 ? Outcome::DestinationUnavailable : Outcome::Accepted));
            proof=attached.motion_diagnostic();
            CHECK(proof.contact_history_origin_pose_serial==origin_serial);
            CHECK(proof.contact_history_segments==static_cast<unsigned>(correction+2));
            CHECK(proof.contact_history_pending==(correction==0));
            CHECK(proof.contact_history_committed==(correction==1));
            CHECK(proof.contact_history_constrained_count==static_cast<unsigned>(correction+1));
            if (correction==0) {
                CHECK(proof.contact_history_constrained_owners[0]==first.id);
                const auto second_proof=proof;
                auto repeated=actual;for (auto& pose:repeated) ++pose.pose_serial;
                const std::array<std::uint64_t,2> repeated_group{actual[0].shard.id,actual[1].shard.id};
                CHECK(attached.constrain_motion(repeated,MotionConstraintPolicy::PreviousNativePoseGroup,repeated_group).outcome==Outcome::Fenced);
                CHECK(attached.motion_diagnostic().contact_history_constrained_count==1 &&
                    attached.motion_diagnostic().contact_history_constrained_owners[0]==first.id &&
                    attached.motion_diagnostic().contact_history_segments==2);
                proof=second_proof;
            } else {
                CHECK(proof.contact_history_constrained_owners[0]==actual[0].shard.id &&
                    proof.contact_history_constrained_owners[1]==actual[1].shard.id);
            }
        }
        CHECK(!attached.paused() && owner.completed_tick_index()==tick);
        CHECK(owner.quantity_ledger().material_cells==baseline.material_cells);
        CHECK(owner.quantity_ledger().water_visible==baseline.water_visible);
        auto moving=next_poses(attached);
        for (auto& pose:moving) pose.y+=repetition%2 ? -1.0 : 1.0;
        CHECK(attached.accept_motion(moving).outcome==Outcome::Accepted);
        check_population_balance(attached);
    }
    auto actual=next_poses(attached);for (auto& pose:actual) {pose.x+=.25;pose.y+=.25;}
    CHECK(attached.accept_motion(actual).outcome==Outcome::DestinationUnavailable);
    const auto proof=attached.motion_diagnostic();
    for (auto& pose:actual) {++pose.pose_serial;if (pose.shard==proof.shard) {
        pose.x=proof.before.x;pose.y=proof.before.y;pose.vx=0;pose.vy=0;pose.angular_velocity=0;
    }}
    owner.clear_transient_obstacles();
    CHECK(attached.constrain_motion(actual).outcome==Outcome::Fenced);
    CHECK(attached.paused() && attached.begin_owner_world_tick().outcome==Outcome::Fenced);
    CHECK(owner.completed_tick_index()==tick);
    std::printf("M4_RESILIENCE_CONTACT_SEQUENCE {\"cycles\":12,\"distinct_constraints\":24,\"original_segments\":12,\"native_ticks_consumed\":0,\"stale_composition_continuation\":false}\n");
}

void m4_dense_displacement_reuses_vacated_cells_within_the_same_budget() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);
    const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
    (void)owner.tick();
    auto config=small_config();config.relocation_probe_budget=10'000;
    Coordinator attached(owner,config);
    const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
    bool authored=true;
    for (int y=0;y<96;++y) for (int x=0;x<128;++x)
        authored=attached.edit(x,y,{Material::Water,amount,0,200}).outcome==Outcome::Accepted && authored;
    for (int y=30;y<46;++y) for (int x=30;x<62;++x)
        authored=attached.edit(x,y,{Material::Wood,71,0,233}).outcome==Outcome::Accepted && authored;
    CHECK(authored);
    const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(attached,prepared.shard));
    const auto baseline=owner.quantity_ledger();
    const auto tick=owner.completed_tick_index();
    bool progressed=true;
    for (unsigned step=0;step<8;++step) {
        const auto before_probes=attached.metrics().relocation_probes;
        auto motion=next_poses(attached);motion[0].y+=step%2 ? -1.0 : 1.0;
        const auto result=attached.accept_motion(motion);
        CHECK(result.outcome==Outcome::Accepted);
        if (result.outcome!=Outcome::Accepted) {
            std::printf("M4_RESILIENCE_VACATED {\"passed\":false,\"step\":%u,\"outcome\":\"%s\",\"predicate\":\"%s\",\"probes\":%llu}\n",
                step,outcome_name(result.outcome),attached.motion_diagnostic().predicate,
                static_cast<unsigned long long>(attached.metrics().relocation_probes-before_probes));
            progressed=false;break;
        }
        const auto ledger=owner.quantity_ledger();
        CHECK(ledger.material_cells==baseline.material_cells);
        CHECK(ledger.water_visible==baseline.water_visible && ledger.water_overfill==baseline.water_overfill &&
            ledger.water_ballistic==baseline.water_ballistic);
        CHECK(attached.metrics().relocation_probes-before_probes<=config.relocation_probe_budget);
        CHECK(owner.completed_tick_index()==tick && !owner.has_failed() && !attached.paused());
        // The only free destinations were just vacated by the body. Every one
        // lies sixteen cells from the corresponding entering row, within the
        // unchanged radius64 contract; no general full-domain search is needed.
        const auto vacated_y=step%2 ? 46 : 30;
        for (int x=30;x<62;++x) CHECK(owner.stored_material(x,vacated_y)==Material::Water);
        check_population_balance(attached);
    }
    CHECK(progressed);
    if (progressed) std::printf("M4_RESILIENCE_VACATED {\"passed\":true,\"segments\":8,\"relocated_water_cells\":%llu,\"probe_budget\":10000,\"radius\":64}\n",
        static_cast<unsigned long long>(attached.metrics().relocated_water_cells));
}

void m4_vacancy_pool_keeps_the_exact_radius_boundary() {
    for (const int height:{64,65}) {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        World owner(wc);const RectI64 domain{0,0,128,96};
        owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
        owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
        Coordinator attached(owner,small_config());
        const auto amount=static_cast<std::uint16_t>(owner.config().water_experiment_policy.maximum());
        bool authored=true;
        for (int y=0;y<96;++y) for (int x=0;x<128;++x)
            authored=attached.edit(x,y,{Material::Water,amount,0,200}).outcome==Outcome::Accepted && authored;
        for (int y=10;y<10+height;++y) for (int x=30;x<33;++x)
            authored=attached.edit(x,y,{Material::Wood,71,0,233}).outcome==Outcome::Accepted && authored;
        CHECK(authored);
        const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted) continue;
        CHECK(activate(attached,prepared.shard));
        const auto baseline=owner.quantity_ledger();
        const auto revision=attached.world_material_revision();
        const auto previous=attached.m4_owner_readback().bodies[0].pose;
        auto motion=next_poses(attached);motion[0].y+=1;
        const auto result=attached.accept_motion(motion);
        // The pool itself never reaches past 64 cells. One cell further, the
        // water in front of the body still flows round it into its wake,
        // because the two are connected; only the way it got there differs.
        CHECK(result.outcome==Outcome::Accepted);
        CHECK(attached.world_material_revision()!=revision && attached.metrics().relocated_cells==3);
        CHECK(attached.metrics().relocated_vacated_cells==(height==64 ? 3U : 0U));
        CHECK(attached.metrics().relief_relocations==(height==64 ? 0U : 3U));
        for (int x=30;x<33;++x) CHECK(owner.stored_material(x,10)==Material::Water);
        const auto moved=attached.m4_owner_readback().bodies[0].pose;
        CHECK(moved.y==previous.y+1 && moved.pose_serial==motion[0].pose_serial);
        const auto ledger=owner.quantity_ledger();
        CHECK(ledger.material_cells==baseline.material_cells && ledger.water_visible==baseline.water_visible);
        check_population_balance(attached);
    }
}

void m4_rooted_mixed_architecture_keeps_severed_wall_caps_and_atomic_masks() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=32;wc.maximum_chunk_count=128;
    wc.active_chunk_capacity=128;wc.active_core_capacity=128;
    World owner(wc);
    const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
    (void)owner.tick();
    Coordinator attached(owner,small_config());
    CHECK(attached.can_detach());
    bool competing_owner_refused=false;
    try {Coordinator second(owner,small_config());}
    catch (const std::invalid_argument&) {competing_owner_refused=true;}
    CHECK(competing_owner_refused);
    for (int x=0;x<128;++x) CHECK(attached.edit(x,88,{Material::Wall}).outcome==Outcome::Accepted);
    for (int y=60;y<88;++y) CHECK(attached.edit(30,y,{Material::Wall}).outcome==Outcome::Accepted);
    for (int y=40;y<60;++y) for (int x=26;x<46;++x) {
        const auto material=x<36 ? Material::Wood : x<41 ? Material::RedBrick : Material::Concrete;
        CHECK(attached.edit(x,y,{material}).outcome==Outcome::Accepted);
    }
    for (int i=0;i<30 && !attached.snapshot(false).admission.census_complete;++i)
        CHECK(attached.prepare_next().outcome!=Outcome::Accepted);
    CHECK(attached.snapshot(false).admission.eligible==0);
    // Only the middle is erased. The small Wall cap still touches the facade;
    // it must travel with the disconnected mixed structure, not pin it forever.
    for (int y=64;y<68;++y) CHECK(attached.edit(30,y,empty()).outcome==Outcome::Accepted);
    const auto prepared=discover(attached);
    CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(attached,prepared.shard));
    const auto* shard=attached.registry().find(prepared.shard);
    CHECK(shard && shard->counts().structural==404);
    CHECK(attached.accounting().promoted[static_cast<unsigned>(Material::Wall)]==4);
    CHECK(attached.accounting().promoted[static_cast<unsigned>(Material::Wood)]==200);
    CHECK(attached.accounting().promoted[static_cast<unsigned>(Material::RedBrick)]==100);
    CHECK(attached.accounting().promoted[static_cast<unsigned>(Material::Concrete)]==100);
    check_population_balance(attached);
    CHECK(!attached.can_detach());
    CHECK(attached.detach().outcome==Outcome::Fenced);
    CHECK(attached.same_world_attached(owner));
    using Cell=World::TransientCompositionCell;
    const std::array<Cell,2> touching{{{30,50,1},{80,80,2}}};
    CHECK(attached.set_immutable_occupancy(touching).outcome==Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(30,50)==1);
    CHECK(owner.transient_obstacle_at(31,50)>=Coordinator::kFirstMutableBodyId);
    CHECK(owner.transient_obstacle_at(80,80)==2);
    CHECK(attached.metrics().composed_overlap_cells>0);
    const std::array<Cell,2> duplicate{{{30,50,1},{30,50,2}}};
    CHECK(attached.set_immutable_occupancy(duplicate).outcome==Outcome::Invalid);
    CHECK(owner.transient_obstacle_at(30,50)==1);
    CHECK(owner.transient_obstacle_at(31,50)>=Coordinator::kFirstMutableBodyId);
    CHECK(!attached.snapshot(false).quarantined && !owner.has_failed());
    CHECK(attached.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(owner.transient_obstacle_at(30,50)>=Coordinator::kFirstMutableBodyId);
    CHECK(owner.transient_obstacle_at(80,80)==0);
    check_population_balance(attached);
    CHECK(attached.snapshot(false).world_materials.empty());
    CHECK(attached.snapshot(true).world_materials.size()==128U*96U);
}

void m4_sixteen_attached_owners_preserve_seventeenth_inventory() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=64;wc.maximum_chunk_count=256;
    wc.active_chunk_capacity=256;wc.active_core_capacity=256;
    World owner(wc);
    const RectI64 domain{0,0,256,128};
    owner.reserve_region({-32,-32,320,192});owner.reserve_temperature_region({-32,-32,320,192});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);
    (void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,256,128};
    config.limits.max_shards=16;config.limits.max_total_area=32768;
    Coordinator attached(owner,config);
    for (int n=0;n<17;++n) for (int y=0;y<3;++y) for (int x=0;x<3;++x)
        CHECK(attached.edit(8+(n%8)*29+x,8+(n/8)*30+y,{Material::Wood}).outcome==Outcome::Accepted);
    for (int n=0;n<16;++n) {
        const auto prepared=discover(attached);
        CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted) return;
        CHECK(activate(attached,prepared.shard));
        CHECK(attached.m4_owner_readback().active_count==static_cast<unsigned>(n+1));
        check_population_balance(attached);
    }
    CHECK(!attached.m4_owner_readback().truncated);
    CHECK(attached.prepare_next().outcome==Outcome::Capacity);
    CHECK(world_population(attached,Material::Wood)==9);
    CHECK(owned_population(attached,Material::Wood)==17U*9U);
    CHECK(attached.snapshot(false).admission.reason==AdmissionReason::BodySlots);
    check_population_balance(attached);
}

// Actual native World and Coordinator, with synthetic PHYSICAL receipts.
// Not a Godot/Rapier test; no physical body installation is claimed.
void m5_full_roster_reference_hold_preserves_inventory() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.initial_chunk_reserve=64;wc.maximum_chunk_count=256;
    wc.active_chunk_capacity=256;wc.active_core_capacity=256;
    World owner(wc);const RectI64 domain{0,0,256,256};
    owner.reserve_region({-32,-32,320,320});owner.reserve_temperature_region({-32,-32,320,320});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    auto config=small_config();config.world_bounds={0,0,256,256};
    config.limits.max_shards=16;config.limits.max_area=16384;
    config.limits.max_total_area=65536;config.limits.max_shapes=512;
    Coordinator c(owner,config);
    for(int n=0;n<17;++n)for(int y=0;y<3;++y)for(int x=0;x<(n==0?11:3);++x)
        CHECK(c.edit(8+(n%8)*29+x,8+(n/8)*30+y,{Material::RedBrick}).outcome==Outcome::Accepted);
    Handle parent{};
    for(int n=0;n<16;++n){
        const auto prepared=discover(c);CHECK(prepared.outcome==Outcome::Accepted);
        if(prepared.outcome!=Outcome::Accepted || !activate(c,prepared.shard)) return;
        if(!n)parent=prepared.shard;
    }
    CHECK(c.m4_owner_readback().active_count==16);
    const auto* shard=c.registry().find(parent);
    CHECK(shard && shard->counts().structural==33);
    if(!shard || shard->counts().structural!=33)return;
    const auto bounds=shard->bounds();
    for(int x:{11,15})for(int y=8;y<11;++y){
        const auto at=static_cast<std::uint32_t>((y-bounds.y)*bounds.width+x-bounds.x);
        const auto* body=CoordinatorTestAccess::body(c,parent);
        CHECK(body!=nullptr);if(!body)return;
        const ShardEditRequest cut{parent,c.next_transaction(),body->body_generation,
            shard->geometry().revision,body->pose.pose_serial,shard->material_revision(),at,
            shard->schedule(at).incarnation,shard->payload(at)};
        CHECK(c.erase_shard(cut).outcome==Outcome::Accepted);
        install_geometry(c);
    }
    CHECK(shard->counts().structural==27 && shard->geometry().islands==3);
    CHECK(c.prepare_next().outcome!=Outcome::Accepted);
    CHECK(CoordinatorTestAccess::body(c,parent)->fragment_deferred);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    FragmentCandidate candidate;
    CHECK(c.inspect_fragment(parent,candidate)==Outcome::Accepted);
    if(candidate.capture.atoms.size()!=9){CHECK(false);return;}
    const auto before=owned_population(c,Material::RedBrick);
    const auto before_digest=shard->payload_digest();
    const auto tick=owner.completed_tick_index();
    FragmentReservation first, token;
    CHECK(c.prepare_fragment_hold(parent,first)==Outcome::Accepted);
    CHECK(c.registry().fragment_hold().inventory().empty() && shard->payload_digest()==before_digest);
    CHECK(c.begin_owner_world_tick().outcome!=Outcome::Accepted);
    // Real identical-payload ABA under the exclusive-owner test seam, not just
    // a malformed receipt. Preserve exact clock and payload; revision changes.
    auto* mutable_parent=CoordinatorTestAccess::registry(c).find(parent);
    const auto aba_index=candidate.capture.atoms[0].source_index;
    const auto aba_payload=mutable_parent->payload(aba_index);
    const auto aba_clock=mutable_parent->schedule(aba_index);
    auto modified=aba_payload;++modified.state_a;
    CHECK(mutable_parent->set_cell(aba_index,modified,Role::Structural,tick)==Outcome::Accepted);
    CHECK(mutable_parent->set_cell(aba_index,aba_payload,Role::Structural,tick)==Outcome::Accepted);
    CHECK(mutable_parent->set_due(aba_index,aba_clock.next_due_tick)==Outcome::Accepted);
    CHECK(shard->payload_digest()==before_digest);
    FragmentPhysicalReceipt aba{first,FragmentPhysicalKind::SourceFrozen,1,tick,
        before_digest,shard->geometry().mask_digest,shard->geometry().shape_digest,candidate.parent_pose};
    CHECK(c.acknowledge_fragment_hold(aba)==Outcome::Stale);
    CHECK(c.registry().fragment_hold().inventory().empty() && shard->payload_digest()==before_digest);
    CHECK(c.cancel_fragment_hold(first)==Outcome::Cancelled);
    CHECK(c.prepare_fragment_hold(parent,token)==Outcome::Accepted);
    CHECK(token.generation!=first.generation && token.transaction!=first.transaction);
    FragmentPhysicalReceipt frozen{token,FragmentPhysicalKind::SourceFrozen,1,tick,
        before_digest,shard->geometry().mask_digest,shard->geometry().shape_digest,candidate.parent_pose};
    auto obsolete=frozen;obsolete.reservation=first;
    CHECK(c.acknowledge_fragment_hold(obsolete)==Outcome::Stale);
    auto forged=frozen;++forged.pose.pose_serial;
    CHECK(c.acknowledge_fragment_hold(forged)==Outcome::Stale);
    CHECK(c.registry().fragment_hold().inventory().empty() && shard->payload_digest()==before_digest);
    CHECK(c.acknowledge_fragment_hold(frozen)==Outcome::Accepted);
    const auto& held=c.registry().fragment_hold();
    CHECK(held.stage==FragmentHoldStage::CommittedHeld && held.inventory().size()==9);
    CHECK(shard->counts().structural==18 && shard->geometry().islands==2);
    CHECK(c.m4_owner_readback().active_count==16 && owned_population(c,Material::RedBrick)==before);
    CHECK(c.cancel_fragment_hold(token)==Outcome::Fenced);
    CHECK(c.acknowledge_fragment_hold(frozen)==Outcome::Accepted);
    for(std::size_t i=0;i<held.inventory().size();++i){
        const auto& a=held.inventory()[i];const auto& b=candidate.capture.atoms[i];
        CHECK(!shard->occupied(a.source_index) && a.source_index==b.source_index &&
            a.payload==b.payload && a.role==b.role && a.schedule.incarnation==b.schedule.incarnation &&
            a.schedule.birth_tick==b.schedule.birth_tick && a.schedule.next_due_tick==b.schedule.next_due_tick);
    }
    CHECK(c.acknowledge(geometry_ack(c,parent)).outcome==Outcome::Fenced);
    auto pose=CoordinatorTestAccess::body(c,parent)->pose;pose.geometry_revision=shard->geometry().revision;
    FragmentPhysicalReceipt installed{token,FragmentPhysicalKind::SourceGeometryInstalled,1,tick,
        shard->payload_digest(),shard->geometry().mask_digest,shard->geometry().shape_digest,pose};
    auto bad=installed;++bad.resource_id;
    CHECK(c.acknowledge_fragment_hold(bad)==Outcome::Stale);
    CHECK(c.paused());
    CHECK(c.acknowledge_fragment_hold(installed)==Outcome::Accepted);
    CHECK(held.stage==FragmentHoldStage::Complete && !c.paused());
    CHECK(c.acknowledge_fragment_hold(installed)==Outcome::Accepted);
    FragmentReservation exhausted;
    CHECK(c.prepare_fragment_hold(parent,exhausted)==Outcome::Capacity);
    CHECK(c.prepare_next().outcome!=Outcome::Accepted);
    CHECK(CoordinatorTestAccess::body(c,parent)->fragment_deferred);
    CHECK(!c.can_detach());
    check_population_balance(c);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
    (void)owner.tick();
    CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(owner.completed_tick_index()==tick+1 && c.m4_owner_readback().active_count==16);
    CHECK(owned_population(c,Material::RedBrick)==before && held.inventory().size()==9);
    check_population_balance(c);
    std::printf("M5_REFERENCE_HOLD native_roster=16 held_atoms=%zu deferred_island=%u actual_world_ticks=1 physical_receipts=SYNTHETIC\n",
        held.inventory().size(),shard->geometry().islands);
    // Exact stationary forward placement at the original lattice cells.
    const auto x=static_cast<std::int64_t>(candidate.parent_pose.x)+
        candidate.capture.atoms[0].source_index%candidate.capture.source_bounds.width;
    const auto y=static_cast<std::int64_t>(candidate.parent_pose.y)+
        candidate.capture.atoms[0].source_index/candidate.capture.source_bounds.width;
    FragmentPlacementReservation placement;
    CHECK(c.edit(x,y,{Material::RedBrick}).outcome==Outcome::Accepted);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(c.prepare_fragment_placement(token,placement)==Outcome::DestinationUnavailable);
    CHECK(c.edit(x,y,{Material::Empty}).outcome==Outcome::Accepted);
    using Cell=World::TransientCompositionCell;
    const std::array<Cell,1> obstacle{{{x,y,1}}};
    CHECK(c.set_immutable_occupancy(obstacle).outcome==Outcome::Accepted);
    CHECK(c.prepare_fragment_placement(token,placement)==Outcome::DestinationUnavailable);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    auto stale_source=token;++stale_source.world_incarnation;
    CHECK(c.prepare_fragment_placement(stale_source,placement)==Outcome::Stale);
    CHECK(c.prepare_fragment_placement(token,placement)==Outcome::Accepted);
    CHECK(held.inventory().size()==9 && c.paused());
    auto stale_placement=placement;++stale_placement.watch_incarnation;
    CHECK(c.commit_fragment_placement(stale_placement)==Outcome::Stale);
    // The actual native World target performs an identical-payload ABA.
    CHECK(owner.set_cell_state(x,y,Material::RedBrick,0,0));
    CHECK(owner.set_cell_state(x,y,Material::Empty,0,0));
    CHECK(c.inspect_world(x,y).material==Material::Empty);
    CHECK(c.commit_fragment_placement(placement)==Outcome::Stale);
    CHECK(held.inventory().size()==9 && c.paused());
    CHECK(c.cancel_fragment_placement(placement)==Outcome::Cancelled);
    CHECK(c.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    CHECK(c.prepare_fragment_placement(token,placement)==Outcome::Accepted);
    CHECK(c.commit_fragment_placement(placement)==Outcome::Accepted);
    CHECK(held.inventory().empty() && c.paused());
    CHECK(c.commit_fragment_placement(placement)==Outcome::Accepted);
    CHECK(c.cancel_fragment_placement(placement)==Outcome::Fenced);
    CHECK(owned_population(c,Material::RedBrick)==before);
    for (const auto& atom:candidate.capture.atoms) {
        const auto wx=static_cast<std::int64_t>(candidate.parent_pose.x)+atom.source_index%candidate.capture.source_bounds.width;
        const auto wy=static_cast<std::int64_t>(candidate.parent_pose.y)+atom.source_index/candidate.capture.source_bounds.width;
        CHECK(c.inspect_world(wx,wy)==atom.payload);
    }
    const auto terrain=c.fragment_placement_terrain();
    CHECK(!terrain.empty());
    CHECK(c.acknowledge_fragment_placement(placement,{})==Outcome::Stale);
    CHECK(c.acknowledge_fragment_placement(placement,terrain)==Outcome::Accepted);
    CHECK(c.acknowledge_fragment_placement(placement,terrain)==Outcome::Accepted);
    CHECK(c.registry().fragment_hold().stage==FragmentHoldStage::Empty && !c.paused());
    CHECK(c.m4_owner_readback().active_count==16);
    check_population_balance(c);
    CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
    (void)owner.tick();
    CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(owned_population(c,Material::RedBrick)==before);
    check_population_balance(c);
    std::printf("M5_NATIVE_PLACEMENT credited_atoms=%zu roster=16 actual_world_ticks=2 terrain_receipts=SYNTHETIC\n",
        candidate.capture.atoms.size());
    std::printf("M5_OBSTRUCTED_DEPOSITION_V2 {\"schema\":\"cybersand.objectshard.obstructed-deposition.v2\","
        "\"ok\":true,\"blocker_material\":\"RedBrick\",\"insertion\":\"Coordinator::edit\","
        "\"insertion_frontier\":\"hold_complete_before_placement_prepare\","
        "\"blocked_outcome\":\"DestinationUnavailable\",\"source_held_atoms\":%zu,"
        "\"world_ticks_while_held\":1,\"removal\":\"Coordinator::edit Empty\","
        "\"placement\":\"Accepted\",\"terrain_ack\":\"Accepted\","
        "\"physical_receipts\":\"SYNTHETIC\",\"exact_original_credit\":false}\n",
        candidate.capture.atoms.size());
}

void m4_fragmentation_is_exact_staged_and_conserves_rigid_velocity() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    Coordinator attached(owner,small_config());
    for (int y=20;y<25;++y) for (int x=20;x<35;++x)
        CHECK(attached.edit(x,y,{Material::Wood,static_cast<std::uint16_t>(x+y),0,350}).outcome==Outcome::Accepted);
    const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(attached,prepared.shard));
    auto motion=next_poses(attached);motion[0].rotation=.1;motion[0].vx=2.;motion[0].vy=3.;motion[0].angular_velocity=.5;
    CHECK(attached.accept_motion(motion).outcome==Outcome::Accepted);
    const auto request=[&](std::uint32_t at) {
        const auto* shard=attached.registry().find(prepared.shard);
        const auto proof=attached.m4_owner_readback();const auto pose=proof.bodies[0].pose;
        return ShardEditRequest{prepared.shard,attached.next_transaction(),pose.body_generation,
            shard->geometry().revision,pose.pose_serial,shard->material_revision(),at,
            shard->schedule(at).incarnation,shard->payload(at)};
    };
    auto* parent=attached.registry().find(prepared.shard);const auto bounds=parent->bounds();
    const auto observed_cell=static_cast<std::uint32_t>((21-bounds.y)*bounds.width+21-bounds.x);
    const auto observed=request(observed_cell);
    CHECK(attached.act_on_shard(observed,ShardAction::Inspect).outcome==Outcome::Accepted);
    const auto old_digest=parent->payload_digest();
    CHECK(attached.act_on_shard(observed,ShardAction::Inspect).outcome==Outcome::Accepted);
    CHECK(parent->payload_digest()==old_digest);
    auto stale=request(observed_cell);++stale.incarnation;
    CHECK(attached.act_on_shard(stale,ShardAction::Ignite).outcome==Outcome::Stale);
    CHECK(parent->payload_digest()==old_digest);
    CHECK(attached.act_on_shard(request(observed_cell),ShardAction::Ignite).outcome==Outcome::Accepted);
    const auto uncut_mass=parent->geometry().mass;
    const auto uncut_pose=attached.m4_owner_readback().bodies[0].pose;
    for (int y=20;y<25;++y) {
        const auto local=static_cast<std::uint32_t>((y-bounds.y)*bounds.width+26-bounds.x);
        CHECK(attached.erase_shard(request(local)).outcome==Outcome::Accepted);
        install_geometry(attached);
    }
    CHECK(parent->geometry().islands==2 && parent->counts().structural==70);
    const auto cut_pose=attached.m4_owner_readback().bodies[0].pose;
    const auto cut_dx=parent->geometry().mass.com_x-uncut_mass.com_x;
    const auto cut_dy=parent->geometry().mass.com_y-uncut_mass.com_y;
    const auto cut_cs=std::cos(uncut_pose.rotation),cut_sn=std::sin(uncut_pose.rotation);
    CHECK(std::abs(cut_pose.vx-(uncut_pose.vx-uncut_pose.angular_velocity*(cut_sn*cut_dx+cut_cs*cut_dy)))<1e-10);
    CHECK(std::abs(cut_pose.vy-(uncut_pose.vy+uncut_pose.angular_velocity*(cut_cs*cut_dx-cut_sn*cut_dy)))<1e-10);
    CHECK(cut_pose.angular_velocity==uncut_pose.angular_velocity);
    check_population_balance(attached);
    const auto source_schedule=parent->schedule(observed_cell);const auto source_payload=parent->payload(observed_cell);
    const auto original_digest=parent->payload_digest();const auto original_geometry=parent->geometry();
    const auto source_pose=attached.m4_owner_readback().bodies[0].pose;
    FragmentCandidate extracted;
    CHECK(attached.inspect_fragment(prepared.shard,extracted)==Outcome::Accepted);
    CHECK(extracted.capture.atoms.size()==30);
    CHECK(extracted.parent_pose==source_pose);
    // Independent unit-square, cell-resolved kinematic oracle. Integrate
    // original and resulting lattice cells about the same fixed world COM,
    // including each square's intrinsic inertia (not calibrated density).
    struct MechanicalTotals { double mass{}, px{}, py{}, angular{}, kinetic{}; };
    const auto cs0=std::cos(source_pose.rotation),sn0=std::sin(source_pose.rotation);
    const double ox=source_pose.x+cs0*original_geometry.mass.com_x-sn0*original_geometry.mass.com_y;
    const double oy=source_pose.y+sn0*original_geometry.mass.com_x+cs0*original_geometry.mass.com_y;
    const auto integrate=[&](MechanicalTotals& out,const Shard& shard,const PoseSample& pose) {
        const auto cs=std::cos(pose.rotation),sn=std::sin(pose.rotation);
        const auto mass=shard.geometry().mass;
        const auto mx=pose.x+cs*mass.com_x-sn*mass.com_y;
        const auto my=pose.y+sn*mass.com_x+cs*mass.com_y;
        for (std::uint32_t i=0;i<shard.area();++i) if (shard.structural(i)||shard.role(i)==Role::Cargo) {
            const auto lx=static_cast<double>(i%shard.bounds().width)+.5;
            const auto ly=static_cast<double>(i/shard.bounds().width)+.5;
            const auto x=pose.x+cs*lx-sn*ly,y=pose.y+sn*lx+cs*ly;
            const auto vx=pose.vx-pose.angular_velocity*(y-my);
            const auto vy=pose.vy+pose.angular_velocity*(x-mx);
            ++out.mass;out.px+=vx;out.py+=vy;
            out.angular+=(x-ox)*vy-(y-oy)*vx+pose.angular_velocity/6.;
            out.kinetic+=.5*(vx*vx+vy*vy)+pose.angular_velocity*pose.angular_velocity/12.;
        }
    };
    MechanicalTotals before_motion;
    integrate(before_motion,*parent,source_pose);
    FragmentReservation moving_hold;
    CHECK(attached.prepare_fragment_hold(prepared.shard,moving_hold)==Outcome::Unsupported);
    CHECK(parent->payload_digest()==original_digest);
    const auto staged=attached.prepare_next();CHECK(staged.outcome==Outcome::Accepted);
    const auto* child=attached.registry().find(staged.shard);
    CHECK(child && !child->owns_inventory() && parent->payload_digest()==original_digest);
    CHECK(attached.snapshot(false).promotion.source_parent==prepared.shard);
    CHECK(owned_population(attached,Material::Wood)==70);
    // Cancellation before any physical reservation leaves every source tuple.
    CHECK(attached.cancel(staged.transaction).outcome==Outcome::Cancelled);
    CHECK(parent->payload_digest()==original_digest && parent->geometry().revision==original_geometry.revision);
    const auto retry=attached.prepare_next();CHECK(retry.outcome==Outcome::Accepted);
    child=attached.registry().find(retry.shard);
    CHECK(child && child->counts().structural==30);
    if (!child) return;
    const auto child_bounds=child->bounds();
    const auto child_cell=static_cast<std::uint32_t>((21-child_bounds.y)*child_bounds.width+21-child_bounds.x);
    CHECK(child->payload(child_cell)==source_payload);
    CHECK(child->schedule(child_cell).birth_tick==source_schedule.birth_tick);
    CHECK(child->schedule(child_cell).next_due_tick==source_schedule.next_due_tick);
    CHECK(child->schedule(child_cell).incarnation==source_schedule.incarnation);
    CHECK(attached.acknowledge(ack_for(attached,AckKind::PhysicsReserved)).outcome==Outcome::Accepted);
    CHECK(parent->counts().structural==40 && child->owns_inventory());
    CHECK(parent->payload(observed_cell).material==Material::Empty);
    CHECK(owned_population(attached,Material::Wood)==70 && world_population(attached,Material::Wood)==0);
    CHECK(attached.acknowledge(ack_for(attached,AckKind::TerrainInstalled)).outcome==Outcome::Accepted);
    CHECK(attached.acknowledge(ack_for(attached,AckKind::BodyActivated)).outcome==Outcome::Fenced);
    install_geometry(attached);
    CHECK(attached.acknowledge(ack_for(attached,AckKind::BodyActivated)).outcome==Outcome::Accepted);
    CHECK(!attached.paused() && attached.m4_owner_readback().active_count==2);
    const auto proof=attached.m4_owner_readback();
    const auto cs=std::cos(source_pose.rotation),sn=std::sin(source_pose.rotation);
    double px=0,py=0;
    for (std::size_t i=0;i<proof.copied_count;++i) {
        const auto& physical=proof.bodies[i];const auto* shard=attached.registry().find(physical.shard);
        const auto& mass=shard->geometry().mass;
        const auto dx=static_cast<double>(shard->bounds().x-bounds.x)+mass.com_x-original_geometry.mass.com_x;
        const auto dy=static_cast<double>(shard->bounds().y-bounds.y)+mass.com_y-original_geometry.mass.com_y;
        CHECK(std::abs(physical.pose.vx-(source_pose.vx-source_pose.angular_velocity*(sn*dx+cs*dy)))<1e-10);
        CHECK(std::abs(physical.pose.vy-(source_pose.vy+source_pose.angular_velocity*(cs*dx-sn*dy)))<1e-10);
        CHECK(physical.pose.angular_velocity==source_pose.angular_velocity);
        px+=mass.mass*physical.pose.vx;py+=mass.mass*physical.pose.vy;
    }
    CHECK(std::abs(px-original_geometry.mass.mass*source_pose.vx)<1e-9);
    CHECK(std::abs(py-original_geometry.mass.mass*source_pose.vy)<1e-9);
    MechanicalTotals after_motion;
    for (std::size_t i=0;i<proof.copied_count;++i) {
        const auto& physical=proof.bodies[i];const auto* shard=attached.registry().find(physical.shard);
        integrate(after_motion,*shard,physical.pose);
    }
    CHECK(after_motion.mass==before_motion.mass);
    CHECK(std::abs(after_motion.px-before_motion.px)<1e-9);
    CHECK(std::abs(after_motion.py-before_motion.py)<1e-9);
    CHECK(std::abs(after_motion.angular-before_motion.angular)<1e-9);
    CHECK(std::abs(after_motion.kinetic-before_motion.kinetic)<1e-9);
    std::printf("M5_MOVING_RIGID_ORACLE mass=%.0f linear_residual=%.12g angular_residual=%.12g kinetic_residual=%.12g physical_receipts=SYNTHETIC\n",
        after_motion.mass,std::hypot(after_motion.px-before_motion.px,after_motion.py-before_motion.py),
        std::abs(after_motion.angular-before_motion.angular),std::abs(after_motion.kinetic-before_motion.kinetic));
    CHECK(attached.metrics().fragments==1);
    check_population_balance(attached);
    CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
    CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(child->payload(child_cell).state_b==source_payload.state_b-1);
    install_geometry(attached);check_population_balance(attached);
}

void m4_attached_replacement_destroys_coordinator_before_world() {
    const auto new_world=[] {
        WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
        auto owner=std::make_unique<World>(wc);const RectI64 domain{0,0,128,96};
        owner->reserve_region({-32,-32,192,160});owner->reserve_temperature_region({-32,-32,192,160});
        owner->set_simulation_region(domain);owner->configure_transient_obstacles(domain,true);(void)owner->tick();
        return owner;
    };
    auto owner=new_world();auto attached=std::make_unique<Coordinator>(*owner,small_config());
    for (int replacement=0;replacement<4;++replacement) {
        CHECK(attached->edit(30,30,{Material::Wood}).outcome==Outcome::Accepted);
        const auto pending=discover(*attached);CHECK(pending.outcome==Outcome::Accepted);
        if (pending.outcome!=Outcome::Accepted) return;
        CHECK(activate(*attached,pending.shard));
        const auto stale=geometry_ack(*attached,pending.shard);
        const auto before=owned_population(*attached,Material::Wood);
        auto candidate=new_world();
        // The retained-cell preparation admission does not discard a live
        // owner merely because a replacement World was successfully built.
        CHECK(!attached->can_detach());CHECK(attached->same_world_attached(*owner));
        CHECK(owned_population(*attached,Material::Wood)==before);
        // Exact lifetime order used at all native facade replacement fences.
        attached.reset();owner.swap(candidate);candidate.reset();
        attached=std::make_unique<Coordinator>(*owner,small_config());
        CHECK(attached->acknowledge(stale).outcome==Outcome::Retired);
        CHECK(attached->set_immutable_occupancy({}).outcome==Outcome::Accepted);
        CHECK(attached->begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner->tick();
        CHECK(attached->after_owner_world_tick().outcome==Outcome::Accepted);
        CHECK(owned_population(*attached,Material::Wood)==0);
        CHECK(!owner->has_failed());
    }
}

void m4_settled_reabsorption_preserves_world_and_waits_for_physical_retirement() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    Coordinator attached(owner,small_config());
    for (int y=20;y<23;++y) for (int x=20;x<23;++x)
        CHECK(attached.edit(x,y,{Material::Wood,static_cast<std::uint16_t>(x+y),0,420}).outcome==Outcome::Accepted);
    const auto promotion=discover(attached);CHECK(promotion.outcome==Outcome::Accepted);
    if (promotion.outcome!=Outcome::Accepted) return;
    CHECK(activate(attached,promotion.shard));
    const auto* shard=attached.registry().find(promotion.shard);
    const auto cell=static_cast<std::uint32_t>(shard->bounds().width+1);
    const auto request=[&] {
        const auto proof=attached.m4_owner_readback();const auto pose=proof.bodies[0].pose;
        return ShardEditRequest{promotion.shard,attached.next_transaction(),pose.body_generation,
            shard->geometry().revision,pose.pose_serial,shard->material_revision(),cell,
            shard->schedule(cell).incarnation,shard->payload(cell)};
    };
    auto motion=next_poses(attached);motion[0].vx=1.;
    CHECK(attached.accept_motion(motion).outcome==Outcome::Accepted);
    CHECK(attached.act_on_shard(request(),ShardAction::Reabsorb).outcome==Outcome::Busy);
    motion=next_poses(attached);motion[0].vx=0;motion[0].rotation=.1;
    CHECK(attached.accept_motion(motion).outcome==Outcome::Accepted);
    CHECK(attached.act_on_shard(request(),ShardAction::Reabsorb).outcome==Outcome::Unsupported);
    motion=next_poses(attached);motion[0].rotation=0;motion[0].sleeping=true;
    CHECK(attached.accept_motion(motion).outcome==Outcome::Accepted);
    const std::array<World::TransientCompositionCell,1> actor{{{20,20,1}}};
    CHECK(attached.set_immutable_occupancy(actor).outcome==Outcome::Accepted);
    CHECK(attached.act_on_shard(request(),ShardAction::Reabsorb).outcome==Outcome::DestinationUnavailable);
    CHECK(shard->counts().total()==9 && world_population(attached,Material::Wood)==0);
    CHECK(attached.set_immutable_occupancy({}).outcome==Outcome::Accepted);
    const auto digest=shard->payload_digest();const auto staged=attached.act_on_shard(request(),ShardAction::Reabsorb);
    CHECK(staged.outcome==Outcome::Accepted && attached.paused());
    CHECK(attached.snapshot(false).reabsorption.present && !attached.snapshot(false).promotion.present);
    CHECK(shard->payload_digest()==digest && world_population(attached,Material::Wood)==0);
    CHECK(attached.cancel(staged.transaction).outcome==Outcome::Cancelled);
    CHECK(!attached.paused() && shard->payload_digest()==digest);
    const auto final_request=request();const auto final=attached.act_on_shard(final_request,ShardAction::Reabsorb);
    CHECK(final.outcome==Outcome::Accepted);
    const auto ack=[&](AckKind kind) {
        const auto view=attached.snapshot(false).reabsorption;
        return Acknowledgement{view.shard,view.transaction,view.body_generation,view.payload_digest,
            view.geometry_revision,view.mask_digest,view.shape_digest,kind,
            kind==AckKind::ReabsorptionComplete ? view.terrain : std::span<const TerrainReceipt>{}};
    };
    auto bad=ack(AckKind::ReabsorptionFrozen);++bad.payload_digest;
    CHECK(attached.acknowledge(bad).outcome==Outcome::Stale);
    CHECK(world_population(attached,Material::Wood)==0 && shard->counts().total()==9);
    CHECK(attached.edit(40,40,{Material::Sand}).outcome==Outcome::Fenced);
    const auto frozen=ack(AckKind::ReabsorptionFrozen);
    const auto transferred=attached.acknowledge(frozen);
    if (transferred.outcome!=Outcome::Accepted)
        std::fprintf(stderr,"Reabsorption freeze refused: %s (%s)\n",outcome_name(transferred.outcome),transferred.detail);
    CHECK(transferred.outcome==Outcome::Accepted);
    CHECK(attached.snapshot(false).reabsorption.world_committed && attached.paused());
    CHECK(shard->counts().total()==0 && world_population(attached,Material::Wood)==9);
    CHECK(attached.inspect_world(20,20)==(Payload{Material::Wood,40,0,420}));
    CHECK(owner.transient_obstacle_at(20,20)==0);
    CHECK(attached.begin_owner_world_tick().outcome==Outcome::Fenced);
    CHECK(attached.cancel(final.transaction).outcome==Outcome::Fenced);
    CHECK(attached.acknowledge(frozen).outcome==Outcome::Accepted);
    check_population_balance(attached);
    const auto completion=ack(AckKind::ReabsorptionComplete);
    CHECK(!completion.terrain.empty());
    auto wrong_terrain=completion;wrong_terrain.terrain={};
    CHECK(attached.acknowledge(wrong_terrain).outcome==Outcome::Stale);
    CHECK(attached.acknowledge(completion).outcome==Outcome::Accepted);
    CHECK(attached.registry().find(promotion.shard)==nullptr && !attached.paused());
    CHECK(attached.m4_owner_readback().active_count==0 && attached.can_detach());
    CHECK(attached.acknowledge(completion).outcome==Outcome::Accepted);
    CHECK(attached.act_on_shard(final_request,ShardAction::Reabsorb).outcome==Outcome::Accepted);
    CHECK(attached.metrics().reabsorptions==1);
    check_population_balance(attached);
    CHECK(attached.detach().outcome==Outcome::Retired);
    CHECK(!attached.same_world_attached(owner));
    CHECK(owner.stored_material(20,20)==Material::Wood && !owner.has_failed());
    CHECK(attached.snapshot(false).last_result.outcome==Outcome::Retired);
    CHECK(attached.snapshot(false).world_materials.empty() && attached.paused());
    CHECK(attached.inspect_world(20,20).material==Material::Empty && attached.world_witness(20,20)==0);
    CHECK(attached.edit(20,20,empty()).outcome==Outcome::Fenced);
    CHECK(attached.accept_motion({}).outcome==Outcome::Fenced);
    CHECK(attached.begin_owner_world_tick().outcome==Outcome::Fenced);
    CHECK(attached.after_owner_world_tick().outcome==Outcome::Retired);
    CHECK(owner.stored_material(20,20)==Material::Wood);
}

void m4_fragmentation_does_not_launder_invalid_sand_entry() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    Coordinator attached(owner,small_config());
    for (int x:{30,32}) CHECK(attached.edit(x,31,{Material::Wood}).outcome==Outcome::Accepted);
    for (int x=30;x<38;++x) CHECK(attached.edit(x,32,{Material::Wood}).outcome==Outcome::Accepted);
    for (int y=30;y<36;++y) for (int x=38;x<44;++x)
        CHECK(attached.edit(x,y,{Material::Wood}).outcome==Outcome::Accepted);
    const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(attached,prepared.shard));
    const auto* parent=attached.registry().find(prepared.shard);
    auto right=next_poses(attached);right[0].x+=2;
    CHECK(attached.accept_motion(right).outcome==Outcome::Accepted);
    CHECK(attached.edit(31,31,{Material::Sand,213,217,-470}).outcome==Outcome::Accepted);
    auto left=next_poses(attached);left[0].x-=2;
    CHECK(attached.accept_motion(left).outcome==Outcome::Accepted);
    CHECK(CoordinatorTestAccess::ingress_fences(attached)==1);
    const auto pose=attached.m4_owner_readback().bodies[0].pose;
    const auto bounds=parent->bounds();
    const auto cut=static_cast<std::uint32_t>((32-bounds.y)*bounds.width+35-bounds.x);
    const ShardEditRequest request{prepared.shard,attached.next_transaction(),pose.body_generation,
        parent->geometry().revision,pose.pose_serial,parent->material_revision(),cut,
        parent->schedule(cut).incarnation,parent->payload(cut)};
    CHECK(attached.erase_shard(request).outcome==Outcome::Accepted);install_geometry(attached);
    const auto digest=parent->payload_digest();
    auto capacity=CoordinatorTestAccess::restrict_ingress_history_capacity(attached);
    CHECK(attached.prepare_next().outcome!=Outcome::Accepted);
    CHECK(!attached.paused() && parent->payload_digest()==digest);
    CHECK(attached.m4_owner_readback().bodies[0].fragment_deferred);
    CHECK(CoordinatorTestAccess::ingress_fences(attached)==1);
    CoordinatorTestAccess::restore_ingress_history_capacity(attached,capacity);
    const auto split=attached.prepare_next();CHECK(split.outcome==Outcome::Accepted);
    if (split.outcome!=Outcome::Accepted) return;
    const auto* child=attached.registry().find(split.shard);
    CHECK(attached.acknowledge(ack_for(attached,AckKind::PhysicsReserved)).outcome==Outcome::Accepted);
    const auto child_cell=static_cast<std::uint32_t>((31-child->bounds().y)*child->bounds().width+31-child->bounds().x);
    CHECK(CoordinatorTestAccess::pocket_fenced(attached,split.shard,child_cell));
    CHECK(CoordinatorTestAccess::ingress_fences(attached)==2);
    install_geometry(attached);
    CHECK(attached.acknowledge(ack_for(attached,AckKind::TerrainInstalled)).outcome==Outcome::Accepted);
    CHECK(attached.acknowledge(ack_for(attached,AckKind::BodyActivated)).outcome==Outcome::Accepted);
    CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Accepted);
    CHECK(attached.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
    CHECK(attached.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(child->counts().cargo==0 && world_population(attached,Material::Sand)==1);
    CHECK(CoordinatorTestAccess::pocket_fenced(attached,split.shard,child_cell));
    CHECK(attached.edit(31,31,empty()).outcome==Outcome::Accepted);
    CHECK(attached.accept_motion(next_poses(attached)).outcome==Outcome::Accepted);
    CHECK(!CoordinatorTestAccess::pocket_fenced(attached,split.shard,child_cell));
    check_population_balance(attached);
}

void m4_returned_inventory_resumes_exact_ordinary_world_chemistry() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc),reference(wc);
    const auto initialize=[](World& world) {
        const RectI64 domain{0,0,128,96};
        world.reserve_region({-32,-32,192,160});world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);
        for (int tick=0;tick<17;++tick) (void)world.tick();
    };
    initialize(owner);initialize(reference);
    Coordinator attached(owner,small_config());
    for (int y=20;y<25;++y) for (int x=20;x<25;++x)
        CHECK(attached.edit(x,y,{Material::Wood,37,0,402}).outcome==Outcome::Accepted);
    const auto prepared=discover(attached);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(attached,prepared.shard));
    auto& registry=CoordinatorTestAccess::registry(attached);auto* shard=registry.find(prepared.shard);
    const auto bounds=shard->bounds();const auto tick=owner.completed_tick_index();
    const auto local=[&](int x,int y){return static_cast<std::uint32_t>((y-bounds.y)*bounds.width+x-bounds.x);};
    // Explicit native carrier fixtures isolate the ownership boundary from
    // random product emission. Exact remaining life and burn state, not a
    // restarted material default, must continue in the ordinary destination.
    CHECK(shard->set_cell(local(20,20),{Material::Wood,37,7,402},Role::Structural,tick)==Outcome::Accepted);
    CHECK(shard->set_cell(local(21,21),{Material::Fire,90,0,500},Role::Product,tick)==Outcome::Accepted);
    CHECK(shard->set_cell(local(23,21),{Material::Smoke,189,0,350},Role::Product,tick)==Outcome::Accepted);
    CHECK(shard->set_cell(local(22,23),{Material::Sand,213,217,-470},Role::Cargo,tick)==Outcome::Accepted);
    CHECK(registry.rebuild_geometry(prepared.shard,tick)==Outcome::Accepted);
    CHECK(attached.acknowledge(geometry_ack(attached,prepared.shard)).outcome==Outcome::Accepted);
    struct Seed {std::int64_t x,y;Payload value;};
    std::vector<Seed> source;
    for (std::size_t at=0;at<shard->area();++at) if (shard->occupied(at))
        source.push_back({bounds.x+static_cast<std::int64_t>(at%bounds.width),
            bounds.y+static_cast<std::int64_t>(at/bounds.width),shard->payload(at)});
    const auto pose=attached.m4_owner_readback().bodies[0].pose;const auto cell=local(20,20);
    const ShardEditRequest request{prepared.shard,attached.next_transaction(),pose.body_generation,
        shard->geometry().revision,pose.pose_serial,shard->material_revision(),cell,
        shard->schedule(cell).incarnation,shard->payload(cell)};
    CHECK(attached.act_on_shard(request,ShardAction::Reabsorb).outcome==Outcome::Accepted);
    const auto acknowledgement=[&](AckKind kind) {
        const auto value=attached.snapshot(false).reabsorption;
        return Acknowledgement{value.shard,value.transaction,value.body_generation,value.payload_digest,
            value.geometry_revision,value.mask_digest,value.shape_digest,kind,
            kind==AckKind::ReabsorptionComplete ? value.terrain : std::span<const TerrainReceipt>{}};
    };
    CHECK(attached.acknowledge(acknowledgement(AckKind::ReabsorptionFrozen)).outcome==Outcome::Accepted);
    CHECK(attached.acknowledge(acknowledgement(AckKind::ReabsorptionComplete)).outcome==Outcome::Accepted);
    CHECK(owner.completed_tick_index()==tick && tick==17);
    CHECK(attached.detach().outcome==Outcome::Retired);
    for (const auto& seed:source) {
        CHECK(owner.stored_material(seed.x,seed.y)==seed.value.material);
        CHECK(owner.stored_state_a(seed.x,seed.y)==seed.value.state_a);
        CHECK(owner.stored_state_b(seed.x,seed.y)==seed.value.state_b);
        CHECK(owner.stored_temperature(seed.x,seed.y)==seed.value.temperature);
        CHECK(reference.set_cell_state(seed.x,seed.y,seed.value.material,seed.value.state_a,seed.value.state_b));
        reference.set_temperature(seed.x,seed.y,seed.value.temperature);
    }
    for (unsigned step=0;step<12;++step) {
        (void)owner.tick();(void)reference.tick();
        bool identical=true;
        for (int y=0;y<96;++y) for (int x=0;x<128;++x) {
            const auto material=owner.stored_material(x,y);
            identical=identical && material==reference.stored_material(x,y);
            if (material!=Material::Empty) identical=identical &&
                owner.stored_state_a(x,y)==reference.stored_state_a(x,y) &&
                owner.stored_state_b(x,y)==reference.stored_state_b(x,y) &&
                owner.stored_temperature(x,y)==reference.stored_temperature(x,y);
        }
        CHECK(identical);
        CHECK(owner.completed_tick_index()==tick+step+1 && reference.completed_tick_index()==owner.completed_tick_index());
        CHECK(owner.quantity_ledger().material_cells==reference.quantity_ledger().material_cells);
        CHECK(!owner.has_failed() && !reference.has_failed());
    }
}

void small_low_inertia_fragment_accepts_bounded_actual_segment() {
    Coordinator coordinator(small_config());
    CHECK(coordinator.edit(40,30,{Material::Wood,170,0,200}).outcome==Outcome::Accepted);
    CHECK(coordinator.edit(40,31,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
    CHECK(coordinator.edit(40,31,empty()).outcome==Outcome::Accepted);
    const auto prepared=discover(coordinator);
    CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(coordinator,prepared.shard));
    const auto* shard=coordinator.registry().find(prepared.shard);
    CHECK(shard && shard->counts().structural==1);
    if (!shard) return;
    CHECK(shard->bounds().width==3 && shard->bounds().height==3);
    const auto original=shard->payload_digest();
    const auto tick=coordinator.world().completed_tick_index();
    auto poses=next_poses(coordinator);
    poses[0].x+=.804;poses[0].rotation+=.274462;poses[0].angular_velocity=68.27;
    CHECK(coordinator.accept_motion(poses).outcome==Outcome::Accepted);
    CHECK(coordinator.world().completed_tick_index()==tick);
    const auto accepted=coordinator.snapshot().bodies[0].pose;
    CHECK(accepted.rotation==poses[0].rotation && accepted.angular_velocity==68.27);
    CHECK(accepted.pose_serial==poses[0].pose_serial && shard->payload_digest()==original);
    CHECK(owned_population(coordinator,Material::Wood)==1);
    check_population_balance(coordinator);
    CHECK(coordinator.accept_motion(poses).outcome==Outcome::Stale);
    auto refused=next_poses(coordinator);refused[0].rotation+=.95;
    CHECK(coordinator.accept_motion(refused).outcome==Outcome::Unsupported);
    CHECK(coordinator.snapshot().bodies[0].pose.pose_serial==accepted.pose_serial);
    refused=next_poses(coordinator);refused[0].x+=4.001;
    CHECK(coordinator.accept_motion(refused).outcome==Outcome::Unsupported);
    CHECK(coordinator.world().completed_tick_index()==tick);
    poses=next_poses(coordinator);poses[0].rotation+=.296369716;
    CHECK(coordinator.accept_motion(poses).outcome==Outcome::Accepted);
    CHECK(coordinator.world().completed_tick_index()==tick);
    CHECK(coordinator.step(next_poses(coordinator)).outcome==Outcome::Accepted);
    CHECK(coordinator.world().completed_tick_index()==tick+1);
    CHECK(owned_population(coordinator,Material::Wood)==1);
    check_population_balance(coordinator);
}


Handle batch_fixture(Coordinator& coordinator,bool mixed=false) {
    for (int y=20;y<28;++y) for (int x=20;x<28;++x)
        CHECK(coordinator.edit(x,y,{mixed && (x%2) ? Material::RedBrick : Material::Wood,37,0,402}).outcome==Outcome::Accepted);
    const auto prepared=discover(coordinator);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return {};
    CHECK(activate(coordinator,prepared.shard));return prepared.shard;
}
std::vector<ShardEditRequest> batch_witnesses(Coordinator& coordinator,Handle handle) {
    std::vector<ShardEditRequest> requests;
    const auto* shard=coordinator.registry().find(handle);
    if (!shard) {CHECK(false);return requests;}
    PoseSample pose;
    for (const auto& body:coordinator.snapshot(false).bodies) if (body.shard==handle) pose=body.pose;
    for (std::uint32_t at=0;at<shard->area();++at) if (shard->structural(at))
        requests.push_back({handle,coordinator.next_transaction(),pose.body_generation,shard->geometry().revision,
            pose.pose_serial,shard->material_revision(),at,shard->schedule(at).incarnation,shard->payload(at)});
    return requests;
}

// The accepted-main Wave implementation uses occupied-mask bounds and derived
// Empty certificates; its optional pool barrier changes dispatch lifetime only.
// Exercise those real paths with the attached structural owner, ordinary actor
// masks and acknowledged cuts. Neither arm invents physics ticks or changes the
// declared material laws, and the complete native state must agree each turn.
void m4_mainline_wave_pool_and_structural_edits_share_one_owner() {
    using Cell = World::TransientCompositionCell;
    std::array<std::unique_ptr<World>,2> worlds;
    std::array<std::unique_ptr<Coordinator>,2> owners;
    std::array<Handle,2> handles;
    std::array<std::vector<ShardEditRequest>,2> old_witnesses;
    const RectI64 domain{0,0,128,96};
    for (std::size_t index=0;index<worlds.size();++index) {
        WorldConfig wc;
        wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
        wc.backend=SimulationBackend::PhasedInPlace;wc.worker_threads=4;
        wc.parallel_job_threshold=1;wc.pubpres_task_completion_barrier=index==1;
        wc.maximum_chunk_count=128;wc.active_chunk_capacity=128;wc.active_core_capacity=256;
        wc.wave_flow.enabled=true;wc.wave_flow.substeps=2;wc.wave_flow.body_push_by_mass=1;
        worlds[index]=std::make_unique<World>(wc);
        auto& world=*worlds[index];
        world.reserve_region({-32,-32,192,160});
        world.reserve_temperature_region({-32,-32,192,160});
        world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);
        (void)world.tick();
        owners[index]=std::make_unique<Coordinator>(world,small_config());
        auto& owner=*owners[index];
        for (int x=0;x<128;++x) CHECK(owner.edit(x,94,{Material::Wall}).outcome==Outcome::Accepted);
        for (int y=0;y<94;++y) {
            CHECK(owner.edit(0,y,{Material::Wall}).outcome==Outcome::Accepted);
            CHECK(owner.edit(127,y,{Material::Wall}).outcome==Outcome::Accepted);
        }
        handles[index]=batch_fixture(owner);
        if (!handles[index].id) return;
        for (int y=4;y<10;++y) for (int x=16;x<76;++x)
            CHECK(owner.edit(x,y,{Material::Water,255,0,200}).outcome==Outcome::Accepted);
        old_witnesses[index]=batch_witnesses(owner,handles[index]);
    }
    const auto water_quantity=[](const World& world) {
        const auto ledger=world.quantity_ledger();
        return ledger.water_visible+ledger.water_overfill+ledger.water_ballistic;
    };
    const auto initial_water=water_quantity(*worlds[0]);
    std::uint64_t completed_steps=0;
    std::uint64_t actor_contacts=0;
    for (int step=0;step<48;++step) {
        for (std::size_t index=0;index<worlds.size();++index) {
            auto& world=*worlds[index];auto& owner=*owners[index];
            // IDs 1 and 64 belong to the accepted actor namespace. Structural
            // IDs remain in their reserved range near 4096, including at sleep.
            const int actor_x=60+(step%3);
            const std::array<Cell,4> actors{{{actor_x,30,1},{actor_x+1,30,1},
                                           {actor_x+2,30,64},{actor_x+3,30,64}}};
            CHECK(owner.set_immutable_occupancy(actors).outcome==Outcome::Accepted);
            CHECK(world.transient_obstacle_at(actor_x,30)==1);
            CHECK(world.transient_obstacle_at(actor_x+3,30)==64);
            if (step==6 || step==24) {
                auto cut=batch_witnesses(owner,handles[index]);
                const auto* body=owner.registry().find(handles[index]);
                const auto column=step==6 ? 20 : 27;
                std::erase_if(cut,[&](const auto& request) {
                    return body->bounds().x+request.cell%body->bounds().width!=column;
                });
                CHECK(cut.size()==8);
                const auto result=owner.act_on_shard_batch(cut,ShardAction::Erase);
                CHECK(result.result.outcome==Outcome::Accepted && result.stats.removed_cells==8);
                CHECK(result.stats.geometry_rebuilds==1);
                install_geometry(owner);
                CHECK(!owner.paused());
                const auto expected=step==6 ? 56U : 48U;
                CHECK(body->counts().structural==expected && body->geometry().mass.mass==expected);
            }
            if (step==25) {
                auto stale=old_witnesses[index];
                for (auto& request:stale) request.sequence=owner.next_transaction();
                const auto before=owner.registry().find(handles[index])->payload_digest();
                CHECK(owner.act_on_shard_batch(stale,ShardAction::Erase).result.outcome==Outcome::Stale);
                CHECK(owner.registry().find(handles[index])->payload_digest()==before);
            }
            auto poses=next_poses(owner);
            for (auto& pose:poses) {
                pose.sleeping=step>=16;
                if (step<16) pose.y+=.25;
            }
            CHECK(owner.accept_motion(poses).outcome==Outcome::Accepted);
            const auto before_tick=world.completed_tick_index();
            CHECK(owner.begin_owner_world_tick().outcome==Outcome::Accepted);
            (void)world.tick();
            CHECK(owner.after_owner_world_tick().outcome==Outcome::Accepted);
            CHECK(world.completed_tick_index()==before_tick+1 && !world.has_failed());
            CHECK(owner.after_owner_world_tick().outcome==Outcome::Stale);
            CHECK(water_quantity(world)==initial_water);
            CHECK(owned_population(owner,Material::Wood)==(step<6 ? 64U : step<24 ? 56U : 48U));
            check_population_balance(owner);
            actor_contacts+=world.transient_contact_count(1)+world.transient_contact_count(64);
            ++completed_steps;
        }
        CHECK(worlds[0]->completed_tick_index()==worlds[1]->completed_tick_index());
        CHECK(worlds[0]->content_hash()==worlds[1]->content_hash());
        CHECK(worlds[0]->state_hash()==worlds[1]->state_hash());
        CHECK(worlds[0]->physical_state_hash()==worlds[1]->physical_state_hash());
        CHECK(worlds[0]->quantity_ledger()==worlds[1]->quantity_ledger());
        CHECK(owners[0]->registry().find(handles[0])->payload_digest()==
              owners[1]->registry().find(handles[1])->payload_digest());
    }
    CHECK(completed_steps==96 && actor_contacts>0);
    const auto pool=worlds[1]->worker_pool_diagnostics();
    CHECK(pool.task_completion_barrier && pool.completed_dispatches>0 && pool.completed_tasks>0);
    CHECK(!worlds[0]->worker_pool_diagnostics().task_completion_barrier);
}

void m4_batch_world_generation_preflight_is_nonwrapping() {
    MutationJournal journal(0,0,1,1);
    MutationJournalTestAccess::generations(journal,UINT64_MAX-3,UINT64_MAX-1);
    CHECK(journal.can_observe(2,1));
    CHECK(!journal.can_observe(4,1));
    CHECK(!journal.can_observe(2,2));
    journal.observe(0,0,Material::Wood);
    CHECK(journal.revision()==UINT64_MAX-2 && journal.topology_revision()==UINT64_MAX);
    CHECK(journal.can_observe(2,0));
    CHECK(!journal.can_observe(1,1));
    journal.observe(0,0,Material::Wood);journal.observe(0,0,Material::Wood);
    CHECK(journal.revision()==UINT64_MAX && !journal.exhausted());
    CHECK(!journal.can_observe(1,0));
    journal.observe(0,0,Material::Wood);
    CHECK(journal.exhausted() && !journal.can_observe(0,0));
}
void m4_batch_fragment_capacity_retains_inventory_and_recovers() {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World owner(wc);const RectI64 domain{0,0,128,96};
    owner.reserve_region({-32,-32,192,160});owner.reserve_temperature_region({-32,-32,192,160});
    owner.set_simulation_region(domain);owner.configure_transient_obstacles(domain,true);(void)owner.tick();
    auto config=small_config();config.limits.max_shards=2;
    Coordinator coordinator(owner,config);
    const auto parent=batch_fixture(coordinator);if (!parent.id) return;
    CHECK(coordinator.edit(65,40,{Material::Wood,37,0,402}).outcome==Outcome::Accepted);
    const auto prepared=discover(coordinator);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    const auto blocker=prepared.shard;CHECK(activate(coordinator,blocker));
    CHECK(coordinator.m4_owner_readback().active_count==2 && owned_population(coordinator,Material::Wood)==65);
    const auto* source=coordinator.registry().find(parent);
    auto cut=batch_witnesses(coordinator,parent);
    std::erase_if(cut,[&](const auto& request){return source->bounds().x+request.cell%source->bounds().width!=24;});
    CHECK(cut.size()==8);
    const auto result=coordinator.act_on_shard_batch(cut,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Accepted && result.stats.removed_cells==8 && result.stats.geometry_rebuilds==1);
    CHECK(result.stats.islands_after==2 && source->counts().structural==56);
    install_geometry(coordinator);
    const auto retained=source->payload_digest();
    CHECK(coordinator.prepare_next().outcome!=Outcome::Accepted);
    CHECK(!coordinator.paused() && source->payload_digest()==retained && source->counts().structural==56);
    bool deferred=false;
    for (const auto& body:coordinator.m4_owner_readback().bodies) if (body.shard==parent) deferred=body.fragment_deferred;
    CHECK(deferred && owned_population(coordinator,Material::Wood)==57 && world_population(coordinator,Material::Wood)==0);
    CHECK(coordinator.accept_motion(next_poses(coordinator)).outcome==Outcome::Accepted);
    CHECK(source->payload_digest()==retained);check_population_balance(coordinator);
    const auto erase_blocker=coordinator.act_on_shard_batch(batch_witnesses(coordinator,blocker),ShardAction::Erase);
    CHECK(erase_blocker.result.outcome==Outcome::Accepted && erase_blocker.stats.removed_cells==1);
    install_geometry(coordinator);
    CHECK(coordinator.m4_owner_readback().active_count==1 && owned_population(coordinator,Material::Wood)==56);
    // Existing retirement policy reclaims an empty draining carrier during
    // the next real semantic exchange interval, after physical retirement.
    CHECK(coordinator.begin_owner_world_tick().outcome==Outcome::Accepted);(void)owner.tick();
    CHECK(coordinator.after_owner_world_tick().outcome==Outcome::Accepted);
    CHECK(coordinator.registry().find(blocker)==nullptr);
    const auto split=coordinator.prepare_next();CHECK(split.outcome==Outcome::Accepted);
    if (split.outcome!=Outcome::Accepted) return;
    CHECK(coordinator.acknowledge(ack_for(coordinator,AckKind::PhysicsReserved)).outcome==Outcome::Accepted);
    install_geometry(coordinator);
    CHECK(coordinator.acknowledge(ack_for(coordinator,AckKind::TerrainInstalled)).outcome==Outcome::Accepted);
    CHECK(coordinator.acknowledge(ack_for(coordinator,AckKind::BodyActivated)).outcome==Outcome::Accepted);
    CHECK(!coordinator.paused() && coordinator.m4_owner_readback().active_count==2);
    CHECK(owned_population(coordinator,Material::Wood)==56 && world_population(coordinator,Material::Wood)==0);
    CHECK(coordinator.accounting().authored_destroyed[static_cast<std::uint8_t>(Material::Wood)]==9);
    check_population_balance(coordinator);
}
void m4_batch_witness_atomicity_and_material_accounting() {
    Coordinator coordinator(small_config());const auto handle=batch_fixture(coordinator);
    if (!handle.id) return;
    auto requests=batch_witnesses(coordinator,handle);
    const auto* shard=coordinator.registry().find(handle);
    const auto original=shard->payload_digest(),original_geometry=shard->geometry().revision;
    auto invalid=requests;invalid.back().expected.state_a^=1;
    auto result=coordinator.act_on_shard_batch(invalid,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Stale && result.stats.changed_cells==0);
    CHECK(shard->payload_digest()==original && shard->geometry().revision==original_geometry);
    requests=batch_witnesses(coordinator,handle);invalid=requests;invalid.back().shard.id+=1;
    result=coordinator.act_on_shard_batch(invalid,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Stale && result.stats.changed_cells==0);
    CHECK(shard->payload_digest()==original);
    requests=batch_witnesses(coordinator,handle);invalid=requests;
    invalid.push_back(invalid[0]);invalid.back().incarnation+=1;
    result=coordinator.act_on_shard_batch(invalid,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Stale && result.stats.changed_cells==0);
    CHECK(shard->payload_digest()==original);
    requests=batch_witnesses(coordinator,handle);invalid=requests;invalid[0].shard.session+=1;
    const auto sequence=coordinator.next_transaction();
    result=coordinator.act_on_shard_batch(invalid,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Retired && coordinator.next_transaction()==sequence);
    invalid=std::vector<ShardEditRequest>(kMaximumEditCells+1,requests[0]);
    result=coordinator.act_on_shard_batch(invalid,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Capacity && coordinator.next_transaction()==sequence);
    result=coordinator.act_on_shard_batch({},ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Invalid && coordinator.next_transaction()==sequence);
    result=coordinator.act_on_shard_batch(requests,ShardAction::Erase,{1'000'001,0,-1});
    CHECK(result.result.outcome==Outcome::Invalid && shard->payload_digest()==original);
    result=coordinator.act_on_shard_batch(requests,ShardAction::Erase,{0,16,-1});
    CHECK(result.result.outcome==Outcome::Accepted && result.stats.eligible_cells==64 && result.stats.changed_cells==0);
    CHECK(result.stats.geometry_rebuilds==0 && shard->geometry().revision==original_geometry && shard->payload_digest()==original);

    // Real accepted rotating/sleeping source pose remains editable. Removal
    // preserves the velocity field of surviving cells and wakes its geometry.
    auto poses=next_poses(coordinator);poses[0].rotation=0.10;poses[0].vx=3.0;poses[0].vy=4.0;
    poses[0].angular_velocity=0.75;poses[0].sleeping=true;
    CHECK(coordinator.accept_motion(poses).outcome==Outcome::Accepted);
    requests=batch_witnesses(coordinator,handle);requests.resize(8);requests.push_back(requests[0]);
    const auto old_mass=shard->geometry().mass;const auto tick=coordinator.world().completed_tick_index();
    result=coordinator.act_on_shard_batch(requests,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Accepted && result.stats.requested_cells==9 && result.stats.unique_cells==8);
    CHECK(result.stats.eligible_cells==8 && result.stats.changed_cells==8 && result.stats.removed_cells==8);
    CHECK(result.stats.geometry_rebuilds==1 && shard->geometry().revision==original_geometry+1);
    CHECK(shard->geometry().mass.mass==56 && coordinator.world().completed_tick_index()==tick);
    const auto after_pose=coordinator.snapshot(false).bodies[0].pose;
    const auto dx=shard->geometry().mass.com_x-old_mass.com_x,dy=shard->geometry().mass.com_y-old_mass.com_y;
    CHECK(std::abs(after_pose.vx-(3.0-.75*(std::sin(.10)*dx+std::cos(.10)*dy)))<1e-12);
    CHECK(std::abs(after_pose.vy-(4.0+.75*(std::cos(.10)*dx-std::sin(.10)*dy)))<1e-12);
    CHECK(after_pose.angular_velocity==.75 && !after_pose.sleeping && coordinator.paused());
    check_population_balance(coordinator);
    const auto remaining=owned_population(coordinator,Material::Wood);
    const auto replay=coordinator.act_on_shard_batch(requests,ShardAction::Erase);
    CHECK(replay.replayed && replay.stats.removed_cells==8 && replay.result.outcome==Outcome::Accepted);
    CHECK(owned_population(coordinator,Material::Wood)==remaining);
    requests[0].expected.state_b=1;
    CHECK(coordinator.act_on_shard_batch(requests,ShardAction::Erase).result.outcome==Outcome::Stale);
    install_geometry(coordinator);CHECK(!coordinator.paused());
    requests=batch_witnesses(coordinator,handle);
    result=coordinator.act_on_shard_batch(requests,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Accepted && result.stats.removed_cells==56 && result.stats.geometry_rebuilds==1);
    CHECK(shard->counts().structural==0 && shard->geometry().mass.mass==0 && shard->geometry().shapes.empty());
    install_geometry(coordinator);CHECK(!coordinator.paused());
    CHECK(owned_population(coordinator,Material::Wood)==0);check_population_balance(coordinator);
}
void m4_batch_weathering_and_ignition_are_deterministic() {
    // Mixed architectural materials belong to ordinary M4, while the retained
    // standalone Lab deliberately discovers its original Wood-only domain.
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    World first_world(wc),second_world(wc);
    for (World* world:{&first_world,&second_world}) {
        world->reserve_region({-32,-32,192,160});world->reserve_temperature_region({-32,-32,192,160});
        world->set_simulation_region(RectI64{0,0,128,96});world->configure_transient_obstacles({0,0,128,96},true);
        (void)world->tick();
    }
    Coordinator first(first_world,small_config()),second(second_world,small_config());
    const auto a=batch_fixture(first,true),b=batch_fixture(second,true);
    if (!a.id || !b.id) return;
    auto wa=batch_witnesses(first,a),wb=batch_witnesses(second,b);
    std::reverse(wb.begin(),wb.end());wb.push_back(wb.front());
    const EditSelection weather{470'000,123456,static_cast<int>(Material::Wood)};
    const auto ra=first.act_on_shard_batch(wa,ShardAction::Erase,weather);
    const auto rb=second.act_on_shard_batch(wb,ShardAction::Erase,weather);
    CHECK(ra.result.outcome==Outcome::Accepted && rb.result.outcome==Outcome::Accepted);
    CHECK(ra.stats.eligible_cells==32 && rb.stats.eligible_cells==32);
    CHECK(ra.stats.changed_cells>0 && ra.stats.changed_cells<32 && ra.stats.changed_cells==rb.stats.changed_cells);
    const auto* sa=first.registry().find(a);const auto* sb=second.registry().find(b);
    CHECK(sa->payload_digest()==sb->payload_digest());
    CHECK(sa->geometry().shape_digest==sb->geometry().shape_digest);
    CHECK(owned_population(first,Material::RedBrick)==32 && owned_population(second,Material::RedBrick)==32);
    check_population_balance(first);check_population_balance(second);
    install_geometry(first);install_geometry(second);
    wa=batch_witnesses(first,a);
    const auto revision=sa->geometry().revision;
    auto ignition=first.act_on_shard_batch(wa,ShardAction::Ignite);
    CHECK(ignition.result.outcome==Outcome::Accepted && ignition.stats.changed_cells==32-ra.stats.removed_cells);
    CHECK(ignition.stats.removed_cells==0 && ignition.stats.geometry_rebuilds==0 && sa->geometry().revision==revision);
    const auto material_revision=sa->material_revision();
    wa=batch_witnesses(first,a);ignition=first.act_on_shard_batch(wa,ShardAction::Ignite);
    CHECK(ignition.result.outcome==Outcome::Accepted && ignition.stats.changed_cells==0 && ignition.stats.eligible_cells==0);
    CHECK(sa->material_revision()==material_revision);
    for (const auto& cell:wa) if (cell.expected.material==Material::Wood) {
        auto value=cell.expected;value.state_b=117;
        CHECK(CoordinatorTestAccess::registry(first).find(a)->set_cell(cell.cell,value,Role::Structural,first.world().completed_tick_index())==Outcome::Accepted);
        CHECK(first.ignite_shard(a,cell.cell).outcome==Outcome::Accepted);
        CHECK(sa->payload(cell.cell).state_b==117);
        break;
    }
    wa=batch_witnesses(first,a);ignition=first.act_on_shard_batch(wa,ShardAction::Ignite);
    CHECK(ignition.stats.changed_cells==0);check_population_balance(first);
}
void m4_world_batch_is_witnessed_deduplicated_and_owner_protected() {
    Coordinator coordinator(small_config());
    for (int x=30;x<38;++x) CHECK(coordinator.edit(x,40,{Material::Wood,37,0,402}).outcome==Outcome::Accepted);
    const auto witnesses=[&]() {
        std::vector<WorldEditTarget> targets;
        for (int x=30;x<38;++x) targets.push_back({x,40,coordinator.inspect_world(x,40),coordinator.world_witness(x,40)});
        targets.push_back(targets[0]);return targets;
    };
    auto targets=witnesses();const auto revision=coordinator.world_material_revision();
    auto result=coordinator.act_on_world_batch(coordinator.m4_owner_readback().session,coordinator.next_transaction(),revision+1,targets,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Stale && world_population(coordinator,Material::Wood)==8);
    targets=witnesses();targets.back().expected.state_b=1;
    result=coordinator.act_on_world_batch(coordinator.m4_owner_readback().session,coordinator.next_transaction(),revision,targets,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Stale && world_population(coordinator,Material::Wood)==8);
    targets=witnesses();
    result=coordinator.act_on_world_batch(coordinator.m4_owner_readback().session,coordinator.next_transaction(),revision,targets,ShardAction::Ignite);
    CHECK(result.result.outcome==Outcome::Accepted && result.stats.requested_cells==9 && result.stats.unique_cells==8 && result.stats.changed_cells==8);
    CHECK(result.stats.removed_cells==0 && result.stats.geometry_rebuilds==0);
    targets=witnesses();
    result=coordinator.act_on_world_batch(coordinator.m4_owner_readback().session,coordinator.next_transaction(),coordinator.world_material_revision(),targets,ShardAction::Ignite);
    CHECK(result.result.outcome==Outcome::Accepted && result.stats.changed_cells==0);
    CHECK(coordinator.inspect_world(30,40).state_b==240);
    auto burning=coordinator.inspect_world(30,40);burning.state_b=31;
    CHECK(coordinator.edit(30,40,burning).outcome==Outcome::Accepted);
    CHECK(coordinator.ignite(30,40).outcome==Outcome::Accepted && coordinator.inspect_world(30,40).state_b==31);
    targets=witnesses();
    result=coordinator.act_on_world_batch(coordinator.m4_owner_readback().session,coordinator.next_transaction(),coordinator.world_material_revision(),targets,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::Accepted && result.stats.removed_cells==8);
    CHECK(world_population(coordinator,Material::Wood)==0);check_population_balance(coordinator);

    const auto owner=batch_fixture(coordinator);
    if (!owner.id) return;
    CHECK(coordinator.edit(70,70,{Material::RedBrick,0,0,200}).outcome==Outcome::Accepted);
    targets={{70,70,coordinator.inspect_world(70,70),coordinator.world_witness(70,70)},
        {23,23,coordinator.inspect_world(23,23),coordinator.world_witness(23,23)}};
    result=coordinator.act_on_world_batch(coordinator.m4_owner_readback().session,coordinator.next_transaction(),coordinator.world_material_revision(),targets,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::DestinationUnavailable && result.stats.changed_cells==0);
    CHECK(coordinator.inspect_world(70,70).material==Material::RedBrick);
    CHECK(owned_population(coordinator,Material::Wood)==64);check_population_balance(coordinator);
    // Product carriers remain visibly owned even inside a true collider hole.
    // Deliberately seed hidden ordinary terrain via the test-only World seam
    // to prove the batch never falls through a visible, uncuttable carrier.
    auto hole=batch_witnesses(coordinator,owner);
    const auto bounds=coordinator.registry().find(owner)->bounds();
    std::erase_if(hole,[&](const auto& r) {
        const auto x=bounds.x+r.cell%bounds.width,y=bounds.y+r.cell/bounds.width;
        return x<22 || x>24 || y<22 || y>24;
    });
    CHECK(coordinator.act_on_shard_batch(hole,ShardAction::Erase).result.outcome==Outcome::Accepted);
    install_geometry(coordinator);
    const auto center=static_cast<std::uint32_t>((23-bounds.y)*bounds.width+23-bounds.x);
    auto* carrier=CoordinatorTestAccess::registry(coordinator).find(owner);
    CHECK(carrier->set_cell(center,{Material::Smoke,100,0,350},Role::Product,coordinator.world().completed_tick_index())==Outcome::Accepted);
    CHECK(!coordinator.world().transient_obstacle_at(23,23));
    CHECK(CoordinatorTestAccess::world(coordinator).set_cell_state(23,23,Material::RedBrick,0,0));
    targets={{23,23,coordinator.inspect_world(23,23),coordinator.world_witness(23,23)}};
    result=coordinator.act_on_world_batch(coordinator.m4_owner_readback().session,coordinator.next_transaction(),coordinator.world_material_revision(),targets,ShardAction::Erase);
    CHECK(result.result.outcome==Outcome::DestinationUnavailable && result.stats.changed_cells==0);
    CHECK(coordinator.inspect_world(23,23).material==Material::RedBrick);
}


void m4_matched_native_batch_performance() {
    using Clock=std::chrono::steady_clock;
    for (const int radius:{1,4,8,16,0}) for (int sample=0;sample<3;++sample) {
        Coordinator single(small_config()),batch(small_config());
        const auto prepare=[](Coordinator& coordinator) {
            bool authored=true;
            for (int y=16;y<64;++y) for (int x=24;x<72;++x)
                authored=coordinator.edit(x,y,{Material::Wood,37,0,402}).outcome==Outcome::Accepted && authored;
            CHECK(authored);
            const auto promoted=discover(coordinator);CHECK(promoted.outcome==Outcome::Accepted);
            if (promoted.outcome!=Outcome::Accepted) return Handle{};
            CHECK(activate(coordinator,promoted.shard));return promoted.shard;
        };
        const auto a=prepare(single),b=prepare(batch);
        if (!a.id || !b.id) return;
        const auto* sa=single.registry().find(a);const auto* sb=batch.registry().find(b);
        std::vector<std::uint32_t> cells;
        const auto bounds=sa->bounds();
        for (std::uint32_t at=0;at<sa->area();++at) if (sa->structural(at)) {
            const auto x=static_cast<int>(bounds.x+at%bounds.width),y=static_cast<int>(bounds.y+at/bounds.width);
            if (radius ? (x-48)*(x-48)+(y-40)*(y-40)<=radius*radius : x==48) cells.push_back(at);
        }
        const auto witness=[](Coordinator& coordinator,Handle handle,std::uint32_t at) {
            const auto* shard=coordinator.registry().find(handle);
            const auto proof=coordinator.m4_owner_readback();PoseSample pose;
            for (std::size_t index=0;index<proof.copied_count;++index)
                if (proof.bodies[index].shard==handle) pose=proof.bodies[index].pose;
            return ShardEditRequest{handle,coordinator.next_transaction(),pose.body_generation,
                shard->geometry().revision,pose.pose_serial,shard->material_revision(),at,
                shard->schedule(at).incarnation,shard->payload(at)};
        };
        const auto installed=[](Coordinator& coordinator,Handle handle) {
            const auto* shard=coordinator.registry().find(handle);const auto proof=coordinator.m4_owner_readback();
            for (std::size_t index=0;index<proof.copied_count;++index) if (proof.bodies[index].shard==handle) {
                const auto& body=proof.bodies[index];const auto& g=shard->geometry();
                return coordinator.acknowledge({handle,body.transaction,body.body_generation,shard->payload_digest(),
                    g.revision,g.mask_digest,g.shape_digest,AckKind::GeometryInstalled,{}}).outcome==Outcome::Accepted;
            }
            return false;
        };
        const auto a_revision=sa->geometry().revision,b_revision=sb->geometry().revision;
        bool single_ok=true;
        const auto single_start=Clock::now();
        for (const auto cell:cells) {
            single_ok=single.erase_shard(witness(single,a,cell)).outcome==Outcome::Accepted && single_ok;
            single_ok=installed(single,a) && single_ok;
        }
        const auto single_ns=std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-single_start).count();
        const auto batch_start=Clock::now();
        std::vector<ShardEditRequest> requests;requests.reserve(cells.size());
        for (const auto cell:cells) requests.push_back(witness(batch,b,cell));
        const auto receipt=batch.act_on_shard_batch(requests,ShardAction::Erase);
        const bool batch_ok=installed(batch,b);
        const auto batch_ns=std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now()-batch_start).count();
        CHECK(single_ok && batch_ok && receipt.result.outcome==Outcome::Accepted);
        CHECK(sa->payload_digest()==sb->payload_digest());
        CHECK(sa->geometry().mask_digest==sb->geometry().mask_digest);
        CHECK(sa->geometry().shape_digest==sb->geometry().shape_digest);
        CHECK(sa->geometry().mass.mass==sb->geometry().mass.mass);
        CHECK(sa->geometry().mass.com_x==sb->geometry().mass.com_x && sa->geometry().mass.com_y==sb->geometry().mass.com_y);
        CHECK(sa->geometry().mass.inertia==sb->geometry().mass.inertia);
        CHECK(sa->geometry().revision-a_revision==cells.size() && sb->geometry().revision-b_revision==1);
        CHECK(receipt.stats.removed_cells==cells.size() && receipt.stats.geometry_rebuilds==1);
        check_population_balance(single);check_population_balance(batch);
        std::printf("M4_BATCH_BENCH {\"radius\":%d,\"slice\":%s,\"sample\":%d,\"body_area\":%zu,\"initial_material_cells\":2304,\"removed_cells\":%zu,\"single_ns\":%lld,\"batch_ns\":%lld,\"single_geometry_rebuilds\":%llu,\"batch_geometry_rebuilds\":%u,\"batch_target_ns\":%llu,\"batch_mutation_ns\":%llu,\"batch_geometry_ns\":%llu,\"matched\":%s}\n",
            radius,radius ? "false" : "true",sample,sa->area(),cells.size(),
            static_cast<long long>(single_ns),static_cast<long long>(batch_ns),
            static_cast<unsigned long long>(sa->geometry().revision-a_revision),receipt.stats.geometry_rebuilds,
            static_cast<unsigned long long>(receipt.stats.target_ns),static_cast<unsigned long long>(receipt.stats.mutation_ns),
            static_cast<unsigned long long>(receipt.stats.geometry_ns),
            single_ok && batch_ok && sa->payload_digest()==sb->payload_digest() && sa->geometry().shape_digest==sb->geometry().shape_digest ? "true" : "false");
        std::fflush(stdout);
    }
}

#include "test_object_shard_microfragment.inc"
#include "test_object_shard_microfragment_cover.inc"
#include "test_object_shard_microfragment_split.inc"
#include "test_object_shard_renaissance.inc"
#include "test_object_shard_m5_dynamic.inc"
#include "test_object_shard_domain_cache.inc"
#include "test_object_shard_native_edit_with_micro.inc"
#include "test_object_shard_native_debris.inc"
#include "test_object_shard_zero_margin.inc"

int main() {
    m5_zero_margin_full_compact_projection_parity();
    m4_reabsorption_rejects_sub_epsilon_hidden_foreign_overlap();
    m5_completed_moving_parent_cuts_preserve_custody();
    m5_dry_domain_cache_preserves_refusals();
    for (int interruption=0;interruption<=4;++interruption)
        m5_native_edit_with_completed_compact(interruption);
    acid_wood_ownership_continuity();
    acid_grounded_missed_lane_retains_native_deadline();
    acid_attached_owner_cuts_and_fragment_handoff();
    lava_wood_ownership_continuity();
    simultaneous_lava_and_acid_preserve_owner_transactions();
    acid_contact_scan_preserves_row_major_source_debits();
    lava_observation_fences_and_inert_controls();
    acid_opportunity_slots_are_one_shot_and_generation_fenced();
    m4_matched_native_batch_performance();
    m4_mainline_wave_pool_and_structural_edits_share_one_owner();
    m4_batch_world_generation_preflight_is_nonwrapping();
    m4_batch_fragment_capacity_retains_inventory_and_recovers();
    m4_batch_witness_atomicity_and_material_accounting();
    m4_batch_weathering_and_ignition_are_deterministic();
    m4_world_batch_is_witnessed_deduplicated_and_owner_protected();
    small_low_inertia_fragment_accepts_bounded_actual_segment();
    m4_sparse_overlap_scratch_matches_dense_pockets_and_refused_plans();
    m5_protected_motion_claim_contact_is_recoverable_and_generation_safe();
    m5_ordered_dense_claim_membership();
    m5_live_claim_chain_contact_preserves_custody_and_reciprocal_response();
    m5_contact_claim_order_follows_the_physical_sweep();
    m5_live_claim_swept_frontier_ignores_raster_id_order();
    m5_earliest_owner_precedes_an_ambiguous_later_pair();
    m5_live_claim_swept_pass_through_has_conservative_frontier();
    m5_relocation_never_crosses_a_foreign_full_body();
    m5_opt_in_contact_arrest_resolves_packed_jam();
    m5_contact_arrest_cascades_a_follower_without_overlap();
    m5_contact_arrest_capacity_refusal_rolls_back();
    m5_contact_arrest_requires_proven_support();
    m5_contact_arrest_rewinds_a_compact_owner();
    m5_support_reaction_sidecar();
    m5_shared_wedge_excitation();
    m5_shared_wedge_resting_partner();
    m5_supported_rest_certificates();
    m5_supported_rest_identity();
    m5_supported_rest_post_validation_rollback();
    m5_supported_rest_movable_support_with_delivery();
    m5_supported_rest_delivery_transition();
    m5_supported_rest_deliver_preflight();
    m5_supported_rest_awake_refusal_rollback();
    m5_rubble_pair_coupling();
    m5_rubble_chain_alignment();
    m5_rubble_slide_arrest();
    m5_rubble_coupling_refusals();
    m5_contact_admission_thresholds_are_bounded();
    m5_extreme_solver_velocity_refuses_before_quantization();
    m5_compact_swept_claim_response_retains_exact_frontier();
    m5_multiple_coherent_contacts_commit_one_complete_claim_batch();
    m5_oblique_obstruction_frontier_has_unilateral_cardinal_chain_response();
    m4_reabsorption_scratch_cannot_change_later_material_displacement();
    m4_attached_displacement_crosses_original_mixed_pool_with_exact_inventory();
    m4_displacement_radius_and_work_refuse_before_any_material_move();
    deep_liquid_rises_when_a_sunk_body_shifts();
    two_sweeps_retry_the_same_mixed_placement();
    displacement_block_stops_a_sealed_owner_and_nothing_else();
    displacement_block_leaves_free_owners_moving_and_carries_followers();
    displacement_block_bounds_its_search_and_repeats_exactly();
    displacement_block_covers_the_region_edge_the_envelope_and_the_probe_budget();
    m4_dense_refusal_boundary_is_repeatable_and_conservative();
    m4_dense_displacement_reuses_vacated_cells_within_the_same_budget();
    m4_constraint_keeps_actual_excursion_contacts_and_closes_capacity_failure();
    m4_sequential_constraints_keep_exact_responsible_body_and_one_history();
    m4_vacancy_pool_keeps_the_exact_radius_boundary();
    m4_sparse_occupancy_matches_legacy_and_reuse_requires_fresh_witnesses();
    m4_conservative_contact_keeps_native_terrain_live();
    layered_blast_retains_load_paths();
    m5_witnessed_world_support_withdrawal_preserves_ordinary_custody();
    m4_retained_native_terrain_edits_keep_projected_custody();
    m4_native_hard_retirement_preserves_stationary_edit_custody();
    member_comes_loose_under_a_standing_actor();
    settled_piece_is_laid_at_any_angle_and_wakes_when_undermined();
    crumbs_on_nothing_are_loose_parts();
    a_brim_full_vessel_moves_only_if_it_may_vent();
    large_pieces_fall_alike_on_one_worker_and_many();
    a_still_piece_lets_water_rest();
    a_still_piece_still_burns();
    older_maps_keep_their_fixed_materials();
    a_long_search_is_shared_out();
    a_search_that_costs_too_much_ends();
    what_burns_too_fast_bursts();
    unattached_growth_falls_and_rooted_growth_stays();
    crushed_stone_slumps_and_built_stone_stands();
    a_falling_chamber_keeps_its_liquid();
    workers_draw_the_same_mask();
    only_a_scrap_crumbles_and_every_cell_is_booked();
    a_blast_breaks_what_is_already_loose();
    shards_too_small_for_a_body_go_at_once();
    crushed_floor_becomes_rubble_between_its_neighbours();
    drawn_cells_are_exactly_the_overlapped_ones();
    overdue_split_waits_while_losses_share_a_shape();
    last_joint_interrupts_coalesced_geometry();
    m4_reabsorption_release_refusal_keeps_accepted_edit_custody();
    m4_returned_inventory_resumes_exact_ordinary_world_chemistry();
    m4_fragmentation_does_not_launder_invalid_sand_entry();
    m4_settled_reabsorption_preserves_world_and_waits_for_physical_retirement();
    m4_attached_replacement_destroys_coordinator_before_world();
    m4_fragmentation_is_exact_staged_and_conserves_rigid_velocity();
    m4_rooted_mixed_architecture_keeps_severed_wall_caps_and_atomic_masks();
    m4_sixteen_attached_owners_preserve_seventeenth_inventory();
    m5_full_roster_reference_hold_preserves_inventory();
    m5_microfragment_single_slot_custody();
    m5_microfragment_alternate_cover_is_exact_and_compatible();
    m5_microfragment_split_custody();
    m5_renaissance_roster_retirement_and_continuing_cut();
    m5_renaissance_roster_retirement_and_continuing_cut(1./1024.);
    m5_native_debris_translation_preserves_exact_custody();
    m5_native_debris_state_and_material_refusals();
    m5_partial_native_prefix_custody_and_forward_completion();
    m5_partial_native_prefix_refuses_mutation();
    m4_attached_owner_one_world_native_material_and_mask();
    m4_composed_transient_collision_is_atomic();
    m4_same_world_promotion_and_exact_motion();
    foreground_release_uses_one_physical_reservation();
    m4_cancel_does_not_consume_world_and_replacement_fences();
    m4_exclusive_mutable_capacity_refuses_fourth_real_owner();
    m4_partial_physics_commit_is_still_exclusive_material();
    finite_coordinate_configuration();
    ordinary_support_loss_and_exact_capture();
    state_temperature_and_aba_refuse();
    pending_event_and_malformed_receipts();
    installed_receipts_and_chemistry_fence();
    cancellation_reset_and_old_control();
    capacities_epoch_wrap_and_three_owners();
    pose_refusal_keeps_pose_and_mask_coherent();
    disjoint_shapes_can_share_a_raster_cell();
    sparse_mask_keeps_overlapping_owners();
    partial_chunk_strain_and_still_mask();
    one_mutation_discovers_every_disconnected_component();
    burning_world_capture_continues_while_sleeping_and_moving();
    blocked_product_lifetime_and_draining_inventory();
    chemistry_perforates_geometry_beyond_eight_shapes();
    authentic_fire_output_world_smoke_and_receipt_retirement();
    real_falling_sand_ingress_aba_and_destroyed_pocket();
    wide_rotated_pocket_admits_real_falling_sand();
    overlap_relocation_cannot_create_a_pocket_entry_witness();
    side_entry_refusal_cannot_be_laundered_by_a_stationary_pose();
    segmented_motion_preserves_invalid_pocket_entry_until_semantic_ingress();
    refused_motion_preserves_existing_invalid_entry_history();
    injected_ingress_history_capacity_keeps_inventory_and_reset_live();
    zero_automatic_budget_cannot_bypass_history_through_public_ingress();
    exhausted_transfer_budget_still_records_later_body_entry_history();
    historical_water_exposure_survives_geometry_and_rejects_replacement();
    exposure_capacity_refuses_without_partial_pose_or_clock();
    two_shards_contend_for_one_real_output_destination();
    three_independent_burning_owners();
    population_accounting_covers_world_ticks_edits_transfers_and_resets();
    std::printf("ObjectShard coordinator: %llu checks, %llu failures\n",
        static_cast<unsigned long long>(checks), static_cast<unsigned long long>(failures));
    return failures == 0 ? 0 : 1;
}
