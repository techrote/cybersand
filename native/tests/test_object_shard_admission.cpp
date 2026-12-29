#include "cybersand/object_shard_coordinator.hpp"

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <deque>
#include <limits>
#include <random>
#include <vector>

namespace cybersand::object_shard {
struct CoordinatorTestAccess {
    static const ComponentDiscovery& discovery(const Coordinator& coordinator) { return *coordinator.discovery_; }
    static World& world(Coordinator& coordinator) { return *coordinator.world_; }
};
}

// Independent reference: a fresh row-major World image, a deque flood fill and
// a separate visited bitmap. It does not read the production discovery cache,
// mutation journal, masks, candidate labels or rectangle decomposition.
namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
std::uint64_t checks{}, failures{};
void check(bool pass, const char* expression, int line) {
    ++checks;
    if (!pass) { ++failures; std::fprintf(stderr, "FAIL %d: %s\n", line, expression); }
}
#define CHECK(value) check((value), #value, __LINE__)
struct ReferenceComponent {
    Material material{};
    std::vector<std::uint32_t> cells;
    bool anchored{}, unknown_boundary{};
};
std::vector<ReferenceComponent> reference_components(const Coordinator& coordinator) {
    const auto bounds = coordinator.config().world_bounds;
    std::vector<Material> image(bounds.area());
    std::vector<bool> visited(image.size());
    for (std::size_t index = 0; index < image.size(); ++index)
        image[index] = coordinator.inspect_world(bounds.x + static_cast<std::int64_t>(index % bounds.width),
            bounds.y + static_cast<std::int64_t>(index / bounds.width)).material;
    std::vector<ReferenceComponent> result;
    for (std::uint32_t root = 0; root < image.size(); ++root) {
        if (visited[root] || (image[root] != Material::Wood && image[root] != Material::RedBrick)) continue;
        ReferenceComponent component;
        component.material = image[root];
        std::deque<std::uint32_t> frontier{root};
        visited[root] = true;
        while (!frontier.empty()) {
            const auto at = frontier.front(); frontier.pop_front();
            component.cells.push_back(at);
            const auto x = static_cast<int>(at % bounds.width), y = static_cast<int>(at / bounds.width);
            for (const auto& [dx, dy] : std::array<std::pair<int, int>, 4>{{{0,-1},{1,0},{0,1},{-1,0}}}) {
                const auto nx = x + dx, ny = y + dy;
                if (nx < 0 || ny < 0 || nx >= bounds.width || ny >= bounds.height) {
                    component.unknown_boundary = true; continue;
                }
                const auto neighbour = static_cast<std::uint32_t>(ny * bounds.width + nx);
                component.anchored = component.anchored || image[neighbour] == Material::Wall;
                if (image[neighbour] == component.material && !visited[neighbour]) {
                    visited[neighbour] = true; frontier.push_back(neighbour);
                }
            }
        }
        std::sort(component.cells.begin(), component.cells.end());
        result.push_back(std::move(component));
    }
    return result;
}
Config config() {
    Config result; result.scenario = 0; result.world_bounds = {0, 0, 128, 96}; return result;
}
void rectangle(Coordinator& coordinator, int x, int y, int width, int height,
               Material material = Material::Wood) {
    for (int row = 0; row < height; ++row) for (int column = 0; column < width; ++column)
        CHECK(coordinator.edit(x + column, y + row, {material, 0, 0, 200}).outcome == Outcome::Accepted);
}
Result await_preparation(Coordinator& coordinator, unsigned limit = 4096) {
    Result result;
    for (unsigned attempt = 0; attempt < limit; ++attempt) {
        result = coordinator.prepare_next();
        if (result.outcome == Outcome::Accepted) return result;
        if (result.outcome != Outcome::Busy && result.outcome != Outcome::Anchored && result.outcome != Outcome::Capacity)
            return result;
    }
    return result;
}
bool activate(Coordinator& coordinator, Handle handle) {
    for (const auto kind : {AckKind::PhysicsReserved, AckKind::TerrainInstalled, AckKind::BodyActivated}) {
        const auto snapshot = coordinator.snapshot();
        const auto* shard = coordinator.registry().find(handle);
        if (!shard) return false;
        const auto& geometry = shard->geometry();
        Acknowledgement receipt{handle, snapshot.promotion.transaction, handle.generation,
            snapshot.promotion.payload_digest, geometry.revision, geometry.mask_digest, geometry.shape_digest,
            kind, kind == AckKind::TerrainInstalled ? snapshot.promotion.terrain : std::span<const TerrainReceipt>{}};
        if (coordinator.acknowledge(receipt).outcome != Outcome::Accepted) return false;
    }
    return true;
}
void simultaneous_fragments_prefer_large_structure() {
    Coordinator coordinator(config());
    rectangle(coordinator, 8, 8, 1, 1);
    rectangle(coordinator, 18, 8, 2, 2);
    rectangle(coordinator, 28, 8, 3, 3);
    rectangle(coordinator, 55, 30, 20, 20);
    const auto oracle = reference_components(coordinator);
    CHECK(oracle.size() == 4);
    CHECK(std::count_if(oracle.begin(), oracle.end(), [](const auto& c) { return !c.anchored && !c.unknown_boundary; }) == 4);
    std::vector<std::uint32_t> admitted;
    for (unsigned slot = 0; slot < 3; ++slot) {
        const auto prepared = await_preparation(coordinator);
        CHECK(prepared.outcome == Outcome::Accepted);
        if (prepared.outcome != Outcome::Accepted) break;
        const auto* shard = coordinator.registry().find(prepared.shard);
        admitted.push_back(shard->counts().structural);
        CHECK(activate(coordinator, prepared.shard));
    }
    std::printf("Admission ordering: [%u,%u,%u], expected first=400\n",
        admitted.size() > 0 ? admitted[0] : 0, admitted.size() > 1 ? admitted[1] : 0,
        admitted.size() > 2 ? admitted[2] : 0);
    CHECK(admitted.size() == 3 && admitted.front() == 400);
    const auto remaining = reference_components(coordinator);
    CHECK(std::none_of(remaining.begin(), remaining.end(), [](const auto& c) { return c.cells.size() == 400; }));
    for (unsigned attempt = 0; attempt < 128; ++attempt) (void)coordinator.prepare_next();
    const auto before = coordinator.metrics().discovered_cells;
    for (unsigned attempt = 0; attempt < 128; ++attempt) (void)coordinator.prepare_next();
    const auto repeated = coordinator.metrics().discovered_cells - before;
    std::printf("Unchanged full-slot rediscovery over 128 calls: %llu cells\n", static_cast<unsigned long long>(repeated));
    CHECK(repeated == 0);
}
void discovery_budget_is_resumable() {
    auto settings = config(); settings.discovery_budget = 32;
    Coordinator coordinator(settings);
    rectangle(coordinator, 30, 25, 20, 20);
    const auto prepared = await_preparation(coordinator, 2048);
    std::printf("400-cell component with 32-work budget: %s (%s)\n", outcome_name(prepared.outcome), prepared.detail);
    CHECK(prepared.outcome == Outcome::Accepted);
    if (prepared.outcome == Outcome::Accepted) {
        const auto* shard = coordinator.registry().find(prepared.shard);
        CHECK(shard->counts().structural == 400);
        // The first observer of the batched seed must already see its exact
        // surface, including the empty carrier ring around the 20 by 20 slab.
        for (std::size_t i = 0; i < shard->area(); ++i) {
            const auto x = i % shard->bounds().width, y = i / shard->bounds().width;
            const bool surface = x >= 1 && x <= 20 && y >= 1 && y <= 20 &&
                (x == 1 || x == 20 || y == 1 || y == 20);
            CHECK(shard->surface(i) == surface);
        }
        CHECK(activate(coordinator, prepared.shard));
    }
}
Result finish_census(Coordinator& coordinator, unsigned limit = 8192) {
    Result result;
    for (unsigned attempt=0;attempt<limit;++attempt) {
        result=coordinator.prepare_next();
        CHECK(coordinator.snapshot().admission.work_last<=coordinator.config().discovery_budget);
        if (result.outcome==Outcome::Accepted || coordinator.snapshot().admission.census_complete) return result;
    }
    CHECK(false);
    return result;
}
void compare_reference_catalogue(Coordinator& coordinator) {
    const auto oracle=reference_components(coordinator);
    const auto& catalogue=CoordinatorTestAccess::discovery(coordinator);
    CHECK(catalogue.complete());CHECK(catalogue.roots().size()==oracle.size());
    std::vector<std::uint32_t> members;members.reserve(coordinator.config().world_bounds.area());
    std::vector<bool> matched(oracle.size());
    for (const auto root:catalogue.roots()) {
        const auto& c=catalogue.candidate(root);
        CHECK(catalogue.members(root,members));
        std::sort(members.begin(),members.end());
        std::size_t found=oracle.size();
        for (std::size_t i=0;i<oracle.size();++i) if (oracle[i].cells==members) {found=i;break;}
        CHECK(found<oracle.size());
        if (found==oracle.size()) continue;
        CHECK(!matched[found]);matched[found]=true;
        CHECK(c.cells==oracle[found].cells.size());CHECK(c.material==oracle[found].material);
        CHECK(c.anchored==oracle[found].anchored);CHECK(c.unknown_boundary==oracle[found].unknown_boundary);
    }
}
void ordinary_irregular_edits_match_independent_connectivity() {
    auto settings=config();settings.discovery_budget=37;
    Coordinator coordinator(settings);
    std::mt19937 random(0x001001U);
    for (unsigned revision=0;revision<80;++revision) {
        // Horizontal, diagonal and irregular cuts, hard replacements and
        // distinct cohesion materials all use the ordinary committed edit API.
        for (unsigned mutation=0;mutation<9;++mutation) {
            const auto x=20+static_cast<int>(random()%14),y=20+static_cast<int>(random()%14);
            const std::array<Material,5> choices{Material::Empty,Material::Wood,Material::Wood,Material::RedBrick,Material::Wall};
            CHECK(coordinator.edit(x,y,{choices[random()%choices.size()],0,0,200}).outcome==Outcome::Accepted);
        }
        const auto result=finish_census(coordinator);
        compare_reference_catalogue(coordinator);
        if (result.outcome==Outcome::Accepted) CHECK(coordinator.cancel(result.transaction).outcome==Outcome::Cancelled);
    }
    // A material at the resident edge is unknown, even if it also touches the
    // authored Wall frame. Diagonal Wall near-contact does not anchor Wood.
    CHECK(coordinator.edit(0,40,{Material::Wood,0,0,200}).outcome==Outcome::Accepted);
    CHECK(coordinator.edit(80,40,{Material::Wood,0,0,200}).outcome==Outcome::Accepted);
    CHECK(coordinator.edit(81,41,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
    const auto result=finish_census(coordinator);compare_reference_catalogue(coordinator);
    CHECK(coordinator.snapshot().admission.unknown_boundary>=1);
    if (result.outcome==Outcome::Accepted) CHECK(coordinator.cancel(result.transaction).outcome==Outcome::Cancelled);
}
void mutation_interrupts_and_resumes_large_component_without_loss() {
    auto settings=config();settings.discovery_budget=16;
    Coordinator coordinator(settings);
    rectangle(coordinator,25,20,40,30);
    bool partial=false;
    for (unsigned call=0;call<2048;++call) {
        const auto result=coordinator.prepare_next();
        CHECK(result.outcome!=Outcome::Accepted);
        if (coordinator.snapshot().admission.frontier_cells>0) {partial=true;break;}
    }
    CHECK(partial);
    // Touch the known first visited cell as well as the far cut: an edit
    // wholly ahead of the frontier is correctly incorporated without restart.
    CHECK(coordinator.edit(25,20,{Material::Empty,0,0,200}).outcome==Outcome::Accepted);
    for (int y=20;y<50;++y) CHECK(coordinator.edit(40,y,{Material::Empty,0,0,200}).outcome==Outcome::Accepted);
    const auto prepared=finish_census(coordinator);
    CHECK(prepared.outcome==Outcome::Accepted);compare_reference_catalogue(coordinator);
    CHECK(coordinator.snapshot().admission.interrupted_searches>0);
    if (prepared.outcome==Outcome::Accepted) {
        CHECK(coordinator.registry().find(prepared.shard)->counts().structural==24*30);
        CHECK(activate(coordinator,prepared.shard));
    }
    CHECK(reference_components(coordinator).size()==1);
}
void independent_capacity_reasons_do_not_hide_an_admissible_component() {
    auto settings=config();settings.limits.max_area=64;settings.limits.max_total_area=192;
    Coordinator coordinator(settings);
    rectangle(coordinator,12,12,8,8); // Count fits; padded bbox does not.
    rectangle(coordinator,35,12,9,9); // Count does not fit either.
    rectangle(coordinator,70,30,3,3); // Independently admissible.
    const auto prepared=finish_census(coordinator);
    CHECK(prepared.outcome==Outcome::Accepted);compare_reference_catalogue(coordinator);
    CHECK(coordinator.snapshot().admission.refused_geometry==2);
    bool count_reason=false,bbox_reason=false;
    for (const auto root:CoordinatorTestAccess::discovery(coordinator).roots()) {
        const auto reason=CoordinatorTestAccess::discovery(coordinator).candidate(root).reason;
        count_reason=count_reason || reason==AdmissionReason::ComponentCells;
        bbox_reason=bbox_reason || reason==AdmissionReason::BoundingBox;
    }
    CHECK(count_reason);CHECK(bbox_reason);
    if (prepared.outcome==Outcome::Accepted) {
        CHECK(coordinator.registry().find(prepared.shard)->counts().structural==9);
        CHECK(activate(coordinator,prepared.shard));
    }
    CHECK(reference_components(coordinator).size()==2);
}
ShardEditRequest erase_request(Coordinator& coordinator,Handle handle,std::uint32_t cell) {
    const auto* shard=coordinator.registry().find(handle);CHECK(shard!=nullptr);
    for (const auto& body:coordinator.snapshot().bodies) if (body.shard==handle)
        return {handle,coordinator.next_transaction(),body.body_generation,shard->geometry().revision,
            body.pose.pose_serial,shard->material_revision(),cell,shard->schedule(cell).incarnation,shard->payload(cell)};
    CHECK(false);return {};
}
bool acknowledge_cut(Coordinator& coordinator,Handle handle) {
    const auto* shard=coordinator.registry().find(handle);CHECK(shard!=nullptr);
    for (const auto& body:coordinator.snapshot().bodies) if (body.shard==handle) {
        const auto& geometry=shard->geometry();
        const auto kind=shard->counts().structural ? AckKind::GeometryInstalled : AckKind::BodyRetired;
        return coordinator.acknowledge({handle,body.transaction,body.body_generation,shard->payload_digest(),
            geometry.revision,geometry.mask_digest,geometry.shape_digest,kind,{}}).outcome==Outcome::Accepted;
    }
    return false;
}
void exact_owned_erasure_and_geometry_capacity() {
    auto settings=config();
    Coordinator coordinator(settings);rectangle(coordinator,30,30,5,5);
    const auto prepared=await_preparation(coordinator);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(activate(coordinator,prepared.shard));
    const auto* shard=coordinator.registry().find(prepared.shard);
    const auto origin=shard->bounds();const auto cell=3U*origin.width+3U;
    auto request=erase_request(coordinator,prepared.shard,cell);
    const auto revision=shard->geometry().revision;
    CHECK(coordinator.erase_shard(request).outcome==Outcome::Accepted);
    CHECK(coordinator.paused());CHECK(shard->counts().structural==24);
    CHECK(shard->geometry().revision==revision+1);CHECK(shard->geometry().shapes.size()==4);
    CHECK(shard->bounds().x==origin.x && shard->bounds().y==origin.y);
    const auto accounted=coordinator.accounting().authored_destroyed[static_cast<std::uint8_t>(Material::Wood)];
    CHECK(coordinator.erase_shard(request).outcome==Outcome::Accepted); // Receipt while ACK barrier is closed.
    CHECK(coordinator.accounting().authored_destroyed[static_cast<std::uint8_t>(Material::Wood)]==accounted);
    auto changed=request;++changed.incarnation;
    CHECK(coordinator.erase_shard(changed).outcome==Outcome::Stale);
    CHECK(acknowledge_cut(coordinator,prepared.shard));CHECK(!coordinator.paused());
    for (unsigned i=0;i<70;++i) {
        auto stale=erase_request(coordinator,prepared.shard,1U*origin.width+1U);++stale.body_generation;
        CHECK(coordinator.erase_shard(stale).outcome==Outcome::Stale);
    }
    CHECK(coordinator.erase_shard(request).outcome==Outcome::Expired);
    CHECK(shard->counts().structural==24);
    CHECK(coordinator.reset(0,19).outcome==Outcome::Accepted);
    CHECK(coordinator.erase_shard(request).outcome==Outcome::Retired);

    settings.limits.max_shapes=1;
    Coordinator limited(settings);rectangle(limited,30,30,5,5);
    const auto next=await_preparation(limited);CHECK(next.outcome==Outcome::Accepted);
    if (next.outcome!=Outcome::Accepted) return;
    CHECK(activate(limited,next.shard));
    const auto* exact=limited.registry().find(next.shard);
    const auto digest=exact->payload_digest(),geometry=exact->geometry().revision;
    const auto refused=erase_request(limited,next.shard,3U*exact->bounds().width+3U);
    CHECK(limited.erase_shard(refused).outcome==Outcome::Capacity);
    CHECK(limited.erase_shard(refused).outcome==Outcome::Capacity);
    CHECK(exact->payload_digest()==digest);CHECK(exact->geometry().revision==geometry);
    CHECK(exact->counts().structural==25);CHECK(!limited.paused());
    CHECK(limited.accounting().authored_destroyed[static_cast<std::uint8_t>(Material::Wood)]==0);
}
void remove_owned_structure(Coordinator& coordinator,Handle handle) {
    const auto* shard=coordinator.registry().find(handle);CHECK(shard!=nullptr);
    for (std::uint32_t cell=0;cell<shard->area();++cell) if (shard->structural(cell)) {
        const auto request=erase_request(coordinator,handle,cell);
        CHECK(coordinator.erase_shard(request).outcome==Outcome::Accepted);
        CHECK(acknowledge_cut(coordinator,handle));
    }
    CHECK(coordinator.step().outcome==Outcome::Accepted);
    CHECK(coordinator.registry().find(handle)==nullptr);
}
void admission_age_prevents_small_component_starvation_and_reuses_released_slot() {
    auto settings=config();settings.limits.max_shards=1;
    Coordinator coordinator(settings);
    rectangle(coordinator,8,8,1,1);
    for (unsigned round=0;round<4;++round) {
        const auto side=static_cast<int>(round)+3;
        rectangle(coordinator,30+static_cast<int>(round)*18,25,side,side);
        const auto prepared=await_preparation(coordinator);CHECK(prepared.outcome==Outcome::Accepted);
        if (prepared.outcome!=Outcome::Accepted) return;
        const auto expected=round==3 ? 1U : static_cast<unsigned>(side*side);
        CHECK(coordinator.registry().find(prepared.shard)->counts().structural==expected);
        CHECK(activate(coordinator,prepared.shard));
        for (unsigned call=0;call<16;++call) (void)coordinator.prepare_next();
        CHECK(coordinator.snapshot().admission.slots_used==1);
        CHECK(coordinator.snapshot().admission.deferred>=1);
        remove_owned_structure(coordinator,prepared.shard);
    }
    const auto remaining=reference_components(coordinator);
    CHECK(remaining.size()==1);CHECK(remaining[0].cells.size()==36);
}
void exact_shape_refusal_does_not_starve_other_eligible_geometry() {
    auto settings=config();settings.limits.max_shapes=2;
    Coordinator coordinator(settings);
    for (int y=10;y<20;++y) {
        CHECK(coordinator.edit(10,y,{Material::Wood,0,0,200}).outcome==Outcome::Accepted);
        if ((y&1)==0) for (int x=11;x<20;++x)
            CHECK(coordinator.edit(x,y,{Material::Wood,0,0,200}).outcome==Outcome::Accepted);
    }
    rectangle(coordinator,60,30,5,5);
    const auto prepared=await_preparation(coordinator);CHECK(prepared.outcome==Outcome::Accepted);
    if (prepared.outcome!=Outcome::Accepted) return;
    CHECK(coordinator.registry().find(prepared.shard)->counts().structural==25);
    bool exact_refusal=false;
    for (const auto root:CoordinatorTestAccess::discovery(coordinator).roots())
        exact_refusal=exact_refusal || CoordinatorTestAccess::discovery(coordinator).candidate(root).reason==AdmissionReason::ShapeLimit;
    CHECK(exact_refusal);CHECK(activate(coordinator,prepared.shard));
    const auto census=finish_census(coordinator);CHECK(census.outcome==Outcome::Capacity);
    const auto work=coordinator.metrics().discovered_cells;
    for (unsigned call=0;call<1000;++call) (void)coordinator.prepare_next();
    CHECK(coordinator.metrics().discovered_cells==work);
    CHECK(reference_components(coordinator)[0].cells.size()==55);
}
void session_metrics_are_distinct_from_process_history() {
    Coordinator coordinator(config());
    for (unsigned i=0;i<12;++i) CHECK(coordinator.step().outcome==Outcome::Accepted);
    const auto previous=coordinator.snapshot().metrics;
    CHECK(previous.steps==12);CHECK(previous.peak_bytes>0);
    CHECK(coordinator.reset(0,24).outcome==Outcome::Accepted);
    const auto reset=coordinator.snapshot();
    CHECK(reset.metrics.steps==0);CHECK(reset.metrics.promotions==0);CHECK(reset.metrics.maximum_pause_ns==0);
    CHECK(reset.lifetime_metrics.steps==12);CHECK(reset.lifetime_metrics.peak_bytes>=previous.peak_bytes);
    CHECK(coordinator.step().outcome==Outcome::Accepted);
    CHECK(coordinator.snapshot().metrics.steps==1);CHECK(coordinator.snapshot().lifetime_metrics.steps==13);
}
void ordinary_tree_trunk_horizontal_and_diagonal_cuts() {
    for (unsigned pattern=0;pattern<5;++pattern) {
        Config settings;settings.scenario=2;
        Coordinator coordinator(settings);
        const auto floor=settings.world_bounds.height-18;
        const auto trunk=settings.world_bounds.width/2;
        // Let the reference supported structure enter the catalogue first.
        const auto supported=finish_census(coordinator);CHECK(supported.outcome!=Outcome::Accepted);
        if (pattern==0) {
            for (int y=floor-31;y<floor;++y) for (int x=trunk-2;x<=trunk+1;++x)
                CHECK(coordinator.edit(x,y,{Material::Empty,0,0,200}).outcome==Outcome::Accepted);
        } else if (pattern<4) {
            const auto height=floor-6-static_cast<int>(pattern)*9;
            for (int x=trunk-14;x<trunk+18;++x)
                CHECK(coordinator.edit(x,height,{Material::Empty,0,0,200}).outcome==Outcome::Accepted);
        } else {
            // A two-cell staircase cut is a genuine four-connected separator;
            // diagonal visual proximity alone is not assumed to sever a bond.
            for (int x=trunk-14;x<trunk+18;++x) {
                const auto y=floor-48+(x-(trunk-14))/2;
                CHECK(coordinator.edit(x,y,{Material::Empty,0,0,200}).outcome==Outcome::Accepted);
                CHECK(coordinator.edit(x,y+1,{Material::Empty,0,0,200}).outcome==Outcome::Accepted);
            }
        }
        auto oracle=reference_components(coordinator);
        std::size_t largest=0;
        for (const auto& c:oracle) if (!c.anchored && !c.unknown_boundary) largest=std::max(largest,c.cells.size());
        CHECK(largest>=100);
        const auto prepared=finish_census(coordinator);CHECK(prepared.outcome==Outcome::Accepted);
        compare_reference_catalogue(coordinator);
        if (prepared.outcome==Outcome::Accepted) {
            CHECK(coordinator.registry().find(prepared.shard)->counts().structural==largest);
            CHECK(activate(coordinator,prepared.shard));
        }
    }
}
void transient_refusals_skip_large_candidate_and_retry_without_topology_change() {
    Coordinator coordinator(config());
    rectangle(coordinator,30,25,10,10);rectangle(coordinator,65,30,3,3);
    // Fault injection through the real World occupancy API: a host footprint
    // temporarily covers one exact source cell. It does not change inventory.
    auto& world=CoordinatorTestAccess::world(coordinator);
    CHECK(world.set_transient_obstacle(34,29,1));
    const auto blocked=finish_census(coordinator);
    CHECK(blocked.outcome==Outcome::Unsupported);
    CHECK(coordinator.registry().inventory_counts().total()==0);
    const auto blocked_work=coordinator.metrics().discovered_cells;
    const auto smaller=await_preparation(coordinator,16);
    CHECK(smaller.outcome==Outcome::Accepted);
    if (smaller.outcome!=Outcome::Accepted) return;
    CHECK(coordinator.registry().find(smaller.shard)->counts().structural==9);
    CHECK(coordinator.metrics().discovered_cells==blocked_work);
    CHECK(activate(coordinator,smaller.shard));
    // The real postcommit mask install clears the injected absent-body mask;
    // no source-material topology edit authorizes the subsequent retry.
    CHECK(world.transient_obstacle_at(34,29)==0);
    const auto larger=await_preparation(coordinator,32);
    CHECK(larger.outcome==Outcome::Accepted);
    if (larger.outcome==Outcome::Accepted) {
        CHECK(coordinator.registry().find(larger.shard)->counts().structural==100);
        CHECK(activate(coordinator,larger.shard));
    }
    CHECK(coordinator.registry().inventory_counts().structural==109);
}
void pending_relevant_work_stays_with_world_without_blocking_unrelated_component() {
    Coordinator coordinator(config());
    rectangle(coordinator,30,25,10,10);rectangle(coordinator,70,35,3,3);
    CHECK(CoordinatorTestAccess::world(coordinator).queue_explosion(34,29,2));
    const auto blocked=finish_census(coordinator);CHECK(blocked.outcome==Outcome::PendingEvent);
    CHECK(coordinator.registry().inventory_counts().total()==0);
    const auto unrelated=await_preparation(coordinator,16);CHECK(unrelated.outcome==Outcome::Accepted);
    if (unrelated.outcome!=Outcome::Accepted) return;
    CHECK(coordinator.registry().find(unrelated.shard)->counts().structural==9);
    // Preparation and commit use the same conservative affected bounds. The
    // queued event cannot become an unresolvable paused-state deadlock.
    CHECK(activate(coordinator,unrelated.shard));
    CHECK(coordinator.world().quantity_ledger().material_cells[static_cast<std::uint8_t>(Material::Wood)]==100);
    const auto before=coordinator.metrics().discovered_cells;
    for (unsigned call=0;call<64;++call) {
        const auto retry=coordinator.prepare_next();
        CHECK(retry.outcome==Outcome::Busy || retry.outcome==Outcome::PendingEvent);
    }
    // One postcommit invalidation pass is permitted; repeated live refusals
    // themselves never rerun the complete large-component connectivity search.
    const auto cached=coordinator.metrics().discovered_cells;
    for (unsigned call=0;call<64;++call) (void)coordinator.prepare_next();
    CHECK(coordinator.metrics().discovered_cells==cached);CHECK(cached>=before);
    CHECK(coordinator.registry().inventory_counts().structural==9);
}
}
// A part tied to the edge loses and gains surface cells without a new search. After every
// batch the catalogue must be the one a full search finds, and both must agree
// with a plain flood fill of the image: same parts, sizes, bounds and reasons.
void lost_surface_cells_leave_the_same_catalogue() {
    constexpr std::uint32_t W=160,H=96;
    std::mt19937 random(24);
    std::uint64_t peeled=0,grafted=0,quick_work=0,full_work=0,sliced=0;
    for (int scene=0;scene<6;++scene) {
        std::vector<std::uint8_t> solid(W*H);
        const auto fill=[&](unsigned x,unsigned y,unsigned w,unsigned h) {for (auto j=y;j<y+h;++j) for (auto i=x;i<x+w;++i) solid[j*W+i]=1;};
        fill(0,84,W,12);fill(20,20,6,64);fill(60,20,6,64);fill(100,20,6,64);
        for (unsigned y=20;y<84;y+=16) fill(16,y,96,3);
        fill(130,60,20,6);fill(130,40,4,4); // Two that hang free.
        const Limits limits{16,16384,65536,512};
        ComponentDiscovery quick({0,0,W,H},limits,true),full({0,0,W,H},limits,true);
        const auto material=[&](std::uint32_t at) {return solid[at] ? Material::Concrete : Material::Empty;};
        for (std::uint32_t at=0;at<W*H;++at) if (solid[at]) {quick.invalidate(at);full.invalidate(at);}
        const auto settle=[&] {
            while (!quick.complete()) quick_work+=quick.advance(4096,0,material);
            while (!full.complete()) full_work+=full.advance(4096,0,material);
        };
        settle();
        for (int round=0;round<120;++round) {
            std::vector<std::uint32_t> lost;
            const auto take=[&](std::uint32_t at) {if (solid[at]) {solid[at]=0;lost.push_back(at);}};
            if (round%5==4) { // A slot through whatever is there, as a cut makes.
                const auto x=random()%(W-8),y=random()%(H-8);const bool down=random()%2;
                for (unsigned i=0;i<8;++i) for (unsigned j=0;j<2;++j) take(down ? (y+i)*W+x+j : (y+j)*W+x+i);
            } else for (int tries=0;tries<400 && lost.size()<14;++tries) { // Surface cells, as acid takes them.
                const auto x=1+random()%(W-2),y=1+random()%(H-2),at=y*W+x;
                if (solid[at] && (!solid[at-1] || !solid[at+1] || !solid[at-W] || !solid[at+W] || random()%40==0)) take(at);
            }
            // Lava that sets and roots that grow: cells on a surface, a few in the open.
            if (scene%2) for (int tries=0;tries<400 && lost.size()<24;++tries) {
                const auto x=1+random()%(W-2),y=1+random()%(H-2),at=y*W+x;
                if (solid[at] || std::find(lost.begin(),lost.end(),at)!=lost.end()) continue;
                if (solid[at-1] || solid[at+1] || solid[at-W] || solid[at+W] || random()%60==0) {solid[at]=1;lost.push_back(at);}
            }
            std::shuffle(lost.begin(),lost.end(),random);
            const auto tell=[&](std::uint32_t at) {
                const bool here=solid[at]!=0;
                quick.structure_changed(at,here);
                if (!(here ? quick.graft(at,[&](std::uint32_t next) {return solid[next]!=0;}) : quick.peel(at))) quick.change(at,here);
            };
            for (const auto at:lost) tell(at);
            if (scene>=3) { // A few cells at a time, and the World goes on losing some meanwhile.
                std::vector<std::uint32_t> waiting;
                for (int slices=0;!quick.complete() || !waiting.empty();++slices) {
                    if (!quick.settling()) {for (const auto at:waiting) tell(at);waiting.clear();}
                    const auto spent=quick.advance(1U+static_cast<std::uint32_t>(random()%97U),0,material);
                    quick_work+=spent;CHECK(spent<=97U);sliced+=quick.settling();
                    if (slices<40 && random()%3==0) {
                        const auto at=static_cast<std::uint32_t>(random()%(W*H));
                        if (solid[at]) {solid[at]=0;lost.push_back(at);waiting.push_back(at);}
                    }
                }
            }
            for (const auto at:lost) {full.structure_changed(at,solid[at]!=0);full.invalidate(at);}
            settle();
            const auto listed=[](const ComponentDiscovery& from) {
                std::vector<std::array<std::uint32_t,7>> out;
                for (const auto root:from.roots()) {const auto& c=from.candidate(root);out.push_back({c.canonical,c.cells,c.min_x,c.min_y,c.max_x,c.max_y,static_cast<std::uint32_t>(c.reason)});}
                std::sort(out.begin(),out.end());return out;
            };
            // What stands may share a number, so only its cells are compared, below.
            const auto loose=[&](const ComponentDiscovery& from) {
                auto rows=listed(from);std::erase_if(rows,[](const auto& row) {return row[6]==static_cast<std::uint32_t>(AdmissionReason::UnknownBoundary);});return rows;
            };
            CHECK(loose(quick)==loose(full));
            std::uint32_t standing=0,counted=0,wrong=0;
            for (const auto root:quick.roots()) if (quick.candidate(root).reason==AdmissionReason::UnknownBoundary) counted+=quick.candidate(root).cells;
            std::vector<std::array<std::uint32_t,2>> found,reference;
            for (const auto root:quick.roots()) if (quick.candidate(root).reason!=AdmissionReason::UnknownBoundary) found.push_back({quick.candidate(root).canonical,quick.candidate(root).cells});
            std::sort(found.begin(),found.end());
            std::vector<std::uint8_t> seen(W*H);std::vector<std::uint32_t> open;
            for (std::uint32_t start=0;start<W*H;++start) if (solid[start] && !seen[start]) {
                open.assign(1,start);seen[start]=1;std::uint32_t cells=0;bool edge=false;std::vector<std::uint32_t> whole;
                while (!open.empty()) {
                    const auto at=open.back();open.pop_back();++cells;whole.push_back(at);
                    edge=edge || at%W==0 || at%W+1==W || at<W || at+W>=W*H;
                    const auto visit=[&](std::uint32_t next) {if (solid[next] && !seen[next]) {seen[next]=1;open.push_back(next);}};
                    if (at%W) visit(at-1);
                    if (at%W+1<W) visit(at+1);
                    if (at>=W) visit(at-W);
                    if (at+W<W*H) visit(at+W);
                }
                for (const auto at:whole) {const auto part=quick.part_of(at);wrong+=part==ComponentDiscovery::kNone || (quick.candidate(part).reason==AdmissionReason::UnknownBoundary)!=edge;}
                if (edge) standing+=cells; else reference.push_back({start,cells});
            }
            for (std::uint32_t at=0;at<W*H;++at) wrong+=!solid[at] && quick.part_of(at)!=ComponentDiscovery::kNone;
            CHECK(found==reference);CHECK(wrong==0);CHECK(standing==counted);
        }
        peeled+=quick.peeled_cells();grafted+=quick.grafted_cells();
    }
    std::printf("Surface cells: %llu lost and %llu gained without a search; %llu cells walked instead of %llu\n",static_cast<unsigned long long>(peeled),static_cast<unsigned long long>(grafted),
        static_cast<unsigned long long>(quick_work),static_cast<unsigned long long>(full_work));
    CHECK(peeled>1000 && grafted>1000 && quick_work*4U<full_work*3U && sliced>1000);
}

// A part too large for one piece parts where the least of it is crossed: here the bridge.
void an_oversize_part_comes_apart_at_its_thinnest() {
    constexpr std::uint32_t W=400,H=120;
    std::vector<std::uint8_t> solid(W*H);
    for (unsigned y=20;y<100;++y) for (unsigned x=20;x<380;++x) if (x<170 || x>=230 || (y>=50 && y<56)) solid[y*W+x]=1;
    ComponentDiscovery found({0,0,W,H},Limits{16,16384,65536,512},true);
    const auto material=[&](std::uint32_t at) {return solid[at] ? Material::Concrete : Material::Empty;};
    for (std::uint32_t at=0;at<W*H;++at) if (solid[at]) found.change(at,true);
    while (!found.complete()) (void)found.advance(4096,0,material);
    CHECK(found.roots().size()==1 && found.candidate(found.roots()[0]).reason==AdmissionReason::ComponentCells);
    std::vector<std::uint32_t> cells;found.seams(found.roots()[0],200,cells);
    CHECK(cells.size()==12);
    for (const auto at:cells) {CHECK(at%W>=170 && at%W<230 && at/W>=50 && at/W<56);solid[at]=0;found.structure_changed(at,false);if (!found.peel(at)) found.change(at,false);}
    while (!found.complete()) (void)found.advance(4096,0,material);
    CHECK(found.roots().size()==2);
    for (const auto root:found.roots()) CHECK(found.candidate(root).reason==AdmissionReason::Ready);
}

// Six rooms share one horizontal deck. Each suspended machine depends
// on its own strut. Remove one strut, then the seven floor supports.
void several_rooms_release_only_their_unsupported_cells() {
    constexpr unsigned W=640,H=224;
    ComponentDiscovery survey({0,0,W,H},{16,65536,131072,512},true);
    std::vector<Material> image(W*H,Material::Empty);
    const auto paint=[&](unsigned x,unsigned y,unsigned w,unsigned h,Material m) {
        for (auto j=y;j<y+h;++j) for (auto i=x;i<x+w;++i) {
            const auto at=j*W+i;
            image[at]=m;
            const bool solid=m!=Material::Empty;
            survey.structure_changed(at,solid);
            if (!(solid ? survey.graft(at,[&](auto n){return image[n]!=Material::Empty;}) : survey.peel(at)))
                survey.change(at,solid);
        }
    };
    const auto settle=[&] {
        const auto before=survey.visited_cells();
        while (!survey.complete()) (void)survey.advance(37,0,[&](auto at){return image[at];});
        return survey.visited_cells()-before;
    };
    paint(32,48,580,4,Material::SteelPlate);
    for (unsigned i=0;i<=6;++i) paint(32+96*i,52,4,H-52,Material::Concrete);
    for (unsigned i=0;i<6;++i) {
        paint(80+96*i,52,4,12,Material::Concrete);
        paint(72+96*i,64,20,4,Material::SteelPlate);
    }
    (void)settle();
    paint(80,52,4,1,Material::Empty);
    const auto local=settle();
    CHECK(local<=130); // Walk the broken machine, stop on the still-supported deck.
    const auto& first=survey.candidate(survey.part_of(64*W+72));
    CHECK(first.reason==AdmissionReason::Ready && first.cells==124);
    for (unsigned i=1;i<6;++i)
        CHECK(survey.candidate(survey.part_of(64*W+72+96*i)).reason==AdmissionReason::UnknownBoundary);
    for (unsigned i=0;i<=6;++i) paint(32+96*i,80,4,1,Material::Empty);
    const auto failure=settle();
    const auto& span=survey.candidate(survey.part_of(48*W+32));
    CHECK(span.reason==AdmissionReason::Ready && span.cells==580*4+7*4*28+5*128);
    CHECK(survey.part_of(48*W+32)==survey.part_of(64*W+72+96*5));
    std::printf("Six rooms: breach %llu visits, span %llu visits\n",
        static_cast<unsigned long long>(local),static_cast<unsigned long long>(failure));
}

// A deck crosses six chunk boundaries. Taking its far foot proves the value
// of the other post; taking that post later invalidates the proof immediately.
void standing_posts_do_not_hide_a_cut() {
    constexpr std::uint32_t W = 512, H = 768;
    ComponentDiscovery survey({0,0,W,H},{16,262144,524288,512},true);
    std::vector<Material> image(W*H,Material::Empty);
    const auto read = [&](std::uint32_t at) { return image[at]; };
    const auto paint = [&](unsigned x, unsigned y, unsigned w, unsigned h, Material m) {
        for (auto j=y; j<y+h; ++j) for (auto i=x; i<x+w; ++i) {
            const auto at = j*W+i;
            image[at]=m;
            const bool solid = m != Material::Empty;
            survey.structure_changed(at,solid);
            if (!(solid ? survey.graft(at,[&](std::uint32_t n) {return image[n]!=Material::Empty;}) : survey.peel(at)))
                survey.change(at,solid);
        }
    };
    const auto settle = [&] {
        const auto before = survey.visited_cells();
        while (!survey.complete()) (void)survey.advance(83,0,read);
        return survey.visited_cells()-before;
    };
    paint(48,48,400,4,Material::SteelPlate);
    paint(48,52,4,H-52,Material::Concrete);
    paint(444,52,4,H-52,Material::Concrete);
    (void)settle();
    paint(48,64,4,1,Material::Empty);
    const auto visited = settle();
    CHECK(visited < 100); // Stop where the low stub meets the deck and its live post.
    CHECK(survey.candidate(survey.part_of(48*W+48)).reason == AdmissionReason::UnknownBoundary);
    paint(444,64,4,1,Material::Empty);
    (void)settle();
    const auto& loose = survey.candidate(survey.part_of(48*W+48));
    CHECK(loose.reason == AdmissionReason::Ready && loose.cells == 400*4+2*4*12);
    CHECK(survey.part_of(48*W+48) == survey.part_of(48*W+447));
    std::printf("Supported deck walk: %llu visits\n",static_cast<unsigned long long>(visited));

    // Restore a post and cut the deck itself. Move that gap over a chunk
    // boundary in a single mutation batch. The live post only certifies
    // cells on its own side of the *current* gap.
    paint(444,64,4,1,Material::Concrete);
    (void)settle();
    CHECK(survey.candidate(survey.part_of(48*W+48)).reason==AdmissionReason::UnknownBoundary);
    paint(255,48,1,4,Material::Empty);
    (void)settle();
    for (unsigned gap:{255U,256U}) {
        if (gap==256U) {
            paint(255,48,1,4,Material::SteelPlate);
            paint(256,48,1,4,Material::Empty);
            (void)settle();
        }
        const auto& free=survey.candidate(survey.part_of(48*W+48));
        CHECK(free.reason==AdmissionReason::Ready && free.cells==(gap-48)*4+4*12);
        CHECK(survey.candidate(survey.part_of(48*W+gap+1)).reason==AdmissionReason::UnknownBoundary);
    }
}

// A full-width run in tile 64, beside two partial boundaries. Another
// edit, or a returning claim, may not force a scan of the other 71 tiles.
void terrain_claim_and_row_order() {
    World world;
    world.reserve_region({-32,-32,608,544});
    world.reserve_temperature_region({-32,-32,608,544});
    world.set_simulation_region(RectI64{0,0,544,480});
    world.configure_transient_obstacles({0,0,544,480},true);
    (void)world.tick();
    auto settings=config();settings.world_bounds={0,0,544,480};
    Coordinator c(world,settings);
    const auto initial=c.metrics().terrain_tiles_checked;
    rectangle(c,64,448,64,4,Material::RedBrick);
    rectangle(c,64,453,64,2,Material::RedBrick);
    rectangle(c,542,478,2,2,Material::RedBrick);
    const auto grid=c.snapshot(false).terrain_chunks;
    CHECK(c.metrics().terrain_tiles_checked-initial==2);
    CHECK(grid.size()==72);
    if (grid.size()!=72) return;
    const std::vector<Rect> initial_cover{{0,0,64,4},{0,5,64,2}};
    CHECK(grid[64].rectangles==initial_cover);
    CHECK((grid[71].rectangles==std::vector<Rect>{{30,30,2,2}}));
    const auto digest=grid[64].identity.digest;
    const auto other=grid[71].identity.revision;
    const auto before=c.metrics().terrain_tiles_checked;
    const auto claim=[&](int x) {
        return ProtectedMotionClaim{x,449,c.inspect_world(x,449),static_cast<std::uint64_t>(x),
            0,0,0,world.stored_mutation_witness(x,449),true};
    };
    const std::array claims{claim(64),claim(127)};
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    CHECK((c.snapshot(false).terrain_chunks[64].rectangles==std::vector<Rect>{
        {0,0,64,1},{1,1,62,1},{0,2,64,2},{0,5,64,2}}));
    CHECK(c.set_protected_motion_claims({}).outcome==Outcome::Accepted);
    const auto restored=c.snapshot(false).terrain_chunks;
    CHECK(c.metrics().terrain_tiles_checked-before==3); // Install, verify live claims, remove.
    CHECK(restored[64].rectangles==initial_cover && restored[64].identity.digest==digest);
    CHECK(restored[71].identity.revision==other);

    // A payload can change without any hardness or coordinate change.
    // Revoke only its exclusion, then accept a new claim at the same site.
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Accepted);
    const auto revision=world.hard_surface_revision();
    world.set_temperature(64,449,350);
    CHECK(world.hard_surface_revision()==revision);
    CHECK((c.snapshot(false).terrain_chunks[64].rectangles==std::vector<Rect>{
        {0,0,64,1},{0,1,63,1},{0,2,64,2},{0,5,64,2}}));
    CHECK(c.set_protected_motion_claims(claims).outcome==Outcome::Stale);
    const std::array renewed{claim(64),claim(127)};
    CHECK(c.set_protected_motion_claims(renewed).outcome==Outcome::Accepted);
    CHECK((c.snapshot(false).terrain_chunks[64].rectangles==std::vector<Rect>{
        {0,0,64,1},{1,1,62,1},{0,2,64,2},{0,5,64,2}}));
    world.set_temperature(127,449,351);
    world.set_temperature(127,449,200);
    CHECK(c.inspect_world(127,449)==renewed[1].payload);
    CHECK(c.set_protected_motion_claims(renewed).outcome==Outcome::Stale);
    CHECK((c.snapshot(false).terrain_chunks[64].rectangles==std::vector<Rect>{
        {0,0,64,1},{1,1,63,1},{0,2,64,2},{0,5,64,2}}));
    CHECK(c.set_protected_motion_claims({}).outcome==Outcome::Accepted);
    CHECK(c.snapshot(false).terrain_chunks[64].identity.digest==digest);
}

// A perforated slab crosses chunk and wake-block edges. Serial and pooled
// preparation must agree down to the surface cells and the live World debit.
void large_release_is_one_exact_carrier() {
    std::uint64_t payload{},shape{};
    for (const auto workers:{1U,3U}) {
        WorldConfig wc;wc.worker_threads=workers;
        World world(wc);
        world.reserve_region({-32,-32,288,224});
        world.reserve_temperature_region({-32,-32,288,224});
        world.set_simulation_region(RectI64{0,0,224,160});
        world.configure_transient_obstacles({0,0,224,160},true);
        (void)world.tick();
        auto settings=config();settings.world_bounds={0,0,224,160};
        settings.limits={3,32768,32768,512};
        Coordinator c(world,settings);
        const auto filled=[](int x,int y) {
            return x>=11 && x<207 && y>=19 && y<131 && !(x>=61 && x<132 && y>=34 && y<83);
        };
        rectangle(c,11,19,196,15);
        rectangle(c,11,34,50,49);
        rectangle(c,132,34,75,49);
        rectangle(c,11,83,196,48);
        const auto revision=world.hard_surface_revision();
        const auto ready=await_preparation(c);
        CHECK(ready.outcome==Outcome::Accepted);
        if (ready.outcome!=Outcome::Accepted) return;
        const auto* slab=c.registry().find(ready.shard);
        const auto& geometry=slab->geometry();
        CHECK(geometry.islands==1 && !geometry.split_pending);
        constexpr auto count=196*112-71*49;
        CHECK(geometry.mass.mass==count);
        if (workers==1) {payload=slab->payload_digest();shape=geometry.shape_digest;}
        CHECK(payload==slab->payload_digest() && shape==geometry.shape_digest);
        CHECK(activate(c,ready.shard));
        CHECK(world.hard_surface_revision()==revision+count);
        for (int y=18;y<=131;++y) for (int x=10;x<=207;++x) {
            const auto local=(y-18)*198+x-10;
            CHECK(c.inspect_world(x,y).material==Material::Empty);
            CHECK(slab->structural(local)==filled(x,y));
            CHECK(slab->surface(local)==(filled(x,y) &&
                !(filled(x-1,y) && filled(x+1,y) && filled(x,y-1) && filled(x,y+1))));
        }
    }
}

// A drawn, suspended deck and an independently fixed neighbour touch
// without a gap. Losing a join is a structural edit even though no
// material was erased at its supported endpoint.
void authored_structure_and_physical_impact() {
    World world;
    world.reserve_region({-32,-32,192,160});
    world.reserve_temperature_region({-32,-32,192,160});
    world.set_simulation_region(RectI64{0,0,128,96});
    world.configure_transient_obstacles({0,0,128,96},true);
    (void)world.tick();
    auto settings=config(); settings.drawing_stands=true; settings.discovery_budget=23;
    for (int x=16; x<112; ++x) for (int y=32; y<40; ++y) world.set(x,y,Material::SteelPlate);
    for (int x : {24,56}) world.set(x,8,Material::Wall);
    for (int x=0; x<128; ++x) for (int y=72; y<80; ++y) world.set(x,y,Material::Wood);
    Coordinator c(world,settings);
    StructuralPlan p;
    p.authored=true;
    p.defaults.bending=2.F;
    StructuralRule slab;
    slab.mass=2.F; slab.inertia=3.F; slab.com_x=1.25F; slab.com_y=-0.5F;
    p.regions.push_back({{16,32,57,8},slab});
    StructuralRule timber; timber.bending=3.F;
    p.materials.emplace_back(Material::Wood,timber);
    StructuralRule root; root.fixed=true;
    p.regions.push_back({{20,8,40,1},root});
    StructuralRule seam; seam.transfer=0.F;
    p.regions.push_back({{73,32,39,8},seam}); // Deliberately off the block grid.
    p.regions.push_back({{105,32,1,1},root});
    StructuralRule floor; floor.impact_threshold=60.F; floor.bending=4.F;
    p.regions.push_back({{0,72,128,8},floor});
    for (int x : {24,56}) {
        StructuralJoin j;
        j.ax=x; j.ay=8; j.ma=Material::Wall;
        j.bx=x; j.by=32; j.mb=Material::SteelPlate;
        j.rule.strength=30.F;
        j.id=x==24 ? "left" : "right";
        p.joins.push_back(j);
    }
    CHECK(c.set_structure(p));
    c.set_strength(true);
    CHECK(c.structure().resolve(22,73,Material::Wood).bending==4.F);
    CHECK(c.structure().resolve(22,30,Material::Wood).bending==3.F);
    CHECK(c.structure().resolve(22,30,Material::SteelPlate).bending==2.F);
    for (const auto& j : c.structure().joins) {
        CHECK(j.active && j.load>0.F && j.limit>j.load);
    }
    const auto path=c.strain().route(16,32);
    CHECK(path.available && path.complete && path.join==0U && path.load>0.F);
    CHECK(path.root_x==24 && path.root_y==8);
    const auto shared=c.structure().joins.back().load;
    const auto survey=[&]() {
        for (int i=0; i<1024; ++i) {
            const auto result=c.prepare_next();
            if (result.outcome!=Outcome::Busy) return result;
        }
        return Result{Outcome::Busy};
    };
    CHECK(survey().outcome!=Outcome::Accepted);
    CHECK(c.rooted(16,32) && c.rooted(105,32));
    CHECK(c.cut_join("left"));
    CHECK(!c.cut_join("left"));
    CHECK(survey().outcome!=Outcome::Accepted);
    CHECK(c.rooted(16,32));
    c.set_strength(true);
    CHECK(c.structure().joins.back().load>shared);
    const auto solo=c.strain().route(16,32);
    CHECK(solo.complete && solo.join==1U && solo.root_x==56);
    const auto visits=c.metrics().discovered_cells;
    // Applying a changed preset cannot revive a consumed ID.
    p.regions.back().rule.impact_threshold=180.F;
    CHECK(c.set_structure(p));
    CHECK(!c.structure().joins.front().active && c.structure().joins.back().active);
    CHECK(survey().outcome!=Outcome::Accepted);
    CHECK(c.metrics().discovered_cells==visits);
    CHECK(!c.impact(48,75,170,853));
    CHECK(c.impact_cells().empty());
    p.regions.back().rule.impact_threshold=60.F;
    CHECK(c.set_structure(p));
    CHECK(c.impact(48,75,170,853));
    CHECK(c.last_event().cause==StructuralCause::Impact && c.impact_cells().size()==64U);
    c.strain_taken();
    CHECK(c.impact_cells().empty());
    CHECK(survey().outcome!=Outcome::Accepted);
    // Remove and replace the anchor before discovery. ABA must not
    // rebind the old bolt to the new wall, even of the very same material.
    CHECK(c.edit(56,8,{Material::Empty,0,0,200}).outcome==Outcome::Accepted);
    CHECK(c.edit(56,8,{Material::Wall,0,0,200}).outcome==Outcome::Accepted);
    const auto released=survey();
    CHECK(!c.structure().joins.back().active && c.structure().joins.back().missing);
    CHECK(c.last_event().cause==StructuralCause::Support);
    CHECK(released.outcome==Outcome::Accepted);
    if (released.outcome!=Outcome::Accepted) return;
    CHECK(c.registry().find(released.shard)->counts().structural==57U*8U);
    // One-cell padding is outside the 57 by 8 material rectangle. Changing
    // mass must not multiply the independently authored moment a second time.
    const auto& body=c.registry().find(released.shard)->geometry().mass;
    CHECK(body.mass==2.*57.*8.);
    CHECK(body.com_x==1.+28.5+1.25 && body.com_y==1.+4.-0.5);
    const auto inertia=3.*57.*8.*(57.*57.+8.*8.)/12.;
    CHECK(body.inertia>inertia-.001 && body.inertia<inertia+.001);
    CHECK(activate(c,released.shard));
    CHECK(c.inspect_world(24,8).material==Material::Wall);
    CHECK(c.inspect_world(56,8).material==Material::Wall);
    CHECK(c.inspect_world(72,32).material==Material::Empty);
    CHECK(c.inspect_world(73,32).material==Material::SteelPlate);
    CHECK(c.inspect_world(105,32).material==Material::SteelPlate);
}

void authored_redistribution_and_yield() {
    World world;
    world.reserve_region({-32,-32,192,160});
    world.reserve_temperature_region({-32,-32,192,160});
    world.set_simulation_region(RectI64{0,0,128,96});
    world.configure_transient_obstacles({0,0,128,96},true);
    (void)world.tick();
    auto settings=config(); settings.drawing_stands=true;
    Coordinator c(world,settings);
    rectangle(c,16,32,64,8,Material::SteelPlate);
    StructuralPlan p; p.authored=true;
    StructuralRule root; root.fixed=true;
    p.regions.push_back({{16,8,64,1},root});
    for (int x : {24,64}) {
        rectangle(c,x,8,1,1,Material::SteelPlate);
        StructuralJoin j;
        j.ax=x; j.ay=8; j.ma=Material::SteelPlate;
        j.bx=x; j.by=32; j.mb=Material::SteelPlate;
        j.rule.strength=30.F;
        j.id=x==24 ? "A" : "B";
        p.joins.push_back(j);
    }
    CHECK(c.set_structure(p));
    c.set_strength(true);
    const auto two=c.structure().joins.back();
    CHECK(two.load>0 && two.stress<1.F);
    // Put B just inside its measured two-tie capacity. Halve load
    // transfer as well as setting strength, without changing the topology.
    p.joins.back().rule.strength=two.stress*30.F*2.4F;
    p.joins.back().rule.transfer=0.5F;
    CHECK(c.set_structure(p));
    const auto tuned=c.structure().joins.back();
    CHECK(tuned.active && tuned.stress<1.F && tuned.limit<two.limit);
    CHECK(c.cut_join("A"));
    c.set_strength(true);
    CHECK(!c.structure().joins.back().active && c.structure().joins.back().stress>1.F);
    CHECK(c.last_event().cause==StructuralCause::Overload && c.last_event().join==1U);
    const auto released=await_preparation(c);
    CHECK(released.outcome==Outcome::Accepted);
    if (released.outcome==Outcome::Accepted) CHECK(c.registry().find(released.shard)->counts().structural==512U);
}

// Wave commits changed rows in bulk, bypassing individual cell edits. A
// legacy canvas still needs the new load, even when every solid is unchanged.
void falling_water_refreshes_load_without_rereading_the_awake_chunk() {
    WorldConfig wc; wc.wave_flow.enabled=true; wc.wave_flow.substeps=2;
    World world(wc);
    world.reserve_region({-32,-32,192,160});
    world.reserve_temperature_region({-32,-32,192,160});
    world.set_simulation_region(RectI64{0,0,128,96});
    world.configure_transient_obstacles({0,0,128,96},true);
    (void)world.tick();
    for (int x : {31,40}) for (int y=40; y<96; ++y) world.set(x,y,Material::Wall);
    for (int x=32; x<40; ++x) {
        for (int y=88; y<96; ++y) world.set(x,y,Material::SteelPlate);
        for (int y=48; y<52; ++y) world.set(x,y,Material::Water);
    }
    Coordinator c(world,config());
    c.set_strength(true);
    const auto dry=c.strain().route(32,88);
    CHECK(dry.complete);
    const auto initial_visits=c.strain().block_visits();
    const auto initial_graphs=c.strain().graph_builds();
    std::uint64_t awake=0;
    // Stop on a publication turn, three turns after the last sample.
    for (unsigned turn=0; turn<126; ++turn) {
        CHECK(c.begin_owner_world_tick().outcome==Outcome::Accepted);
        (void)world.tick();
        CHECK(c.after_owner_world_tick().outcome==Outcome::Accepted);
        if (world.completed_tick_index()%Coordinator::kStrainEvery==0)
            world.awake_blocks([&](auto x,auto y) { if (x>=0 && x<128 && y>=0 && y<96) ++awake; });
        c.strain_tick();
    }
    (void)c.strain_at(32,88); // Join any remaining helper work.
    std::array<Material,64> cells{};
    const auto weight=world.strain_block(32,80,cells);
    const auto wet=c.strain().route(32,88);
    CHECK(weight>4.F && wet.complete);
    CHECK(std::abs(wet.load-dry.load-weight)<0.01F);
    CHECK(c.strain().graph_builds()==initial_graphs);
    const auto reads=c.strain().block_visits()-initial_visits;
    CHECK(reads>0 && reads<awake);
}

int main() {
    falling_water_refreshes_load_without_rereading_the_awake_chunk();
    authored_redistribution_and_yield();
    authored_structure_and_physical_impact();
    large_release_is_one_exact_carrier();
    terrain_claim_and_row_order();
    several_rooms_release_only_their_unsupported_cells();
    standing_posts_do_not_hide_a_cut();
    an_oversize_part_comes_apart_at_its_thinnest();
    lost_surface_cells_leave_the_same_catalogue();
    simultaneous_fragments_prefer_large_structure();
    discovery_budget_is_resumable();
    ordinary_irregular_edits_match_independent_connectivity();
    mutation_interrupts_and_resumes_large_component_without_loss();
    independent_capacity_reasons_do_not_hide_an_admissible_component();
    exact_owned_erasure_and_geometry_capacity();
    admission_age_prevents_small_component_starvation_and_reuses_released_slot();
    exact_shape_refusal_does_not_starve_other_eligible_geometry();
    session_metrics_are_distinct_from_process_history();
    ordinary_tree_trunk_horizontal_and_diagonal_cuts();
    transient_refusals_skip_large_candidate_and_retry_without_topology_change();
    pending_relevant_work_stays_with_world_without_blocking_unrelated_component();
    std::printf("ObjectShard admission: %llu checks, %llu failures\n",
        static_cast<unsigned long long>(checks), static_cast<unsigned long long>(failures));
    return failures == 0 ? 0 : 1;
}
