// Standalone research only; no dependency on production World or material IDs.
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstdint>
#include <fstream>
#include <exception>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <string>
#include <thread>
#include <vector>
using I = std::int64_t;
constexpr I Q = I{1} << 24;
constexpr I Tmax = I{1} << 32; // temperature quanta, +/-256 lab units
constexpr int tile = 16;
void require(bool b, const char* what) { if (!b) throw std::runtime_error(what); }
I checked_add(I a, I b) {
    require(b >= 0 ? a <= std::numeric_limits<I>::max()-b : a >= std::numeric_limits<I>::min()-b, "ledger overflow");
    return a+b;
}
struct Grid {
    int w,h,tw,th,den;
    std::vector<I> e;
    std::vector<std::uint16_t> c;
    std::vector<std::uint8_t> k, active, next;
    std::vector<int> work, later;
    struct Face { int a,b; I q; };
    Grid(int W,int H,int D=32):w(W),h(H),tw((W+tile-1)/tile),th((H+tile-1)/tile),den(D) {
        require(w>0 && h>0 && I(w)*h<=8388608 && den>=32 && den<=1000000,"grid bounds/stability");
        e.resize(w*h); c.assign(w*h,1); k.assign(w*h,1);
        active.resize(tw*th); next.resize(tw*th);
    }
    int tid(int i) const { return (i/w/tile)*tw+(i%w/tile); }
    static void mark(int t,std::vector<std::uint8_t>& flags,std::vector<int>& list) {
        if (!flags[t]) { flags[t]=1; list.push_back(t); }
    }
    void set(int i,int capacity,int conductivity,I temperature) {
        require(i>=0 && i<w*h && capacity>=1 && capacity<=1024 && conductivity>=0 && conductivity<=8 && temperature>=-Tmax && temperature<=Tmax,"invalid material state");
        c[i]=static_cast<std::uint16_t>(capacity); k[i]=static_cast<std::uint8_t>(conductivity); e[i]=capacity*temperature;
        mark(tid(i),active,work);
    }
    void heat(int i,I q) {
        require(i>=0 && i<w*h,"invalid source"); I n=checked_add(e[i],q);
        require(n>=-Tmax*c[i] && n<=Tmax*c[i],"source outside energy domain"); e[i]=n; mark(tid(i),active,work);
    }
    I flux(int a,int b) const {
        if (!k[a] || !k[b]) return 0;
        // Exact rational harmonic conductance, dt=1/den, unit face/spacing.
        // Bounds above give numerator <=2^63-1; signed division truncates toward zero.
        const I numerator=(e[a]*c[b]-e[b]*c[a])*2*k[a]*k[b];
        const I denominator=I(c[a])*c[b]*(k[a]+k[b])*den;
        return numerator/denominator;
    }
    I sum() const { I s=0; for(I v:e) s=checked_add(s,v); return s; }
    void dense() {
        std::vector<I> d(e.size());
        auto face=[&](int a,int b){I q=flux(a,b); d[a]-=q; d[b]+=q;};
        for(int y=0;y<h;++y) for(int x=0;x<w;++x) {
            int i=y*w+x; if(x+1<w) face(i,i+1); if(y+1<h) face(i,i+w);
        }
        for(std::size_t i=0;i<e.size();++i) e[i]+=d[i];
        // Dense is a separate oracle. To switch to sparse, re-admit all tiles.
    }
    void admit_all() { for(int t=0;t<tw*th;++t) mark(t,active,work); }
    std::size_t sparse(int workers=1) {
        require(workers>=1 && workers<=6,"invalid workers");
        if(work.empty()) return 0;
        int count=std::min(workers,static_cast<int>(work.size()));
        std::vector<std::vector<Face>> records(count);
        auto calculate=[&](int j){
            auto& out=records[j];
            auto face=[&](int a,int b){I q=flux(a,b); if(q) out.push_back({a,b,q});};
            for(std::size_t n=j;n<work.size();n+=count) {
                int t=work[n], x0=(t%tw)*tile, y0=(t/tw)*tile;
                for(int y=y0;y<std::min(h,y0+tile);++y) for(int x=x0;x<std::min(w,x0+tile);++x) {
                    int i=y*w+x;
                    if(x+1<w) face(i,i+1);
                    if(y+1<h) face(i,i+w);
                    if(x==x0 && x>0 && !active[t-1]) face(i-1,i);
                    if(y==y0 && y>0 && !active[t-tw]) face(i-w,i);
                }
            }
        };
        // Immutable snapshot during face calculation; commit only after all joins.
        // jthread joins on unwind; allocation failures inside workers are propagated.
        std::vector<std::exception_ptr> errors(count);
        auto safe=[&](int j){try {calculate(j);} catch(...) {errors[j]=std::current_exception();}};
        { std::vector<std::jthread> threads; for(int j=1;j<count;++j) threads.emplace_back(safe,j); safe(0); }
        for(auto& err:errors) if(err) std::rethrow_exception(err);
        std::size_t faces=0;
        // Stage next frontier before committing any energy (allocation can fail).
        later.clear(); later.reserve(tw*th);
        for(auto& list:records) for(auto f:list) { mark(tid(f.a),next,later); mark(tid(f.b),next,later); ++faces; }
        for(auto& list:records) for(auto f:list) { e[f.a]-=f.q; e[f.b]+=f.q; }
        for(int t:work) active[t]=0;
        active.swap(next); work.swap(later); later.clear();
        return faces;
    }
};
struct Parcel { int mass=0; I energy=0; int material=1; };
void transfer(Parcel& a,Parcel& b,int n) {
    auto valid=[](const Parcel& p){return p.mass>=0 && p.mass<=255 && p.energy>=-Tmax*p.mass && p.energy<=Tmax*p.mass;};
    require(&a!=&b && valid(a) && valid(b) && n>=0 && n<=a.mass && b.mass+n<=255 && a.material==b.material,"refused transfer");
    if(!n) return;
    I q=a.energy*n/a.mass;
    a.mass-=n; b.mass+=n; a.energy-=q; b.energy+=q;
}
struct Phase { double temperature, liquid, vapour; };
Phase phase(I h) { // per-unit enthalpy; arbitrary lab units, equal sensible capacities
    if(h<0) return {double(h)/Q,0,0};
    if(h<=10*Q) return {0,double(h)/(10*Q),0};
    if(h<30*Q) return {double(h-10*Q)/Q,1,0};
    if(h<=70*Q) {double v=double(h-30*Q)/(40*Q); return {20,1-v,v};}
    return {20+double(h-70*Q)/Q,0,1};
}
int checks=0;
void check(bool b,const char* what){require(b,what);++checks;}
void fixtures(){
    Grid g(2,1);g.set(0,1,1,100*Q);g.set(1,4,1,0);I total=g.sum();
    for(int i=0;i<2048;++i)g.dense();
    check(g.sum()==total,"heterogeneous ledger");check(std::abs(double(g.e[0])/Q-20)<.0001,"capacity equilibrium");
    Grid ins(3,1);ins.set(0,1,8,100*Q);ins.set(1,1,0,0);for(int i=0;i<100;++i)ins.sparse();check(ins.e[0]==100*Q && ins.e[2]==0,"insulation");
    Grid extreme(9,9);for(int i=0;i<81;++i)extreme.set(i,1,8,(i%2?Tmax:-Tmax));I s=extreme.sum();for(int i=0;i<100;++i){extreme.dense();check(extreme.sum()==s,"extreme ledger");for(I v:extreme.e)check(v>=-Tmax && v<=Tmax,"monotonic bound");}
    bool refused=false;try{Grid bad(2,2,31);}catch(const std::runtime_error&){refused=true;}check(refused,"unstable dt refused");
    Grid a(67,53),b(67,53),d(67,53),f(67,53),z(67,53);
    auto seed=[](Grid& x){x.set(16*x.w+16,4,8,150*Q);x.set(15*x.w+15,1,2,-100*Q);x.set(16*x.w+17,2,0,0);};
    seed(a);seed(b);seed(d);seed(f);seed(z); I original=a.sum();
    for(int t=0;t<128;++t){
        if(t==47){for(Grid* x:{&a,&b,&d,&f,&z})x->heat(31*x->w+31,20*Q);original+=20*Q;}
        a.dense();b.sparse(1);d.sparse(2);f.sparse(4);z.sparse(6);
        check(a.e==b.e && a.e==d.e && a.e==f.e && a.e==z.e,"sparse/worker parity");check(a.sum()==original,"cross-seam ledger");
    }
    Grid rest(512,512);check(rest.sparse()==0 && rest.work.empty(),"idle");rest.heat(16*512+16,Q);check(rest.sparse()>0,"wake");
    Grid uniform(32,32);for(int i=0;i<1024;++i)uniform.set(i,1+i%4,1+i%8,42*Q);auto saved=uniform.e;uniform.sparse();check(uniform.e==saved && uniform.work.empty(),"uniform heterogeneous rest");
    // Abstract committed parcel transfer, not actual World/Shard integration.
    Parcel world{255,255*100*Q},body{},fragment{},cold{0,0};I initial=world.energy;
    transfer(world,body,255);transfer(body,fragment,127);transfer(fragment,cold,127);transfer(body,cold,128);transfer(cold,world,255);
    check(world.mass==255 && world.energy==initial && body.energy==0 && fragment.energy==0 && cold.energy==0,"ownership cycle");
    Parcel hot{100,100*100*Q},mix{100,100*-20*Q};transfer(hot,mix,100);check(mix.energy==200*40*Q && hot.energy==0,"weighted mixing");
    Parcel split{255,-1234567},receiver{};I E=split.energy;for(int n=0;n<255;++n)transfer(split,receiver,1);check(receiver.energy==E && split.energy==0,"rounding inventory");
    refused=false;try{transfer(receiver,split,256);}catch(const std::runtime_error&){refused=true;}check(refused && receiver.energy==E && receiver.mass==255,"overdraw atomic refusal");
    I h=-5*Q, base=h, external=0;for(int i=0;i<85;++i){h+=Q;external+=Q;auto p=phase(h);check(p.liquid>=0 && p.vapour>=0 && p.liquid+p.vapour<=1.00000001,"phase fraction");}
    check(phase(h).vapour==1 && phase(5*Q).temperature==0 && phase(50*Q).temperature==20,"latent plateaux");for(int i=0;i<85;++i){h-=Q;external-=Q;}check(h==base && external==0,"closed ice steam cycle");
    double prior=1e9;for(int n:{16,32,64,128}){Grid rod(n,1);const double pi=std::acos(-1.0);for(int x=0;x<n;++x)rod.set(x,1,1,std::llround(100*Q*std::cos(pi*(x+.5)/n)));for(int t=0;t<n*n;++t)rod.dense();double sq=0;for(int x=0;x<n;++x){double exact=100*std::cos(pi*(x+.5)/n)*std::exp(-pi*pi/32);double err=double(rod.e[x])/Q-exact;sq+=err*err;}double rmse=std::sqrt(sq/n);std::cout<<"rod,"<<n<<','<<rmse<<'\n';check(rmse<prior,"rod convergence");prior=rmse;}
    std::cout<<"checks,"<<checks<<",PASS\n";
}
void bench(){
    using Clock=std::chrono::steady_clock;
    std::cout<<"size,activity,workers,operator,steps,p50_ms,p95_ms,p99_ms,max_ms,faces_last,energy_error\n";
    for(int n:{128,512,1024,2048}) for(int mode=0;mode<3;++mode){
        if(n>1024 && mode==2)continue; // bound expensive dense frontier temporary storage
        Grid base(n,n);if(mode==1)base.set((n/2)*n+n/2,1,4,100*Q);if(mode==2){for(int i=0;i<n*n;++i)base.set(i,1,1,((i/n+i%n)%2?50:-50)*Q);}
        Grid oracle=base;for(int t=0;t<16;++t)oracle.dense();I initial=base.sum();
        for(int workers:{0,1,2,4,6}){
            if(workers>1 && mode==0)continue;
            Grid g=base;std::vector<double> durations;std::size_t faces=0;
            for(int t=0;t<16;++t){auto start=Clock::now();if(workers==0)g.dense();else faces=g.sparse(workers);durations.push_back(std::chrono::duration<double,std::milli>(Clock::now()-start).count());}
            require(g.e==oracle.e && g.sum()==initial,"benchmark parity");std::sort(durations.begin(),durations.end());
            auto pct=[&](double p){return durations[static_cast<std::size_t>(std::ceil(p*static_cast<double>(durations.size())))-1];};
            std::cout<<n<<','<<mode<<','<<workers<<','<<(workers?"sparse":"dense")<<",16,"<<pct(.5)<<','<<pct(.95)<<','<<pct(.99)<<','<<durations.back()<<','<<faces<<','<<g.sum()-initial<<'\n';
        }
    }
}
void picture(const char* path){Grid g(256,128);for(int y=0;y<128;++y)for(int x=0;x<256;++x){if(x==128 && (y<48 || y>80))g.set(y*256+x,1,0,0);if(x<32 && y>40 && y<88)g.set(y*256+x,1,4,150*Q);}for(int t=0;t<2048;++t)g.sparse();std::ofstream out(path,std::ios::binary);out<<"P6\n256 128\n255\n";for(std::size_t i=0;i<g.e.size();++i){int v=std::clamp(int(double(g.e[i])/Q*255/150),0,255);unsigned char rgb[3]={static_cast<unsigned char>(v),static_cast<unsigned char>(v/2),static_cast<unsigned char>(g.k[i]?32+v/4:180)};out.write(reinterpret_cast<char*>(rgb),3);}require(bool(out),"image write");}
int main(int argc,char** argv){try{if(argc==2 && std::string(argv[1])=="--bench")bench();else if(argc==3 && std::string(argv[1])=="--image")picture(argv[2]);else if(argc==1)fixtures();else throw std::runtime_error("usage: lab [--bench | --image path]");}catch(const std::exception& ex){std::cerr<<"FAIL,"<<ex.what()<<'\n';return 1;}}
