// CMR-001 native seam: composed mechanical occupancy crosses dormant botanical
// dependencies, sparse region edges and literal epoch rollovers. Verification
// macros execute the original laws/certificates as live independent oracles.
#include "cybersand/world.hpp"
#include "cybersand/megaflora.hpp"
#include <algorithm>
#include <array>
#include <chrono>
#include <cstdint>
#include <iostream>
#include <memory>
#include <stdexcept>
#include <vector>
namespace {
using namespace cybersand;
namespace mf=megaflora;
unsigned checks=0;
constexpr RectI64 domain{-32,-32,320,256};
constexpr std::uint16_t first_shard=2048;
void require(bool value,const char* message) {++checks;if(!value)throw std::runtime_error(message);}
WorldConfig configuration(unsigned workers,bool wave) {
    WorldConfig c;c.chunk_size=32;c.activity_block_size=c.scheduling_core_size=16;
    c.sleep_after_quiet_ticks=16;c.worker_threads=workers;c.parallel_job_threshold=1;
    c.active_chunk_capacity=c.maximum_chunk_count=128;c.active_core_capacity=512;c.wave_flow.enabled=wave;
    return c;
}
void fill(World& w,int x,int y,int width,int height,Material m) {
    for(int yy=y;yy<y+height;++yy)for(int xx=x;xx<x+width;++xx)w.set(xx,yy,m);
}
void seed(World& w) {
    w.reserve_region(domain);w.set_simulation_region(domain);w.configure_transient_obstacles(domain,true);
    fill(w,-32,223,320,1,Material::Wall);fill(w,-32,-32,1,256,Material::Wall);
    fill(w,287,-32,1,256,Material::Wall);fill(w,-31,160,318,12,Material::PackedEarth);
    for(const int x:{-17,15,47,79,111,143,175,207,239,271}) {
        w.set(x,159,Material::Wall);
        require(w.set_cell_state(x,158,Material::BroadOak,0,mf::encode(mf::Role::Anchor,1,0)),"botanical anchor");
        for(int y=157;y>=151;--y)
            require(w.set_cell_state(x,y,Material::BroadOak,0,mf::encode(mf::Role::Stem,4,0)),"botanical stem");
        w.set(x+1,161,Material::NutrientVein);
    }
    fill(w,-20,40,55,18,Material::Water);fill(w,65,40,35,8,Material::Oil);
    fill(w,150,35,55,9,Material::Sand);fill(w,-25,100,105,1,Material::Wall);
    w.set(330,15,Material::Copper); // Sparse resident outside dense admission.
}
std::vector<World::TransientCompositionCell> moving_mask(unsigned tick,unsigned segment) {
    constexpr std::array<unsigned,7> population{0,1,4,8,12,16,0};
    const auto count=population[(tick/48U)%population.size()];
    std::vector<World::TransientCompositionCell> cells;
    for(unsigned body=0;body<count;++body) {
        const int x=-18+static_cast<int>(body)*17+static_cast<int>((tick+segment)/3U%17U);
        const int y=148+static_cast<int>((tick+segment)/8U%12U);
        for(int dy=0;dy<2;++dy)for(int dx=0;dx<2;++dx)
            cells.push_back({x+dx,y+dy,static_cast<std::uint16_t>(first_shard+body)});
    }
    std::sort(cells.begin(),cells.end(),[](const auto& a,const auto& b){return a.y!=b.y?a.y<b.y:a.x<b.x;});
    return cells;
}
void mutate(World& w,unsigned tick) {
    if(tick==254||tick==255||tick==256||tick==510||tick==511)w.set(330,15,(tick&1U)?Material::Copper:Material::Wall);
    if(tick==255)w.set(15,152,Material::Acid);
    if(tick==256)w.set(16,153,Material::NanoFeed);
    if(tick==300)w.set_simulation_region(RectI64{-32,-32,160,256});
    if(tick==310)w.set(175,153,Material::Empty);
    if(tick==311)w.set(176,154,Material::NutrientVein);
    if(tick==320)w.set_simulation_region(domain);
    if(tick==500)fill(w,76,100,4,1,Material::Empty);
}
void compose(World& w,const std::vector<World::TransientCompositionCell>& cells,unsigned tick) {
    const std::array<World::TransientCompositionCell,1> actor{{{-30,-25,1}}};
    const auto before_tick=w.completed_tick_index();
    const auto receipt=w.compose_transient_obstacles(actor,cells,first_shard);
    require(receipt.outcome==World::TransientCompositionOutcome::Applied,"composition admission");
    require(w.transient_composition_current(receipt),"fresh composed occupancy receipt");
    require(w.completed_tick_index()==before_tick,"geometry publication advanced native time");
    if(tick%71U==0) {
        const std::array<World::TransientCompositionCell,1> overlap{{{-30,-25,first_shard}}};
        const auto bad=w.compose_transient_obstacles(actor,overlap,first_shard);
        require(bad.outcome==World::TransientCompositionOutcome::Overlap,"overlap must refuse");
        require(w.transient_obstacle_at(-30,-25)==1,"refusal changed retained mask");
        require(!w.transient_composition_current(receipt),"refused successor cannot reuse old receipt");
        require(w.compose_transient_obstacles(actor,cells,first_shard).outcome==World::TransientCompositionOutcome::Applied,
            "fresh publication after explicit refusal");
    }
}
// Contrast an ordered publication with literal public single-cell writes.
// Traverse negative coordinates, block/chunk corners and long runs in both
// ownership domains. The next tick observes activity and Wave coverage too.
void wake_runs(bool wave) {
    World literal(configuration(1,wave)), composed(configuration(1,wave));
    seed(literal);
    seed(composed);
    for (int step=0;step<80;++step) {
        std::vector<World::TransientCompositionCell> actors, shards;
        if (step%7!=0) {
            const int y=step<40 ? 38+step%20 : 148+step%12;
            for (int x=-30;x<90;++x) {
                if ((x+step)%19==0) continue;
                if ((x/5)%2==0) actors.push_back({x,y,1});
                else shards.push_back({x,y,first_shard});
            }
        }
        literal.clear_transient_obstacles();
        for (const auto* cells : {&actors,&shards})
            for (const auto& cell : *cells)
                require(literal.set_transient_obstacle(cell.x,cell.y,cell.body_id),"literal occupant");
        const auto receipt=composed.compose_transient_obstacles(actors,shards,first_shard);
        require(composed.transient_composition_current(receipt),"ordered mask receipt");
        require(literal.physical_state_hash()==composed.physical_state_hash(),"mask activity differs");
        (void)literal.tick();
        (void)composed.tick();
        require(literal.physical_state_hash()==composed.physical_state_hash(),"mask wake propagation differs");
    }
}
void run(unsigned workers,bool wave) {
    auto reference=std::make_unique<World>(configuration(1,wave));
    auto actual=std::make_unique<World>(configuration(workers,wave));
    seed(*reference);seed(*actual);
    unsigned observed_workers=0;
    std::uint64_t clears=0,skips=0,certifications=0,hits=0,invalidations=0;
    std::vector<double> tick_ms;
    for(unsigned tick=1;tick<=544;++tick) {
        mutate(*reference,tick);mutate(*actual,tick);
        const unsigned segments=tick%53U==0?16U:tick%7U==0?4U:1U;
        for(unsigned segment=0;segment<segments;++segment) {
            const auto cells=moving_mask(tick,segment);compose(*reference,cells,tick);compose(*actual,cells,tick);
        }
        const auto a=reference->tick();const auto started=std::chrono::steady_clock::now();const auto b=actual->tick();
        tick_ms.push_back(std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-started).count());
        require(!actual->has_failed()&&a.tick==tick&&b.tick==tick,"one healthy native tick");
        require(a.visited_cells==b.visited_cells&&a.moved_cells==b.moved_cells&&a.active_blocks_after==b.active_blocks_after,
            "worker-dependent native work trajectory");
        require(reference->state_hash()==actual->state_hash(),"worker-dependent material state");
        require(reference->physical_state_hash()==actual->physical_state_hash(),"worker-dependent epochs/activity");
        observed_workers=std::max(observed_workers,b.worker_threads_observed);
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
        clears+=b.native_work.epoch_clear_chunks;skips+=b.native_work.epoch_skip_chunks;
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
        certifications+=b.botanical_cache_certifications;hits+=b.botanical_cache_hits;
        invalidations+=b.botanical_cache_invalidated_slots;
#endif
    }
    if(workers>1)require(observed_workers>1,"parallel native pool never participated");
#if defined(CYBERSAND_NATIVE_WORK_PROFILE)
    require(clears>0&&skips>0,"literal and certified epoch paths both required");
#endif
#if defined(CYBERSAND_BOTANICAL_NOOP_CENSUS)
    require(certifications>0&&hits>0&&invalidations>0,"botanical certificate lifecycle not exercised");
#endif
    std::sort(tick_ms.begin(),tick_ms.end());
    const auto quantile=[&](unsigned p){return tick_ms[(tick_ms.size()-1)*p/100];};
    std::cout<<"CUMULATIVE_MECHANICAL_NATIVE family="<<(wave?"wave":"cellular")<<" workers="<<workers
        <<" observed_workers="<<observed_workers<<" ticks=544 epoch_clear="<<clears<<" epoch_skip="<<skips
        <<" botanical_certified="<<certifications<<" botanical_hits="<<hits<<" botanical_invalidated="<<invalidations
        <<" tick_p50_ms="<<quantile(50)<<" tick_p95_ms="<<quantile(95)<<" tick_p99_ms="<<quantile(99)
        <<" tick_worst_ms="<<tick_ms.back()<<" physical="<<actual->physical_state_hash()<<'\n';
}
}
int main() {
    try {
        for(const bool wave:{false,true})wake_runs(wave);
        for(const bool wave:{false,true})for(const unsigned workers:{1U,2U,4U,6U})run(workers,wave);
        std::cout<<"CUMULATIVE_MECHANICAL_NATIVE PASS checks="<<checks<<'\n';return 0;
    }catch(const std::exception& e){std::cerr<<"CUMULATIVE_MECHANICAL_NATIVE FAIL checks="<<checks<<" reason="<<e.what()<<'\n';return 1;}
}
