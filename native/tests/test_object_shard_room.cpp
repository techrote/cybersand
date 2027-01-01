// Finding room for loose material that bodies push aside: the search in use against the
// plain one it replaced (object_shard_room_reference.inc). Two equal Worlds get the same
// random scene, the same poses and the same edits; one plans with each. After every call the
// planned relocations in order, the cells let go, every counter, the refusal and its
// diagnostics, the marks left behind and the World's physical hash have to be the same.
//
//     test_object_shard_room [FIRST COUNT]
//
// Needs the coordinator built with CYBERSAND_OBJECT_SHARD_VERIFY_ROOM.
#include "cybersand/material_rules.hpp"
#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <map>
#include <memory>
#include <random>
#include <string>
#include <vector>

namespace cybersand::object_shard {
struct CoordinatorTestAccess {
    static void plain(bool on) {Coordinator::plain_room_search_=on;}
    // Everything a plan leaves behind, in order.
    static void plan(const Coordinator& c,std::vector<std::uint64_t>& out) {
        out.clear();
        for (const auto& m:c.relocations_) for (const auto value:{static_cast<std::uint64_t>(m.from_x),static_cast<std::uint64_t>(m.from_y),
                static_cast<std::uint64_t>(m.to_x),static_cast<std::uint64_t>(m.to_y),static_cast<std::uint64_t>(m.payload.material),
                static_cast<std::uint64_t>(m.payload.state_a),static_cast<std::uint64_t>(m.payload.state_b),
                static_cast<std::uint64_t>(m.payload.temperature),static_cast<std::uint64_t>(m.protected_contact)}) out.push_back(value);
        out.push_back(~std::uint64_t{0});
        for (const auto at:c.vented_) out.push_back(at);
        out.push_back(~std::uint64_t{0});
        for (const auto at:c.crowded_) out.push_back(at);
        out.push_back(~std::uint64_t{0});
        for (const auto at:c.vacated_destinations_) out.push_back(at);
        out.push_back(~std::uint64_t{0});
        for (const auto at:c.reserved_destination_indices_) out.push_back(at);
        out.push_back(c.reserved_destinations_dense_);
        for (std::size_t at=0;at<c.reserved_destinations_.size();++at) if (c.reserved_destinations_[at]) out.push_back(at);
    }
    static bool clean(const Coordinator& c) {
        return std::all_of(c.relief_step_.begin(),c.relief_step_.end(),[](auto step) {return step==0;});
    }
};
}
using namespace cybersand;
using namespace cybersand::object_shard;

namespace {
std::uint64_t checks=0,failures=0;
#define CHECK(value) do {++checks;if (!(value)) {if (++failures<40) std::fprintf(stderr,"%s:%d: %s\n",__FILE__,__LINE__,#value);}} while (false)

// Counters only: no times and no sizes, which are not part of the plan.
Metrics counted(Metrics m) {
    for (auto* time:{&m.batch_target_ns,&m.batch_mutation_ns,&m.batch_geometry_ns,&m.world_ns,&m.chemistry_ns,&m.contact_ns,&m.occupancy_ns,
            &m.geometry_ns,&m.snapshot_ns,&m.discovery_ns,&m.terrain_ns,&m.exchange_ns,&m.relocation_ns,&m.terrain_scan_ns,&m.terrain_build_ns,
            &m.terrain_claim_ns,&m.capture_prepare_ns,&m.capture_seed_ns,&m.capture_geometry_ns,&m.capture_validate_ns,&m.capture_debit_ns,
            &m.raster_generate_ns,&m.raster_replay_ns,&m.material_scan_ns,&m.destination_ns,&m.compose_ns,&m.swift_ns,&m.head_flow_ns,&m.growth_ns,
            &m.maximum_pause_ns,&m.maximum_geometry_wait_ns}) *time=0;
    m.coordinator_bytes=m.world_bytes=m.live_bytes=m.retained_bytes=m.peak_bytes=0;
    return m;
}
static_assert(sizeof(Metrics)%sizeof(std::uint64_t)==0);
bool same_counters(const Metrics& a,const Metrics& b) {
    const auto x=counted(a),y=counted(b);
    return std::memcmp(&x,&y,sizeof x)==0;
}
bool same_diagnostic(const MotionDiagnostic& a,const MotionDiagnostic& b) {
    return a.valid==b.valid && a.precommit_refusal==b.precommit_refusal && a.recoverable==b.recoverable &&
        a.material_committed==b.material_committed && a.occupancy_committed==b.occupancy_committed &&
        a.composition_attempted==b.composition_attempted && a.contact_rolled_back==b.contact_rolled_back && a.poses_restored==b.poses_restored &&
        std::string(a.stage)==b.stage && std::string(a.predicate)==b.predicate && a.before.x==b.before.x && a.before.y==b.before.y &&
        a.attempted.x==b.attempted.x && a.attempted.y==b.attempted.y && a.translation==b.translation && a.source_x==b.source_x && a.source_y==b.source_y && a.relocation_probes==b.relocation_probes &&
        a.planned_relocations==b.planned_relocations && a.destination_outside==b.destination_outside && a.destination_occupied==b.destination_occupied &&
        a.destination_structural==b.destination_structural && a.destination_immutable==b.destination_immutable &&
        a.destination_reserved==b.destination_reserved && a.destination_ingress==b.destination_ingress && a.composition_outcome==b.composition_outcome;
}

Result discover(Coordinator& c) {
    Result result;
    for (int attempt=0;attempt<400;++attempt) {
        result=c.prepare_next();
        if (result.outcome!=Outcome::Busy && result.outcome!=Outcome::Anchored) break;
    }
    return result;
}
bool activate(Coordinator& c,Handle expected) {
    for (const auto kind:{AckKind::PhysicsReserved,AckKind::TerrainInstalled,AckKind::BodyActivated}) {
        const auto& promotion=c.snapshot().promotion;
        const auto* shard=c.registry().find(promotion.shard);
        if (!promotion.present || !shard || promotion.shard!=expected) return false;
        const auto& geometry=shard->geometry();
        if (c.acknowledge({promotion.shard,promotion.transaction,promotion.shard.generation,promotion.payload_digest,geometry.revision,
                geometry.mask_digest,geometry.shape_digest,kind,
                kind==AckKind::TerrainInstalled ? promotion.terrain : std::span<const TerrainReceipt>{}}).outcome!=Outcome::Accepted) return false;
    }
    return true;
}
void install(Coordinator& c) {
    for (const auto& body:c.snapshot(false).bodies) if (body.has_body && body.geometry_pending) {
        const auto* shard=c.registry().find(body.shard);
        if (!shard) continue;
        const auto& g=shard->geometry();
        (void)c.acknowledge({body.shard,0,body.shard.generation,0,g.revision,g.mask_digest,g.shape_digest,AckKind::GeometryInstalled,{}});
    }
}
std::vector<PoseSample> poses_of(Coordinator& c) {
    std::vector<PoseSample> poses;
    for (const auto& body:c.snapshot(false).bodies) if (body.has_body) {poses.push_back(body.pose);++poses.back().pose_serial;}
    return poses;
}

// What the seeds came across, so that a quiet generator cannot pass for a tested search.
struct Seen {
    std::uint64_t moves{},relocations{},vented{},crowded{},sided{},vacated{},relief{},claims{},actors{},pockets{},largest{},constrained{},stopped{};
    std::map<std::string,std::uint64_t> refusals;
} met;

// Loose materials of every kind the catalogue has, in its order.
const std::vector<Material>& loose_materials() {
    static const auto list=[] {
        std::vector<Material> loose;
        for (std::size_t id=1;id<kMaterialDefinitions.size();++id) {
            const auto m=static_cast<Material>(id);
            if (valid_material(static_cast<std::uint16_t>(id)) && !MaterialRules::is_hard_surface(m) && m!=Material::Mite && m!=Material::Cloner && m!=Material::Rocket) loose.push_back(m);
        }
        return loose;
    }();
    return list;
}

struct Side {std::unique_ptr<World> world;std::unique_ptr<Coordinator> c;};

void play(std::uint32_t seed) {
    std::mt19937 random(seed*2654435761U+17U);
    const auto pick=[&](int low,int high) {return low+static_cast<int>(random()%static_cast<unsigned>(high-low+1));};
    const auto one_in=[&](int n) {return random()%static_cast<unsigned>(n)==0;};
    // Regions of any size and place, so that tiles, words and chunks end anywhere.
    const int width=pick(64,210),height=pick(64,170),ox=one_in(2) ? 0 : pick(-90,90),oy=one_in(2) ? 0 : pick(-90,90);
    const int chunk=one_in(3) ? 32 : one_in(2) ? 64 : 128;
    const bool wave=one_in(3);
    Config config;config.scenario=0;config.world_bounds={ox,oy,static_cast<std::uint16_t>(width),static_cast<std::uint16_t>(height)};
    config.limits.max_shards=4;config.limits.max_area=16'384;config.limits.max_total_area=static_cast<std::uint32_t>(std::min(width*height,32'768));
    constexpr std::uint32_t budgets[]{1,2,7,36,37,38,120,400,1'500,6'000,30'000,1'048'576,1'048'576,1'048'576};
    config.relocation_probe_budget=budgets[random()%std::size(budgets)];
    const bool keep=!one_in(4),vent=one_in(2),block=one_in(4);
    // The drawing, once, then into both Worlds.
    std::vector<Material> cells(static_cast<std::size_t>(width)*static_cast<std::size_t>(height),Material::Empty);
    const auto fill=[&](int x,int y,int w,int h,auto&& what) {
        for (int j=std::max(0,y);j<std::min(height,y+h);++j) for (int i=std::max(0,x);i<std::min(width,x+w);++i)
            cells[static_cast<std::size_t>(j)*static_cast<std::size_t>(width)+static_cast<std::size_t>(i)]=what();
    };
    const auto& loose=loose_materials();
    const auto any_loose=[&] {return loose[random()%loose.size()];};
    constexpr Material common[]{Material::Water,Material::Water,Material::Oil,Material::Sand,Material::Acid,Material::Salt};
    const auto one_of_common=[&] {return common[random()%std::size(common)];};
    const int style=pick(0,6);
    const int surface=style==5 ? 0 : pick(0,height*2/3);
    if (style<=1 || style==5) {const auto m=style==0 ? Material::Water : one_of_common();fill(0,surface,width,height,[&] {return m;});}
    if (style==2) for (int y=surface;y<height;) {const auto m=one_of_common();const int h=pick(3,40);fill(0,y,width,h,[&] {return m;});y+=h;}
    if (style==3) {const int thin=pick(1,9);fill(0,surface,width,height,[&] {return random()%10U<static_cast<unsigned>(thin) ? any_loose() : Material::Empty;});}
    if (style==4) for (int n=pick(3,14);n>0;--n) {const auto m=any_loose();fill(pick(0,width),pick(0,height),pick(4,70),pick(4,50),[&] {return m;});}
    if (style==6) for (int y=surface;y<height;y+=12) for (int x=0;x<width;x+=12) {const auto m=any_loose();fill(x,y,12,12,[&] {return m;});}
    for (int n=pick(0,5);n>0;--n) { // Ground, shelves, shafts and closed boxes.
        const int x=pick(-4,width),y=pick(-4,height),w=pick(2,80),h=pick(2,50);
        fill(x,y,w,h,[] {return Material::GraniteBlock;});
        if (one_in(2)) {const auto m=one_in(2) ? Material::Empty : one_of_common();fill(x+2,y+2,w-4,h-4,[&] {return m;});}
    }
    if (one_in(2)) fill(0,height-pick(1,8),width,height,[] {return Material::GraniteBlock;});
    for (int n=pick(1,4);n>0;--n) { // Bodies, some of them vessels, some open at the top.
        const int w=pick(3,40),h=pick(3,30),x=pick(3,std::max(3,width-w-3)),y=pick(3,std::max(3,height-h-3));
        const auto around=one_in(3) ? Material::Empty : one_of_common();
        fill(x-2,y-2,w+4,h+4,[&] {return around;});
        fill(x,y,w,h,[] {return Material::SteelPlate;});
        if (w>8 && h>8 && one_in(2)) {const auto m=one_in(4) ? Material::Empty : one_of_common();fill(x+2,y+(one_in(3) ? 0 : 2),w-4,h-4,[&] {return m;});}
    }
    Side sides[2];
    for (auto& side:sides) {
        WorldConfig wc;wc.chunk_size=chunk;wc.wave_flow.enabled=wave && chunk==128;
        if (chunk==32) {wc.activity_block_size=16;wc.scheduling_core_size=32;}
        wc.maximum_chunk_count=1024;wc.active_chunk_capacity=1024;
        side.world=std::make_unique<World>(wc);auto& world=*side.world;
        world.reserve_region({ox-32,oy-32,width+64,height+64});world.reserve_temperature_region({ox-32,oy-32,width+64,height+64});
        world.set_simulation_region(RectI64{ox,oy,width,height});world.configure_transient_obstacles({ox,oy,width,height},true);
        for (int y=0;y<height;++y) for (int x=0;x<width;++x) {
            const auto m=cells[static_cast<std::size_t>(y)*static_cast<std::size_t>(width)+static_cast<std::size_t>(x)];
            if (m!=Material::Empty) world.set(ox+x,oy+y,m);
        }
        (void)world.tick();
        side.c=std::make_unique<Coordinator>(world,config);
        side.c->set_keep_sides(keep);side.c->set_vent(vent);side.c->set_displacement_block(block);
        for (int part=0;part<4;++part) {
            const auto found=discover(*side.c);
            if (found.outcome!=Outcome::Accepted || !activate(*side.c,found.shard)) break;
        }
    }
    auto& first=*sides[0].c;auto& second=*sides[1].c;
    if (first.paused() || poses_of(first).empty() || poses_of(first).size()!=poses_of(second).size()) return;
    std::vector<std::uint64_t> plan[2];
    const auto together=[&](auto&& call) {
        std::array<Outcome,2> outcomes{};
        for (int n=0;n<2;++n) {
            CoordinatorTestAccess::plain(n==0);
            outcomes[static_cast<std::size_t>(n)]=call(*sides[n].c).outcome;
            CoordinatorTestAccess::plan(*sides[n].c,plan[n]);
        }
        CoordinatorTestAccess::plain(false);
        const auto wrong=failures;
        CHECK(outcomes[0]==outcomes[1]);
        CHECK(plan[0]==plan[1]);
        CHECK(same_counters(first.metrics(),second.metrics()));
        CHECK(same_diagnostic(first.motion_diagnostic(),second.motion_diagnostic()));
        CHECK(CoordinatorTestAccess::clean(first) && CoordinatorTestAccess::clean(second));
        CHECK(sides[0].world->physical_state_hash()==sides[1].world->physical_state_hash());
        if (failures!=wrong && failures<40) std::fprintf(stderr,"  seed %u style %d budget %u keep %d vent %d: %s %s, probes %llu and %llu\n",seed,style,
            config.relocation_probe_budget,keep,vent,first.motion_diagnostic().stage,first.motion_diagnostic().predicate,
            static_cast<unsigned long long>(first.metrics().relocation_probes),static_cast<unsigned long long>(second.metrics().relocation_probes));
        return outcomes[0];
    };
    const auto wrong=failures;
    const double haste=one_in(3) ? 3.4 : one_in(2) ? 1.6 : .4;
    const auto part=[&] {return static_cast<double>(static_cast<int>(random()%2001U)-1000)*.001;};
    std::vector<std::array<double,3>> course;
    for (std::size_t i=0;i<poses_of(first).size();++i) course.push_back({part()*haste*.6,part()*haste,part()*.05});
    for (int turn=0;turn<10 && failures==wrong;++turn) {
        // An actor somewhere, and now and then none.
        if (one_in(4)) {
            std::vector<World::TransientCompositionCell> actor;
            const int ax=pick(0,width-1),ay=pick(0,height-1),aw=pick(1,9),ah=pick(1,14);
            if (!one_in(4)) for (int y=ay;y<std::min(height,ay+ah);++y) for (int x=ax;x<std::min(width,ax+aw);++x)
                actor.push_back({ox+x,oy+y,1});
            met.actors+=together([&](Coordinator& c) {return c.set_immutable_occupancy(actor);})==Outcome::Accepted && !actor.empty();
        }
        // Claimed carriers: single cells the search may neither enter nor move.
        if (one_in(4)) {
            std::vector<std::pair<int,int>> places;
            for (int n=pick(1,60);n>0;--n) places.push_back({pick(0,height-1),pick(0,width-1)});
            std::sort(places.begin(),places.end());places.erase(std::unique(places.begin(),places.end()),places.end());
            met.claims+=together([&](Coordinator& c) {
                std::vector<ProtectedMotionClaim> claims;std::uint64_t serial=1;
                for (const auto& [y,x]:places) {
                    const auto payload=c.inspect_world(ox+x,oy+y);
                    if (payload.material==Material::Empty || c.world().transient_obstacle_at(ox+x,oy+y)) continue;
                    claims.push_back({ox+x,oy+y,payload,serial++,0,0,0,{},false});
                }
                return c.set_protected_motion_claims(claims);
            })==Outcome::Accepted;
        }
        for (auto& by:course) if (one_in(6)) by={part()*haste*.6,part()*haste,part()*.05};
        const auto before=first.metrics();
        const auto moved=together([&](Coordinator& c) {
            auto poses=poses_of(c); // Every registry names its pieces differently.
            for (std::size_t i=0;i<poses.size();++i) {
                const auto& by=course[i%course.size()];
                poses[i].x+=by[0];poses[i].y+=by[1];poses[i].rotation+=by[2];
            }
            return c.accept_motion(poses);
        });
        const auto& after=first.metrics();
        ++met.moves;met.relocations+=after.relocated_cells-before.relocated_cells;met.vented+=after.vented_cells-before.vented_cells;
        met.crowded+=after.crowded_relocations-before.crowded_relocations;met.sided+=after.sided_relocations-before.sided_relocations;
        met.vacated+=after.relocated_vacated_cells-before.relocated_vacated_cells;met.relief+=after.relief_relocations-before.relief_relocations;
        met.largest=std::max(met.largest,after.relief_cells-before.relief_cells);
        if (moved!=Outcome::Accepted) {
            ++met.refusals[first.motion_diagnostic().predicate];
            if (!first.paused()) break;
            if (together([&](Coordinator& c) {
                    auto back=poses_of(c);std::vector<std::uint64_t> all;
                    for (auto& pose:back) {++pose.pose_serial;all.push_back(pose.shard.id);}
                    std::sort(all.begin(),all.end());
                    return c.constrain_motion(back,MotionConstraintPolicy::PreviousNativePoseGroup,all);
                })!=Outcome::Accepted) break;
            ++met.constrained;
            for (auto& by:course) by={part()*haste*.6,part()*haste,part()*.05};
        }
        // What bodies did to claimed carriers has to be taken note of before anything else.
        if (!first.protected_motion_responses().empty()) (void)together([&](Coordinator& c) {
            auto now=poses_of(c);
            for (auto& pose:now) for (const auto& r:c.protected_motion_responses())
                if (r.compact_slot==UINT32_MAX && r.before.shard==pose.shard) {const auto serial=pose.pose_serial;pose=r.after;pose.pose_serial=serial;}
            return c.acknowledge_protected_motion_response(now);
        });
        (void)together([&](Coordinator& c) {return c.set_protected_motion_claims({});});
        if (one_in(5)) continue; // The World stands still while bodies go on moving.
        const auto begun=first.begin_owner_world_tick().outcome;
        CHECK(second.begin_owner_world_tick().outcome==begun);
        if (begun!=Outcome::Accepted) {++met.stopped;break;}
        for (auto& side:sides) {
            (void)side.world->tick();CHECK(side.c->after_owner_world_tick().outcome==Outcome::Accepted);install(*side.c);
        }
        if (one_in(3)) { // And somebody pours something in.
            const auto m=one_in(3) ? Material::Empty : one_of_common();const int x=pick(0,width-1),y=pick(0,height-1),w=pick(1,16),h=pick(1,16);
            for (int j=y;j<std::min(height,y+h);++j) for (int i=x;i<std::min(width,x+w);++i) {
                const auto a=first.edit(ox+i,oy+j,{m,0,0,200}).outcome,b=second.edit(ox+i,oy+j,{m,0,0,200}).outcome;
                CHECK(a==b);
            }
        }
        if (first.paused()) break;
    }
}
}

int main(int argc,char** argv) {
    const auto first=argc>2 ? static_cast<std::uint32_t>(std::strtoul(argv[1],nullptr,10)) : 1U;
    const auto count=argc>2 ? static_cast<std::uint32_t>(std::strtoul(argv[2],nullptr,10)) : 400U;
    for (std::uint32_t seed=first;seed<first+count;++seed) play(seed);
    std::printf("moves %llu relocations %llu (sided %llu crowded %llu vacated %llu relief %llu) vented %llu constrained %llu stopped %llu actors %llu claims %llu largest search %llu\n",
        static_cast<unsigned long long>(met.moves),static_cast<unsigned long long>(met.relocations),static_cast<unsigned long long>(met.sided),
        static_cast<unsigned long long>(met.crowded),static_cast<unsigned long long>(met.vacated),static_cast<unsigned long long>(met.relief),
        static_cast<unsigned long long>(met.vented),static_cast<unsigned long long>(met.constrained),static_cast<unsigned long long>(met.stopped),static_cast<unsigned long long>(met.actors),
        static_cast<unsigned long long>(met.claims),static_cast<unsigned long long>(met.largest));
    for (const auto& [name,times]:met.refusals) std::printf("  refused %s %llu\n",name.c_str(),static_cast<unsigned long long>(times));
    std::printf("ObjectShard room: %llu checks, %llu failures\n",static_cast<unsigned long long>(checks),static_cast<unsigned long long>(failures));
    return failures==0 ? 0 : 1;
}
