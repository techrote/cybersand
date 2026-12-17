// Linked to the scratch-only header produced by run_omitted_gravity_shadow.py.
#include "world_lane_shadow.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <stdexcept>
#include <vector>

namespace m5_debris::world_v2 {
std::array<std::uint64_t, 8> observed{};
std::size_t observed_count{};
bool overflow{};
void shadow_gravity_skipped(std::uint64_t piece) noexcept {
    if (observed_count == observed.size()) { overflow = true; return; }
    observed[observed_count++] = piece;
}
}
using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
using cybersand::World;
namespace {
void require(bool ok, const char* msg) { if (!ok) throw std::runtime_error(msg); }
OwnerContactDecision propose(void*, const OwnerContactRequest& r) noexcept {
    OwnerContactDecision d; d.disposition=OwnerContactDisposition::resolve; d.receipt=r.serial; return d;
}
bool ack(void*, const OwnerContactRequest&, const OwnerContactDecision&) noexcept { return true; }
std::vector<std::uint64_t> snapshot(Lane& lane,int x) {
    std::vector<std::uint64_t> result;
    for (const auto& p:lane.completed(true).motion)
        if (p.asleep && floor_cell(p.q).x==x) result.push_back(p.id);
    std::sort(result.begin(),result.end());
    return result;
}
std::vector<std::uint64_t> actual() {
    require(!overflow,"shadow recorder overflow");
    std::vector<std::uint64_t> result(observed.begin(),observed.begin()+static_cast<std::ptrdiff_t>(observed_count));
    std::sort(result.begin(),result.end());
    require(std::adjacent_find(result.begin(),result.end())==result.end(),"duplicate actual skip");
    return result;
}
void reset() { observed_count=0; overflow=false; }
}
int main() try {
    World w;
    w.reserve_region({0,0,64,64});w.reserve_temperature_region({0,0,64,64});
    w.set_simulation_region(cybersand::RectI64{0,0,64,64});w.configure_transient_obstacles({0,0,64,64},true);
    for (int x=0; x<64; ++x) w.set(x,60,Material::Wall);
    (void)w.tick();
    cybersand::object_shard::Config cfg; cfg.scenario=0; cfg.world_bounds={0,0,64,64};
    cfg.limits.max_area=4096;cfg.limits.max_total_area=4096;
    cybersand::object_shard::Coordinator coordinator(w,cfg);
    Lane lane(w,42,64,64,8,Contact::finite,PeerSupport::provisional,RestSupport::completed_hard_below,
              GravityLaw::original_60_ballistic);
    require(!lane.debris_sleep() && lane.set_debris_sleep(true),"opt-in disabled or unavailable");
    require(lane.set_owner_contact_resolver(nullptr,propose,ack),"register scripted owner");
    for (int x:{8,16}) {
        for (int y=8;y<12;++y) w.set(x,y,Material::Wood);
        require(w.set_transient_obstacle(x,12,x==8?100:101),"two separate shelves");
        for (int y=8;y<12;++y) require(lane.admit({x,y},{0,256})==Admission::accepted,"claim admission");
    }
    const auto inventory=w.quantity_ledger().material_cells;
    auto advance=[&]() {
        reset(); const auto start=w.completed_tick_index();
        const auto sleeps=lane.stats().asleep_now;
        const auto updates=lane.stats().updates;
        require(!lane.begin_interval(0)&&observed_count==0&&w.completed_tick_index()==start&&
                lane.stats().updates==updates,"invalid segment emits no shadow");
        require(lane.begin_interval(4),"begin actual interval");
        auto seen=actual();
        require(!lane.begin_interval(4)&&actual()==seen,"already-open interval cannot emit duplicate shadow");
        (void)w.tick(); require(lane.finish_interval(),"complete actual interval");
        require(w.completed_tick_index()==start+1&&w.quantity_ledger().material_cells==inventory,"semantic tick and custody");
        return std::pair{sleeps, seen};
    };
    bool newly_asleep_excluded=false;
    for (int i=0;i<85 && lane.stats().asleep_now!=8;++i) {
        const auto [before, seen]=advance();
        require(seen.size()==before,"stable shelf skips exactly pre-existing sleepers");
        if (lane.stats().asleep_now>before) {
            auto after=snapshot(lane,8); const auto right=snapshot(lane,16);
            after.insert(after.end(),right.begin(),right.end());
            require(after.size()>seen.size(),"newly asleep not in actual skip cohort");
            newly_asleep_excluded=true;
        }
    }
    require(newly_asleep_excluded&&lane.stats().asleep_now==8,"two fully settled shelves");
    const auto left=snapshot(lane,8), right=snapshot(lane,16);
    require(left.size()==4&&right.size()==4,"exact root populations");
    auto both=left;both.insert(both.end(),right.begin(),right.end());std::sort(both.begin(),both.end());
    require(advance().second==both,"all settled serials skipped exactly once");
    constexpr std::array<std::uint16_t,1> moving{100};
    require(lane.set_moving_supports(moving),"mask 100 moving");
    require(advance().second==right && lane.stats().asleep_now==4,"moving root excluded before gravity skip");
    require(lane.set_debris_sleep(false),"turn off experimental sleep");
    require(advance().second.empty()&&lane.stats().asleep_now==0,"OFF emits no skip");
    std::cout<<"{\"case\":\"omitted-gravity-shadow\",\"status\":\"PASS\",\"settled_skips\":8,"
             <<"\"after_root100_moves\":4,\"sleep_off_skips\":0,\"new_sleep_excluded\":true,"
             <<"\"invalid_and_repeated_begin_refused\":true,\"scope\":\"native_observer_no_load_application\"}\n";
} catch(const std::exception& e) {
    std::cerr<<"OMITTED_GRAVITY_SHADOW_FAILURE: "<<e.what()<<'\n';return 1;
}
