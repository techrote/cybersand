#include "fluid_coupling.hpp"
#include "cybersand/world.hpp"

#include <chrono>
#include <cstdlib>
#include <iomanip>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>

namespace {
using namespace cybersand;
namespace fluid = cybersand::coupling_lab::fluids;
std::uint32_t checks = 0;
void require(bool ok, const char* message) {
    ++checks;
    if (!ok) throw std::runtime_error(message);
}
bool near(double a, double b, double epsilon = 1e-9) { return std::abs(a - b) <= epsilon; }

struct NativeReader {
    const World& world;
    bool stored = true;
    bool mask_blocks = false;
    fluid::Cell operator()(std::int64_t x, std::int64_t y) const {
        const auto material = world.stored_material(x, y);
        return {material == Material::Water ?
            static_cast<std::uint64_t>(stored ? world.stored_state_a(x, y) : world.liquid_mass(x, y)) : 0,
            world.config().water_experiment_policy.maximum(),
            MaterialRules::is_hard_surface(material) || (mask_blocks && world.transient_obstacle_at(x, y) != 0),
            x < 0 || x >= 128 || y < 0 || y >= 96};
    }
};
void fill(World& world, RectI64 r, Material material) {
    for (std::int64_t y = r.y; y < r.y + r.height; ++y)
        for (std::int64_t x = r.x; x < r.x + r.width; ++x) world.set(x, y, material);
}
std::uint64_t quantity(const World& world) {
    const auto q = world.quantity_ledger();
    return q.water_visible + q.water_overfill + q.water_ballistic;
}
void basin(World& world) {
    world.reserve_region({0, 0, 128, 96});
    world.configure_transient_obstacles({0, 0, 128, 96}, true);
    fill(world, {0, 80, 128, 1}, Material::Wall);
    fill(world, {0, 0, 1, 80}, Material::Wall);
    fill(world, {127, 0, 1, 80}, Material::Wall);
    fill(world, {1, 32, 126, 48}, Material::Water);
}

// Only Current/FreeMass transactions are admitted. Public serialized-owner
// writes record ExternalEdit; the lab container balances that explicit boundary.
bool admitted_container_family(const World& world) {
    const auto assignment = world.liquid_solver_policy().assignment(static_cast<std::uint16_t>(Material::Water));
    return assignment && assignment->family == LiquidSolverFamily::FreeMassV1 &&
        !world.wave_flow_enabled() && !world.ballistic_water_enabled() &&
        world.config().water_experiment_policy.maximum() == 255;
}
fluid::Transfer ingress(World& world, fluid::Container& container, std::int64_t x,
                        std::int64_t y, std::uint64_t budget, bool supported = true) {
    if (!supported || !admitted_container_family(world)) return {fluid::TransferStatus::Unsupported, 0};
    if (world.stored_material(x, y) != Material::Water || world.transient_obstacle_at(x, y) != 0)
        return {fluid::TransferStatus::Invalid, 0};
    const auto before = world.stored_state_a(x, y);
    auto transfer = container.plan_ingress(before, budget, supported);
    if (transfer.status == fluid::TransferStatus::Applied) {
        const auto after = static_cast<std::uint16_t>(before - transfer.quantity);
        if (!world.set_cell_state(x, y, Material::Water, after, world.stored_state_b(x, y)))
            return {fluid::TransferStatus::Invalid, 0};
        container.commit_ingress(transfer);
    }
    return transfer;
}
fluid::Transfer release(World& world, fluid::Container& container, std::int64_t x,
                        std::int64_t y, std::uint64_t budget, bool supported = true) {
    if (!supported || !admitted_container_family(world)) return {fluid::TransferStatus::Unsupported, 0};
    const auto material = world.stored_material(x, y);
    if ((material != Material::Water && material != Material::Empty) || world.transient_obstacle_at(x, y) != 0)
        return {fluid::TransferStatus::Invalid, 0};
    const auto before = material == Material::Water ? world.stored_state_a(x, y) : 0;
    auto transfer = container.plan_release(255U - before, budget, supported);
    if (transfer.status == fluid::TransferStatus::Applied) {
        const auto after = static_cast<std::uint16_t>(before + transfer.quantity);
        if (!world.set_cell_state(x, y, Material::Water, after, 0)) return {fluid::TransferStatus::Invalid, 0};
        container.commit_release(transfer);
    }
    return transfer;
}

void native_overlap_and_surface() {
    World world; basin(world);
    fluid::Body body; body.center = {48, 33}; body.half = {8, 4}; body.mass = 64;
    const auto initial_q = quantity(world);
    const auto surface_before = fluid::exterior_surface(body, NativeReader{world, true, true});
    require(surface_before.status == fluid::SurfaceStatus::Wet, "native exterior surface refused");
    require(near(surface_before.height0, 32) && near(surface_before.height1, 32), "native surface height");
    const auto geometric_before = fluid::clip_envelope(body, surface_before);
    require(near(geometric_before.area, 80), "clipped displaced area");
    require(near(fluid::interior_occupancy(body, 8, NativeReader{world}).area, 80), "interior before displacement");
    for (int y = 29; y < 37; ++y)
        for (int x = 40; x < 56; ++x) require(world.set_transient_obstacle(x, y, 1), "mask admission");
    require(fluid::interior_occupancy(body, 8, NativeReader{world, false}).area == 0, "liquid_mass hides masked Water");
    require(near(fluid::interior_occupancy(body, 8, NativeReader{world, true}).area, 80), "stored Water under mask");
    require(quantity(world) == initial_q, "mask changed Water quantity");
    std::uint32_t moved = 0;
    // Controlled relocation into a collection pocket is an accounting witness,
    // not a physical ejection-path/tunnelling model. It clears the hull footprint.
    for (int y = 32; y < 37; ++y) {
        for (int x = 40; x < 56; ++x) {
            const auto dx = 80 + static_cast<int>(moved % 16), dy = 10 + static_cast<int>(moved / 16);
            require(world.relocate_stored_cell(x, y, dx, dy), "controlled displacement refused"); ++moved;
        }
    }
    const auto surface_after = fluid::exterior_surface(body, NativeReader{world, true, true});
    const auto geometric_after = fluid::clip_envelope(body, surface_after);
    const auto occupied_after = fluid::interior_occupancy(body, 8, NativeReader{world});
    require(occupied_after.area == 0, "negative control interior remained wet");
    require(near(geometric_after.area, geometric_before.area), "external immersion depended on interior overlap");
    require(quantity(world) == initial_q, "controlled displacement lost Water");
    require(world.water_quantity({0, 0, 128, 96}) == initial_q, "authority scan disagrees with ledger");
    for (int tick = 0; tick < 24; ++tick) { (void)world.tick(); require(quantity(world) == initial_q, "native Water quantity drift"); }
    std::cout << "{\"fixture\":\"native_displacement_vs_immersion\",\"surface_reads\":" << surface_after.cell_reads
        << ",\"interior_probes\":64,\"affected_cells\":" << moved * 2 << ",\"moved_water_units\":" << moved * 255
        << ",\"quantity_residual\":0,\"naive_area_after\":" << occupied_after.area
        << ",\"external_area_after\":" << geometric_after.area << ",\"native_ticks\":24,\"rigid_solver\":\"none\"}\n";
}

void geometry_and_refusals() {
    fluid::Body body; body.center = {48, 32}; body.half = {8, 4}; body.mass = 64;
    auto flat = [](std::int64_t, std::int64_t y) { return fluid::Cell{y >= 32 ? 255U : 0U}; };
    const auto surface = fluid::exterior_surface(body, flat);
    require(surface.status == fluid::SurfaceStatus::Wet && surface.cell_reads <= 128, "bounded flat surface");
    for (int i = 0; i < 100; ++i) {
        body.angle = i * 0.031;
        const auto immersed = fluid::clip_envelope(body, fluid::exterior_surface(body, flat));
        require(immersed.accepted && near(immersed.area, 64, 1e-8), "rotating half-submerged area");
    }
    body.angle = 0;
    auto partial = [](std::int64_t, std::int64_t y) { return fluid::Cell{y == 32 ? 128U : y > 32 ? 255U : 0U}; };
    const auto partial_surface = fluid::exterior_surface(body, partial);
    require(near(partial_surface.height0, 33.0 - 128.0 / 255), "partial top cell geometry");
    require(near(fluid::clip_envelope(body, partial_surface).area, 16 * (36 - partial_surface.height0)), "partial immersion area");
    auto overfill = [](std::int64_t, std::int64_t) { return fluid::Cell{1020}; };
    require(near(fluid::interior_occupancy(body, 8, overfill).area, 128), "overfill multiplied displaced volume");
    const auto deep = fluid::exterior_surface(body, overfill);
    require(deep.status == fluid::SurfaceStatus::MissingDryBoundary, "deep surface inference must refuse");
    require(!fluid::fluid_wrench(body, deep).accepted, "unknown surface became force");
    auto disconnected = [](std::int64_t, std::int64_t y) { return fluid::Cell{y >= 32 && y != 34 ? 255U : 0U}; };
    require(fluid::exterior_surface(body, disconnected).status == fluid::SurfaceStatus::FragmentedColumn, "falling/fragmented column refusal");
    auto walls = [](std::int64_t, std::int64_t) { return fluid::Cell{0, 255, true}; };
    require(fluid::exterior_surface(body, walls).status == fluid::SurfaceStatus::BlockedColumn, "blocked probe refusal");
    auto dry = [](std::int64_t, std::int64_t) { return fluid::Cell{}; };
    require(fluid::fluid_wrench(body, fluid::exterior_surface(body, dry)).immersed_area == 0, "dry response");
    body.half.y = 30;
    require(fluid::exterior_surface(body, flat).status == fluid::SurfaceStatus::ReadBudget, "oversize scan refusal");
    body.half.y = 4; body.center.y = std::numeric_limits<double>::quiet_NaN();
    require(!fluid::fluid_wrench(body, surface).accepted, "nonfinite body refusal");
    std::cout << "{\"fixture\":\"fluid_geometry_and_refusals\",\"rotated_half_area_cases\":100,"
                 "\"max_native_reads_per_observation\":128,\"maximum_envelope_vertices\":8,\"quantity_writes\":0}\n";
}

void current_and_drag() {
    fluid::Body body; body.center = {48, 32}; body.half = {8, 4}; body.mass = 64;
    fluid::Surface surface{fluid::SurfaceStatus::Wet, 0, 128, 32, 32};
    surface.current = {4, 0}; surface.current_known = true;
    require(fluid::fluid_wrench(body, surface).impulse.x > 0, "current must push downstream");
    surface.current_known = false;
    require(fluid::fluid_wrench(body, surface).impulse.x == 0, "unknown current invented");
    body.velocity = {10, 0};
    fluid::ForceConfig config; config.gravity = 0; config.drag = 10000; config.dt = 0.25;
    const auto drag = fluid::fluid_wrench(body, surface, config);
    const auto next = body.velocity + drag.impulse * (1.0 / body.mass);
    require(drag.drag_clamped && next.x >= -1e-12, "drag reversal");
    require(fluid::dot(next, next) <= fluid::dot(body.velocity, body.velocity), "drag added energy");
    body.velocity = {}; body.angular_velocity = 2;
    require(fluid::fluid_wrench(body, surface, config).angular_impulse < 0, "off-centre drag must oppose spin");
    body.center.y = 48;
    config.drag_subdivisions = 1;
    const auto centroid_control = fluid::fluid_wrench(body, surface, config);
    require(centroid_control.angular_impulse == 0, "centroid-only negative control changed");
    config.drag_subdivisions = 2;
    const auto distributed = fluid::fluid_wrench(body, surface, config);
    require(distributed.drag_sites == 4 && distributed.angular_impulse < 0,
            "four drag sites must damp fully submerged spin");
    require(body.angular_velocity + distributed.angular_impulse / body.inertia() >= -1e-12,
            "aggregate rotational drag overshot reversal");
    fluid::ForceConfig accuracy; accuracy.gravity = 0; accuracy.drag = 3;
    const double exact_angular = -accuracy.drag * body.angular_velocity *
        (4 * body.half.x * body.half.y) * (body.half.x * body.half.x + body.half.y * body.half.y) / 3 * accuracy.dt;
    accuracy.drag_subdivisions = 1;
    const auto one_site = fluid::fluid_wrench(body, surface, accuracy);
    accuracy.drag_subdivisions = 2;
    const auto four_sites = fluid::fluid_wrench(body, surface, accuracy);
    accuracy.drag_subdivisions = 4;
    const auto sixteen_sites = fluid::fluid_wrench(body, surface, accuracy);
    require(!four_sites.drag_clamped && !sixteen_sites.drag_clamped, "accuracy oracle unexpectedly clamped");
    require(near(four_sites.angular_impulse / exact_angular, 0.75) &&
            near(sixteen_sites.angular_impulse / exact_angular, 0.9375), "rotational quadrature moment convergence");
    std::cout << "{\"fixture\":\"rotational_drag_quadrature\",\"analytic_angular_impulse\":" << exact_angular
        << ",\"one_site_impulse\":" << one_site.angular_impulse << ",\"four_site_impulse\":" << four_sites.angular_impulse
        << ",\"sixteen_site_impulse\":" << sixteen_sites.angular_impulse
        << ",\"four_site_relative_error\":0.25,\"sixteen_site_relative_error\":0.0625}\n";
    for (int i = 0; i < 50; ++i) {
        body.angle = i * 0.07; body.velocity = {i * 0.3 - 7, 2 - i * 0.15}; body.angular_velocity = i * 0.2 - 5;
        const auto wrench = fluid::fluid_wrench(body, surface, config);
        const auto after_v = body.velocity + wrench.impulse * (1.0 / body.mass);
        const auto after_omega = body.angular_velocity + wrench.angular_impulse / body.inertia();
        const auto before_energy = 0.5 * body.mass * fluid::dot(body.velocity, body.velocity) +
            0.5 * body.inertia() * body.angular_velocity * body.angular_velocity;
        const auto after_energy = 0.5 * body.mass * fluid::dot(after_v, after_v) +
            0.5 * body.inertia() * after_omega * after_omega;
        require(wrench.accepted && after_energy <= before_energy + 1e-8, "distributed drag added energy");
    }
    config.dt = -1;
    require(!fluid::fluid_wrench(body, surface, config).accepted, "invalid timestep refusal");
    std::cout << "{\"fixture\":\"current_and_drag\",\"current_source\":\"explicit_external_fixture\","
                 "\"drag_stop_clamp\":true,\"buoyancy_momentum_owner\":\"prescribed_environment_reservoir\"}\n";
    std::cout << "{\"fixture\":\"submerged_spin_drag_control\",\"centroid_torque_impulse\":" << centroid_control.angular_impulse
        << ",\"four_site_torque_impulse\":" << distributed.angular_impulse
        << ",\"four_site_native_extra_reads\":0,\"drag_only_energy_cases\":50}\n";
}

void native_flooding_accounting() {
    World world; world.reserve_region({0, 0, 128, 96}); world.configure_transient_obstacles({0, 0, 128, 96});
    world.set(20, 20, Material::Water); world.set(21, 20, Material::Water); world.set(22, 20, Material::Water);
    fluid::Container container{600}; const auto initial = quantity(world);
    require(ingress(world, container, 20, 20, 80).status == fluid::TransferStatus::Closed, "sealed container ingress");
    container.breached = true;
    require(ingress(world, container, 20, 20, 80).quantity == 80, "bounded ingress");
    require(quantity(world) + container.quantity == initial && container.closes(), "ingress accounting");
    require(ingress(world, container, 20, 20, 300).quantity == 175, "source clamp");
    require(ingress(world, container, 21, 20, 300).quantity == 255, "second ingress");
    require(ingress(world, container, 22, 20, 300).quantity == 90, "container capacity clamp");
    require(ingress(world, container, 22, 20, 300).status == fluid::TransferStatus::Capacity, "full refusal");
    const auto before = quantity(world);
    require(ingress(world, container, 22, 20, 300, false).status == fluid::TransferStatus::Unsupported, "family refusal");
    require(quantity(world) == before && container.quantity == 600, "unsupported mutated owner");
    world.set(30, 30, Material::Wall);
    require(release(world, container, 30, 30, 600).status == fluid::TransferStatus::Invalid, "solid destination refusal");
    require(world.set_transient_obstacle(31, 30, 2), "container mask");
    require(release(world, container, 31, 30, 600).status == fluid::TransferStatus::Invalid, "masked destination refusal");
    require(release(world, container, 22, 20, 600).quantity == 90, "partial release capacity");
    require(release(world, container, 20, 20, 600).quantity == 255, "release first cell");
    require(release(world, container, 21, 20, 600).quantity == 255, "release last cell");
    require(container.quantity == 0 && container.closes() && quantity(world) == initial, "container roundtrip");
    const auto q = world.quantity_ledger();
    const auto external = q.kinds[static_cast<std::size_t>(QuantityKind::ExternalEdit)];
    require(external.consumed == 600 && external.produced == initial + 600, "native ExternalEdit accounting");
    (void)world.save_physical_state();
    WorldConfig reduced_config; reduced_config.water_experiment_policy = WaterExperimentPolicy{3, 0};
    World reduced(reduced_config); reduced.reserve_region({0, 0, 128, 96}); reduced.set(20, 20, Material::Water);
    fluid::Container reduced_container{600}; reduced_container.breached = true;
    const auto reduced_q = quantity(reduced);
    require(ingress(reduced, reduced_container, 20, 20, 80).status == fluid::TransferStatus::Unsupported,
            "native non-mass8 family must refuse container shortcut");
    require(quantity(reduced) == reduced_q && reduced_container.quantity == 0, "family refusal wrote quantity");
    std::cout << "{\"fixture\":\"native_breach_container_roundtrip\",\"ingressed\":" << container.ingressed
        << ",\"released\":" << container.released << ",\"container_capacity\":600,\"quantity_residual\":0,"
        << "\"native_quantity_cause\":\"ExternalEdit\",\"supported_family\":\"Current_FreeMass_only\"}\n";
}

struct Trajectory {
    double final_y = 0, final_vy = 0, tail_jitter = 0, maximum_speed = 0;
    double buoyancy_impulse_y = 0, drag_impulse_y = 0, gravity_impulse_y = 0;
};

Trajectory proxy_trajectory(double mass, int interval, std::vector<std::array<double, 5>>* trace = nullptr) {
    fluid::Body body; body.center = {48, 20}; body.half = {8, 4}; body.mass = mass;
    fluid::Surface surface{fluid::SurfaceStatus::Wet, 0, 128, 32, 32};
    fluid::ForceConfig config;
    Trajectory out;
    std::array<double, 200> tail{};
    fluid::Wrench response;
    for (int tick = 0; tick < 1800; ++tick) {
        if (tick % interval == 0) response = fluid::fluid_wrench(body, surface, config);
        require(response.accepted, "proxy force refused");
        // Intentional sample-and-hold, per-base-step impulses (dt applied once).
        body.velocity = body.velocity + response.impulse * (1.0 / body.mass);
        body.velocity.y += config.gravity * config.dt;
        body.center = body.center + body.velocity * config.dt;
        out.buoyancy_impulse_y += response.buoyancy_impulse.y;
        out.drag_impulse_y += response.drag_impulse.y;
        out.gravity_impulse_y += body.mass * config.gravity * config.dt;
        out.maximum_speed = std::max(out.maximum_speed, std::abs(body.velocity.y));
        if (tick >= 1600) tail[static_cast<std::size_t>(tick - 1600)] = body.center.y;
        if (trace != nullptr && tick % 6 == 0) trace->push_back({tick * config.dt, body.center.y, body.velocity.y,
            response.immersed_area, response.impulse.y});
    }
    double sum = 0;
    for (double y : tail) sum += y;
    const double mean = sum / tail.size();
    for (double y : tail) out.tail_jitter += (y - mean) * (y - mean);
    out.tail_jitter = std::sqrt(out.tail_jitter / tail.size());
    out.final_y = body.center.y; out.final_vy = body.velocity.y;
    require(std::abs(body.mass * body.velocity.y - out.buoyancy_impulse_y - out.drag_impulse_y - out.gravity_impulse_y) < 1e-6,
            "proxy impulse accounting");
    return out;
}

void proxy_stability(bool write_trace) {
    std::vector<std::array<double, 5>> trace;
    const auto dry_hull = proxy_trajectory(64, 1, write_trace ? &trace : nullptr);
    require(std::abs(dry_hull.final_y - 32) < 0.02 && dry_hull.tail_jitter < 0.01, "float equilibrium/jitter");
    const auto flooded = proxy_trajectory(112, 1);
    require(std::abs(flooded.final_y - 35) < 0.02, "flooding mass must reduce freeboard");
    const auto replay = proxy_trajectory(64, 1);
    require(replay.final_y == dry_hull.final_y && replay.final_vy == dry_hull.final_vy, "same-build deterministic replay");
    for (const int interval : {1, 2, 4, 8}) {
        const auto run = proxy_trajectory(64, interval);
        require(std::isfinite(run.final_y) && std::abs(run.final_y - 32) < 0.1, "frequency arm unstable within envelope");
        std::cout << "{\"fixture\":\"neutral_float_proxy\",\"rigid_solver\":\"semi_implicit_reference_not_Rapier\","
            << "\"environment\":\"prescribed_vented_plane_not_World_dynamics\",\"coupling_hz\":" << 60.0 / interval
            << ",\"ticks\":1800,\"final_y\":" << run.final_y << ",\"equilibrium_y\":32,\"tail_jitter_cells\":" << run.tail_jitter
            << ",\"maximum_speed\":" << run.maximum_speed << ",\"momentum_ledger_residual_tolerance\":1e-6}\n";
    }
    std::cout << "{\"fixture\":\"flooded_mass_proxy\",\"dry_mass\":64,\"flooded_mass\":112,\"dry_final_y\":"
        << dry_hull.final_y << ",\"flooded_final_y\":" << flooded.final_y << ",\"quantity_per_proxy_mass\":255}\n";
    if (write_trace) {
        for (const auto& row : trace) std::cout << "{\"trace\":\"float\",\"t\":" << row[0] << ",\"y\":" << row[1]
            << ",\"vy\":" << row[2] << ",\"immersed_area\":" << row[3] << ",\"impulse_y\":" << row[4] << "}\n";
    }
}

double digest_sink = 0;
template<class F>
void benchmark(const char* arm, int bodies, int iterations, std::uint32_t max_queries, F&& function) {
    std::vector<double> timings;
    timings.reserve(static_cast<std::size_t>(iterations));
    for (int repeat = 0; repeat < iterations + 10; ++repeat) {
        const auto start = std::chrono::steady_clock::now();
        for (int b = 0; b < bodies; ++b) digest_sink += function(b);
        const auto end = std::chrono::steady_clock::now();
        if (repeat >= 10) timings.push_back(std::chrono::duration<double, std::micro>(end - start).count());
    }
    std::sort(timings.begin(), timings.end());
    std::cout << "{\"type\":\"benchmark\",\"benchmark\":\"" << arm << "\",\"bodies\":" << bodies << ",\"iterations\":" << iterations
        << ",\"p50_us_batch\":" << timings[timings.size() / 2]
        << ",\"p95_us_batch\":" << timings[timings.size() * 95 / 100]
        << ",\"p50_us_body\":" << timings[timings.size() / 2] / bodies
        << ",\"timing_scope\":\"native_World_reads_and_candidate_only\",\"max_cell_queries_per_body\":" << max_queries
        << ",\"affected_cells\":0}\n";
}

void run_benchmarks() {
    World world; basin(world);
    const NativeReader reader{world};
    std::array<fluid::Body, 64> bodies{};
    for (std::size_t i = 0; i < bodies.size(); ++i) {
        bodies[i].id = i + 1;
        bodies[i].center = {24.0 + static_cast<double>(i % 8) * 12.0, 32.0 + static_cast<double>(i / 8) * 0.1};
        bodies[i].half = {4, 2}; bodies[i].angle = static_cast<double>(i) * 0.003;
        bodies[i].velocity = {1.0 + static_cast<double>(i) * 0.03, -2.0 + static_cast<double>(i) * 0.02};
        bodies[i].angular_velocity = (static_cast<double>(i % 3) - 1.0) * 0.3;
    }
    for (int count : {1, 16, 64}) {
        for (std::uint32_t side : {2U, 4U, 8U}) {
            const auto label = "native_interior_" + std::to_string(side * side);
            benchmark(label.c_str(), count, 300, side * side, [&](int b) {
                return fluid::interior_occupancy(bodies[static_cast<std::size_t>(b)], side, reader).area;
            });
        }
        std::uint32_t max_queries = 0;
        for (int b = 0; b < count; ++b) max_queries = std::max(max_queries,
            fluid::exterior_surface(bodies[static_cast<std::size_t>(b)], NativeReader{world, true, true}).cell_reads);
        for (std::uint32_t drag_side : {1U, 2U, 4U}) {
            const auto label = "native_exterior_drag" + std::to_string(drag_side * drag_side);
            benchmark(label.c_str(), count, 300, max_queries, [&](int b) {
                const auto& body = bodies[static_cast<std::size_t>(b)];
                const auto surface = fluid::exterior_surface(body, NativeReader{world, true, true});
                fluid::ForceConfig config; config.drag_subdivisions = drag_side;
                return fluid::fluid_wrench(body, surface, config).impulse.y;
            });
        }
    }
    require(std::isfinite(digest_sink) && digest_sink != 0, "benchmark optimizer witness");
}
} // namespace

int main(int argc, char** argv) {
    try {
        std::cout << std::setprecision(12);
        bool benches = true, trace = false;
        for (int i = 1; i < argc; ++i) {
            const std::string arg = argv[i];
            if (arg == "--benchmark") benches = true;
            else if (arg == "--no-benchmark") benches = false;
            else if (arg == "--trace") trace = true;
            else throw std::runtime_error("usage: fluid_lab [--benchmark|--no-benchmark] [--trace]");
        }
        native_overlap_and_surface(); geometry_and_refusals(); current_and_drag(); native_flooding_accounting();
        proxy_stability(trace);
        if (benches) run_benchmarks();
        std::cout << "{\"type\":\"summary\",\"pass\":true,\"status\":\"pass\",\"checks\":" << checks
            << ",\"scope\":\"fluid_research_only\"}\n";
        return EXIT_SUCCESS;
    } catch (const std::exception& error) {
        std::cerr << "fluid_lab FAIL: " << error.what() << '\n';
        return EXIT_FAILURE;
    }
}
