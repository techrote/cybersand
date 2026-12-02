#include "cybersand/object_shard_coordinator.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cmath>
#include <cstdio>
#include <numeric>
#include <stdexcept>
#include <vector>

// Development component probe linked to the exact supplied native runtime.
// Native ownership receipts use value poses; this does not install Rapier RIDs.
// The only Acid is trapped far from every body. There are therefore no eligible
// target mutations when advance_acid is timed separately before owner completion.
namespace cybersand::object_shard {
struct CoordinatorTestAccess {
    static std::array<std::uint64_t,4> component(Coordinator& c) {
        using Clock=std::chrono::steady_clock;
        const auto begin=Clock::now();
        if(c.begin_owner_world_tick().outcome!=Outcome::Accepted)
            throw std::runtime_error("exact attached owner begin refused");
        const auto prepared=Clock::now();
        (void)c.world_->tick();
        const auto stepped=Clock::now();
        c.advance_acid();
        const auto scanned=Clock::now();
        if(c.after_owner_world_tick().outcome!=Outcome::Accepted)
            throw std::runtime_error("exact attached owner completion refused");
        const auto completed=Clock::now();
        const auto ns=[](auto a,auto b){return static_cast<std::uint64_t>(
            std::chrono::duration_cast<std::chrono::nanoseconds>(b-a).count());};
        return {ns(begin,prepared),ns(prepared,stepped),ns(stepped,scanned),ns(scanned,completed)};
    }
};
}
namespace {
using namespace cybersand;
using namespace cybersand::object_shard;
void require(bool value,const char* message){if(!value)throw std::runtime_error(message);}
void accepted(Result value,const char* message){require(value.outcome==Outcome::Accepted,message);}
void promote_one(Coordinator& c) {
    Result prepared{};bool found=false;
    const auto maximum=c.config().world_bounds.area()/c.config().discovery_budget+128;
    for(std::size_t n=0;n<maximum;++n) {
        prepared=c.prepare_next();
        if(prepared.outcome==Outcome::Accepted){found=true;break;}
        require(prepared.outcome==Outcome::Busy || prepared.outcome==Outcome::Anchored,"native discovery refused");
    }
    require(found,"native discovery exhausted");
    for(const auto kind:{AckKind::PhysicsReserved,AckKind::TerrainInstalled,AckKind::BodyActivated}) {
        const auto& promotion=c.snapshot(false).promotion;
        const auto* shard=c.registry().find(promotion.shard);
        require(promotion.present && shard,"exact promotion owner missing");
        const auto& geometry=shard->geometry();
        accepted(c.acknowledge({promotion.shard,promotion.transaction,promotion.shard.generation,
            promotion.payload_digest,geometry.revision,geometry.mask_digest,geometry.shape_digest,kind,
            kind==AckKind::TerrainInstalled?promotion.terrain:std::span<const TerrainReceipt>{}}),"native acknowledgement refused");
    }
}
void prepare_bodies(Coordinator& c,unsigned count) {
    for(unsigned i=0;i<count;++i) {
        const auto x=20+static_cast<std::int64_t>(i%6)*26,y=20+static_cast<std::int64_t>(i/6)*32;
        for(int dy=0;dy<3;++dy)for(int dx=0;dx<3;++dx)
            accepted(c.edit(x+dx,y+dy,{Material::Wood,0,0,200}),"Wood authoring refused");
        for(int dx=0;dx<3;++dx)accepted(c.edit(x+dx,y+3,{Material::Wall,0,0,200}),"support authoring refused");
    }
    for(unsigned i=0;i<count;++i) {
        const auto x=20+static_cast<std::int64_t>(i%6)*26,y=20+static_cast<std::int64_t>(i/6)*32;
        for(int dx=0;dx<3;++dx)accepted(c.edit(x+dx,y+3,{Material::Empty,0,0,200}),"support removal refused");
    }
    for(unsigned i=0;i<count;++i)promote_one(c);
}
void print_samples(const char* name,std::vector<std::uint64_t>& values) {
    std::sort(values.begin(),values.end());
    const auto percentile=[&](double p){return static_cast<double>(values[
        std::min(values.size()-1,static_cast<std::size_t>(std::ceil(p*values.size()))-1)])/1000.;};
    const auto total=std::accumulate(values.begin(),values.end(),std::uint64_t{});
    std::printf("\"%s\":{\"samples\":%zu,\"mean_us\":%.3f,\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,\"max_us\":%.3f}",
        name,values.size(),static_cast<double>(total)/values.size()/1000.,percentile(.5),percentile(.95),percentile(.99),percentile(1));
}
}
int main() {
    try {
        std::printf("{\"schema\":\"objectshard-acid-scan-component-v1\",\"scope\":\"exact supplied runtime native component with real World ticks; native value-pose ownership receipts, no Rapier/render/owner-machine timing claim\",\"cases\":[");
        bool comma=false;
        for(const unsigned count:{0U,1U,6U,12U}) {
            constexpr std::uint16_t extent=1024;
            Config config;config.scenario=0;config.world_bounds={0,0,extent,extent};
            config.limits.max_shards=12;config.limits.max_area=64;
            config.limits.max_total_area=12*64;config.limits.max_shapes=64;
            WorldConfig wc;wc.maximum_chunk_count=256;wc.worker_threads=1;wc.backend=SimulationBackend::SerialInPlace;
            World world(wc);const RectI64 domain{0,0,extent,extent};
            world.reserve_region({-128,-128,extent+256,extent+256});
            world.reserve_temperature_region({-128,-128,extent+256,extent+256});
            world.set_simulation_region(domain);world.configure_transient_obstacles(domain,true);(void)world.tick();
            Coordinator c(world,config);prepare_bodies(c,count);
            constexpr std::int64_t x=extent-10,y=extent-10;
            for(int dy=-1;dy<=1;++dy)for(int dx=-1;dx<=1;++dx)
                if(dx||dy)accepted(c.edit(x+dx,y+dy,{Material::Wall,0,0,200}),"isolated source pocket refused");
            accepted(c.edit(x,y,{Material::Acid,255,0,200}),"ordinary Acid source refused");
            require(c.m4_owner_readback().active_count==count,"native installed population differs");
            std::array<std::vector<std::uint64_t>,4> samples;
            for(auto& values:samples)values.reserve(1000);
            const auto tick=world.completed_tick_index();
            for(unsigned n=0;n<1200;++n) {
                const auto values=CoordinatorTestAccess::component(c);
                if(n>=200)for(std::size_t at=0;at<values.size();++at)samples[at].push_back(values[at]);
            }
            require(world.completed_tick_index()==tick+1200,"semantic steps skipped");
            require(c.inspect_world(x,y)==Payload(Material::Acid,255,0,200),"remote Acid changed");
            require(c.registry().inventory_counts().structural==9*count,"owned Wood changed");
            require(c.accounting().destroyed[static_cast<unsigned>(Material::Wood)]==0,"noncontact Acid destroyed Wood");
            if(comma)std::printf(",");
            comma=true;
            std::printf("{\"extent\":1024,\"bodies\":%u,\"native_ticks\":1200,\"acid_cells\":1,\"owned_wood\":%u,",count,9*count);
            print_samples("owner_preparation",samples[0]);std::printf(",");print_samples("World_tick",samples[1]);
            std::printf(",");print_samples("advance_acid",samples[2]);std::printf(",");print_samples("remaining_owner_service",samples[3]);
            std::printf("}");
        }
        std::printf("],\"failures\":0}\n");return 0;
    } catch(const std::exception& error) {std::fprintf(stderr,"Acid profile failed: %s\n",error.what());return 1;}
}
