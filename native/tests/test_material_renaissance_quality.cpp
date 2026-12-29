// Actual World, with read-only access through its existing probe friendship.
// Do not also link world.cpp as a separate translation unit.
#include "../src/world.cpp"
#include <array>
#include <iostream>
#include <stdexcept>
#include <string>
#include <tuple>

namespace cybersand {
class PrecisionProbe {
public:
    struct Block { bool active; std::uint64_t deadline; };
    static Block block(const World& w, std::int64_t x, std::int64_t y) {
        const auto at = w.address(x, y);
        const auto* chunk = w.find_chunk(at.chunk);
        if (chunk == nullptr) return {false, 0};
        const auto size = w.config_.activity_block_size;
        const auto index = static_cast<std::size_t>(at.local_y / size) *
            static_cast<std::size_t>(chunk->activity_blocks_per_axis) +
            static_cast<std::size_t>(at.local_x / size);
        const auto& b = chunk->activity_blocks.at(index);
        return {b.active, b.next_interaction_tick};
    }
};
}

namespace {
using namespace cybersand;
void require(bool v, const std::string& message) { if (!v) throw std::runtime_error(message); }
WorldConfig config(unsigned quiet = 3, unsigned workers = 1) {
    WorldConfig c;
    c.sleep_after_quiet_ticks = quiet; c.worker_threads = workers; c.parallel_job_threshold = 1;
    return c;
}
void room(World& w, std::int64_t x, std::int64_t y, int width = 1, int height = 1) {
    w.reserve_region({x - 1, y - 1, width + 2, height + 2});
    for (auto yy = y - 1; yy <= y + height; ++yy)
        for (auto xx = x - 1; xx <= x + width; ++xx) w.set(xx, yy, Material::Wall);
}
void molten(World& w, std::int64_t x, std::int64_t y, std::uint16_t cooling) {
    require(w.set_cell_state(x, y, Material::MoltenGlass, cooling, 0), "fixture rejected");
}
auto tuple(const World& w, std::int64_t x, std::int64_t y) {
    return std::tuple{w.stored_material(x, y), w.stored_state_a(x, y),
                      w.stored_state_b(x, y), w.stored_temperature(x, y)};
}
void ticks(World& w, unsigned n) { for (unsigned i = 0; i < n; ++i) (void)w.tick(); }

void cold_countdown_survives_sleep() {
    constexpr std::array<std::pair<std::int64_t, std::int64_t>, 15> points{{
        {8,8},{9,8},{10,8},{11,8},{12,8},{31,31},{32,32},{63,63},{64,64},
        {127,127},{128,128},{-1,-1},{-32,-32},{-64,-64},{-128,-128}}};
    std::array<bool,4> phases{};
    for (const auto& [x,y] : points) {
        phases[temporal_lane_phase(x,y,4U,192U)] = true;
        for (const auto quiet : {1U,3U}) {
            World sleepy(config(quiet)), awake(config(1024));
            room(sleepy,x,y); room(awake,x,y); molten(sleepy,x,y,4); molten(awake,x,y,4);
            bool missing_deadline = false;
            for (unsigned step = 0; step < 20; ++step) {
                (void)sleepy.tick(); (void)awake.tick();
                require(tuple(sleepy,x,y) == tuple(awake,x,y),
                    "lost cooling opportunity x="+std::to_string(x)+" y="+std::to_string(y)+
                    " quiet="+std::to_string(quiet)+" tick="+std::to_string(sleepy.tick_index()));
                const auto b = PrecisionProbe::block(sleepy,x,y);
                if (!b.active && sleepy.stored_material(x,y) == Material::MoltenGlass)
                    missing_deadline = missing_deadline || b.deadline <= sleepy.tick_index() ||
                        b.deadline > sleepy.tick_index()+4U;
            }
            require(sleepy.stored_material(x,y) == Material::Glass,"isolated source did not finish");
            require(!missing_deadline,"sleeping cold source lacks bounded future deadline");
        }
    }
    require(std::all_of(phases.begin(),phases.end(),[](bool v){return v;}),"missing thermal phase");
    World long_lived(config()); room(long_lived,8,8); molten(long_lived,8,8,180); ticks(long_lived,728);
    require(long_lived.stored_material(8,8)==Material::Glass,"full countdown froze");
    const auto b=PrecisionProbe::block(long_lived,8,8);
    require(!b.active && b.deadline==0 && long_lived.tick().visited_cells==0,"finished Glass failed to rest");
}

void unchanged_heat_and_rest() {
    for (auto heat : {Material::Lava})
        for (auto initial : {std::uint16_t{0},std::uint16_t{7},std::uint16_t{180}}) {
            World w(config()); room(w,8,8,2); molten(w,8,8,initial);
            w.set(9,8,heat);
            ticks(w,32);
            require(w.stored_material(8,8)==Material::MoltenGlass && w.stored_state_a(8,8)==180,
                "visible heat must retain the existing 180 reset law");
            const auto b=PrecisionProbe::block(w,8,8);
            require(!b.active && b.deadline==0 && w.tick().visited_cells==0,"hot-180 fixed point failed to rest");
            w.set(9,8,Material::Wall); ticks(w,728);
            require(w.stored_material(8,8)==Material::Glass,"removing heat failed to restart cooling");
        }
    // Melt no longer keeps melt hot: an unheated pool sets from its skin inwards, while
    // Lava still holds melt it reaches through other melt, until the Lava goes.
    World pool(config()); room(pool,8,8,2); molten(pool,8,8,180); molten(pool,9,8,180); ticks(pool,728);
    require(pool.stored_material(8,8)==Material::Glass && pool.stored_material(9,8)==Material::Glass,"unheated pair never set");
    World held(config()); room(held,8,8,3); molten(held,8,8,180); molten(held,9,8,180); held.set(10,8,Material::Lava); ticks(held,1600);
    require(held.stored_material(8,8)==Material::MoltenGlass && held.stored_state_a(8,8)==180,"Lava stopped heating through melt");
    held.set(10,8,Material::Wall); ticks(held,1000);
    require(held.stored_material(8,8)==Material::Glass && held.stored_material(9,8)==Material::Glass,"melt outlived its heat source");
    for (auto temp : {std::int16_t{-300},std::int16_t{20000}}) {
        World w(config()); room(w,8,8); molten(w,8,8,4); w.set_temperature(8,8,temp); ticks(w,20);
        require(w.stored_material(8,8)==Material::Glass,"stored temperature changed thermal law");
    }
    World spark(config()); room(spark,8,7,1,2); molten(spark,8,8,4);
    require(spark.set_cell_state(8,7,Material::Spark,255,0),"Spark fixture rejected"); ticks(spark,20);
    require(spark.stored_material(8,8)==Material::Glass,"Spark must not become a MoltenGlass heat source");
}

void masks_regions_zero_and_restore() {
    World masked(config()); room(masked,8,8); molten(masked,8,8,4);
    masked.configure_transient_obstacles({0,0,32,32});
    require(masked.set_transient_obstacle(8,8,1),"source mask rejected");
    const auto retained=tuple(masked,8,8); ticks(masked,100);
    require(tuple(masked,8,8)==retained,"masked source cooled");
    masked.clear_transient_obstacles(); ticks(masked,20);
    require(masked.stored_material(8,8)==Material::Glass,"unmask failed to resume cooling");
    World hidden(config()); room(hidden,8,8,2); molten(hidden,8,8,4); molten(hidden,9,8,180);
    hidden.configure_transient_obstacles({0,0,32,32});
    require(hidden.set_transient_obstacle(9,8,2),"neighbor mask rejected"); ticks(hidden,20);
    require(hidden.stored_material(8,8)==Material::Glass && hidden.stored_state_a(9,8)==180,
        "hidden heat must be invisible without mutating retained material");
    World excluded(config()); room(excluded,8,8); molten(excluded,8,8,12); ticks(excluded,5);
    excluded.set_simulation_region(RectI64{1024,1024,64,64});
    const auto paused=tuple(excluded,8,8); ticks(excluded,100);
    require(tuple(excluded,8,8)==paused,"excluded region cooled");
    excluded.set_simulation_region(std::nullopt); ticks(excluded,52);
    require(excluded.stored_material(8,8)==Material::Glass,"region re-entry failed");
    World zero(config(1)); room(zero,8,8); molten(zero,8,8,0); ticks(zero,4);
    require(zero.stored_material(8,8)==Material::Glass,"zero state lost conversion opportunity");
    World original(config(1)); room(original,8,8); molten(original,8,8,16); ticks(original,3);
    auto restored=World::restore_physical_state(config(1),original.save_physical_state());
    require(restored->physical_state_hash()==original.physical_state_hash(),"restore lost physical identity");
    for (unsigned i=0;i<72;++i) {
        (void)original.tick(); (void)restored->tick();
        require(restored->physical_state_hash()==original.physical_state_hash(),"continuation diverged");
    }
}

void workers_and_growth_controls() {
    World one(config(3,1)),four(config(3,4));
    for (std::int64_t i=0;i<64;++i) {
        const auto x=8+(i%8)*128,y=8+(i/8)*128;
        room(one,x,y); room(four,x,y); molten(one,x,y,4); molten(four,x,y,4);
    }
    unsigned observed=0;
    for (unsigned i=0;i<24;++i) {
        (void)one.tick(); const auto stats=four.tick();
        observed=std::max(observed,static_cast<unsigned>(stats.worker_threads_observed));
        require(one.physical_state_hash()==four.physical_state_hash(),"workers 1/4 differ");
    }
    for (std::int64_t i=0;i<64;++i)
        require(one.stored_material(8+(i%8)*128,8+(i/8)*128)==Material::Glass,"distributed chamber stuck");
    std::cout << "configured_workers=4 observed_workers=" << observed << '\n';
    for (const auto material : {Material::Plant,Material::Fungus}) {
        World w(config()); room(w,0,0,24,24);
        for (int y=0;y<24;++y) for (int x=0;x<24;++x) w.set(x,y,Material::Empty);
        require(w.set_cell_state(12,12,material,32,0),"growth fixture rejected"); ticks(w,256);
        unsigned count=0,energy=0;
        for (int y=0;y<24;++y) for (int x=0;x<24;++x)
            if (w.stored_material(x,y)==material) {++count;energy+=w.stored_state_a(x,y);}
        require(count>1 && count+energy==33,"legacy growth budget changed or underflowed");
        require(w.quantity_ledger().water_visible==0,"dry growth created Water");
    }
}

std::uint64_t legacy_fingerprint() {
    World w(config());
    constexpr std::array<Material,10> materials{{Material::Paste,Material::Slush,Material::Brine,
        Material::Oil,Material::Smoke,Material::Steam,Material::Foam,Material::Plant,Material::Fungus,Material::Mite}};
    for (std::size_t i=0;i<materials.size();++i) {
        const auto x=static_cast<std::int64_t>(i)*8; room(w,x,8,5,4);
        for (int dy=0;dy<4;++dy) for (int dx=0;dx<5;++dx) w.set(x+dx,8+dy,Material::Empty);
        w.set(x+2,10,materials[i]);
    }
    std::uint64_t hash=14695981039346656037ULL;
    auto add=[&hash](std::uint64_t v) {for(unsigned i=0;i<8;++i){hash^=v&255U;hash*=1099511628211ULL;v>>=8U;}};
    for (unsigned step=0;step<192;++step) {
        (void)w.tick();
        for (int y=7;y<=12;++y) for (int x=-1;x<=78;++x) {
            add(static_cast<unsigned>(w.stored_material(x,y)));add(w.stored_state_a(x,y));
            add(w.stored_state_b(x,y));add(static_cast<std::uint16_t>(w.stored_temperature(x,y)));
        }
    }
    return hash;
}
}

int main(int argc,char** argv) {
    try {
        if (argc==2 && std::string(argv[1])=="--legacy-fingerprint") {
            std::cout << std::hex << legacy_fingerprint() << '\n'; return 0;
        }
        cold_countdown_survives_sleep(); unchanged_heat_and_rest();
        masks_regions_zero_and_restore(); workers_and_growth_controls();
        std::cout << "MATERIAL-RENAISSANCE-001 quality controls PASS\n"; return 0;
    } catch(const std::exception& e) {
        std::cerr << "MATERIAL-RENAISSANCE-001 quality controls FAIL: " << e.what() << '\n'; return 1;
    }
}
