#include "transport.hpp"
#include <iostream>
using namespace thermo;
int checks=0;
void check(bool b,const char* msg){demand(b,msg);++checks;}
template<class F> void reject(F fn,const Ledger& l){auto old=l.state();bool failed=false;try{fn();}catch(const std::runtime_error&){failed=true;}check(failed && old==l.state(),"transaction refusal changed state");}
int main(){try{
    Handle a{0,1},b{1,1},c{2,1},d{3,1};
    Capture seed{1,0,{{1,3,255,255,255*100*scale},{1,3,100,255,-100*20*scale},{1,3,0,255,0},{1,3,0,255,0}}};
    Ledger l(seed), reversed(seed);
    std::vector<Move> batch{{a,b,55},{a,c,100},{a,d,100},{b,c,100}};
    l.apply(1,batch);std::reverse(batch.begin(),batch.end());reversed.apply(1,batch);
    check(l.state()==reversed.state(),"canonical order parity");check(l.owner(a).mass==0 && l.owner(a).energy==0,"full debit");
    check(l.owner(b).mass==55 && l.owner(b).energy==55*100*scale,"no same-stage re-export of incoming");
    check(l.owner(c).mass==200 && l.owner(c).energy==200*40*scale,"simultaneous mixing");
    I energy=0,mass=0;for(auto o:l.state().owners){energy+=o.energy;mass+=o.mass;}check(energy==255*100*scale-100*20*scale && mass==355,"batch conservation");
    reject([&]{l.apply(1,{});},l);reject([&]{l.apply(2,{{b,a,55},{b,d,1}});},l);reject([&]{l.apply(2,{{b,a,1},{b,a,1}});},l);reject([&]{l.apply(2,{{c,d,200}});},l);
    auto snapshot=l.state();Ledger restored(snapshot);l.apply(2,{{c,a,100},{b,a,55}});restored.apply(2,{{b,a,55},{c,a,100}});check(l.state()==restored.state(),"in-memory capture continuation");
    l.replace_empty(b);reject([&]{l.apply(3,{{a,b,1}});},l);reject([&]{l.replace_empty(a);},l);
    l.apply(3,{{a,{1,2},155}});check(l.owner({1,2}).mass==155,"generation replacement");
    for(I e:{I(-1234567),I(1234567),-limit*255,limit*255}){
        Ledger r(Capture{1,0,{{1,3,255,255,e},{1,3,0,255,0}}});for(unsigned n=1;n<=255;++n){r.apply(n,{{a,b,1}});check(r.owner(a).energy+r.owner(b).energy==e,"partial transfer ledger");}
        check(r.owner(a).mass==0 && r.owner(b).energy==e,"rounding remainder arrives with final unit");
    }
    std::cout<<"transport_checks,"<<checks<<",PASS\n";
}catch(const std::exception& e){std::cerr<<"FAIL,"<<e.what()<<'\n';return 1;}}
