// What it costs to find room for loose material that moving bodies push aside.
//
//     displaced_room [--turns N] [--drop CELLS] [--deep] [--vent] [--mixed] [--narrow] [--workers N]
//
// Two slabs of 252 by 20 cells sink through a wide, deep pool, as in the Busy Worlds
// scene "Flood": nearly every cell they cover has to rise to the free surface. The poses
// are scripted, so two builds of the coordinator do the same work, and the line `print`
// must read the same for both: it covers every planned relocation in order, the probe
// counters, the refusal diagnostics and the World's physical hash.
//
// --deep makes the pool so deep that the search for both slabs at once passes the limit on
// what one plan may visit. --vent lets cells go for want of room. --mixed floats Oil on the
// Water and puts Sand on the floor, so the search passes through several materials.
// --narrow walls each slab in, so that what it pushes has to go round its ends.
#include "cybersand/object_shard_coordinator.hpp"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string_view>
#include <vector>

namespace cybersand::object_shard {
struct CoordinatorTestAccess {
    template <typename Note> static void plan(const Coordinator& c,Note&& note) {
        for (const auto& move:c.relocations_) {
            note(static_cast<std::uint64_t>(move.from_x));note(static_cast<std::uint64_t>(move.from_y));
            note(static_cast<std::uint64_t>(move.to_x));note(static_cast<std::uint64_t>(move.to_y));
            note(static_cast<std::uint64_t>(move.payload.material));
        }
        for (const auto at:c.vented_) note(at);
    }
};
}
using namespace cybersand;
using namespace cybersand::object_shard;

namespace {
Result discover(Coordinator& c) {
    Result result;
    for (int attempt=0;attempt<20'000;++attempt) {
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
}

int main(int argc,char** argv) {
    int turns=70;double drop=2.;bool deep=false,vent=false,mixed=false,narrow=false;unsigned workers=1;
    for (int i=1;i<argc;++i) {
        const std::string_view arg=argv[i];
        if (arg=="--vent") vent=true;
        else if (arg=="--deep") deep=true;
        else if (arg=="--mixed") mixed=true;
        else if (arg=="--narrow") narrow=true;
        else if (arg=="--turns" && i+1<argc) turns=std::atoi(argv[++i]);
        else if (arg=="--drop" && i+1<argc) drop=std::atof(argv[++i]);
        else if (arg=="--workers" && i+1<argc) workers=static_cast<unsigned>(std::atoi(argv[++i]));
        else {std::fprintf(stderr,"unknown argument %s\n",argv[i]);return 2;}
    }
    constexpr int kWidth=3072,kHeight=896;
    WorldConfig wc;wc.worker_threads=workers;wc.parallel_job_threshold=2;wc.wave_flow.enabled=true;
    wc.maximum_chunk_count=1024;wc.active_chunk_capacity=1024;
    World owner(wc);
    owner.reserve_region({-128,-128,kWidth+256,kHeight+256});owner.reserve_temperature_region({-128,-128,kWidth+256,kHeight+256});
    owner.set_simulation_region(RectI64{0,0,kWidth,kHeight});owner.configure_transient_obstacles({0,0,kWidth,kHeight},true);
    const auto put=[&](int x,int y,int w,int h,Material m) {for (int j=y;j<y+h;++j) for (int i=x;i<x+w;++i) owner.set(i,j,m);};
    put(0,864,kWidth,32,Material::GraniteBlock);put(0,0,16,864,Material::GraniteBlock);put(kWidth-16,0,16,864,Material::GraniteBlock);
    const int surface=deep ? 540 : 704;
    put(16,surface,kWidth-32,864-surface,Material::Water);
    if (mixed) {put(16,surface,kWidth-32,30,Material::Oil);put(16,834,kWidth-32,30,Material::Sand);}
    const int first=680,second=kWidth-680-252,top=surface-24;
    if (narrow) for (const int x:{first,second}) {put(x-12,400,8,464,Material::GraniteBlock);put(x+252+4,400,8,464,Material::GraniteBlock);}
    put(first,top,252,20,Material::SteelPlate);put(second,deep ? top : top-30,252,20,Material::SteelPlate);
    (void)owner.tick();
    Config config;config.scenario=0;config.world_bounds={0,0,kWidth,kHeight};
    config.limits.max_shards=16;config.limits.max_area=262'144;config.limits.max_total_area=1'048'576;config.limits.coarsen_cover=true;
    Coordinator c(owner,config);c.set_keep_sides(true);c.set_vent(vent);
    for (int part=0;part<2;++part) {
        const auto loose=discover(c);
        if (loose.outcome!=Outcome::Accepted || !activate(c,loose.shard)) {std::fprintf(stderr,"no slab: %s\n",loose.detail);return 1;}
    }
    std::uint64_t print=1469598103934665603ULL,worst=0;
    const auto note=[&](std::uint64_t value) {print=(print^value)*1099511628211ULL;};
    int refused=0,commits=0;
    for (int turn=0;turn<turns;++turn) {
        std::vector<PoseSample> poses;
        for (const auto& body:c.snapshot(false).bodies) if (body.has_body) {poses.push_back(body.pose);++poses.back().pose_serial;}
        for (std::size_t i=0;i<poses.size();++i) {
            poses[i].y+=drop;poses[i].x+=i==0 ? .13 : -.11;poses[i].rotation+=(turn%40<20 ? .0006 : -.0006)*(i==0 ? 1. : -1.);
        }
        const auto before=c.metrics();
        const auto moved=c.accept_motion(poses);
        const auto& after=c.metrics();
        commits+=after.relocated_cells!=before.relocated_cells;
        worst=std::max(worst,after.destination_ns-before.destination_ns);
        CoordinatorTestAccess::plan(c,note);
        const auto& d=c.motion_diagnostic();
        note(static_cast<std::uint64_t>(moved.outcome));note(d.relocation_probes);note(d.planned_relocations);note(d.destination_outside);
        note(d.destination_occupied);note(d.destination_structural);note(d.destination_immutable);note(d.destination_reserved);note(d.destination_ingress);
        if (moved.outcome!=Outcome::Accepted) {std::printf("turn %d: %s %s\n",turn,d.stage,d.predicate);++refused;break;}
        if (c.begin_owner_world_tick().outcome!=Outcome::Accepted) return 1;
        (void)owner.tick();
        if (c.after_owner_world_tick().outcome!=Outcome::Accepted) return 1;
        note(owner.physical_state_hash());
    }
    const auto& m=c.metrics();
    for (const auto value:{m.relocation_probes,m.relocation_probe_limit_hits,m.relief_searches,m.relief_cells,m.relief_relocations,
            m.sided_relocations,m.crowded_relocations,m.vented_cells,m.relocated_cells,m.relocated_vacated_cells}) note(value);
    const auto cells=static_cast<double>(std::max<std::uint64_t>(1,m.relocated_cells+m.vented_cells));
    std::printf("commits %d refused %d cells %llu vented %llu probes %llu relief searches %llu cells %llu sided %llu crowded %llu vacated %llu\n",
        commits,refused,static_cast<unsigned long long>(m.relocated_cells),static_cast<unsigned long long>(m.vented_cells),
        static_cast<unsigned long long>(m.relocation_probes),static_cast<unsigned long long>(m.relief_searches),
        static_cast<unsigned long long>(m.relief_cells),static_cast<unsigned long long>(m.sided_relocations),
        static_cast<unsigned long long>(m.crowded_relocations),static_cast<unsigned long long>(m.relocated_vacated_cells));
    const auto ms=[](std::uint64_t ns) {return static_cast<double>(ns)*1e-6;};
    std::printf("destination %.3f ms  a commit %.3f  worst %.3f  a cell %.1f ns  of relocation %.3f ms (scan %.3f compose %.3f)\n",
        ms(m.destination_ns),ms(m.destination_ns)/std::max(1,commits),ms(worst),static_cast<double>(m.destination_ns)/cells,
        ms(m.relocation_ns),ms(m.material_scan_ns),ms(m.compose_ns));
    std::printf("print %016llx\n",static_cast<unsigned long long>(print));
    return 0;
}
