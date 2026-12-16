// Actual native World readback with an isolated energy ledger. NOT a general
// Wave face hook: net quantity in a closed two-cell system cannot identify
// opposing gross substep transfers or multi-face circulation.
#include "cybersand/world.hpp"
#include "transport.hpp"
#include <array>
#include <iostream>
#include <span>
using namespace cybersand;
using thermo::demand;
WorldConfig config(int mode){
    WorldConfig c;c.chunk_size=32;c.activity_block_size=16;c.scheduling_core_size=32;
    c.backend=mode==0?SimulationBackend::SerialInPlace:SimulationBackend::PhasedInPlace;
    c.worker_threads=mode==0?1:4;c.parallel_job_threshold=1;c.maximum_chunk_count=128;
    c.wave_flow.enabled=mode==2;c.wave_flow.substeps=2;
    if(mode==3){
        auto words=LiquidSolverPolicy::default_request();
        auto n=static_cast<std::size_t>(words[LiquidSolverPolicy::kHeaderWords]);
        for(std::size_t i=0;i<n;++i){auto at=LiquidSolverPolicy::kHeaderWords+1U+3U*i;
            if(words[at]==static_cast<std::int32_t>(Material::Water)){
                words[at+1]=static_cast<std::int32_t>(LiquidSolverFamily::PressureFlowV1);words[at+2]=0;
            }
        }
        auto decoded=LiquidSolverPolicy::decode(std::span<const std::int32_t>(words));
        demand(decoded.accepted(),"pressure policy refused");c.liquid_solver_policy=*decoded.policy;
    }
    return c;
}
unsigned mass(const World& w,int y){auto m=w.stored_material(40,y);demand(m==Material::Empty || m==Material::Water,"unexpected material");return m==Material::Water?w.stored_state_a(40,y):0;}
int main(){try{
    constexpr std::array labels{"serial","phased","wave","pressure"};
    std::cout<<"backend,tick,source_mass,destination_mass,source_legacy_T,destination_legacy_T,source_E,destination_E,net_transfer\n";
    for(int mode=0;mode<4;++mode){
        World w(config(mode));w.reserve_region({-32,-32,128,128});w.reserve_temperature_region({-32,-32,128,128});w.set_simulation_region(RectI64{0,0,64,64});
        for(int x=39;x<=41;++x){w.set(x,19,Material::Wall);w.set(x,22,Material::Wall);}
        for(int y=20;y<=21;++y){w.set(39,y,Material::Wall);w.set(41,y,Material::Wall);}
        for(int i=0;i<6;++i)(void)w.tick();
        w.set(40,20,Material::Water);w.set_temperature(40,20,900);
        unsigned initial=mass(w,20),before=mass(w,21);demand(initial==255 && before==0,"initial closed inventory");
        constexpr thermo::I energy=255*700*thermo::scale;
        thermo::Handle a{0,1},b{1,1};thermo::Ledger l(thermo::Capture{1,0,{{1,3,initial,65535,energy},{1,3,0,65535,0}}});
        bool moved=false;
        for(unsigned t=0;t<=16;++t){
            if(t){(void)w.tick();demand(!w.has_failed(),"native tick failed");}
            unsigned ma=mass(w,20),mb=mass(w,21);demand(ma+mb==initial,"native mass escaped closed geometry");
            int delta=static_cast<int>(mb)-static_cast<int>(before);
            if(t){std::vector<thermo::Move> moves;if(delta>0)moves.push_back({a,b,static_cast<unsigned>(delta)});if(delta<0)moves.push_back({b,a,static_cast<unsigned>(-delta)});l.apply(t,moves);}
            demand(l.owner(a).mass==ma && l.owner(b).mass==mb && l.owner(a).energy+l.owner(b).energy==energy,"sidecar ledger mismatch");
            std::cout<<labels[mode]<<','<<w.completed_tick_index()<<','<<ma<<','<<mb<<','<<w.stored_temperature(40,20)<<','<<w.stored_temperature(40,21)<<','<<l.owner(a).energy<<','<<l.owner(b).energy<<','<<delta<<'\n';
            moved=moved || delta!=0;before=mb;
        }
        demand(moved,"no material movement observed");
    }
    std::cout<<"world_net_transport_witness,PASS\n";
}catch(const std::exception& ex){std::cerr<<"FAIL,"<<ex.what()<<'\n';return 1;}}
