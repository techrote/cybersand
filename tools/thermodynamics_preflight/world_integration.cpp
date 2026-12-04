#include "cybersand/experimental_thermal.hpp"
#include <cmath>
#include <chrono>
#include <iostream>
#include <numbers>
#include <stdexcept>
#include <vector>
using namespace cybersand;
using Lab=ExperimentalThermalWorld;
static unsigned assertions=0;
static void check(bool ok,const char* why){++assertions;if(!ok)throw std::runtime_error(why);}
static std::vector<ThermalSeed> chamber(int w,int h){
    std::vector<ThermalSeed> s(static_cast<std::size_t>(w*h));
    for(int y=0;y<h;++y)for(int x=0;x<w;++x)
        if(!x||!y||x==w-1||y==h-1)s[static_cast<std::size_t>(y*w+x)]={Material::Wall,0};
    return s;
}
static void ledger(const Lab& l){
    check(l.total()==l.initial()+l.sources()-l.sinks(),"ledger");
    check(l.steps()==l.completed_tick(),"thermal clock frontier");
}
static double temp(const Lab& l,int x,int y){return static_cast<double>(l.temperature_quanta(x,y))/Lab::scale;}
static void rod(){
    constexpr int n=64,w=n+2,h=3,steps=256;
    auto s=chamber(w,h);
    for(int i=0;i<n;++i)s[w+1+i]={Material::Glass,static_cast<int>(std::lround(100*std::cos(std::numbers::pi*(i+0.5)/n)))};
    Lab a(0,0,w,h,s),b(-31,-1,w,h,s);
    for(int t=0;t<steps;++t){
        (void)a.tick();(void)b.tick();ledger(a);ledger(b);
        for(int i=0;i<n;++i)check(a.energy(i+1,1)==b.energy(i-30,0),"translated cross-chunk parity");
    }
    // Independent discrete cosine eigenmode. Initial rounding <=0.5 unit.
    const double sinv=std::sin(std::numbers::pi/(2*n));
    const double decay=std::pow(1-4*(2.0/32)*sinv*sinv,steps);
    double worst=0;
    for(int i=0;i<n;++i){
        const double expected=100*std::cos(std::numbers::pi*(i+0.5)/n)*decay;
        worst=std::max(worst,std::abs(temp(a,i+1,1)-expected));
        check(std::abs(temp(a,i+1,1)-expected)<0.51,"independent rod mode");
        check(a.material(i+1,1)==Material::Glass,"actual rod material");
    }
    std::cout<<"rod,"<<worst<<','<<a.total()<<','<<a.payload_bytes()<<'\n';
}
static void composite(){
    auto s=chamber(4,3);s[5]={Material::Glass,100};s[6]={Material::Metal,0};
    Lab a(30,0,4,3,s);
    for(int t=0;t<512;++t){(void)a.tick();ledger(a);}
    check(std::abs(temp(a,31,1)-20)<0.0001,"glass equilibrium");
    check(std::abs(temp(a,32,1)-20)<0.0001,"metal equilibrium");
    check(a.energy(31,1)!=a.energy(32,1),"different energy at equal T");
    auto before=a.total();
    check(!a.heat(31,1,1000*Lab::scale),"overflow source refused");
    check(!a.heat(30,1,Lab::scale),"boundary refused");
    check(a.total()==before && a.sources()==0,"refusal unchanged");
    check(a.heat(31,1,-40*Lab::scale),"signed cooling");
    check(temp(a,31,1)<0,"negative reference energy");
    check(a.heat(32,1,20*Lab::scale),"external heating");ledger(a);
    std::cout<<"composite,"<<temp(a,31,1)<<','<<temp(a,32,1)<<','<<a.total()<<'\n';
}
static void transport(){
    constexpr int w=8,h=12,ox=29,oy=27;
    auto s=chamber(w,h);s[2*w+3]={Material::Sand,100};
    Lab a(ox,oy,w,h,s);World control(Lab::native_config());
    control.reserve_region({ox-32,oy-32,w+64,h+64});
    control.set_simulation_region(RectI64{ox,oy,w,h});
    for(int j=0;j<h;++j)for(int i=0;i<w;++i)
        if(s[j*w+i].material!=Material::Empty)control.set(ox+i,oy+j,s[j*w+i].material);
    const auto E=200*Lab::scale;
    check(a.energy(ox+3,oy+2)==E,"hot native sand");
    for(int t=0;t<14;++t){
        (void)a.tick();(void)control.tick();ledger(a);
        check(a.native_hash()==control.state_hash(),"ordinary native trajectory");
        unsigned grains=0;
        for(int y=1;y<h-1;++y)for(int x=1;x<w-1;++x){
            auto m=a.material(ox+x,oy+y);
            if(m==Material::Sand){++grains;check(a.energy(ox+x,oy+y)==E,"sand energy custody");}
            else if(m==Material::Empty)check(a.energy(ox+x,oy+y)==0,"Empty owns no energy");
        }
        check(grains==1,"native grain count");
    }
    check(a.moves()>0,"actual committed native motion");
    int fx=-1;
    for(int x=1;x<w-1;++x)if(a.material(ox+x,oy+h-2)==Material::Sand)fx=x;
    check(fx>=1,"actual native landing");
    check(!a.relocate(ox+fx,oy+h-2,ox,oy+h-2),"blocked relocation");
    auto count=a.moves();
    check(a.relocate(ox+fx,oy+h-2,ox+2,oy+1),"native relocation");
    check(a.moves()==count+1 && a.energy(ox+2,oy+1)==E &&
          a.energy(ox+fx,oy+h-2)==0,"committed relocation energy");
    check(a.legacy_temperature(ox+2,oy+1)==200,"legacy temperature unchanged");ledger(a);
    std::cout<<"transport,"<<a.moves()<<','<<a.total()<<','<<a.payload_bytes()<<'\n';
}
static void rest_extreme(){
    auto s=chamber(5,5);s[6]={Material::Glass,100};s[7]={Material::Metal,100};
    Lab a(0,0,5,5,s);
    for(int i=0;i<10;++i){(void)a.tick();ledger(a);check(!a.nonzero_faces(),"heterogeneous rest");}
    check(a.heat(1,1,Lab::scale),"local source");(void)a.tick();
    check(a.nonzero_faces()>0,"rest invalidation");ledger(a);
    auto z=chamber(5,5);
    for(int y=1;y<4;++y)for(int x=1;x<4;++x)z[y*5+x]={Material::Metal,((x+y)%2)?256:-256};
    Lab b(0,0,5,5,z);
    for(int i=0;i<64;++i){(void)b.tick();ledger(b);}
    for(int y=1;y<4;++y)for(int x=1;x<4;++x)check(std::abs(temp(b,x,y))<=256,"extreme gradient bound");
}
static void gross_freemass(){
    // Actual serial native order: C (bottom) has no outlet, B fills 64 units
    // into C, A fills the newly opened 64-unit inventory at B. B has exactly
    // zero net quantity change but receives hot material and exports cold.
    constexpr int ox=30,oy=29,w=3,h=5;
    auto s=chamber(w,h);
    s[4]={Material::Water,100,64};
    s[7]={Material::Water,-50,128};
    s[10]={Material::Water,-50,191};
    Lab a(ox,oy,w,h,s);
    World control(Lab::native_config());
    control.reserve_region({ox-32,oy-32,w+64,h+64});
    control.set_simulation_region(RectI64{ox,oy,w,h});
    for(int j=0;j<h;++j)for(int i=0;i<w;++i) {
        const auto seed=s[j*w+i];
        if(seed.material==Material::Water)
            check(control.set_cell_state(ox+i,oy+j,seed.material,seed.water_quantity,0),"control authored quantity");
        else if(seed.material!=Material::Empty)control.set(ox+i,oy+j,seed.material);
    }
    check(a.quantity(31,30)==64 && a.quantity(31,31)==128 &&
          a.quantity(31,32)==191,"initial native FreeMass quantities");
    (void)a.tick();(void)control.tick();ledger(a);
    check(a.native_hash()==control.state_hash(),"FreeMass native trajectory unchanged");
    check(a.quantity(31,30)==0 && a.quantity(31,31)==128 &&
          a.quantity(31,32)==255,"actual zero-net intermediate quantity");
    check(a.material(31,30)==Material::Empty && a.energy(31,30)==0,"full drain");
    check(a.partial_transfers()==2 && a.gross_quantity()==128,"gross actual receipts");
    const auto rr=a.last_receipts();
    check(rr.size()==2 && !a.receipt_dropped(),"bounded receipts complete");
    check(rr[0].ax==31 && rr[0].ay==31 && rr[0].by==32 &&
          rr[0].amount==64 && rr[0].donor_before==128 &&
          rr[0].receiver_before==191 && rr[0].energy==-3200*Lab::scale,
          "signed cold accepted cross-chunk transfer");
    check(rr[1].ax==31 && rr[1].ay==30 && rr[1].by==31 &&
          rr[1].amount==64 && rr[1].donor_before==64 &&
          rr[1].receiver_before==64 && rr[1].energy==6400*Lab::scale,
          "hot accepted transfer into zero-net intermediate");
    check(temp(a,31,31)>24 && temp(a,31,31)<25,"actual post-conduction mixed temperature");
    std::cout<<"gross_freemass,"<<a.quantity(31,31)<<','<<rr[0].amount<<','<<rr[1].amount<<','
             <<rr[0].energy<<','<<rr[1].energy<<','<<temp(a,31,31)<<','<<a.total()<<'\n';
    (void)a.tick();(void)control.tick();ledger(a);
    check(a.partial_transfers()==2 && a.last_receipts().empty(),"capacity refusal produced no energy receipt");
    check(a.native_hash()==control.state_hash(),"second FreeMass native trajectory unchanged");
}
static double median(std::vector<double> times) {
    std::sort(times.begin(),times.end());
    return times[times.size()/2];
}
static void sparse_specimen(int n,int tile,bool full) {
    auto s=chamber(n,n);
    for(int y=1;y<n-1;++y)for(int x=1;x<n-1;++x)
        s[static_cast<std::size_t>(y*n+x)]={Material::Glass,full?((x+y)%2?100:-100):0};
    constexpr int ox=-17,oy=13;
    Lab sparse(ox,oy,n,n,s,{tile,false}),dense(ox,oy,n,n,s,{tile,true});
    World control(Lab::native_config());
    control.reserve_region({ox-32,oy-32,n+64,n+64});
    control.set_simulation_region(RectI64{ox,oy,n,n});
    for(int j=0;j<n;++j)for(int i=0;i<n;++i)
        control.set(ox+i,oy+j,s[static_cast<std::size_t>(j*n+i)].material);
    auto compare=[&] {
        bool equal=true;
        for(int j=0;j<n;++j)for(int i=0;i<n;++i)
            equal=equal && sparse.energy(ox+i,oy+j)==dense.energy(ox+i,oy+j);
        check(equal,"dense/sparse exact per-owner parity");
        check(sparse.nonzero_faces()==dense.nonzero_faces(),"dense/sparse exact nonzero face parity");
        ledger(sparse);ledger(dense);
    };
    // Rest certificate and post-rest source; whole native worlds, not an
    // independent lattice. x/y deliberately unaligned to native chunks.
    for(int i=0;i<3;++i) {
        (void)sparse.tick();(void)dense.tick();(void)control.tick();compare();
    }
    if(!full) {
        check(sparse.faces_examined()==0,"discrete rest skipped all faces");
        check(sparse.active_tiles()==0,"rest frontier empty");
        const int x=ox+n/2-1,y=oy+n/2;
        check(sparse.heat(x,y,100*Lab::scale) && dense.heat(x,y,100*Lab::scale),"source invalidates rest");
    }
    std::uint64_t sparse_faces=0,dense_faces=0;
    std::vector<double> st,dt,nt;
    auto timed=[](auto& world) {
        auto a=std::chrono::steady_clock::now();
        (void)world.tick();
        return std::chrono::duration<double,std::milli>(std::chrono::steady_clock::now()-a).count();
    };
    for(int i=0;i<16;++i) {
        // Alternating order reduces systematic warm-cache bias.
        if(i%2){dt.push_back(timed(dense));st.push_back(timed(sparse));}
        else{st.push_back(timed(sparse));dt.push_back(timed(dense));}
        nt.push_back(timed(control));
        sparse_faces+=sparse.faces_examined();dense_faces+=dense.faces_examined();
        if(full)check(sparse.dense_last(),"high-activity fallback");
        compare();
    }
    if(!full && n>=128 && tile<=16)
        check(sparse_faces<dense_faces,"localized frontier reduced actual faces");
    check(sparse.native_hash()==control.state_hash() &&
          dense.native_hash()==control.state_hash(),"ordinary native hash under both schedules");
    std::cout<<"thermal_sparse,"<<n<<','<<tile<<','<<(full?"full":"local")<<",16,"
             <<sparse_faces<<','<<dense_faces<<','<<median(st)<<','<<median(dt)<<','<<median(nt)
             <<','<<sparse.payload_bytes()<<'\n';
}
static void sparse_campaign(){
    for(int tile:{8,16,32,64})sparse_specimen(128,tile,false);
    sparse_specimen(512,16,false);
    // Full activity retains dense fallback and its measured cost.
    sparse_specimen(128,16,true);
    // Invalid tile size rejected before installing experimental state.
    auto s=chamber(4,4);bool refused=false;
    try{Lab a(0,0,4,4,s,{7,false});}catch(const std::invalid_argument&){refused=true;}
    check(refused,"invalid tile size refused");
}
static void capture_continuation(){
    constexpr int ox=30,oy=29,w=3,h=5;
    auto s=chamber(w,h);
    s[4]={Material::Water,100,64};s[7]={Material::Water,-50,128};
    s[10]={Material::Water,-50,191};
    Lab a(ox,oy,w,h,s);
    (void)a.tick();check(a.heat(31,31,12345),"capture source");
    const auto cap=a.capture();
    check(cap.version()==1 && cap.tick()==1 && cap.native_bytes()>0,"versioned actual native capture");
    bool refused=false;
    try{(void)Lab::reconstruct(cap,2);}catch(const std::invalid_argument&){refused=true;}
    check(refused,"wrong expected capture frontier refused");
    refused=false;
    try{(void)Lab::reconstruct(Lab::Capture{},0);}catch(const std::invalid_argument&){refused=true;}
    check(refused,"default invalid capture refused");
    auto b=Lab::reconstruct(cap,1);
    auto compare=[&] {
        for(int j=0;j<h;++j)for(int i=0;i<w;++i){
            const int x=ox+i,y=oy+j;
            check(a.material(x,y)==b->material(x,y) && a.quantity(x,y)==b->quantity(x,y) &&
                  a.energy(x,y)==b->energy(x,y),"exact reconstructed per-owner authority");
        }
        check(a.native_physical_hash()==b->native_physical_hash(),"native physical continuation");
        check(a.initial()==b->initial() && a.sources()==b->sources() && a.sinks()==b->sinks() &&
              a.moves()==b->moves() && a.partial_transfers()==b->partial_transfers() &&
              a.gross_quantity()==b->gross_quantity() && a.steps()==b->steps(),"capture ledger and counters");
        ledger(a);ledger(*b);
    };
    compare();
    check(a.relocate(31,31,31,30) && b->relocate(31,31,31,30),"restored committed relocation");
    compare();
    for(int i=0;i<12;++i){
        check(a.heat(31,32,-12345) && b->heat(31,32,-12345),"continuation sink");
        (void)a.tick();(void)b->tick();compare();
    }
    check(cap.tick()==1 && a.steps()==13,"snapshot remains detached");
    auto c=Lab::reconstruct(cap,1);
    check(c->steps()==1 && c->sources()==12345,"independent repeated reconstruction");
    std::cout<<"capture_continuation,1,"<<a.steps()<<','<<cap.native_bytes()<<','<<a.total()<<",PASS\n";
}
static void refusal(){
    auto s=chamber(4,4);s[5]={Material::Water,0};bool refused=false;
    try{Lab a(0,0,4,4,s);}catch(const std::invalid_argument&){refused=true;}
    check(refused,"zero-quantity Water refused");
    s[5]={Material::Water,0,256};refused=false;
    try{Lab a(0,0,4,4,s);}catch(const std::invalid_argument&){refused=true;}
    check(refused,"unsupported Wave-range quantity refused");
    s[5]={Material::Empty,1};refused=false;
    try{Lab a(0,0,4,4,s);}catch(const std::invalid_argument&){refused=true;}
    check(refused,"Empty energy refused");
    s[5]={Material::Sand,0};s[0]={Material::Empty,0};refused=false;
    try{Lab a(0,0,4,4,s);}catch(const std::invalid_argument&){refused=true;}
    check(refused,"unsealed chamber refused");
}
int main(){
    try{rod();composite();transport();rest_extreme();gross_freemass();sparse_campaign();capture_continuation();refusal();
        std::cout<<"world_thermal_assertions,"<<assertions<<",PASS\n";return 0;
    }catch(const std::exception& e){
        std::cerr<<"world_thermal_assertions,"<<assertions<<",FAIL,"<<e.what()<<'\n';return 1;
    }
}
