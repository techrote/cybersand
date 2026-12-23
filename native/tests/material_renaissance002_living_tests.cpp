#include "cybersand/world.hpp"
#include "cybersand/material_rules.hpp"
#include "cybersand/material_appearance.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>

namespace {
using namespace cybersand;
std::uint64_t assertions = 0;
std::string group;
std::filesystem::path captures;
void require(bool pass, const std::string& message) {
    ++assertions;
    if (!pass) throw std::runtime_error(group + ": " + message);
}
WorldConfig config(unsigned workers = 1) {
    WorldConfig c;
    c.worker_threads = workers;
    c.parallel_job_threshold = 1;
    c.maximum_chunk_count = 128;
    c.active_chunk_capacity = 128;
    c.active_core_capacity = 512;
    return c;
}
void rect(World& w, int x, int y, int width, int height, Material m) {
    for (int yy = y; yy < y + height; ++yy)
        for (int xx = x; xx < x + width; ++xx) w.set(xx, yy, m);
}
void prepare(World& w, int side = 256) {
    w.reserve_region({0, 0, side, side});
    w.set_simulation_region(RectI64{0, 0, side, side});
    rect(w, 0, 0, side, 1, Material::Wall);
    rect(w, 0, side - 1, side, 1, Material::Wall);
    rect(w, 0, 0, 1, side, Material::Wall);
    rect(w, side - 1, 0, 1, side, Material::Wall);
}
TickStats ticks(World& w, int count) {
    TickStats last;
    for (int n = 0; n < count; ++n) last = w.tick();
    return last;
}
std::uint64_t cells(const World& w, Material m) {
    return w.quantity_ledger().material_cells[static_cast<unsigned>(m)];
}
std::uint64_t stored_sum(const World& w, Material m, int side = 256) {
    std::uint64_t n = 0;
    for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x)
        if (w.stored_material(x, y) == m) n += w.stored_state_a(x, y);
    return n;
}
std::uint64_t potential(const World& w, int side = 256) {
    std::uint64_t n = 0;
    for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x) {
        const auto m = w.stored_material(x, y);
        if (m == Material::NanoFeed) n += 96U;
        if (m == Material::NutrientVein) n += w.stored_state_a(x, y);
        if (m == Material::EdgeWeaver || m == Material::ScarTissue || m == Material::Branchite ||
            (m >= Material::BranchVine && m <= Material::LivingSpore))
            n += 1U + w.stored_state_a(x, y);
    }
    return n;
}
void capture(const World& w, const std::string& name, int side = 256) {
    if (captures.empty()) return;
    std::filesystem::create_directories(captures);
    std::ofstream out(captures / (name + ".ppm"), std::ios::binary);
    out << "P6\n" << side << ' ' << side << "\n255\n";
    for (int y = 0; y < side; ++y) for (int x = 0; x < side; ++x) {
        const auto m = w.stored_material(x, y);
        auto rgba = MaterialRules::descriptor(m).rgba;
        // Diagnostic state palette, not a Godot framebuffer claim.
        if (m == Material::MemoryMesh) {
            if (w.stored_state_a(x, y) != 0U) rgba = {220, 255, 255, 255};
            else if ((w.stored_state_b(x, y) & 128U) != 0U) rgba = {241, 171, 72, 255};
        }
        if (m == Material::NutrientVein && w.stored_state_a(x, y) != 0U)
            rgba = {237, 220, 94, 255};
        if (m == Material::EdgeWeaver && w.stored_state_a(x, y) != 0U)
            rgba = {250, 240, 140, 255};
        for (unsigned channel = 0; channel < 3; ++channel)
            out.put(static_cast<char>(rgba[channel]));
    }
    require(static_cast<bool>(out), "diagnostic capture write failed");
}
void pellet(World& w, int x, int y) {
    // Keep powder adjacent through the staggered four-tick contact opportunity.
    rect(w, x - 1, y + 1, 3, 1, Material::Wall);
    w.set(x - 1, y, Material::Wall);
    w.set(x, y, Material::NanoFeed);
}
void identities() {
    group = "identities";
    static_assert(static_cast<unsigned>(Material::EdgeWeaver) == 164U);
    static_assert(static_cast<unsigned>(Material::MemoryMesh) == 165U);
    static_assert(static_cast<unsigned>(Material::NutrientVein) == 166U);
    static_assert(sizeof(Material) == 1U);
    require(!valid_material(10U), "historical invalid material admitted");
    for (auto m : {Material::EdgeWeaver, Material::MemoryMesh, Material::NutrientVein}) {
        require(MaterialRules::descriptor(m).kernel == RuleKernel::LivingLaboratory,
                "wrong family dispatcher");
        require(MaterialRules::descriptor(m).maximum_write_radius == 1U,
                "living laboratory escaped Moore write domain");
    }
}
void boundary_construction() {
    group = "boundary construction";
    World w(config()); prepare(w);
    rect(w, 64, 64, 24, 12, Material::Wall);
    w.set(64, 63, Material::EdgeWeaver);
    const auto initial = potential(w);
    capture(w, "edge-weaver-000");
    for (int step = 0; step < 400; ++step) {
        (void)w.tick();
        if (step % 8 == 0) require(potential(w) <= initial, "construction minted budget");
        if (step == 63 || step == 159) capture(w, "edge-weaver-" + std::to_string(step + 1));
    }
    const auto scars = cells(w, Material::ScarTissue);
    require(scars >= 64U && scars <= 96U, "tip did not form a macroscopic finite outline");
    require(cells(w, Material::EdgeWeaver) == 1U, "tip reproduced or disappeared");
    require(w.stored_material(63, 70) == Material::ScarTissue &&
            w.stored_material(88, 70) == Material::ScarTissue,
            "outline did not turn around both ends");
    require(w.stored_material(74, 76) == Material::ScarTissue,
            "outline did not reach underside");
    capture(w, "edge-weaver-400");
    const auto stable = w.content_hash();
    const auto rest = ticks(w, 512);
    require(stable == w.content_hash() && rest.visited_cells == 0U,
            "completed outline retained hidden busy work");
    std::cout << "LIVINGLAB_EDGE scars=" << scars << " potential=" << potential(w)
              << " resting_visited=" << rest.visited_cells << '\n';
    World free(config()); prepare(free); free.set(64, 64, Material::EdgeWeaver);
    ticks(free, 512);
    require(cells(free, Material::ScarTissue) == 0U &&
            free.stored_state_a(64, 64) == 96U,
            "free-floating tip created its own substrate");
    // A genuine later neighboring edit reawakens a long-resting tip.
    rect(free, 64, 65, 40, 1, Material::Glass); ticks(free, 128);
    require(cells(free, Material::ScarTissue) >= 20U,
            "dormant tip did not wake on substrate authoring");
}
void recorded_pulse_and_reset() {
    group = "recorded pulse and reset";
    World w(config()); prepare(w);
    rect(w, 40, 80, 80, 1, Material::MemoryMesh);
    rect(w, 120, 80, 16, 1, Material::Synaptech);
    require(w.set_cell_state(39, 80, Material::PulseCell, 1, 0), "single pulse setup");
    bool old_wire_activated = false;
    for (int step = 0; step < 320; ++step) {
        (void)w.tick();
        old_wire_activated = old_wire_activated || w.stored_state_a(128, 80) != 0U;
        if (step == 31 || step == 79) capture(w, "memory-mesh-" + std::to_string(step + 1));
    }
    for (int x = 40; x < 120; ++x)
        require((w.stored_state_b(x, 80) & 128U) != 0U && w.stored_state_a(x, 80) == 0U,
                "pulse history was lost or remained excited");
    require(old_wire_activated, "recorded pulse failed native Synaptech output");
    capture(w, "memory-mesh-320");
    const auto history = w.content_hash(); ticks(w, 512);
    require(history == w.content_hash(), "one-shot wire rearmed itself");
    // Reset is explicit and local. Neighboring recorded cells remain memory.
    w.set(80, 79, Material::InhibitorCell); ticks(w, 8);
    require(w.stored_state_b(80, 80) == 0U && w.stored_state_b(78, 80) == 128U,
            "inhibitor did not perform bounded local erase");
    w.set(80, 79, Material::Empty);
    w.set(80, 79, Material::Spark); ticks(w, 24);
    require(w.stored_state_b(80, 80) == 128U,
            "erased memory did not accept a new real signal");
    World inhibited_target(config()); prepare(inhibited_target);
    inhibited_target.set(64, 64, Material::MemoryMesh);
    inhibited_target.set(65, 64, Material::Synaptech);
    inhibited_target.set(66, 64, Material::InhibitorCell);
    require(inhibited_target.set_cell_state(63, 64, Material::PulseCell, 1, 0),
            "target-inhibition pulse");
    bool source_recorded = false;
    for (int step = 0; step < 32; ++step) {
        (void)inhibited_target.tick();
        source_recorded = source_recorded || inhibited_target.stored_state_b(64, 64) == 128U;
        require(inhibited_target.stored_state_a(65, 64) == 0U,
                "Memory Mesh bypassed target-owned Synaptech inhibition");
    }
    require(source_recorded, "target-inhibition control accidentally inhibited the source");
    std::cout << "LIVINGLAB_MEMORY recorded=80 old_wire_output=1 local_reset=1\n";
}
void memory_gate() {
    group = "memory-controlled construction";
    World w(config()); prepare(w);
    rect(w, 64, 64, 64, 1, Material::Wall);
    w.set(64, 63, Material::EdgeWeaver);
    w.set(63, 63, Material::MemoryMesh);
    ticks(w, 1024);
    require(cells(w, Material::ScarTissue) == 0U &&
            w.stored_state_a(64, 63) == 96U, "unrecorded gate did not hold its tip");
    require(w.set_cell_state(62, 63, Material::PulseCell, 1, 0), "gate pulse");
    ticks(w, 160);
    require(cells(w, Material::ScarTissue) >= 20U,
            "recorded signal did not release boundary construction");
    capture(w, "memory-gated-outline-160");
}
void paid_signal_chain() {
    group = "pulse-memory-resource-construction chain";
    World w(config()); prepare(w);
    rect(w, 40, 180, 190, 2, Material::SteelPlate);
    w.set(136, 180, Material::NeonAmber);
    w.set(40, 179, Material::EdgeWeaver);
    rect(w, 16, 179, 24, 1, Material::MemoryMesh);
    w.set(15, 179, Material::PulseCell);
    rect(w, 116, 164, 21, 1, Material::NutrientVein);
    rect(w, 136, 164, 1, 15, Material::NutrientVein);
    pellet(w, 115, 164);
    const auto initial = potential(w);
    capture(w, "paid-memory-construction-000");
    for (int step = 0; step < 640; ++step) {
        (void)w.tick();
        if (step % 8 == 0) require(potential(w) <= initial, "composite minted construction potential");
    }
    require(cells(w, Material::ScarTissue) == 128U,
            "paid reservoir did not extend construction beyond its initial96 budget");
    require(w.stored_material(168, 179) == Material::EdgeWeaver &&
            w.stored_state_a(168, 179) == 0U, "composite tip exceeded the paid extension");
    require(cells(w, Material::NanoFeed) == 0U && stored_sum(w, Material::NutrientVein) == 53U,
            "composite feed cost/residual reservoir changed");
    capture(w, "paid-memory-construction-640");
    std::cout << "LIVINGLAB_COMPOSITION scars=128 initial_tip_budget=96 residual_resource=53 potential="
              << potential(w) << '\n';
}
void resource_transport_and_growth() {
    group = "resource transport";
    World w(config()); prepare(w);
    rect(w, 32, 100, 40, 1, Material::NutrientVein);
    pellet(w, 31, 100);
    require(w.set_cell_state(72, 100, Material::LumenCoral, 0, 0), "depleted growth endpoint");
    const auto initial = potential(w);
    bool remote_charge = false;
    for (int step = 0; step < 420; ++step) {
        (void)w.tick();
        remote_charge = remote_charge || w.stored_state_a(64, 100) != 0U;
        if (step % 8 == 0) require(potential(w) <= initial, "paid resource path minted potential");
        if (step == 63 || step == 159) capture(w, "nutrient-vein-" + std::to_string(step + 1));
    }
    require(remote_charge, "nutrient packet never traversed the conduit");
    require(cells(w, Material::NanoFeed) == 0U, "input pellet was not actually consumed");
    require(cells(w, Material::LumenCoral) >= 24U,
            "remote paid nutrient did not restart macroscopic growth");
    // About one unit in four hops: a 40 cell run still loses energy, never gains it.
    require(potential(w) < initial - 4U, "transport dissipation was absent");
    capture(w, "nutrient-vein-420");
    std::cout << "LIVINGLAB_VEIN initial_potential=" << initial << " final_potential="
              << potential(w) << " coral=" << cells(w, Material::LumenCoral) << '\n';
    World loop(config()); prepare(loop);
    rect(loop, 64, 64, 12, 1, Material::NutrientVein);
    rect(loop, 64, 75, 12, 1, Material::NutrientVein);
    rect(loop, 64, 64, 1, 12, Material::NutrientVein);
    rect(loop, 75, 64, 1, 12, Material::NutrientVein);
    require(loop.set_cell_state(64, 64, Material::NutrientVein, 80, 128), "loop packet");
    ticks(loop, 2560);          // one unit in about four hops, four ticks a hop
    require(stored_sum(loop, Material::NutrientVein) == 0U,
            "closed resource loop retained an immortal packet");
    require(ticks(loop, 64).visited_cells == 0U, "exhausted loop did not sleep");
}
void masks_water_hazards_and_inhibition() {
    group = "containment and Water";
    for (auto m : {Material::EdgeWeaver, Material::MemoryMesh, Material::NutrientVein}) {
        World w(config()); prepare(w);
        rect(w, 62, 62, 5, 5, Material::Wall);
        w.set(64, 64, m);
        require(w.set_cell_state(65, 64, Material::Water, 17, 0), "partial Water");
        ticks(w, 256);
        require(stored_sum(w, Material::Water) == 17U,
                "new primitive consumed fractional Water");
        w.configure_transient_obstacles({0, 0, 256, 256});
        w.set(63, 64, Material::NanoFeed);
        require(w.set_transient_obstacle(63, 64, 1), "masked feed");
        ticks(w, 64);
        require(w.stored_material(63, 64) == Material::NanoFeed,
                "primitive consumed masked resource");
        w.set(64, 63, Material::Acid);
        require(w.set_transient_obstacle(64, 63, 1), "masked hazard");
        ticks(w, 32);
        require(w.stored_material(64, 64) == m, "hidden hazard crossed a body mask");
        w.clear_transient_obstacles(); ticks(w, 24);
        require(w.stored_material(64, 64) != m, "unmasked hazard did not wake primitive");
    }
    World wire(config()); prepare(wire);
    rect(wire, 40, 64, 64, 1, Material::MemoryMesh);
    require(wire.set_cell_state(39, 64, Material::PulseCell, 1, 0), "mask wire pulse");
    wire.configure_transient_obstacles({0, 0, 256, 256});
    require(wire.set_transient_obstacle(70, 64, 1), "wire mask break");
    ticks(wire, 256);
    require(wire.stored_state_b(68, 64) == 128U && wire.stored_state_b(72, 64) == 0U,
            "recorded wave traversed masked wire");
    World inhibited(config()); prepare(inhibited);
    rect(inhibited, 64, 64, 32, 1, Material::Wall);
    inhibited.set(64, 63, Material::EdgeWeaver);
    inhibited.set(63, 63, Material::InhibitorCell);
    ticks(inhibited, 256);
    require(cells(inhibited, Material::ScarTissue) == 0U, "inhibited tip kept building");
    inhibited.set(63, 63, Material::Empty); ticks(inhibited, 80);
    require(cells(inhibited, Material::ScarTissue) > 8U, "unblocked tip failed to wake");
}
void mixed(World& w) {
    prepare(w, 512);
    for (int by = 0; by < 4; ++by) for (int bx = 0; bx < 4; ++bx) {
        const int x = 16 + bx * 128, y = 24 + by * 128;
        rect(w, x, y, 28, 12, Material::Wall);
        w.set(x, y - 1, Material::EdgeWeaver);
        rect(w, x, y + 32, 64, 1, Material::MemoryMesh);
        require(w.set_cell_state(x - 1, y + 32, Material::PulseCell, 1, 0), "mixed pulse");
        rect(w, x, y + 64, 40, 1, Material::NutrientVein);
        pellet(w, x - 1, y + 64);
        require(w.set_cell_state(x + 40, y + 64, Material::BranchVine, 0, 0), "mixed exhausted flora");
    }
}
void parity_and_continuation() {
    group = "worker parity and exact continuation";
    World one(config(1)), four(config(4));
    mixed(one); mixed(four);
    unsigned observed = 0;
    for (int step = 0; step < 160; ++step) {
        (void)one.tick(); observed = std::max(observed, four.tick().worker_threads_observed);
        require(one.physical_state_hash() == four.physical_state_hash(),
                "one/four-worker physical states diverged");
    }
    require(observed >= 2U, "fixture did not actually observe parallel workers");
    const auto saved = four.save_physical_state();
    auto restored = World::restore_physical_state(config(4), saved);
    require(restored->physical_state_hash() == four.physical_state_hash(), "exact state restore failed");
    for (int step = 0; step < 128; ++step) {
        (void)four.tick(); (void)restored->tick();
        require(restored->physical_state_hash() == four.physical_state_hash(),
                "continued compact routing or memory changed");
    }
    capture(four, "living-lab-composition-288", 512);
    std::cout << "LIVINGLAB_PARITY requested=4 observed=" << observed << " continuation_ticks=128\n";
}
void costs() {
    group = "advisory cost";
    for (unsigned workers : {1U, 4U}) {
        World w(config(workers)); mixed(w);
        std::uint64_t visits = 0;
        unsigned observed = 0;
        const auto before = std::chrono::steady_clock::now();
        for (int step = 0; step < 256; ++step) {
            const auto s = w.tick(); visits += s.visited_cells;
            observed = std::max(observed, s.worker_threads_observed);
        }
        const double seconds = std::chrono::duration<double>(std::chrono::steady_clock::now() - before).count();
        std::cout << "LIVINGLAB_COST ticks=256 requested=" << workers << " observed=" << observed
                  << " seconds=" << seconds << " ticks_per_second=" << 256.0 / seconds
                  << " visits=" << visits << " (advisory; not the registered performance gate)\n";
    }
}
void authored_scene(const char* input_path, int duration) {
    group = "authored gallery normalization";
    std::ifstream input(input_path);
    int width = 0, height = 0, count = 0;
    require(static_cast<bool>(input >> width >> height >> count), "missing normalized scene header");
    require(width == 512 && height == 512 && count > 0 && count < 10000,
            "normalized scene dimensions/count outside the owned 512 gallery");
    World w(config()); prepare(w, width);
    for (int i = 0; i < count; ++i) {
        int x, y, rx, ry, material;
        require(static_cast<bool>(input >> x >> y >> rx >> ry >> material), "truncated normalized scene");
        require(x >= 0 && y >= 0 && rx > 0 && ry > 0 && rx <= width && ry <= height &&
                x <= width-rx && y <= height-ry && material >= 0 && material <= 255 &&
                valid_material(static_cast<std::uint16_t>(material)), "invalid authored rectangle");
        rect(w, x, y, rx, ry, static_cast<Material>(material));
    }
    std::string trailing;
    require(!(input >> trailing), "unexpected normalized scene trailing tokens");
    capture(w, "authored-000", 512);
    for (int step = 1; step <= duration; ++step) {
        (void)w.tick();
        if (step == 16 || step == 32 || step == 64 || step == 128 ||
            step == 256 || step == 512 || step == 1024 || step == duration)
            capture(w, "authored-" + std::to_string(step), 512);
    }
    std::uint64_t memory = 0;
    for (int y = 0; y < 512; ++y) for (int x = 0; x < 512; ++x)
        memory += w.stored_material(x,y) == Material::MemoryMesh &&
                  (w.stored_state_b(x,y) & 128U) != 0U;
    std::cout << "LIVINGLAB_AUTHORED ticks=" << duration << " scars=" << cells(w,Material::ScarTissue)
              << " memory=" << memory << " coral=" << cells(w,Material::LumenCoral)
              << " vine=" << cells(w,Material::BranchVine) << " mycelium=" << cells(w,Material::Mycelium)
              << " feed=" << cells(w,Material::NanoFeed) << " resource=" << stored_sum(w,Material::NutrientVein,512)
              << " hash=" << w.physical_state_hash() << '\n';
}
} // namespace
int main(int argc, char** argv) {
    try {
        if (argc == 5 && std::string(argv[1]) == "--scene") {
            captures = argv[4];
            const int duration = std::stoi(argv[3]);
            require(duration > 0 && duration <= 4096, "gallery duration outside bounded observation");
            authored_scene(argv[2], duration);
            return 0;
        }
        if (argc > 2) throw std::runtime_error("usage: material_renaissance002_living_tests [capture-directory]");
        if (argc == 2) captures = argv[1];
        identities();
        boundary_construction();
        recorded_pulse_and_reset();
        memory_gate();
        paid_signal_chain();
        resource_transport_and_growth();
        masks_water_hazards_and_inhibition();
        parity_and_continuation();
        costs();
        std::cout << "MATERIAL_RENAISSANCE002_LIVING: PASS assertions=" << assertions << '\n';
        return 0;
    } catch (const std::exception& e) {
        std::cerr << "MATERIAL_RENAISSANCE002_LIVING: FAIL " << e.what() << '\n';
        return 1;
    }
}
