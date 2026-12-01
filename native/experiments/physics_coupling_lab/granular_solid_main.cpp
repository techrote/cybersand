#include "granular_solid.hpp"

#include <chrono>
#include <iomanip>
#include <iostream>
#include <memory>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
using namespace cybersand::coupling_lab::granular;
using Clock = std::chrono::steady_clock;
constexpr RectI64 domain{0, 0, 128, 96};
std::uint64_t checks = 0, failures = 0, cases = 0;

void check(bool value, const char* description) {
    ++checks;
    if (!value) {
        ++failures;
        std::cout << "{\"type\":\"check_failure\",\"lane\":\"granular_solid\",\"message\":\""
                  << description << "\"}\n";
        throw std::runtime_error(description);
    }
}
bool close(double a, double b, double tolerance = 1e-9) { return std::abs(a - b) <= tolerance; }
template<class Function> void test(const char* name, Function&& function) {
    ++cases;
    const auto previous_failures = failures, previous_checks = checks;
    try { function(); }
    catch (const std::exception& error) {
        if (failures == previous_failures) {
            ++failures;
            std::cout << "{\"type\":\"exception\",\"lane\":\"granular_solid\",\"case\":\""
                      << name << "\",\"message\":\"" << error.what() << "\"}\n";
        }
    }
    std::cout << "{\"type\":\"case\",\"lane\":\"granular_solid\",\"case\":\"" << name
              << "\",\"checks\":" << checks - previous_checks << ",\"pass\":"
              << (previous_failures == failures ? "true" : "false") << "}\n";
}
std::unique_ptr<World> fixture(bool walls = true) {
    WorldConfig config;
    config.chunk_size = 64;
    config.initial_chunk_reserve = 4;
    config.maximum_chunk_count = 32;
    config.worker_threads = 1;
    auto world = std::make_unique<World>(config);
    world->reserve_region(domain);
    world->reserve_temperature_region(domain);
    world->set_simulation_region(domain);
    world->configure_transient_obstacles(domain, true);
    if (walls) {
        for (std::int64_t x = 0; x < domain.width; ++x) {
            world->set(x, 0, Material::Wall); world->set(x, domain.height - 1, Material::Wall);
        }
        for (std::int64_t y = 1; y + 1 < domain.height; ++y) {
            world->set(0, y, Material::Wall); world->set(domain.width - 1, y, Material::Wall);
        }
    }
    return world;
}
void fill(World& world, RectI64 rectangle, Material material) {
    for (auto y = rectangle.y; y < rectangle.y + rectangle.height; ++y)
        for (auto x = rectangle.x; x < rectangle.x + rectangle.width; ++x) world.set(x, y, material);
}
std::uint64_t amount(const World& world, Material material) {
    std::uint64_t result = 0;
    for (std::int64_t y = 0; y < domain.height; ++y)
        for (std::int64_t x = 0; x < domain.width; ++x)
            result += world.stored_material(x, y) == material;
    return result;
}
// Coordinates intentionally do not contribute to this unordered inventory.
// Exact tuples are independently checked in the representation fixture.
std::uint64_t payload_sum(const World& world, Material material) {
    std::uint64_t result = 0;
    for (std::int64_t y = 0; y < domain.height; ++y) for (std::int64_t x = 0; x < domain.width; ++x)
        if (world.stored_material(x, y) == material) {
            const auto tuple = static_cast<std::uint64_t>(world.stored_state_a(x, y)) |
                (static_cast<std::uint64_t>(world.stored_state_b(x, y)) << 16U) |
                (static_cast<std::uint64_t>(static_cast<std::uint16_t>(world.stored_temperature(x, y))) << 24U);
            result += tuple * 1099511628211ULL;
        }
    return result;
}
void frame(const char* specimen, const World& world, const Body& body, std::uint32_t tick) {
    std::cout << "{\"type\":\"frame\",\"lane\":\"granular_solid\",\"case\":\"" << specimen
              << "\",\"tick\":" << tick << ",\"width\":128,\"height\":96,\"body\":{\"x\":"
              << body.center.x << ",\"y\":" << body.center.y << ",\"half_x\":" << body.half.x
              << ",\"half_y\":" << body.half.y << ",\"angle\":" << body.angle << "},\"rle\":[";
    auto previous = world.stored_material(0, 0);
    std::uint32_t run = 0;
    bool first = true;
    auto flush = [&] {
        if (!first) std::cout << ',';
        std::cout << '[' << static_cast<unsigned>(previous) << ',' << run << ']'; first = false;
    };
    for (std::int64_t y = 0; y < domain.height; ++y) for (std::int64_t x = 0; x < domain.width; ++x) {
        const auto material = world.stored_material(x, y);
        if (material != previous) { flush(); run = 0; previous = material; }
        ++run;
    }
    flush(); std::cout << "]}\n";
}

void support_and_excavation() {
    auto world = fixture();
    fill(*world, {1, 50, 126, 45}, Material::Sand);
    Body body; body.center = {64.0, 46.0}; body.half = {32.0, 4.0};
    for (const auto n : {8U, 16U, 32U, 64U}) {
        const auto observation = support(*world, body, n, 0, 0);
        check(observation.status == Status::Ok && observation.hits == n, "flat packed bed has complete support");
        check(observation.packing_calls == n, "one known-depth packing witness per probe");
    }
    const auto before = amount(*world, Material::Sand);
    fill(*world, {31, 50, 66, 8}, Material::Empty);
    const auto observation = support(*world, body, 16, 0, 2);
    check(observation.hits == 0, "excavation removes support on the next query without cache");
    check(before - amount(*world, Material::Sand) == 528, "excavation books its explicit cell sink");
    std::cout << "{\"type\":\"observation\",\"lane\":\"granular_solid\",\"case\":\"excavation\","
              << "\"support_before\":1,\"support_after\":" << observation.fraction
              << ",\"explicit_removed_cells\":528,\"packing_calls\":" << observation.packing_calls << "}\n";
}
void support_domains_and_negative_alias() {
    Body body; body.center = {64.0, 46.0}; body.half = {32.0, 4.0};
    auto hard = fixture(); fill(*hard, {1, 50, 126, 45}, Material::Wall);
    check(support(*hard, body).hits == 0, "hard terrain is excluded from granular support owner");
    auto liquid = fixture(); fill(*liquid, {1, 50, 126, 45}, Material::Water);
    check(support(*liquid, body).hits == 0, "Water is not granular load bearing");
    auto film = fixture(); fill(*film, {1, 50, 126, 1}, Material::Sand);
    check(support(*film, body).hits == 0, "single loose granular film is not packed support");
    auto pillar = fixture(); fill(*pillar, {64, 50, 3, 45}, Material::Sand);
    const auto sparse = support(*pillar, body, 8, 0, 0), dense = support(*pillar, body, 64, 0, 0);
    check(sparse.hits == 0 && dense.hits > 0, "retained counterexample: sparse quadrature misses thin support");
    std::cout << "{\"type\":\"negative_result\",\"lane\":\"granular_solid\",\"case\":\"sparse_support_alias\","
              << "\"sparse_probes\":8,\"sparse_hits\":" << sparse.hits << ",\"dense_probes\":64,\"dense_hits\":"
              << dense.hits << ",\"conclusion\":\"Fixed sparse probes cannot certify absence of narrow support\"}\n";
    auto island = fixture(); fill(*island, {32, 50, 64, 4}, Material::Sand);
    const auto initial = support(*island, body, 16, 0, 0);
    for (int i = 0; i < 12; ++i) (void)island->tick();
    const auto falling = support(*island, body, 16, 0, 0);
    check(initial.hits > 0 && falling.hits == 0, "retained counterexample: local packing is not grounded connectivity");
    std::cout << "{\"type\":\"negative_result\",\"lane\":\"granular_solid\",\"case\":\"floating_packed_island\","
              << "\"initial_hits\":" << initial.hits << ",\"after_12_ticks_hits\":" << falling.hits
              << ",\"conclusion\":\"Current native packing witness is local and must stay fresh\"}\n";
    auto rotated = fixture(); fill(*rotated, {1, 50, 126, 45}, Material::Sand);
    body.center.y = 46.0; body.half.x = 12.0; body.angle = 0.25;
    const auto rotation = support(*rotated, body, 16, 4, 4);
    check(rotation.status == Status::Ok && rotation.hits > 0, "rotated lower silhouette produces bounded native observations");
    check(rotation.packing_calls <= 16 * 9, "rotated support stencil budget enforced");
}
void displacement_accounting_and_path() {
    auto world = fixture();
    fill(*world, {20, 48, 25, 8}, Material::Sand);
    for (int i = 0; i < 32; ++i) {
        const auto x = 28 + i % 8, y = 48 + i / 8;
        (void)world->set_cell_state(x, y, Material::Sand, static_cast<std::uint16_t>(i + 1), 3);
        world->set_temperature(x, y, static_cast<std::int16_t>(300 + i));
    }
    const auto count = amount(*world, Material::Sand), inventory = payload_sum(*world, Material::Sand);
    Body body; body.center = {32, 48}; body.half = {4, 4};
    const auto mask = footprint(body, body, domain, false);
    check(mask.status == Status::Ok && install(*world, mask), "install independent occupancy over stored grains");
    const auto result = displace(*world, body, mask, domain);
    check(result.moved > 0, "penetrating body causes actual native granular relocation");
    check(result.sources == result.moved + result.unresolved + result.deferred, "every encountered grain has explicit displacement outcome");
    check(amount(*world, Material::Sand) == count, "displacement preserves exact granular quantity");
    check(payload_sum(*world, Material::Sand) == inventory, "displacement preserves state and temperature inventory");
    check(result.destination_tests <= 32 * 32 && result.path_cell_reads <= 32 * 32 * 16,
          "candidate and path work are bounded independently of world area");
    std::cout << "{\"type\":\"observation\",\"lane\":\"granular_solid\",\"case\":\"body_enters_sand\","
              << "\"sources\":" << result.sources << ",\"moved\":" << result.moved << ",\"unresolved\":" << result.unresolved
              << ",\"deferred\":" << result.deferred << ",\"destination_tests\":" << result.destination_tests
              << ",\"path_reads\":" << result.path_cell_reads << ",\"material_delta\":0}\n";
    frame("body_enters_sand", *world, body, 0);
    world->clear_transient_obstacles();
    fill(*world, {40, 10, 1, 60}, Material::Wall);
    Displacement path_metrics;
    check(!legal_path(*world, {39, 30}, {41, 30}, 1, domain, path_metrics), "ejection path cannot cross a one-cell hard wall");
    check(world->set_transient_obstacle(48, 30, 2), "foreign body witness installed");
    check(!legal_path(*world, {47, 30}, {49, 30}, 1, domain, path_metrics), "ejection path cannot cross foreign occupancy");
    auto trapped = fixture(); fill(*trapped, {1, 1, 126, 94}, Material::Sand);
    body.center = {64, 48}; const auto trapped_mask = footprint(body, body, domain, false);
    check(install(*trapped, trapped_mask), "trapped body occupancy installed");
    const auto trapped_count = amount(*trapped, Material::Sand);
    const auto full = displace(*trapped, body, trapped_mask, domain, 1);
    check(full.sources == 64 && full.moved == 0 && full.unresolved == 1 && full.deferred == 63,
          "no destination and exhausted source budget retain payload explicitly");
    check(amount(*trapped, Material::Sand) == trapped_count, "buried body does not erase sand to recover room");
    std::cout << "{\"type\":\"observation\",\"lane\":\"granular_solid\",\"case\":\"burial_capacity\","
              << "\"moved\":0,\"unresolved\":1,\"deferred\":63,\"material_delta\":0}\n";
}
void sweeps_and_refusal() {
    auto world = fixture(); fill(*world, {28, 10, 1, 50}, Material::Wall);
    Body before; before.center = {16, 30}; before.half = {2, 2};
    auto after = before; after.center.x = 40;
    const auto endpoint = footprint(before, after, domain, false);
    const auto swept = footprint(before, after, domain, true);
    auto hard_hits = [&](const Footprint& plan) {
        std::size_t count = 0;
        for (std::size_t i = 0; i < plan.count; ++i)
            count += MaterialRules::is_hard_surface(world->stored_material(plan.cells[i].x, plan.cells[i].y));
        return count;
    };
    check(endpoint.status == Status::Ok && swept.status == Status::Ok, "finite endpoint and swept local footprints admitted");
    check(hard_hits(endpoint) == 0 && hard_hits(swept) > 0, "retained endpoint tunnelling negative and swept terrain witness");
    const auto refused = footprint(before, after, domain, true, 16);
    check(refused.status == Status::Capacity && refused.count == 0, "swept capacity refuses before publishing partial footprint");
    auto fast = before; fast.center.x = 100;
    check(footprint(before, fast, domain, true).status == Status::TooFast, "motion beyond finite sample budget is explicit refusal");
    before.center = {64, 32}; before.half = {6, 2}; after = before; after.angle = 0.5 * std::acos(-1.0);
    const auto rotating = footprint(before, after, domain, true);
    check(rotating.status == Status::Ok && rotating.samples > 1 && rotating.count > 48,
          "rotational travel contributes to swept coverage and work");
    after.generation = 2;
    check(footprint(before, after, domain, true).status == Status::Invalid, "sweep cannot join different body generations");
    Body tiny; tiny.center={64,32}; tiny.half={0.5,0.5}; tiny.angle=0.25*std::acos(-1.0);
    check(footprint(tiny,tiny,domain,false).status==Status::NoCoverage,
          "tiny rotated fragment with no covered cell centre is explicitly refused");
    std::cout << "{\"type\":\"negative_result\",\"lane\":\"granular_solid\",\"case\":\"tiny_fragment_raster_gap\","
              << "\"shape_area\":1,\"covered_cell_centres\":0,\"angle_degrees\":45,\"outcome\":\"no_coverage_refusal\"}\n";
    std::cout << "{\"type\":\"observation\",\"lane\":\"granular_solid\",\"case\":\"fast_thin_contact\","
              << "\"endpoint_hard_hits\":" << hard_hits(endpoint) << ",\"swept_hard_hits\":" << hard_hits(swept)
              << ",\"swept_samples\":" << swept.samples << ",\"affected_cells\":" << swept.count
              << ",\"geometry_tests\":" << swept.geometry_tests << ",\"over_budget\":\"refused\","
              << "\"qualification\":\"native occupancy witness; no Rapier CCD claim\"}\n";
}

struct Trajectory {
    Body body;
    std::vector<double> y;
    std::uint64_t moved = 0, unresolved = 0, deferred = 0, support_queries = 0;
    double coupling_us = 0.0, world_tick_us = 0.0, friction_impulse = 0.0;
    std::uint32_t completed = 0;
};
Trajectory drive(World& world, Body body, const char* specimen, std::uint32_t ticks,
                 std::uint32_t phase_offset = 0, bool emit_frames = true, bool contact_band = true) {
    Trajectory result; result.body = body;
    constexpr double dt = 1.0 / 60.0, gravity = 92.0;
    for (std::uint32_t step = 0; step < ticks; ++step) {
        const auto before = body;
        body.velocity.y += gravity * dt;
        body.center = body.center + body.velocity * dt;
        if (body.center.y + body.half.y >= 90 || body.center.x - body.half.x <= 2 ||
            body.center.x + body.half.x >= 125) break;
        const auto coupling_start = Clock::now();
        const auto contact = support(world, body, 16, 2, contact_band ? 1U : 0U);
        result.support_queries += contact.packing_calls;
        const bool gap_admitted = !contact_band || contact.mean_surface_y <= body.center.y + body.half.y + 0.5;
        if (contact.hits && gap_admitted && body.velocity.y > 0.0) {
            const auto gravity_impulse = gravity * dt * body.mass;
            const auto yielding = gravity_impulse + std::max(0.0, body.velocity.y - gravity * dt) * body.mass * 0.18;
            const auto capacity = std::min(20.0, contact.represented_width * contact.fraction * 2.0);
            const auto impulse = std::min({body.velocity.y * body.mass, yielding, capacity});
            if (body.velocity.y <= 4.0)
                body.center.y -= std::min(0.5, std::max(0.0, body.center.y - before.center.y) * 0.99);
            body.velocity.y -= impulse / body.mass;
            const auto friction = std::min(std::abs(body.velocity.x) * body.mass, impulse * 0.35);
            if (body.velocity.x) body.velocity.x -= std::copysign(friction / body.mass, body.velocity.x);
            result.friction_impulse += friction;
        }
        world.clear_transient_obstacles();
        const auto mask = footprint(body, body, domain, false);
        check(mask.status == Status::Ok && install(world, mask), "scalar host sample has complete bounded occupancy");
        const auto displacements = displace(world, body, mask, domain);
        result.moved += displacements.moved; result.unresolved += displacements.unresolved;
        result.deferred += displacements.deferred;
        result.coupling_us += std::chrono::duration<double, std::micro>(Clock::now() - coupling_start).count();
        const auto tick_start = Clock::now(); (void)world.tick();
        result.world_tick_us += std::chrono::duration<double, std::micro>(Clock::now() - tick_start).count();
        result.y.push_back(body.center.y); ++result.completed;
        if (step % 30 == 0 || step + 1 == ticks) {
            std::cout << "{\"type\":\"trace\",\"lane\":\"granular_solid\",\"case\":\"" << specimen
                      << "\",\"tick\":" << step + phase_offset << ",\"x\":" << body.center.x << ",\"y\":" << body.center.y
                      << ",\"vx\":" << body.velocity.x << ",\"vy\":" << body.velocity.y
                      << ",\"support_fraction\":" << contact.fraction << ",\"moved_cumulative\":" << result.moved
                      << ",\"unresolved_cumulative\":" << result.unresolved << "}\n";
        }
    }
    result.body = body;
    if (emit_frames) frame(specimen, world, body, phase_offset + result.completed);
    return result;
}
void dynamics_and_friction() {
    Body body; body.center = {45, 42}; body.half = {8, 4}; body.mass = 1.5; body.velocity.x = 8;
    auto point_only = fixture(); fill(*point_only, {1, 50, 126, 45}, Material::Sand);
    const auto original_amount = amount(*point_only, Material::Sand);
    const auto rejected = drive(*point_only, body, "point_only_rejected", 180, 0, true, false);
    check(rejected.body.center.y > 56, "retained negative: point-only support loses the external contact row");
    check(amount(*point_only, Material::Sand) == original_amount, "failed support candidate still preserves material quantity");
    std::cout << "{\"type\":\"negative_result\",\"lane\":\"granular_solid\",\"case\":\"point_only_support\","
              << "\"final_y\":" << rejected.body.center.y << ",\"nominal_rest_y\":46,\"late_sink_cells\":" << rejected.body.center.y - 46
              << ",\"conclusion\":\"Sampling only floor(bottom) loses the immediately external occupancy row; candidate rejected\"}\n";
    auto light = fixture(); fill(*light, {1, 50, 126, 45}, Material::Sand);
    const auto initial_count = amount(*light, Material::Sand);
    frame("light_ground_contact", *light, body, 0);
    const auto standing = drive(*light, body, "light_ground_contact", 180);
    check(standing.completed == 180 && std::isfinite(standing.body.center.y), "light proxy finishes stable finite trajectory");
    check(standing.body.center.y < 56, "ordinary load does not traverse the entire packed bed");
    check(amount(*light, Material::Sand) == initial_count, "ordinary support and deformation conserve all Sand");
    check(standing.friction_impulse > 0.0 && std::abs(standing.body.velocity.x) < 1.0,
          "bounded contact impulse creates observable friction-like deceleration");
    const auto window = std::min<std::size_t>(60, standing.y.size());
    const auto first = standing.y.end() - static_cast<std::ptrdiff_t>(window);
    const auto [low, high] = std::minmax_element(first, standing.y.end());
    const auto jitter = *high - *low;
    std::cout << "{\"type\":\"observation\",\"lane\":\"granular_solid\",\"case\":\"light_ground_contact\","
              << "\"backend\":\"scalar host integrator plus real native World\",\"ticks\":" << standing.completed
              << ",\"final_y\":" << standing.body.center.y << ",\"late_y_peak_to_peak_cells\":" << jitter
              << ",\"friction_impulse\":" << standing.friction_impulse << ",\"moved\":" << standing.moved
              << ",\"unresolved\":" << standing.unresolved << ",\"coupling_mean_us\":" << standing.coupling_us / standing.completed
              << ",\"world_tick_mean_us\":" << standing.world_tick_us / standing.completed << ",\"material_delta\":0}\n";
    light->clear_transient_obstacles();
    const auto old_count = amount(*light, Material::Sand);
    const auto start_x = static_cast<std::int64_t>(std::floor(standing.body.center.x - body.half.x - 2));
    const auto start_y = static_cast<std::int64_t>(std::floor(standing.body.center.y + body.half.y - 2));
    fill(*light, {start_x, start_y, 20, 30}, Material::Empty);
    const auto removed = old_count - amount(*light, Material::Sand);
    const auto released = drive(*light, standing.body, "excavation_release", 45, 180);
    check(released.body.center.y > standing.body.center.y + 5, "excavation releases supported body into downward motion");
    check(amount(*light, Material::Sand) + removed == initial_count, "excavation is the only granular sink");
    auto heavy = fixture(); fill(*heavy, {1, 50, 126, 45}, Material::Sand);
    body.mass = 18.0; body.velocity.x = 14;
    const auto tracked = drive(*heavy, body, "heavy_ground_proxy", 120);
    check(tracked.body.center.y > standing.body.center.y + 5, "over-capacity heavy load yields more deeply than ordinary load");
    check(tracked.moved > 0 || tracked.unresolved > 0, "heavy proxy produces actual deformation or explicit unresolved material");
    check(amount(*heavy, Material::Sand) == initial_count, "heavy traversal retains full material quantity");
    std::cout << "{\"type\":\"observation\",\"lane\":\"granular_solid\",\"case\":\"heavy_ground_proxy\","
              << "\"backend\":\"scalar host integrator plus real native World\",\"ticks\":" << tracked.completed
              << ",\"final_y\":" << tracked.body.center.y << ",\"moved\":" << tracked.moved
              << ",\"unresolved\":" << tracked.unresolved << ",\"deferred\":" << tracked.deferred
              << ",\"coupling_mean_us\":" << tracked.coupling_us / tracked.completed
              << ",\"world_tick_mean_us\":" << tracked.world_tick_us / tracked.completed
              << ",\"material_delta\":0,\"stop_policy\":\"finite lab window before hard floor; no fabricated hard contact\"}\n";
}

void representation_transition() {
    auto world = fixture();
    std::array<Pixel, 32> source{};
    for (std::size_t i = 0; i < source.size(); ++i) {
        source[i] = {20 + static_cast<std::int64_t>(i % 8), 20 + static_cast<std::int64_t>(i / 8)};
        const auto p = source[i];
        (void)world->set_cell_state(p.x, p.y, Material::Wood, static_cast<std::uint16_t>(i + 1),
                                   static_cast<std::uint8_t>(i % 8));
        world->set_temperature(p.x, p.y, static_cast<std::int16_t>(300 + i));
    }
    const auto inventory = payload_sum(*world, Material::Wood);
    Aggregate aggregate;
    check(promote(*world, source, domain, aggregate, 1001) == Status::Ok, "one-time native payload promotion admitted");
    check(amount(*world, Material::Wood) == 0 && aggregate.live && aggregate.count == 32,
          "cell authority transfers once with no duplicate material in World");
    check(close(aggregate.body.center.x, 24) && close(aggregate.body.center.y, 22), "aggregate COM reconstructed from membership");
    for (auto p : source)
        check(world->stored_temperature(p.x, p.y) == 200, "promoted thermal payload is not duplicated at its old empty source");
    for (std::size_t i = 0; i < aggregate.count; ++i)
        check(aggregate.members[i].origin_identity == 1001 && aggregate.members[i].member == i + 1,
              "member provenance survives outside cell authority");
    aggregate.body.center = {64, 40}; aggregate.body.angle = 0.5 * std::acos(-1.0);
    aggregate.body.velocity = {7, -3}; aggregate.body.angular_velocity = 0.4;
    const auto original = aggregate;
    std::array<bool, 32> loose{};
    for (std::size_t i = 0; i < loose.size(); ++i) loose[i] = i % 8 < 2;
    const auto blocked_position = world_position(aggregate, aggregate.members[0]);
    const Pixel blocked{static_cast<std::int64_t>(std::floor(blocked_position.x)),
                        static_cast<std::int64_t>(std::floor(blocked_position.y))};
    world->set(blocked.x, blocked.y, Material::Wall);
    const auto failed = release(*world, aggregate, 1001, 1, loose, domain, 1002, true);
    check(failed.status == Status::Blocked && aggregate.count == 32 && amount(*world, Material::Wood) == 0,
          "occupied debris destination refuses whole preflight without duplicate or missing members");
    world->set(blocked.x, blocked.y, Material::Empty);
    check(release(*world, aggregate, 1001, 1, loose, domain, 1002, false).status == Status::MotionPolicy,
          "moving aggregate cannot silently discard momentum into ordinary cells");
    const auto result = release(*world, aggregate, 1001, 1, loose, domain, 1002, true);
    check(result.status == Status::Ok && result.released == 8 && result.retained == 24,
          "damage partitions only the selected corner into cellular debris");
    check(aggregate.live && aggregate.body.identity == 1002 && aggregate.body.generation == 2,
          "damaged coherent child has fresh identity");
    check(amount(*world, Material::Wood) + aggregate.count == 32, "partial fracture preserves complete quantity ledger");
    const auto momentum_error = length(result.before.momentum - result.after.momentum - result.explicitly_discarded_motion.momentum);
    const auto angular_error = std::abs(result.before.angular_momentum - result.after.angular_momentum - result.explicitly_discarded_motion.angular_momentum);
    const auto energy_error = std::abs(result.before.energy - result.after.energy - result.explicitly_discarded_motion.energy);
    check(momentum_error < 1e-9 && angular_error < 1e-8 && energy_error < 1e-9,
          "COM shift preserves retained kinematics and explicitly accounts discarded debris motion");
    check(result.maximum_position_error < 1e-9, "quarter-turn rigid transform lands on exact pixel centres");
    std::array<bool, 32> seen{};
    for (std::size_t i = 0; i < result.released; ++i) {
        const auto member_index = static_cast<std::size_t>(result.released_members[i] - 1);
        check(member_index < seen.size() && !seen[member_index], "released provenance has no duplicated member");
        seen[member_index] = true;
        const auto target = result.destinations[i]; const auto& payload = original.members[member_index];
        check(world->stored_material(target.x, target.y) == payload.material &&
              world->stored_state_a(target.x, target.y) == payload.state_a &&
              world->stored_state_b(target.x, target.y) == payload.state_b &&
              world->stored_temperature(target.x, target.y) == payload.temperature,
              "debris returns exact admitted material, state and temperature");
    }
    for (std::size_t i = 0; i < aggregate.count; ++i) {
        const auto member_index = static_cast<std::size_t>(aggregate.members[i].member - 1);
        check(member_index < seen.size() && !seen[member_index], "coherent and cellular partitions are disjoint");
        seen[member_index] = true;
        const auto expected_velocity = member_velocity(original, original.members[member_index]);
        check(length(member_velocity(aggregate, aggregate.members[i]) - expected_velocity) < 1e-10,
              "surviving material points keep rigid-body velocity across COM shift");
    }
    check(std::all_of(seen.begin(), seen.end(), [](bool present) { return present; }), "all original material identities accounted exactly once");
    std::array<bool, 256> all_loose{}; all_loose.fill(true);
    check(release(*world, aggregate, 1001, 1, std::span<const bool>(all_loose.data(), aggregate.count), domain, 0, true).status == Status::Stale,
          "retired parent handle cannot release its child a second time");
    const auto final = release(*world, aggregate, 1002, 2, std::span<const bool>(all_loose.data(), aggregate.count), domain, 0, true);
    check(final.status == Status::Ok && !aggregate.live && final.released == 24, "remaining coherent body can return through an explicit final transition");
    check(amount(*world, Material::Wood) == 32 && payload_sum(*world, Material::Wood) == inventory,
          "closed cells-body-damaged-body-cells loop restores exact payload inventory");
    std::cout << "{\"type\":\"observation\",\"lane\":\"granular_solid\",\"case\":\"representation_cycle\","
              << "\"initial_cells\":32,\"promoted_members\":32,\"first_debris\":8,\"coherent_child\":24,\"final_cells\":32,"
              << "\"retired_parent\":1001,\"child\":1002,\"quantity_delta\":0,\"momentum_accounting_error\":" << momentum_error
              << ",\"angular_momentum_accounting_error\":" << angular_error << ",\"energy_accounting_error\":" << energy_error
              << ",\"first_release_discarded_px\":" << result.explicitly_discarded_motion.momentum.x
              << ",\"first_release_discarded_py\":" << result.explicitly_discarded_motion.momentum.y
              << ",\"first_release_discarded_energy\":" << result.explicitly_discarded_motion.energy
              << ",\"maximum_position_error\":" << result.maximum_position_error
              << ",\"policy\":\"ordinary cells carry no rigid velocity; losses are explicit receipts, not physical conservation\"}\n";
    Body final_pose = original.body; frame("representation_cycle", *world, final_pose, 1);
}
void transition_refusals() {
    auto world = fixture(); world->set(20, 20, Material::Wood);
    Aggregate aggregate;
    const std::array<Pixel, 2> duplicate{{{20,20},{20,20}}};
    check(promote(*world, duplicate, domain, aggregate, 2001) == Status::Invalid &&
          world->stored_material(20,20) == Material::Wood, "duplicate membership cannot double-count a source cell");
    std::array<Pixel, 257> oversized{};
    check(promote(*world, oversized, domain, aggregate, 2001) == Status::Capacity && !aggregate.live,
          "transition capacity refusal preserves the old representation");
    world->set(20,20,Material::Water);
    const std::array<Pixel, 1> water{{{20,20}}};
    check(promote(*world, water, domain, aggregate, 2001) == Status::Blocked &&
          world->stored_material(20,20) == Material::Water, "unmodelled liquid payload sidecars refuse promotion");
    world->set(20,20,Material::Empty);
    std::array<Pixel,4> square{{{20,20},{21,20},{20,21},{21,21}}};
    for (auto p : square) world->set(p.x,p.y,Material::Wood);
    check(promote(*world,square,domain,aggregate,2002)==Status::Ok,"small rotation fixture promoted");
    aggregate.body.center={64,40}; aggregate.body.angle=0.25*std::acos(-1.0);
    const std::array<bool,4> loose{{true,true,true,true}};
    const auto collision=release(*world,aggregate,2002,1,loose,domain,0,true);
    check(collision.status==Status::Blocked && aggregate.live && aggregate.count==4 && amount(*world,Material::Wood)==0,
          "rotated raster collision refuses rather than merging two material identities into one pixel");
    std::cout << "{\"type\":\"negative_result\",\"lane\":\"granular_solid\",\"case\":\"rotated_debris_alias\","
              << "\"angle_degrees\":45,\"members\":4,\"outcome\":\"blocked_before_writes\","
              << "\"conclusion\":\"Nearest-cell rasterization is not injective; relocation or retained body ownership is required\"}\n";
    std::array<bool,4> one_loose{{false,true,false,false}};
    check(release(*world,aggregate,2002,1,one_loose,domain,2003,true).status==Status::Blocked,
          "debris cannot occupy a grid square overlapping retained coherent member geometry");
    WorldConfig warmer_config; warmer_config.ambient_temperature=500;
    World warmer(warmer_config); warmer.reserve_region(domain); warmer.reserve_temperature_region(domain);
    warmer.configure_transient_obstacles(domain,true); warmer.set(20,20,Material::Wood);
    warmer.set_temperature(20,20,900);
    Aggregate warm_aggregate;
    check(promote(warmer,water,domain,warm_aggregate,2004)==Status::Ok &&
          warmer.stored_temperature(20,20)==500 && warm_aggregate.members[0].temperature==900,
          "promotion uses actual World ambient and retains original body thermal payload");
    auto lineage=fixture(false);
    for (auto p:square) lineage->set(p.x,p.y,Material::Wood);
    Aggregate ancestor;
    check(promote(*lineage,square,domain,ancestor,3001)==Status::Ok,"lineage source promotion");
    const std::array<bool,4> split_one{{true,false,false,false}};
    check(release(*lineage,ancestor,3001,1,split_one,domain,3002,true).status==Status::Ok &&
          ancestor.body.generation==2,"first child advances generation");
    const std::array<bool,3> split_two{{true,false,false}};
    check(release(*lineage,ancestor,3002,2,split_two,domain,3001,true).status==Status::Ok &&
          ancestor.body.generation==3,"ancestor identity reuse cannot reuse ancestor generation");
    const std::array<bool,2> split_final{{true,false}};
    check(release(*lineage,ancestor,3001,1,split_final,domain,3003,true).status==Status::Stale,
          "ancestor handle remains retired after identity reuse");
    ancestor.body.generation=std::numeric_limits<std::uint64_t>::max();
    const auto count_before_exhaustion=amount(*lineage,Material::Wood);
    check(release(*lineage,ancestor,3001,ancestor.body.generation,split_final,domain,3003,true).status==Status::Exhausted &&
          ancestor.count==2 && amount(*lineage,Material::Wood)==count_before_exhaustion &&
          ancestor.body.generation==std::numeric_limits<std::uint64_t>::max(),
          "generation exhaustion refuses before writes and never wraps");
    auto long_world=fixture(false); const std::array<Pixel,2> long_source{{{20,20},{300,20}}};
    for (auto p:long_source) long_world->set(p.x,p.y,Material::Wood);
    Aggregate oversized_body;
    check(promote(*long_world,long_source,{0,0,1024,96},oversized_body,4001)==Status::Invalid &&
          !oversized_body.live && long_world->stored_material(20,20)==Material::Wood &&
          long_world->stored_material(300,20)==Material::Wood,
          "invalid derived aggregate extent refuses before source erasure");
    auto unbalanced=fixture(false); const std::array<Pixel,4> broad{{{0,20},{1,20},{126,20},{127,20}}};
    for (auto p:broad) unbalanced->set(p.x,p.y,Material::Wood);
    Aggregate edge_parent;
    check(promote(*unbalanced,broad,domain,edge_parent,4002)==Status::Ok,
          "admissible broad parent created for child COM test");
    const std::array<bool,4> offcentre_loss{{false,true,false,false}};
    check(release(*unbalanced,edge_parent,4002,1,offcentre_loss,domain,4003,true).status==Status::Invalid &&
          edge_parent.count==4 && edge_parent.body.identity==4002 &&
          unbalanced->stored_material(1,20)==Material::Empty && amount(*unbalanced,Material::Wood)==0,
          "invalid derived child extent refuses before debris writes or ownership transfer");
}

struct CrashReceipt {
    Status status = Status::Invalid;
    bool contact = false;
    std::uint32_t endpoint_hits = 0, swept_hits = 0, sweep_samples = 0;
    std::uint64_t affected_cells = 0, contact_search_reads = 0;
    double first_contact_fraction = 0.0, collision_energy_dissipated = 0.0;
    Vec requested_arrest{}, admitted_impulse{}, unapplied_request{}, wall_reaction{}, contact_point{};
    Mechanics incoming{}, after_impulse{};
    ReleaseReceipt transition{};
};

// A single finite ballistic/impact experiment. The normal is admitted only for
// this fixture's exposed vertical wall and positive horizontal approach. This
// is an authored collision/damage law, not a production rigid solver.
CrashReceipt crash_once(World& world, Aggregate& body, double dt, std::uint32_t interval_limit) {
    CrashReceipt out;
    if (!body.live || !admitted(body.body) || dt <= 0.0 || dt > 0.1 ||
        body.body.velocity.x <= 0.0 || body.body.velocity.y != 0.0 ||
        body.body.angle != 0.0 || body.body.angular_velocity != 0.0) return out;
    const auto initial = body.body;
    auto predicted = initial; predicted.center = initial.center + initial.velocity * dt;
    const auto sweep = footprint(initial, predicted, domain, true, Footprint::capacity, interval_limit);
    out.status = sweep.status;
    if (sweep.status != Status::Ok) return out;
    out.sweep_samples = sweep.samples; out.affected_cells = sweep.count;
    const auto count_hard = [&](const Footprint& plan, bool contact_search = false) {
        std::uint32_t hits = 0;
        for (std::size_t i = 0; i < plan.count; ++i) {
            if (contact_search) ++out.contact_search_reads;
            const auto p = plan.cells[i];
            hits += MaterialRules::is_hard_surface(world.stored_material(p.x, p.y));
        }
        return hits;
    };
    out.endpoint_hits = count_hard(footprint(initial, predicted, domain, false));
    out.swept_hits = count_hard(sweep);
    if (out.swept_hits == 0) { body.body = predicted; return out; }
    Body last_clear = initial, contact_pose = initial;
    bool found = false;
    for (std::uint32_t i = 0; i < sweep.samples; ++i) {
        const double t = sweep.samples == 1 ? 1.0 : static_cast<double>(i) / (sweep.samples - 1);
        auto candidate = initial;
        candidate.center = initial.center * (1.0 - t) + predicted.center * t;
        const auto local = footprint(candidate, candidate, domain, false);
        if (local.status != Status::Ok) { out.status = local.status; return out; }
        if (count_hard(local, true) != 0) {
            if (i == 0) { out.status = Status::Blocked; return out; }
            contact_pose = candidate; out.first_contact_fraction = t; found = true; break;
        }
        last_clear = candidate;
    }
    if (!found) { out.status = Status::Invalid; return out; }
    const auto contact_mask = footprint(contact_pose, contact_pose, domain, false);
    std::uint32_t face_count = 0;
    for (std::size_t i = 0; i < contact_mask.count; ++i) {
        const auto p = contact_mask.cells[i];
        if (!MaterialRules::is_hard_surface(world.stored_material(p.x, p.y))) continue;
        if (MaterialRules::is_hard_surface(world.stored_material(p.x - 1, p.y))) {
            out.status = Status::Invalid; return out;
        }
        out.contact_point = out.contact_point + Vec{static_cast<double>(p.x), static_cast<double>(p.y) + 0.5};
        ++face_count;
    }
    if (face_count == 0) { out.status = Status::Invalid; return out; }
    out.contact_point = out.contact_point / face_count;
    out.contact = true;
    // Last-clear placement is a declared <=1-cell sampling uncertainty, not an
    // exact TOI or a claim that the capped impulse completely arrests the body.
    body.body = last_clear;
    out.incoming = mechanics(body);
    out.requested_arrest = {-body.body.mass * body.body.velocity.x, 0};
    constexpr double impulse_budget = 5120.0, energy_per_debris_unit = 500000.0;
    out.admitted_impulse = {std::max(-impulse_budget, out.requested_arrest.x), 0};
    out.unapplied_request = out.requested_arrest - out.admitted_impulse;
    out.wall_reaction = out.admitted_impulse * -1.0;
    body.body.velocity = body.body.velocity + out.admitted_impulse / body.body.mass;
    out.after_impulse = mechanics(body);
    out.collision_energy_dissipated = out.incoming.energy - out.after_impulse.energy;
    const auto damage = std::min<std::size_t>({8, body.count - 1,
        static_cast<std::size_t>(std::max(0.0, std::floor(out.collision_energy_dissipated / energy_per_debris_unit)))});
    if (damage == 0) return out;
    std::array<std::size_t, Aggregate::capacity> order{};
    for (std::size_t i = 0; i < body.count; ++i) order[i] = i;
    std::sort(order.begin(), order.begin() + static_cast<std::ptrdiff_t>(body.count), [&](std::size_t a, std::size_t b) {
        const auto ax = body.members[a].local.x, bx = body.members[b].local.x;
        return ax != bx ? ax > bx : a < b;
    });
    std::array<bool, Aggregate::capacity> loose{};
    for (std::size_t i = 0; i < damage; ++i) loose[order[i]] = true;
    out.transition = release(world, body, initial.identity, initial.generation,
        std::span<const bool>(loose.data(), body.count), domain, 5002, true);
    out.status = out.transition.status;
    return out;
}

void connected_high_speed_impact() {
    auto prepare = [](World& world, Aggregate& aggregate, bool wall) {
        std::array<Pixel,32> source{};
        for (std::size_t i=0;i<source.size();++i) {
            source[i]={20+static_cast<std::int64_t>(i%8),20+static_cast<std::int64_t>(i/8)};
            const auto p=source[i];
            (void)world.set_cell_state(p.x,p.y,Material::Wood,static_cast<std::uint16_t>(i+1),
                                        static_cast<std::uint8_t>(i%8));
            world.set_temperature(p.x,p.y,static_cast<std::int16_t>(300+i));
        }
        check(promote(world,source,domain,aggregate,5001)==Status::Ok,"ballistic structure promotion");
        aggregate.body.center={40,40}; aggregate.body.velocity={1440,0};
        if (wall) fill(world,{64,28,1,28},Material::SteelPlate);
        (void)world.tick();
    };
    constexpr double dt=1.0/30.0;
    auto empty=fixture(); Aggregate control; prepare(*empty,control,false);
    const auto no_contact=crash_once(*empty,control,dt,64);
    check(no_contact.status==Status::Ok && !no_contact.contact && no_contact.swept_hits==0 &&
          control.count==32 && control.body.identity==5001 && control.body.generation==1 &&
          close(control.body.center.x,88) && amount(*empty,Material::Wood)==0,
          "same fast motion without native obstacle cannot trigger damage or material release");
    auto world=fixture(); Aggregate body; prepare(*world,body,true);
    const auto old_hash=world->content_hash(); const auto old_pose=body.body;
    const auto insufficient=crash_once(*world,body,dt,8);
    check(insufficient.status==Status::TooFast && !insufficient.contact && body.count==32 &&
          body.body.identity==old_pose.identity && body.body.generation==old_pose.generation &&
          close(body.body.center.x,old_pose.center.x) && close(body.body.velocity.x,old_pose.velocity.x) &&
          world->content_hash()==old_hash,"insufficient sweep budget refuses before body motion or cell writes");
    frame("high_speed_impact_before",*world,body.body,0);
    const auto start=Clock::now(); const auto impact=crash_once(*world,body,dt,64);
    const auto coupling_us=std::chrono::duration<double,std::micro>(Clock::now()-start).count();
    check(impact.status==Status::Ok && impact.contact && impact.endpoint_hits==0 && impact.swept_hits>0,
          "actual native thin-wall sweep contact triggers the connected impact specimen");
    check(impact.transition.released==8 && body.count==24 && body.body.identity==5002 &&
          body.body.generation==2 && amount(*world,Material::Wood)==8,
          "contact-driven finite damage releases only front members and retains one coherent child");
    check(amount(*world,Material::Wood)+body.count==32 && amount(*world,Material::SteelPlate)==28,
          "connected crash preserves source material and native obstacle quantity");
    const auto after=mechanics(body);
    const auto p_error=length(impact.incoming.momentum-after.momentum-
        impact.transition.explicitly_discarded_motion.momentum-impact.wall_reaction);
    const auto angular_error=std::abs(impact.incoming.angular_momentum-after.angular_momentum-
        impact.transition.explicitly_discarded_motion.angular_momentum-cross(impact.contact_point,impact.wall_reaction));
    const auto energy_error=std::abs(impact.incoming.energy-after.energy-
        impact.transition.explicitly_discarded_motion.energy-impact.collision_energy_dissipated);
    check(p_error<1e-8 && angular_error<1e-7 && energy_error<1e-6,
          "crash ledger closes across retained body, explicit debris motion loss and fixed obstacle reservoir");
    check(close(impact.requested_arrest.x,impact.admitted_impulse.x+impact.unapplied_request.x),
          "requested arrest beyond impulse capacity is explicitly unapplied rather than silently absorbed");
    std::array<bool,32> seen{};
    for(std::size_t i=0;i<body.count;++i) {
        const auto id=static_cast<std::size_t>(body.members[i].member-1);
        check(id<seen.size() && !seen[id] && body.members[i].origin_identity==5001,
              "surviving crash members retain distinct source provenance"); seen[id]=true;
    }
    for(std::size_t i=0;i<impact.transition.released;++i) {
        const auto id=static_cast<std::size_t>(impact.transition.released_members[i]-1);
        const auto target=impact.transition.destinations[i];
        check(id<seen.size() && !seen[id] && world->stored_material(target.x,target.y)==Material::Wood &&
              world->stored_state_a(target.x,target.y)==id+1 && world->stored_state_b(target.x,target.y)==id%8 &&
              world->stored_temperature(target.x,target.y)==300+static_cast<std::int16_t>(id),
              "crash debris has exact source identity and stored payload"); seen[id]=true;
    }
    check(std::all_of(seen.begin(),seen.end(),[](bool value){return value;}),"crash membership partitions source exactly once");
    std::cout << "{\"type\":\"observation\",\"lane\":\"granular_solid\",\"case\":\"connected_high_speed_impact\","
              << "\"backend\":\"ballistic scalar host plus real native World obstacle\",\"speed_cells_s\":1440,\"dt\":"<<dt
              << ",\"travel_cells\":48,\"endpoint_hard_hits\":"<<impact.endpoint_hits<<",\"swept_hard_hits\":"<<impact.swept_hits
              << ",\"sweep_samples\":"<<impact.sweep_samples<<",\"affected_cells\":"<<impact.affected_cells
              << ",\"contact_search_reads\":"<<impact.contact_search_reads<<",\"first_contact_fraction\":"<<impact.first_contact_fraction
              << ",\"requested_impulse_x\":"<<impact.requested_arrest.x<<",\"admitted_impulse_x\":"<<impact.admitted_impulse.x
              << ",\"unapplied_requested_impulse_x\":"<<impact.unapplied_request.x<<",\"fixed_wall_reaction_x\":"<<impact.wall_reaction.x
              << ",\"collision_energy_dissipated\":"<<impact.collision_energy_dissipated<<",\"energy_per_debris_unit\":500000,\"maximum_damage_units\":8"
              << ",\"source_cells\":32,\"cellular_debris\":8,\"coherent_members\":24,\"quantity_delta\":0"
              << ",\"retired_identity\":5001,\"child_identity\":5002,\"child_generation\":2,\"retained_vx\":"<<body.body.velocity.x
              << ",\"debris_discarded_px\":"<<impact.transition.explicitly_discarded_motion.momentum.x
              << ",\"debris_discarded_energy\":"<<impact.transition.explicitly_discarded_motion.energy
              << ",\"momentum_accounting_error\":"<<p_error<<",\"angular_momentum_accounting_error\":"<<angular_error
              << ",\"energy_accounting_error\":"<<energy_error<<",\"coupling_us\":"<<coupling_us
              << ",\"policy\":\"declared finite impact/damage law; fixed obstacle reservoir; no Rapier or exact TOI claim\"}\n";
    frame("high_speed_impact_after",*world,body.body,1);
}

double percentile(std::vector<double> samples, double q) {
    std::sort(samples.begin(), samples.end());
    return samples[std::min(samples.size() - 1, static_cast<std::size_t>(q * static_cast<double>(samples.size() - 1)))];
}
void benchmarks() {
    auto world=fixture(); fill(*world,{1,50,126,45},Material::Sand);
    Body body; body.center={64,46}; body.half={32,4};
    std::uint64_t checksum=0;
    for(const auto probes:{8U,16U,32U,64U}) {
        std::vector<double> batches;
        for(int batch=0;batch<9;++batch) {
            const auto start=Clock::now();
            for(int iteration=0;iteration<512;++iteration) checksum+=support(*world,body,probes,2,2).hits;
            batches.push_back(std::chrono::duration<double,std::micro>(Clock::now()-start).count()/512.0);
        }
        const auto witness=support(*world,body,probes,2,2);
        std::cout<<"{\"type\":\"benchmark\",\"lane\":\"granular_solid\",\"case\":\"support_quadrature\",\"probes_per_body\":"<<probes
                 <<",\"packing_calls\":"<<witness.packing_calls<<",\"maximum_internal_material_reads\":"<<witness.packing_calls*11U
                 <<",\"median_us\":"<<percentile(batches,0.5)<<",\"p95_us\":"<<percentile(batches,0.95)
                 <<",\"batch_count\":9,\"calls_per_batch\":512,\"timing_scope\":\"native support query only; no World tick, mask, fixture or rigid step\"}\n";
    }
    for(const auto distance:{0.0,8.0,24.0}) {
        auto after=body; body.half={4,4}; after.half=body.half; after.center.x+=distance;
        std::vector<double> batches;
        for(int batch=0;batch<9;++batch) {
            const auto start=Clock::now();
            for(int iteration=0;iteration<256;++iteration) checksum+=footprint(body,after,domain,true).count;
            batches.push_back(std::chrono::duration<double,std::micro>(Clock::now()-start).count()/256.0);
        }
        const auto plan=footprint(body,after,domain,true);
        std::cout<<"{\"type\":\"benchmark\",\"lane\":\"granular_solid\",\"case\":\"local_swept_occupancy\",\"travel_cells\":"<<distance
                 <<",\"samples\":"<<plan.samples<<",\"affected_cells\":"<<plan.count<<",\"geometry_tests\":"<<plan.geometry_tests
                 <<",\"median_us\":"<<percentile(batches,0.5)<<",\"p95_us\":"<<percentile(batches,0.95)
                 <<",\"timing_scope\":\"local footprint planning only; no World mutation or rigid step\"}\n";
    }
    std::vector<double> displacement_times;
    Displacement last;
    for(int repeat=0;repeat<32;++repeat) {
        auto local=fixture(); fill(*local,{20,48,25,8},Material::Sand);
        Body intruder; intruder.center={32,48}; intruder.half={4,4};
        const auto plan=footprint(intruder,intruder,domain,false);
        check(install(*local,plan),"displacement benchmark occupancy installed");
        const auto start=Clock::now(); last=displace(*local,intruder,plan,domain);
        displacement_times.push_back(std::chrono::duration<double,std::micro>(Clock::now()-start).count());
        checksum+=last.moved;
    }
    std::cout<<"{\"type\":\"benchmark\",\"lane\":\"granular_solid\",\"case\":\"conservative_displacement\",\"samples\":32,\"sources\":"<<last.sources
             <<",\"moved\":"<<last.moved<<",\"unresolved\":"<<last.unresolved<<",\"destination_tests\":"<<last.destination_tests
             <<",\"path_reads\":"<<last.path_cell_reads<<",\"median_us\":"<<percentile(displacement_times,0.5)
             <<",\"p95_us\":"<<percentile(displacement_times,0.95)
             <<",\"timing_scope\":\"native material relocation, lookup and wake work; setup and World ticks excluded\"}\n";
    check(checksum>0,"benchmark results consumed");
}
} // namespace

int main() {
    std::cout<<std::setprecision(12);
    std::cout<<"{\"type\":\"identity\",\"lane\":\"granular_solid\",\"schema\":\"physics-coupling-lab-001-v1\","
             <<"\"native_world\":true,\"rapier_executed\":false,\"world_size\":[128,96],\"worker_threads\":1,"
             <<"\"units\":\"cells, seconds, declared laboratory mass/impulse units\",\"disposition\":\"Research/Draft-HOLD\"}\n";
    test("support_and_excavation",support_and_excavation);
    test("support_domains_and_retained_negatives",support_domains_and_negative_alias);
    test("native_displacement_and_burial",displacement_accounting_and_path);
    test("swept_contact_and_budgets",sweeps_and_refusal);
    test("ground_proxy_dynamics",dynamics_and_friction);
    test("representation_transition",representation_transition);
    test("transition_refusals",transition_refusals);
    test("connected_high_speed_impact",connected_high_speed_impact);
    test("cost_measurements",benchmarks);
    std::cout<<"{\"type\":\"summary\",\"lane\":\"granular_solid\",\"cases\":"<<cases<<",\"checks\":"<<checks
             <<",\"failures\":"<<failures<<",\"pass\":"<<(failures==0?"true":"false")<<"}\n";
    return failures==0?0:1;
}
