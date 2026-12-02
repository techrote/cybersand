#include "cybersand/object_shard_coordinator.hpp"

#include <algorithm>
#include <chrono>
#include <cstdio>
#include <vector>

// Native-only causal measurement, source-compatible with the dense predecessor.
// No physical engine is present: these explicit pose packets measure accepted
// occupancy/contact transactions, never gameplay or semantic ticks per second.
using namespace cybersand;
using namespace cybersand::object_shard;
using Clock=std::chrono::steady_clock;
static std::uint64_t now_ns() {
    return static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(Clock::now().time_since_epoch()).count());
}
static bool activate(Coordinator& c,Handle handle) {
    for (const auto kind:{AckKind::PhysicsReserved,AckKind::TerrainInstalled,AckKind::BodyActivated}) {
        const auto snapshot=c.snapshot(false);const auto* shard=c.registry().find(handle);
        if (!shard) return false;
        const auto& g=shard->geometry();
        if (c.acknowledge({handle,snapshot.promotion.transaction,handle.generation,snapshot.promotion.payload_digest,
                g.revision,g.mask_digest,g.shape_digest,kind,
                kind==AckKind::TerrainInstalled ? snapshot.promotion.terrain : std::span<const TerrainReceipt>{}}).outcome!=Outcome::Accepted)
            return false;
    }
    return true;
}
static bool run(unsigned extent,unsigned count,bool moving) {
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.maximum_chunk_count=4096;wc.initial_chunk_reserve=2048;wc.active_chunk_capacity=4096;wc.active_core_capacity=4096;
    World world(wc);
    world.reserve_region({-32,-32,extent+64,extent+64});
    world.reserve_temperature_region({-32,-32,extent+64,extent+64});
    world.set_simulation_region(RectI64{0,0,extent,extent});world.configure_transient_obstacles({0,0,extent,extent},true);
    (void)world.tick();
    Config config;config.scenario=0;config.world_bounds={0,0,static_cast<std::uint16_t>(extent),static_cast<std::uint16_t>(extent)};
    config.limits.max_shards=16;config.limits.max_area=16384;config.limits.max_total_area=65536;config.limits.max_shapes=512;
    Coordinator c(world,config);
    for (unsigned body=0;body<count;++body) {
        const auto x=16+body*40;
        for (unsigned y=0;y<4;++y) for (unsigned dx=0;dx<20;++dx)
            if (c.edit(x+dx,420+y,{Material::Wood,0,0,200}).outcome!=Outcome::Accepted) return false;
        bool admitted=false;
        for (unsigned call=0;call<4096;++call) {
            const auto result=c.prepare_next();
            if (result.outcome==Outcome::Accepted) {admitted=activate(c,result.shard);break;}
            if (result.outcome!=Outcome::Busy && result.outcome!=Outcome::Anchored) return false;
        }
        if (!admitted) return false;
    }
    std::vector<PoseSample> poses;
    for (const auto& body:c.snapshot(false).bodies) if (body.has_body) poses.push_back(body.pose);
    if (poses.size()!=count) return false;
    const auto tick=world.completed_tick_index();
    const auto cells=world.quantity_ledger().material_cells;
    std::vector<std::uint64_t> samples;samples.reserve(2048);
    const auto metrics=c.metrics();
    for (unsigned sample=0;sample<2304;++sample) {
        for (auto& pose:poses) {
            ++pose.pose_serial;pose.sleeping=!moving;
            if (moving) pose.x+=sample%2 ? -.125 : .125;
        }
        const auto start=now_ns();const auto result=c.accept_motion(poses);const auto elapsed=now_ns()-start;
        if (result.outcome!=Outcome::Accepted) return false;
        if (sample>=256) samples.push_back(elapsed);
    }
    if (world.completed_tick_index()!=tick || world.quantity_ledger().material_cells!=cells ||
        c.registry().inventory_counts().structural!=80*count || c.paused() || world.has_failed()) return false;
    std::sort(samples.begin(),samples.end());
    const auto after=c.snapshot(false);
    std::printf("{\"schema\":\"objectshard-motion-scratch-cost-v1\",\"extent\":%u,\"bodies\":%u,\"moving\":%s,"
        "\"samples\":%zu,\"p50_ns\":%llu,\"p95_ns\":%llu,\"p99_ns\":%llu,\"max_ns\":%llu,"
        "\"occupancy_ns\":%llu,\"relocation_ns\":%llu,\"semantic_ticks\":0,\"wood_cells\":%u,"
        "\"coordinator_bytes\":%zu,\"scope\":\"native occupancy/contact transactions from explicit pose packets; no Godot or Rapier\"}\n",
        extent,count,moving ? "true" : "false",samples.size(),
        static_cast<unsigned long long>(samples[samples.size()/2]),
        static_cast<unsigned long long>(samples[samples.size()*95/100]),
        static_cast<unsigned long long>(samples[samples.size()*99/100]),
        static_cast<unsigned long long>(samples.back()),
        static_cast<unsigned long long>(after.metrics.occupancy_ns-metrics.occupancy_ns),
        static_cast<unsigned long long>(after.metrics.relocation_ns-metrics.relocation_ns),80*count,
        after.metrics.coordinator_bytes);
    return true;
}
int main() {
    for (const unsigned extent:{512U,1024U}) for (const unsigned bodies:{0U,1U,3U,6U,12U})
        for (const bool moving:{false,true}) if (!run(extent,bodies,moving)) return 1;
    return 0;
}
