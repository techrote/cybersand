// Bounded B2 population retained from accepted #920 source05e8049054.
// Inertia/pour and approximate gas modes are outside maritime admission.
#include "cybersand/marine_water.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <iostream>
#include <memory>
#include <span>
#include <stdexcept>
#include <string>
#include <vector>
namespace {
using namespace cybersand;
std::uint64_t checks=0;
void check(bool value,const std::string& label) {++checks;if(!value)throw std::runtime_error(label);}
WorldConfig base_config(std::int32_t variant, std::uint32_t workers) {
    auto request = LiquidSolverPolicy::default_request();
    request[21] = 3;
    request[22] = variant;
    const auto family_count_at = request.size() - 2U;
    request[family_count_at] = 1;
    request.insert(request.begin() + static_cast<std::ptrdiff_t>(family_count_at) + 1, {3, 1, 2, 1, 32});
    const auto decoded = LiquidSolverPolicy::decode(std::span<const std::int32_t>(request));
    check(decoded.accepted(), "gas-enabled PressureFlow policy refused");
    WorldConfig config;
    config.liquid_solver_policy = *decoded.policy;
    config.worker_threads = workers;
    config.chunk_size = 16;
    config.activity_block_size = 8;
    config.scheduling_core_size = 8;
    config.parallel_job_threshold = 1;
    config.maximum_chunk_count = 256;
    config.active_chunk_capacity = 256;
    config.active_core_capacity = 1024;
    config.sleep_after_quiet_ticks = 3;
    config.workbench_parallel_pressure_heads = workers > 1U;
    return config;
}

void fill(World& w, int x, int y, int width, int height, Material material) {
    for (int dy = 0; dy < height; ++dy)
        for (int dx = 0; dx < width; ++dx) w.set(x + dx, y + dy, material);
}

std::unique_ptr<World> bell(bool gas, std::uint32_t workers, bool bulk) {
    auto config = base_config(2, workers);
    if (!gas) {
        auto request = LiquidSolverPolicy::default_request();
        request[21] = 3; request[22] = 2;
        const auto at = request.size() - 2U;
        request[at] = 1;
        request.insert(request.begin() + static_cast<std::ptrdiff_t>(at) + 1, {3, 1, 2, 0, 32});
        config.liquid_solver_policy = *LiquidSolverPolicy::decode(std::span<const std::int32_t>(request)).policy;
    }
    config.pressure_bulk_transport = bulk;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 128, 128};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 120, 128, 8, Material::Wall);
    fill(*w, 0, 0, 2, 120, Material::Wall);
    fill(*w, 126, 0, 2, 120, Material::Wall);
    fill(*w, 2, 24, 124, 96, Material::Water);
    fill(*w, 48, 40, 32, 2, Material::Wall);        // bell roof
    fill(*w, 48, 40, 2, 60, Material::Wall);        // bell walls, open below y=100
    fill(*w, 78, 40, 2, 60, Material::Wall);
    fill(*w, 50, 42, 28, 50, Material::Empty);      // trapped air
    return w;
}

std::uint64_t water_in(const World& w) { return w.water_quantity({50, 42, 28, 58}); }

void bulk_transport_conserves_and_resists() {
    auto one = bell(true, 1, true), four = bell(true, 4, true), open = bell(false, 4, true);
    const auto water = one->water_quantity({0, 0, 128, 128});
    const auto start_inside = water_in(*one);
    for (int tick = 1; tick <= 400; ++tick) {
        for (auto* w : {one.get(), four.get(), open.get()}) (void)w->tick();
        check(!one->has_failed() && !four->has_failed() && !open->has_failed(), "bulk transport quarantined");
        check(one->physical_state_hash() == four->physical_state_hash(),
              "bulk transport differs between one and four workers at tick " + std::to_string(tick));
        for (auto* w : {one.get(), open.get()}) {
            check(w->water_quantity({0, 0, 128, 128}) == water, "bulk transport changed the Water quantity");
            const auto q = w->quantity_ledger();
            std::uint64_t produced = q.baseline_water, consumed = 0;
            for (const auto& flow : q.kinds) { produced += flow.produced; consumed += flow.consumed; }
            check(q.water_visible + q.water_overfill == produced - consumed, "bulk Water ledger did not close");
        }
        const auto g = one->gas_ledger();
        check(g.created + g.absorbed == g.vented + g.collapsed + g.amount_live, "bulk gas balance does not close");
    }
    // Deep pressure pushes Water up into the bell; trapped air resists it.
    check(water_in(*open) > start_inside, "pressure never lifted Water into the gas-free bell");
    check(water_in(*one) + 4U * 255U < water_in(*open), "trapped air did not resist the rising Water");
    check(!one->gas_compartments().empty(), "the bell's air was not kept as a pocket");
    // Restore continuity with the same execution configuration.
    const auto bytes = one->save_physical_state();
    auto restored = World::restore_physical_state(one->config(), bytes);
    for (int tick = 0; tick < 40; ++tick) {
        (void)one->tick(); (void)restored->tick();
        check(one->physical_state_hash() == restored->physical_state_hash(), "restored bulk transport diverged");
    }
    // Refusals: no Wave beside it, PressureFlow Water required.
    bool refused = false;
    try { auto c = base_config(2, 1); c.pressure_bulk_transport = true; c.wave_flow.enabled = true; World w(c); }
    catch (const std::invalid_argument&) { refused = true; }
    check(refused, "bulk transport accepted wave_flow");
    refused = false;
    try { WorldConfig c; c.pressure_bulk_transport = true; World w(c); } catch (const std::invalid_argument&) { refused = true; }
    check(refused, "bulk transport accepted a non-PressureFlow Water policy");
}

std::unique_ptr<World> vessels(std::uint32_t workers) {
    auto config = base_config(2, workers);
    config.pressure_bulk_transport = true;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 128, 128};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 120, 128, 8, Material::Wall);
    fill(*w, 0, 0, 2, 120, Material::Wall);
    fill(*w, 126, 0, 2, 120, Material::Wall);
    fill(*w, 62, 8, 4, 104, Material::Wall);    // divider, open below y = 112
    fill(*w, 2, 24, 60, 96, Material::Water);   // high left chamber
    fill(*w, 66, 96, 60, 24, Material::Water);  // low right chamber
    fill(*w, 80, 10, 24, 24, Material::Water);  // a block falling into it
    return w;
}

void bulk_transport_keeps_bodies_whole_and_transmits() {
    auto one = vessels(1), four = vessels(4);
    const RectI64 left{2, 0, 60, 120};
    const auto before = one->water_quantity(left);
    for (int tick = 1; tick <= 300; ++tick) {
        (void)one->tick(); (void)four->tick();
        check(one->physical_state_hash() == four->physical_state_hash(),
              "bulk vessels differ between one and four workers at tick " + std::to_string(tick));
    }
    check(before - one->water_quantity(left) >= 600U * 255U, "pressure did not push Water under the divider");
    int holes = 0, thin = 0;
    for (int y = 1; y < 119; ++y)
        for (int x = 3; x < 125; ++x) {
            if (one->get(x - 1, y) != Material::Water || one->get(x + 1, y) != Material::Water ||
                one->get(x, y - 1) != Material::Water || one->get(x, y + 1) != Material::Water) continue;
            if (one->get(x, y) == Material::Empty) ++holes;
            else if (one->get(x, y) == Material::Water && one->liquid_mass(x, y) < 128U) ++thin;
        }
    check(holes <= 4, "bulk Water body has " + std::to_string(holes) + " interior holes");
    check(thin <= 16, "bulk Water body has " + std::to_string(thin) + " thin interior cells");
}

std::unique_ptr<World> drop_scene(std::uint32_t workers) {
    auto config = base_config(2, workers);
    config.pressure_bulk_transport = true;
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 64, 256};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 248, 64, 8, Material::Wall);
    fill(*w, 24, 8, 16, 32, Material::Water);
    return w;
}

void bulk_falls_accelerate_and_stay_whole() {
    auto one = drop_scene(1), four = drop_scene(4);
    const RectI64 all{0, 0, 64, 248};
    const auto water = one->water_quantity(all);
    const auto lowest = [](const World& w) {
        for (int y = 247; y >= 0; --y)
            for (int x = 0; x < 64; ++x) if (w.get(x, y) == Material::Water) return y;
        return -1;
    };
    for (int tick = 1; tick <= 300; ++tick) {
        (void)one->tick(); (void)four->tick();
        check(one->physical_state_hash() == four->physical_state_hash(),
              "bulk fall differs between one and four workers at tick " + std::to_string(tick));
        check(one->water_quantity(all) == water, "bulk fall changed the Water quantity at tick " + std::to_string(tick));
        if (tick == 50) {
            // One row per tick would put the block's lowest row at 89.
            check(lowest(*one) >= 39 + 100, "falling Water did not accelerate (lowest row " +
                  std::to_string(lowest(*one)) + ")");
            int cells = 0;
            for (int y = 0; y < 248; ++y)
                for (int x = 0; x < 64; ++x) cells += one->get(x, y) == Material::Water ? 1 : 0;
            check(cells >= 16 * 32 - 8, "the falling block broke up (" + std::to_string(cells) + " cells)");
        }
    }
    int top = 248;
    for (int y = 0; y < 248 && top == 248; ++y)
        for (int x = 0; x < 64; ++x) if (one->get(x, y) == Material::Water) { top = y; break; }
    check(248 - top <= 16, "the landed block still stands " + std::to_string(248 - top) + " rows tall");
}

std::unique_ptr<World> ledge_scene(std::uint32_t workers, int depth = 50, bool inertia = false) {
    auto config = base_config(2, workers);
    config.pressure_bulk_transport = true;
    check(!inertia,"inertia is outside maritime B2 admission");
    auto w = std::make_unique<World>(config);
    const RectI64 extent{0, 0, 192, 160};
    w->reserve_region(extent);
    w->configure_transient_obstacles(extent);
    fill(*w, 0, 152, 192, 8, Material::Wall);
    fill(*w, 40, 120, 120, 4, Material::Wall);   // shelf, open at x = 40
    fill(*w, 156, 40, 4, 80, Material::Wall);    // far wall
    fill(*w, 40, 120 - depth, 116, depth, Material::Water);
    return w;
}

void bulk_open_face_draws_down() {
    auto one = ledge_scene(1), four = ledge_scene(4);
    const RectI64 all{0, 0, 192, 152}, shelf{40, 0, 116, 120};
    const auto water = one->water_quantity(all);
    std::unique_ptr<World> restored;
    for (int tick = 1; tick <= 120; ++tick) {
        (void)one->tick(); (void)four->tick();
        if (restored != nullptr) {
            (void)restored->tick();
            check(one->physical_state_hash() == restored->physical_state_hash(),
                  "restored open face diverged at tick " + std::to_string(tick));
        }
        check(one->physical_state_hash() == four->physical_state_hash(),
              "open face differs between one and four workers at tick " + std::to_string(tick));
        check(one->water_quantity(all) == water, "open face changed the Water quantity at tick " + std::to_string(tick));
        // Mid-pour save/restore continuity.
        if (tick == 60) restored = World::restore_physical_state(one->config(), one->save_physical_state());
    }
    // The one-cell-per-tick body kept about 4624 cells on the shelf and the
    // far column full (50 rows) at tick 120.
    const auto left = one->water_quantity(shelf) / 255U;
    check(left <= 4000U, "the open face drained too slowly (" + std::to_string(left) + " cells left)");
    int far = 0;
    for (int y = 0; y < 120; ++y) far += one->get(150, y) == Material::Water ? 1 : 0;
    check(far <= 45, "the drawdown never reached the far wall (" + std::to_string(far) + " rows)");
}

constexpr RectI64 kExtent{-8,-8,96,48};
std::unique_ptr<World> scene(const WorldConfig& config) {
    auto w = std::make_unique<World>(config);
    w->reserve_region(kExtent);
    w->configure_transient_obstacles(kExtent);
    fill(*w, -8, 36, 96, 4, Material::Wall);
    fill(*w, -8, -8, 2, 44, Material::Wall);
    fill(*w, 86, -8, 2, 44, Material::Wall);
    fill(*w, -6, 22, 40, 14, Material::Water);           // open basin
    for (const int x0 : {40, 62}) {                        // sealed rooms
        fill(*w, x0, 12, 20, 24, Material::Wall);
        fill(*w, x0 + 2, 14, 16, 20, Material::Empty);
        fill(*w, x0 + 2, 24, 16, 10, Material::Water);
    }
    return w;
}

void move_masks(World& w, int tick) {
    w.clear_transient_obstacles();
    // Body 1 sweeps through air and Water of the open basin.
    const int x1 = 2 + (tick % 28), y1 = 14 + (tick / 7) % 12;
    for (int dy = 0; dy < 4; ++dy)
        for (int dx = 0; dx < 3; ++dx) (void)w.set_transient_obstacle(x1 + dx, y1 + dy, 1);
    // Body 2 rests on a sealed room's roof, then occasionally dips into the vent.
    const int y2 = (tick / 23) % 2 == 0 ? 8 : 11;
    for (int dy = 0; dy < 3; ++dy)
        for (int dx = 0; dx < 3; ++dx) (void)w.set_transient_obstacle(48 + dx, y2 + dy, 2);
}

void edit(World& w, int tick) {
    // Open and reseal a vent in the first room's roof every 40 ticks.
    if (tick % 40 == 10) fill(w, 49, 12, 2, 2, Material::Empty);
    if (tick % 40 == 30) fill(w, 49, 12, 2, 2, Material::Wall);
}

void ledgers_close(const World& w, std::uint64_t water) {
    check(!w.has_failed(), "tick quarantined");
    check(w.water_quantity(kExtent) == water, "closed Water quantity changed");
    const auto g = w.gas_ledger();
    std::uint64_t live = 0;
    const auto table = w.gas_compartments();
    for (const auto& c : table) live += c.amount;
    check(g.amount_live == live && g.created + g.absorbed == g.vented + g.collapsed + g.amount_live,
          "gas balance does not close");
    for (int y = kExtent.y; y < kExtent.y + kExtent.height; ++y)
        for (int x = kExtent.x; x < kExtent.x + kExtent.width; ++x) {
            const auto label = w.pressure_cell(x, y).gas;
            if (label == 0U || label == kVacuumLabel || label == kAtmosphereLabel) continue;
            bool live_label = false;
            for (const auto& c : table) live_label = live_label || c.id == label;
            check(live_label, "stored label refers to a retired compartment");
        }
}

void moving_masks_and_reservoirs() {
    auto config=base_config(2,1);config.pressure_bulk_transport=true;
    auto a=scene(config);config.worker_threads=4;auto b=scene(config);
    const auto total=a->water_quantity(kExtent);
    std::uint64_t held_a=0,held_b=0;
    const auto step=[&](World& w,std::uint64_t& held,int tick) {
        move_masks(w,tick);edit(w,tick);
        check(w.transient_obstacle_at(2+tick%28,14+(tick/7)%12)==1,"B2 host did not reinstall its actual mask domain");
        held+=w.withdraw_water_quantity(3+tick%24,29,47);
        if(tick%3==0)held-=w.deposit_water_quantity(6+tick%25,17,static_cast<std::uint32_t>(std::min<std::uint64_t>(held,41)),64);
        (void)w.tick();ledgers_close(w,total-held);
        for(std::uint16_t id:{1U,2U})check(w.transient_contact_impulse_x(id)==w.transient_water_contact_impulse_x(id)
            && w.transient_contact_impulse_y(id)==w.transient_water_contact_impulse_y(id),"B2 body force escaped Water partition");
    };
    for(int tick=1;tick<=180;++tick){
        step(*a,held_a,tick);step(*b,held_b,tick);
        if (held_a!=held_b || a->physical_state_hash()!=b->physical_state_hash()) {
            std::cerr<<"BULK_MASK_DIFFERENCE tick="<<tick<<" held="<<held_a<<','<<held_b<<" hashes="<<a->physical_state_hash()<<','<<b->physical_state_hash()<<'\n';
            for(int y=-8;y<40;++y)for(int x=-8;x<88;++x){
                const auto p=a->pressure_cell(x,y),q=b->pressure_cell(x,y);
                if(a->stored_material(x,y)!=b->stored_material(x,y)||a->stored_state_a(x,y)!=b->stored_state_a(x,y)||
                    p.flow!=q.flow||p.overfill!=q.overfill||p.gas!=q.gas||a->pressure_bulk_fall_speed(x,y)!=b->pressure_bulk_fall_speed(x,y))
                    std::cerr<<x<<','<<y<<" material="<<int(a->stored_material(x,y))<<','<<int(b->stored_material(x,y))<<" mass="<<a->stored_state_a(x,y)<<','<<b->stored_state_a(x,y)<<" flow="<<p.flow<<','<<q.flow<<" gas="<<p.gas<<','<<q.gas<<" fall="<<int(a->pressure_bulk_fall_speed(x,y))<<','<<int(b->pressure_bulk_fall_speed(x,y))<<'\n';
            }
        }
        check(held_a==held_b && a->physical_state_hash()==b->physical_state_hash(),"B2 masks/reservoirs differ across worker counts at tick "+std::to_string(tick));
        if(tick==90){
            a->clear_transient_obstacles();b->clear_transient_obstacles();
            b=World::restore_physical_state(config,b->save_physical_state());
            // CYPS8, like ordinary PF, leaves the mechanical mask owner to
            // reconstruct its domain and generation-fenced body roster.
            b->configure_transient_obstacles(kExtent);
        }
    }
    check(held_a>0,"B2 reservoir witness never acquired real Water");
}

void marine_carrier_and_format() {
    auto w=drop_scene(1);
    for (int i=0;i<20;++i) (void)w->tick();
    check(w->physical_state_format_version()==8 && w->physical_state_hash_version()==8,"B2 must have explicit CYPS8 identity");
    int x=-1,y=-1;
    for(int j=0;j<248 && x<0;++j)for(int i=0;i<64;++i)
        if(w->pressure_bulk_fall_speed(i,j)>0){x=i;y=j;break;}
    check(x>=0,"actual B2 downward carrier not exercised");
    const auto sample=marine_water::observe(*w,x,y,1./60.);
    const auto speed=w->pressure_bulk_fall_speed(x,y);
    check(sample.solver==marine_water::Solver::PressureBulk && sample.flow_observed
        && std::abs(sample.vy-speed*60./16.)<1e-9,"adapter must expose actual downward carrier units");
    const auto before=w->water_quantity({0,0,64,256});
    const auto removed=w->withdraw_water_quantity(x,y,17);
    check(removed==17 && w->pressure_bulk_fall_speed(x,y)==speed,"partial pump withdrawal erased falling remainder");
    check(w->deposit_water_quantity(x,y,8)==8,"B2 pump deposit refused available room");
    const auto mixed=static_cast<std::uint8_t>(std::uint64_t(speed)*(sample.quantity-17)/(sample.quantity-9));
    check(w->pressure_bulk_fall_speed(x,y)==mixed,"B2 pump inflow did not mix zero vertical velocity");
    check(w->water_quantity({0,0,64,256})+9==before,"B2 external plus internal Water ledger drift");
    check(w->relocate_stored_cell(x,y,10,10),"body displacement did not move actual B2 cell");
    check(w->pressure_bulk_fall_speed(10,10)==mixed && w->pressure_bulk_fall_speed(x,y)==0,"B2 carrier did not follow authoritative relocation");
    const auto state=w->physical_state_hash();
    w->set(10,10,Material::Water);
    check(w->pressure_bulk_fall_speed(10,10)==0 && w->physical_state_hash()!=state,"paint must retire old B2 velocity");
    const auto bytes=w->save_physical_state();
    auto restored=World::restore_physical_state(w->config(),bytes);
    for(int tick=0;tick<40;++tick){
        (void)w->tick();(void)restored->tick();
        check(w->physical_state_hash()==restored->physical_state_hash(),"marine B2 exchange/save continuation differs");
    }
    auto other=w->config();other.pressure_bulk_transport=false;
    bool refused=false;try{(void)World::restore_physical_state(other,bytes);}catch(const std::invalid_argument&){refused=true;}
    check(refused,"CYPS8 silently restored into ordinary PF");
    auto wrong=base_config(2,1);wrong.pressure_bulk_transport=true;wrong.pressure_gas_compartment_capacity=2048;
    refused=false;try{World q(wrong);}catch(const std::invalid_argument&){refused=true;}
    check(refused,"unqualified B2 gas capacity admitted");
}
} // namespace
int main(){try{
    bulk_transport_conserves_and_resists();
    bulk_transport_keeps_bodies_whole_and_transmits();
    bulk_falls_accelerate_and_stay_whole();
    bulk_open_face_draws_down();
    marine_carrier_and_format();
    moving_masks_and_reservoirs();
    std::cout<<"MARINE_PRESSURE_BULK: "<<checks<<" checks, 0 failures\n";return 0;
}catch(const std::exception& e){std::cerr<<"MARINE_PRESSURE_BULK FAILED after "<<checks<<": "<<e.what()<<'\n';return 1;}}
