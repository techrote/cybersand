// Linked to the scratch-only header produced by run_omitted_gravity_shadow.py.
#include "world_lane_shadow.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <array>
#include <cstdint>
#include <iostream>
#include <map>
#include <stdexcept>
#include <vector>

namespace m5_debris::world_v2 {
struct ShadowRow { std::uint64_t id; Pos cell; std::uint16_t mask; };
std::array<ShadowRow, 8> observed{};
std::size_t observed_count{};
bool overflow{};
void shadow_gravity_skipped(const Piece& piece) noexcept {
    if (observed_count == observed.size()) { overflow = true; return; }
    observed[observed_count++] = {piece.id,floor_cell(piece.q),piece.support_mask};
}
}
using namespace m5_debris;
using namespace m5_debris::world_v2;
using cybersand::Material;
using cybersand::World;
namespace {
void require(bool ok, const char* msg) { if (!ok) throw std::runtime_error(msg); }
bool hold_partial{};
OwnerContactDecision propose(void*, const OwnerContactRequest& r) noexcept {
    OwnerContactDecision d;
    d.disposition=hold_partial&&r.mask_id==102?OwnerContactDisposition::hold:OwnerContactDisposition::resolve;
    d.receipt=r.serial;return d;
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
    std::vector<std::uint64_t> result;
    for(std::size_t i=0;i<observed_count;++i) result.push_back(observed[i].id);
    std::sort(result.begin(),result.end());
    require(std::adjacent_find(result.begin(),result.end())==result.end(),"duplicate actual skip");
    return result;
}

constexpr bool unit_omitted_gravity() {
    RationalMotionResidual state{};
    const auto step=rational_vertical_step(0,speed_cap,state);
    return 15*step.velocity+state.velocity==64; // selected native owner converts vy15 / 64
}
static_assert(unit_omitted_gravity());
struct Load { unsigned count{}; int moment{}; };
std::array<Load,2> reduce(std::vector<ShadowRow> rows, const World& w) {
    std::sort(rows.begin(),rows.end(),[](const auto& a,const auto& b){return a.cell.y>b.cell.y;});
    std::map<std::pair<int,int>,std::uint16_t> rooted;
    std::array<Load,2> loads{};
    for(const auto& r:rows) {
        const auto below=std::pair{r.cell.x,r.cell.y+1};
        auto root=r.mask;
        if(root) require(w.transient_obstacle_at(below.first,below.second)==root,"stale terminal root");
        else {
            const auto next=rooted.find(below);
            require(next!=rooted.end(),"missing actual skipped support");
            root=next->second;
        }
        require(root==100||root==101,"unrecognized root");
        require(rooted.emplace(std::pair{r.cell.x,r.cell.y},root).second,"duplicate skipped cell");
        const auto i=root-100;
        const int com_cell=i==0?10:14; // fictional owner COM x at cell center for the signed-moment check
        ++loads[i].count;
        loads[i].moment+=r.cell.x-com_cell; // J_y = 1 per skipped unit-inertia carrier
    }
    return loads;
}
std::vector<ShadowRow> actual_rows() {
    (void)actual();
    return {observed.begin(),observed.begin()+static_cast<std::ptrdiff_t>(observed_count)};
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
    Lane lane(w,42,64,64,9,Contact::finite,PeerSupport::provisional,RestSupport::completed_hard_below,
              GravityLaw::original_60_ballistic);
    require(!lane.debris_sleep() && lane.set_debris_sleep(true),"opt-in disabled or unavailable");
    require(lane.set_owner_contact_resolver(nullptr,propose,ack),"register scripted owner");
    for (int x:{8,16}) {
        for (int y=8;y<12;++y) w.set(x,y,Material::Wood);
        require(w.set_transient_obstacle(x,12,x==8?100:101),"two separate shelves");
        for (int y=8;y<12;++y) require(lane.admit({x,y},{0,256})==Admission::accepted,"claim admission");
    }
    auto inventory=w.quantity_ledger().material_cells;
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
    const auto loads=reduce(actual_rows(),w);
    require(loads[0].count==4&&loads[1].count==4&&loads[0].moment==-8&&loads[1].moment==8,
            "mirrored terminal COMs get equal impulse and opposite moments");
    auto orphan=actual_rows();
    const auto orphan_root=std::find_if(orphan.begin(),orphan.end(),[](const auto& r){return r.mask==100;});
    require(orphan_root!=orphan.end(),"expected root 100 before removing its observation");
    orphan.erase(orphan_root);
    bool refused=false;
    try { (void)reduce(orphan,w); } catch(const std::runtime_error&) { refused=true; }
    require(refused,"missing actual support must not charge an invented owner");
    auto changed=actual_rows();
    const auto stale_root=std::find_if(changed.begin(),changed.end(),[](const auto& r){return r.mask==100;});
    require(stale_root!=changed.end(),"expected root 100 before corrupting its observation");
    stale_root->mask=101;
    refused=false;
    try { (void)reduce(changed,w); } catch(const std::runtime_error&) { refused=true; }
    require(refused,"stale terminal mask must be refused");
    // The skip branch runs in preparation, before a later independent contact can refuse.
    w.set(24,8,Material::Wood);
    require(w.set_transient_obstacle(24,10,102),"third support for forward-hold control");
    require(lane.admit({24,8},{0,768})==Admission::accepted,"awake control admission");
    inventory=w.quantity_ledger().material_cells;
    hold_partial=true;
    reset();
    const auto held_tick=w.completed_tick_index();
    require(!lane.begin_interval(4)&&lane.preparation_pending()&&!lane.held()&&actual()==both,
            "later contact refusal exposes an uncommitted shadow, never a charge");
    require(w.completed_tick_index()==held_tick&&!lane.finish_interval(),"partial preparation cannot publish a completed interval");
    require(!lane.begin_interval(4)&&actual()==both,"retry of same held interval must not recapture skip serials");
    hold_partial=false;
    require(lane.begin_interval(4)&&actual()==both,"resume same prepared cohort only once");
    (void)w.tick();
    require(lane.finish_interval()&&w.completed_tick_index()==held_tick+1&&
            w.quantity_ledger().material_cells==inventory,"one completed boundary after forward continuation");
    constexpr std::array<std::uint16_t,1> moving{100};
    require(lane.set_moving_supports(moving),"mask 100 moving");
    require(advance().second==right && lane.stats().asleep_now==4,"moving root excluded before gravity skip");
    const auto changed_load=reduce(actual_rows(),w);
    require(changed_load[0].count==0&&changed_load[1].count==4&&changed_load[1].moment==8,
            "the moving owner receives no shadow load");
    require(lane.set_debris_sleep(false),"turn off experimental sleep");
    require(advance().second.empty()&&lane.stats().asleep_now==0,"OFF emits no skip");
    std::cout<<"{\"case\":\"omitted-gravity-shadow\",\"status\":\"PASS\",\"settled_skips\":8,"
             <<"\"after_root100_moves\":4,\"sleep_off_skips\":0,\"new_sleep_excluded\":true,"
             <<"\"virtual_owner_impulses\":[4,4],\"virtual_owner_moments\":[-8,8],"
             <<"\"invalid_and_repeated_begin_refused\":true,\"missing_and_stale_root_refused\":true,"
             <<"\"hold_retry_captures_once\":true,"
             <<"\"scope\":\"native_observer_no_load_application\"}\n";
} catch(const std::exception& e) {
    std::cerr<<"OMITTED_GRAVITY_SHADOW_FAILURE: "<<e.what()<<'\n';return 1;
}
