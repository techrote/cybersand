#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <chrono>
#include <cstdio>
#include <cstdlib>
#include <ctime>
#include <stdexcept>
#include <vector>
using namespace cybersand;
using namespace cybersand::object_shard;
void require(bool ok,const char* message){if(!ok)throw std::runtime_error(message);}
void install(Coordinator& c) {
    Result r;
    for(unsigned call=0;call<1024;++call){r=c.prepare_next();if(r.outcome==Outcome::Accepted)break;}
    require(r.outcome==Outcome::Accepted,"promotion refused");
    for(const auto kind:{AckKind::PhysicsReserved,AckKind::TerrainInstalled,AckKind::BodyActivated}){
        const auto v=c.snapshot(false);const auto& p=v.promotion;const auto* s=c.registry().find(p.shard);
        require(s!=nullptr,"missing shard");const auto& g=s->geometry();
        const Acknowledgement a{p.shard,p.transaction,p.shard.generation,p.payload_digest,g.revision,g.mask_digest,
            g.shape_digest,kind,kind==AckKind::TerrainInstalled?p.terrain:std::span<const TerrainReceipt>{}};
        require(c.acknowledge(a).outcome==Outcome::Accepted,"ack refused");
    }
}
int main(int argc,char** argv){
    const unsigned count=argc>1?static_cast<unsigned>(std::atoi(argv[1])):16;
    const bool terrain=argc>2&&std::atoi(argv[2])!=0;
    const unsigned iterations=argc>3?static_cast<unsigned>(std::atoi(argv[3])):1000;
    const bool complete_intervals=argc>4&&std::atoi(argv[4])!=0;
    require(count<=16&&count>0,"body count");
    WorldConfig wc;wc.backend=SimulationBackend::SerialInPlace;wc.worker_threads=1;
    wc.chunk_size=32;wc.activity_block_size=16;wc.scheduling_core_size=32;
    World world(wc);const RectI64 region{0,0,512,512};
    world.reserve_region({-32,-32,576,576});world.reserve_temperature_region({-32,-32,576,576});
    world.set_simulation_region(region);world.configure_transient_obstacles(region,true);(void)world.tick();
    Config config;config.scenario=0;config.world_bounds={0,0,512,512};
    config.limits.max_shards=16;config.limits.max_area=16384;config.limits.max_total_area=65536;config.limits.max_shapes=512;
    Coordinator c(world,config);
    for(unsigned n=0;n<count;++n)for(unsigned y=0;y<8;++y)for(unsigned x=0;x<8;++x)
        require(c.edit(20+(n%4)*26+x,20+(n/4)*26+y,{Material::SteelPlate}).outcome==Outcome::Accepted,"author refused");
    for(unsigned n=0;n<count;++n)install(c);
    if(terrain)for(unsigned n=0;n<count;++n)for(unsigned y=0;y<8;++y)
        require(c.edit(28+(n%4)*26,20+(n/4)*26+y,{Material::Wall}).outcome==Outcome::Accepted,"terrain refused");
    std::vector<PoseSample> poses;
    for(const auto& b:c.snapshot(false).bodies)if(b.has_body){poses.push_back(b.pose);poses.back().x+=.25;}
    require(poses.size()==count,"roster mismatch");
    const auto submit=[&]{
        for(auto& p:poses)++p.pose_serial;
        require(c.accept_motion(poses).outcome==Outcome::Accepted,"motion refused");
        if(complete_intervals){
            require(c.begin_owner_world_tick().outcome==Outcome::Accepted,"native tick preparation refused");
            (void)world.tick();
            require(c.after_owner_world_tick().outcome==Outcome::Accepted,"native completion refused");
        }
    };
    for(unsigned i=0;i<100;++i)submit();
    const auto before_hash=world.physical_state_hash(),before_tick=world.completed_tick_index();
    const auto before_quantities=world.quantity_ledger().material_cells;
    const auto before=c.metrics();
    std::vector<long long> samples;samples.reserve(iterations);
    const auto cpu_start=std::clock();
    for(unsigned i=0;i<iterations;++i){const auto start=std::chrono::steady_clock::now();submit();
        samples.push_back(std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-start).count());}
    const auto cpu_ns=static_cast<double>(std::clock()-cpu_start)*1e9/CLOCKS_PER_SEC;
    const auto after=c.metrics();
    std::sort(samples.begin(),samples.end());
    const auto q=[&](double fraction){return samples[static_cast<std::size_t>((samples.size()-1)*fraction)];};
    const auto after_hash=world.physical_state_hash();
    require(world.completed_tick_index()==before_tick+(complete_intervals?iterations:0),"native tick count changed");
    require(before_quantities==world.quantity_ledger().material_cells,"native quantity changed");
    if(!complete_intervals)require(before_hash==after_hash,"persistent native state changed");
    require(c.registry().inventory_counts().total()==count*64,"coherent quantity mismatch");
    std::printf("{\"bodies\":%u,\"hard_contact\":%s,\"iterations\":%u,\"cpu_ns_per_call\":%.1f,\"p50_ns\":%lld,\"p95_ns\":%lld,\"p99_ns\":%lld,\"worst_ns\":%lld,\"occupancy_ns_per_call\":%.1f,\"relocation_ns_per_call\":%.1f,\"quantities_unchanged\":true,\"coherent_cells\":%u,\"complete_native_intervals\":%s,\"native_ticks\":%llu,\"physical_hash\":\"%016llx\"}\n",
        count,terrain?"true":"false",iterations,cpu_ns/iterations,q(.5),q(.95),q(.99),samples.back(),
        static_cast<double>(after.occupancy_ns-before.occupancy_ns)/iterations,
        static_cast<double>(after.relocation_ns-before.relocation_ns)/iterations,count*64,
        complete_intervals?"true":"false",static_cast<unsigned long long>(world.completed_tick_index()-before_tick),
        static_cast<unsigned long long>(after_hash));
}
