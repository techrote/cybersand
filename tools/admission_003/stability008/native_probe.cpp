// Mission 008: native replay of the physical owner's 2048x1024 Water fixture.
// This is a correctness/capacity witness, not an FPS benchmark. Keep its exact
// authored rectangles and Workbench construction (including the thermal halo).
// usage: pf_stability008 CAPACITY WORKERS TICKS VARIANT [owner-water|ordinary-mixed]
// Each line is a flushed JSON object. A failed World is never retried or saved.
#include "cybersand/world.hpp"

#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <iomanip>
#include <iostream>
#include <memory>
#include <set>
#include <stdexcept>
#include <string>
#include <vector>

using namespace cybersand;
namespace {
using Clock = std::chrono::steady_clock;
void require(bool valid, const char* message) {
    if (!valid) throw std::runtime_error(message);
}
std::string quoted(const std::string& text) {
    std::string out = "\"";
    for (const unsigned char ch : text) {
        if (ch == '"' || ch == '\\') out += '\\';
        if (ch == '\n') out += "\\n";
        else if (ch == '\r') out += "\\r";
        else if (ch == '\t') out += "\\t";
        else if (ch >= 32) out += static_cast<char>(ch);
    }
    return out + '"';
}
using Rectangle = std::array<int, 5>;
struct Fixture { int width, height; std::vector<Rectangle> rectangles; };
Fixture fixture(const std::string& name) {
    if (name == "owner-water") return {2048, 1024, {
        {0,1016,2048,8,58}, {0,0,8,1024,58}, {2040,0,8,1024,58},
        {16,64,682,944,3}, {1024,768,1008,248,3}, {1016,704,8,200,58}}};
    if (name == "ordinary-mixed") return {320, 192, {
        {0,184,320,8,58}, {0,0,8,192,58}, {312,0,8,192,58},
        {16,96,88,88,3}, {184,152,120,32,3}, {144,120,8,48,58},
        {96,24,64,24,2}, {216,64,40,16,2}}};
    throw std::invalid_argument("unknown fixture");
}
WorldConfig config(int capacity, int workers, int variant, const Fixture& f) {
    require(capacity == 1024 || capacity == 2048, "capacity must be 1024 or 2048");
    require(workers == 1 || workers == 4 || workers == 6, "workers must be 1, 4 or 6");
    require(variant >= 0 && variant <= 2, "variant must be 0, 1 or 2");
    WorldConfig c;
    c.worker_threads = static_cast<std::uint32_t>(workers);
    c.maximum_chunk_count = std::max<std::size_t>(128,
        static_cast<std::size_t>((f.width+127)/128+2) * ((f.height+127)/128+2));
    c.active_chunk_capacity = c.maximum_chunk_count;
    c.active_core_capacity = 1024;
    c.initial_chunk_reserve = 64;
    c.parallel_job_threshold = 2;
    c.backend = SimulationBackend::PhasedInPlace;
    c.workbench_parallel_pressure_heads = true;
    c.physics_diagnostics.enabled = true;
    // Exact Baseline transport table compiled by transport_profiles.gd. The
    // older generic native PF benchmark's unconfigured profile is a different
    // construction, and must not be substituted for this owner reproduction.
    c.transport_policy.configured = true;
    for (std::size_t s=0; s<TransportPolicy::materials; ++s) {
        const bool powder = s==2 || s==13 || s==14 || s==19 || s==23 || s==25 || s==26 || s==27 || s==29;
        for (std::size_t t=0; t<TransportPolicy::materials; ++t)
            if (s==33 || (powder && t==33)) c.transport_policy.pairs[s*TransportPolicy::materials+t].permeability=30;
    }
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 3;
    request[22] = variant;
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
    require(decoded.accepted(), "PressureFlow policy refused");
    c.liquid_solver_policy = *decoded.policy;
    c.pressure_gas_compartment_capacity = static_cast<std::uint16_t>(capacity);
    c.pressure_gas_cadence = 1;
    c.pressure_gas_atmosphere_cells = 16384;
    c.pressure_gas_atmosphere_recheck = 0;
    c.pressure_bulk_transport = true;
    c.pressure_bulk_inertia = true;
    c.pressure_bulk_ballistic_pour = 8;
    c.ballistic_water.enabled = true;
    c.ballistic_water.capacity = 32768;
    c.ballistic_water.face_release = false;
    return c;
}
void install(World& world, const Fixture& f) {
    // PreparedWorldBuilder reserves one complete thermal chunk beyond every
    // edge. It changes gas discovery's resident domain; reserve_region alone
    // did not reproduce the owner's tick-92 C1024 failure.
    world.reserve_temperature_region({-128,-128,f.width+256,f.height+256});
    for (const auto& r : f.rectangles)
        for (int y=r[1]; y<r[1]+r[3]; ++y)
            for (int x=r[0]; x<r[0]+r[2]; ++x)
                world.set(x,y,static_cast<Material>(r[4]));
    world.configure_transient_obstacles({0,0,f.width,f.height},true);
    world.set_simulation_region(RectI64{0,0,f.width,f.height});
}
std::uint64_t water(const QuantityLedgerSnapshot& q) {
    return q.water_visible+q.water_overfill+q.water_ballistic;
}
int run(int argc, char** argv) {
    require(argc == 5 || argc == 6, "usage: CAPACITY WORKERS TICKS VARIANT [owner-water|ordinary-mixed]");
    const int capacity=std::stoi(argv[1]), workers=std::stoi(argv[2]), ticks=std::stoi(argv[3]), variant=std::stoi(argv[4]);
    require(ticks>0 && ticks<=1800, "ticks must be 1..1800");
    const std::string name = argc==6 ? argv[5] : "owner-water";
    const auto f=fixture(name);
    const auto cfg=config(capacity,workers,variant,f);
    auto owner=std::make_unique<World>(cfg);
    auto& world=*owner;
    install(world,f);
    const auto initial=world.quantity_ledger();
    const auto expected=water(initial);
    require(world.pressure_flow_enabled() && world.pressure_flow_parameters().gas_enabled, "exact gas family not applied");
    require(world.config().pressure_gas_compartment_capacity==capacity, "capacity readback mismatch");
    if (name=="owner-water") require(expected==227916960, "physical-owner authored Water quantity changed");
    std::cout << "{\"event\":\"construction\",\"schema\":\"cybersand.stability008.native.v1\",\"fixture\":" << quoted(name)
        << ",\"width\":" << f.width << ",\"height\":" << f.height
        << ",\"capacity_requested\":" << capacity << ",\"capacity_applied\":" << world.config().pressure_gas_compartment_capacity
        << ",\"workers_requested\":" << workers << ",\"workers_effective\":" << world.config().worker_threads
        << ",\"variant\":" << variant << ",\"gas_enabled\":true,\"gas_cadence\":1,\"bulk\":true,\"inertia\":true,\"pour\":8"
        << ",\"ballistic_capacity\":" << world.config().ballistic_water.capacity << ",\"requested_ticks\":" << ticks
        << ",\"initial_water_cells\":" << initial.material_cells[3] << ",\"expected_water\":" << expected << "}" << std::endl;
    std::size_t peak=0;
    std::set<std::uint32_t> previous;
    std::uint64_t created_ids=0, retired_ids=0;
    const auto campaign_start=Clock::now();
    for (int attempt=1; attempt<=ticks; ++attempt) {
        const auto start=Clock::now();
        TickStats stats;
        try { stats=world.tick(); }
        catch (const std::exception& error) {
            // The immutable completed snapshot is already flushed. Do not read
            // partial physical state, pause, save or retry the quarantined World.
            std::cout << "{\"event\":\"failure\",\"outcome\":\"FAIL\",\"classification\":\"native_tick_failure\""
                << ",\"failed_tick_index\":" << attempt << ",\"last_completed_tick\":" << world.completed_tick_index()
                << ",\"tick_failure_count\":1,\"quarantined\":" << (world.has_failed()?"true":"false")
                << ",\"last_tick_error\":" << quoted(error.what()) << ",\"peak_live_completed\":" << peak << "}" << std::endl;
            return 1;
        }
        const auto elapsed=std::chrono::duration_cast<std::chrono::microseconds>(Clock::now()-start).count();
        require(!world.has_failed() && world.completed_tick_index()==static_cast<std::uint64_t>(attempt), "native tick not completed");
        const auto q=world.quantity_ledger();
        const auto g=world.gas_ledger();
        const auto live=world.gas_compartments();
        require(water(q)==expected, "Water conservation failed");
        require(g.amount_live+g.vented+g.collapsed==g.created+g.absorbed, "gas accounting failed");
        require(live.size()<=static_cast<std::size_t>(capacity), "live compartments exceeded applied capacity");
        peak=std::max(peak,live.size());
        std::set<std::uint32_t> current;
        std::uint64_t volume=0, amount=0, one=0, small=0, fresh=0, retired=0;
        for (const auto& cell:live) {
            require(cell.id>0 && cell.id<kVacuumLabel && current.insert(cell.id).second, "duplicate or reserved live gas identity");
            require(cell.volume>0 && cell.volume<=16384, "invalid live compartment volume");
            volume+=cell.volume; amount+=cell.amount;
            one+=cell.volume==1; small+=cell.volume<=4;
            fresh+=!previous.contains(cell.id);
        }
        for (const auto id:previous) retired+=!current.contains(id);
        created_ids+=fresh; retired_ids+=retired;
        require(amount==g.amount_live && created_ids-retired_ids==live.size(), "live gas identity accounting failed");
        previous=std::move(current);
        const auto projection=world.liquid_comparison_hash(LiquidStateProjection::PressureVariantEquivalenceV1);
        std::cout << "{\"event\":\"tick\",\"tick\":" << attempt << ",\"native_usec\":" << elapsed
            << ",\"workers_observed\":" << stats.worker_threads_observed << ",\"live\":" << live.size() << ",\"peak_live\":" << peak
            << ",\"one_cell\":" << one << ",\"at_most_four_cells\":" << small << ",\"gas_volume\":" << volume
            << ",\"identities_created\":" << fresh << ",\"identities_retired\":" << retired
            << ",\"next_id\":" << world.gas_next_id() << ",\"creations\":" << g.creations << ",\"merges\":" << g.merges
            << ",\"splits\":" << g.splits << ",\"vents\":" << g.vents << ",\"collapses\":" << g.collapses
            << ",\"gas_created\":" << g.created << ",\"gas_absorbed\":" << g.absorbed << ",\"gas_vented\":" << g.vented
            << ",\"gas_collapsed\":" << g.collapsed << ",\"gas_live_amount\":" << g.amount_live
            << ",\"water_visible\":" << q.water_visible << ",\"water_overfill\":" << q.water_overfill
            << ",\"water_ballistic\":" << q.water_ballistic << ",\"water_total\":" << water(q)
            << ",\"projection\":\"" << std::hex << projection << std::dec << "\",\"ledgers_valid\":true}" << std::endl;
    }
    const auto elapsed=std::chrono::duration_cast<std::chrono::milliseconds>(Clock::now()-campaign_start).count();
    std::cout << "{\"event\":\"complete\",\"outcome\":\"PASS\",\"completed_ticks\":" << world.completed_tick_index()
        << ",\"elapsed_ms\":" << elapsed << ",\"peak_live\":" << peak << ",\"live_final\":" << previous.size()
        << ",\"identities_created\":" << created_ids << ",\"identities_retired\":" << retired_ids << "}" << std::endl;
    return 0;
}
}
int main(int argc, char** argv) {
    try { return run(argc,argv); }
    catch (const std::exception& error) {
        std::cout << "{\"event\":\"apparatus_failure\",\"outcome\":\"FAIL\",\"error\":" << quoted(error.what()) << "}" << std::endl;
        return 2;
    }
}
