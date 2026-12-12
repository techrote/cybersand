#include "cybersand/pixelboat_compartments.hpp"
#include <cmath>
#include <cstdint>
#include <iostream>
#include <limits>
#include <random>

namespace {
std::uint64_t checks=0,failures=0;
void expect(bool condition,const char* name) {
    ++checks;
    if (!condition) {++failures; if (failures<20) std::cerr<<"FAIL "<<name<<'\n';}
}
bool near(double a,double b,double tolerance=1e-8) {return std::abs(a-b)<=tolerance;}
void trim_pump_witnesses() {
    using namespace cybersand::pixelboat;
    std::mt19937 random(0x940004);
    for (std::uint16_t quantum:{std::uint16_t{16},std::uint16_t{255}}) {
        Compartments water;
        water.receive(0,53U*quantum+1U,quantum);
        water.receive(1,17U*quantum+3U,quantum);
        const auto total=water.quantity();
        for (unsigned tick=0;tick<2000;++tick) {
            const std::size_t from=random()%2U,to=1U-from;
            const auto budget=static_cast<std::uint32_t>(random()%(8U*quantum));
            const auto expected=std::min({static_cast<std::uint64_t>(budget),water.quantity(from),water.room(to,quantum)});
            expect(water.transfer(from,to,budget,quantum)==expected,"trim pump obeys source, receiver and actuator bounds");
            expect(water.quantity()==total,"internal trim never changes total owned Water");
            expect(water.valid(quantum),"internal trim preserves every cell capacity");
        }
        const auto before=water.cells;
        expect(water.transfer(0,0,100,quantum)==0,"self pump refused");
        expect(water.transfer(2,0,100,quantum)==0,"unknown source pump refused");
        expect(water.transfer(0,2,100,quantum)==0,"unknown destination pump refused");
        expect(water.transfer(0,1,100,0)==0 && water.cells==before,"malformed pump never mutates either tank");
    }
}
// Frozen pre-optimization relaxation reference: exact state comparison, not
// only total water conservation. The original sort and movement budget remain.
void legacy_relax(cybersand::pixelboat::Compartments& target,double gx,double gy,std::uint16_t quantum,std::uint64_t tick) {
    using namespace cybersand::pixelboat;
    auto& cells=target.cells;
        if (!target.valid(quantum) || !std::isfinite(gx) || !std::isfinite(gy)) return;
        // Bounded hydrostatic free-surface approximation. Order all 84 cells
        // by gravitational potential and move at most two cell volumes per
        // compartment per tick. This conserves integer quantity exactly and
        // permits trim-dependent COM changes; it is not momentum-resolved CFD.
        std::array<std::size_t,kCompartmentCells> order{};
        for (std::size_t compartment=0;compartment<kCompartments;++compartment) {
            for (std::size_t i=0;i<kCompartmentCells;++i) order[i]=compartment*kCompartmentCells+i;
            const auto potential=[&](std::size_t i){return gx*Compartments::local_x(i)+gy*Compartments::local_y(i);};
            std::sort(order.begin(),order.end(),[&](std::size_t a,std::size_t b){
                const auto pa=potential(a),pb=potential(b);
                if (pa!=pb) return pa>pb;
                // Stable deterministic alternating tie preference avoids a
                // persistent left/right numerical bias at level attitude.
                return (tick&1U) ? a>b : a<b;
            });
            std::uint32_t budget=2U*quantum;
            std::size_t high=0,low=kCompartmentCells-1;
            while (high<low && budget) {
                auto& dst=cells[order[high]];
                auto& src=cells[order[low]];
                if (dst==quantum) {++high;continue;}
                if (!src) {--low;continue;}
                if (potential(order[high])-potential(order[low])<=.1) break;
                const auto moved=std::min({budget,static_cast<std::uint32_t>(src),
                    static_cast<std::uint32_t>(quantum-dst)});
                dst=static_cast<std::uint16_t>(dst+moved);
                src=static_cast<std::uint16_t>(src-moved); budget-=moved;
            }
            // Equal-height lateral levelling is conservative and bounded.
            if (std::abs(gx)<.05 && gy>.5) for (std::size_t y=0;y<kRows;++y)
                for (std::size_t n=1;n<kColumns;++n) {
                    const auto x=(tick&1U) ? kColumns-n : n;
                    auto& a=cells[Compartments::index(compartment,x-1,y)]; auto& b=cells[Compartments::index(compartment,x,y)];
                    const auto total=static_cast<std::uint32_t>(a)+b;
                    a=static_cast<std::uint16_t>(total/2U);
                    b=static_cast<std::uint16_t>(total-a);
                }
        }
    }

void equivalence_witnesses() {
    using namespace cybersand::pixelboat;
    constexpr std::uint16_t q=255;
    std::mt19937 rng(0x940);
    for (unsigned mode=0;mode<9;++mode) {
        Compartments baseline,candidate;
        for (std::size_t i=0;i<baseline.cells.size();++i) {
            const bool bow=i>=kCompartmentCells;
            const auto v=mode==0?0U:mode==1?static_cast<unsigned>(q):mode==2?(bow?0U:q):
                mode==3?(bow?q:0U):mode==4?(bow?q:rng()%256U):mode==5?(bow?0U:rng()%256U):rng()%256U;
            baseline.cells[i]=candidate.cells[i]=static_cast<std::uint16_t>(v);
        }
        for (unsigned tick=0;tick<4000;++tick) {
            const double theta=std::sin(tick*.017)*3.141592653589793;
            const double gx=tick%11==0?0:std::sin(theta),gy=tick%13==0?1:std::cos(theta);
            if (mode>=6) {
                const auto c=static_cast<std::size_t>(rng()%2U);
                const auto n=static_cast<std::uint32_t>(rng()%1500U);
                const auto m=static_cast<std::uint32_t>(rng()%1500U);
                const auto ai=baseline.receive(c,n,q),bi=candidate.receive(c,n,q);
                const auto ad=baseline.drain(c,m),bd=candidate.drain(c,m);
                expect(ai==bi && ad==bd,"reference transfer ledger exact");
            }
            legacy_relax(baseline,gx,gy,q,tick);
            candidate.relax(gx,gy,q,tick);
            expect(baseline.cells==candidate.cells,"reference relaxation exact cells");
        }
    }
}

void manifold_witnesses() {
    using namespace cybersand::pixelboat;
    constexpr std::uint16_t q=255;
    Compartments tank;
    tank.receive(0,84U*q,q);
    const auto initial=tank.quantity();
    const auto isolated=tank.cells;
    expect(tank.equalize(q,0)==0 && tank.cells==isolated,"closed manifold preserves exact cells");
    expect(tank.equalize(0,100)==0 && tank.cells==isolated,"invalid quantum cannot mutate manifold");
    expect(tank.equalize(q,51)==51,"bounded aft to fore transfer");
    expect(tank.quantity(0)==initial-51 && tank.quantity(1)==51,"both internal owners debit and credit exactly");
    for (unsigned tick=0;tick<600;++tick) {
        const auto moved=tank.equalize(q,51);
        tank.relax(0.,1.,q,tick);
        expect(moved<=51 && tank.quantity()==initial && tank.valid(q),"equalization conserves integer inventory under relaxation");
    }
    expect(tank.quantity(0)==tank.quantity(1),"metered manifold reaches balanced inventory");
    const auto balanced=tank.mass_properties(q,.02);
    expect(near(balanced.mass,1.68) && std::abs(balanced.x)<.1 && std::isfinite(balanced.inertia),"equalized inventory has correct mass and near-central COM");
    const auto stable=tank.cells;
    expect(tank.equalize(q,51)==0 && tank.cells==stable,"balanced inventory has no churn");
    tank.drain(0,1000);
    expect(tank.equalize(q,51)==51 && tank.quantity(0)>initial/2U-1000,"manifold works in reverse after aft drain");
    std::mt19937 rng(0x9404);
    for (std::uint16_t quantum:std::array<std::uint16_t,4>{1,17,255,65535}) {
        Compartments sample;
        for (unsigned tick=0;tick<2000;++tick) {
            const auto side=static_cast<std::size_t>(rng()%2U);
            sample.receive(side,static_cast<std::uint32_t>(rng()%(3U*quantum+1U)),quantum);
            sample.drain(1U-side,static_cast<std::uint32_t>(rng()%(2U*quantum+1U)));
            const auto a=sample.quantity(0),b=sample.quantity(1);
            const auto difference=a>b?a-b:b-a;
            const auto limit=static_cast<std::uint32_t>(rng()%(quantum+1U));
            const auto moved=sample.equalize(quantum,limit);
            const auto c=sample.quantity(0),d=sample.quantity(1);
            expect(moved==std::min<std::uint64_t>(limit,difference/2U),"exact bounded transfer amount");
            expect(c+d==a+b && sample.valid(quantum),"arbitrary quantization preserves inventory and capacity");
            expect((c>d?c-d:d-c)==difference-2U*moved,"transfer reduces imbalance without overshoot");
        }
    }
}

void marine_witnesses() {
    using namespace cybersand::pixelboat;
    for (const std::uint16_t q:{1U,255U,4095U,65535U}) {
        for (unsigned percent=0;percent<=100;++percent) for (int trim=-10;trim<=10;++trim) {
            const auto target=ballast_targets(percent*.01,trim*.1,q);
            const auto neutral=ballast_targets(percent*.01,0,q);
            expect(target[0]+target[1]==neutral[0]+neutral[1],"trim preserves exact target Water inventory");
            expect(target[0]<=84ULL*q && target[1]<=84ULL*q,"controlled targets stay inside both real tanks");
            expect(trim<=0 || target[1]>=target[0],"positive trim places Water forward");
        }
    }
    expect(ballast_targets(-1,0,255)==std::array<std::uint64_t,2>{},"dormant target has no demand");
    expect(ballast_targets(NAN,0,255)==std::array<std::uint64_t,2>{},"nonfinite target rejected");
    Compartments tank;
    expect(tank.head_at(0,-7,3,0,1,255)==0,"dry tank has no outward head");
    tank.receive(0,84U*255U,255);
    expect(near(tank.head_at(0,-7,3,0,1,255),6),"full upright tank head follows its actual six-cell geometry");
    expect(near(tank.head_at(0,-7,-3,0,-1,255),6),"capsized full tank head reverses with gravity");
    expect(tank.head_at(1,7,3,0,1,255)==0,"isolated empty fore tank has no fictitious stern pressure");
    const auto retained=tank.cells;
    for (int n=0;n<720;++n) {
        const double angle=n*.017453292519943295;
        const auto head=tank.head_at(0,-7,3,std::sin(angle),std::cos(angle),255);
        expect(std::isfinite(head) && head>=0 && head<=32,"arbitrary-orientation head remains bounded");
    }
    expect(tank.cells==retained,"pressure sampling never redistributes Water");
    expect(breach_rate(0,100)==0 && breach_rate(1,0)==0,"sealed or balanced breach has zero demand");
    expect(near(breach_rate(.5,16),16) && near(breach_rate(.5,-16),-16),"pressure reversal reverses bounded breach direction");
    expect(breach_rate(1,4)>breach_rate(1,1) && breach_rate(1,100)==32,"orifice demand grows with head and respects fixed ceiling");
    expect(breach_rate(NAN,2)==0 && breach_rate(1,NAN)==0,"nonfinite breach input cannot actuate");
}
}
int main() {
    using namespace cybersand::pixelboat;
    constexpr std::uint16_t q=255;
    Compartments water;
    expect(water.valid(q),"dry valid");
    expect(water.quantity()==0,"dry empty");
    expect(water.mass_properties(q,.02).mass==0,"dry mass");
    expect(water.receive(2,100,q)==0,"invalid compartment rejected");
    expect(water.receive(0,84U*q,q)==84U*q,"exact stern capacity");
    expect(water.receive(0,1,q)==0,"saturation no overfill");
    auto mass=water.mass_properties(q,.02);
    expect(near(mass.mass,1.68),"asymmetric mass");
    expect(near(mass.x,-7),"stern center of mass");
    expect(near(mass.y,0),"full stern vertical center");
    expect(water.receive(1,84U*q,q)==84U*q,"exact bow capacity");
    mass=water.mass_properties(q,.02);
    expect(near(mass.mass,3.36),"full mass");
    expect(near(mass.x,0)&&near(mass.y,0),"full center");
    expect(near(mass.inertia,3.36*(28.*28.+6.*6.)/12.),"independent rectangle inertia");
    expect(water.drain(0,100000)==84U*q,"bounded drain");
    expect(water.drain(1,100000)==84U*q,"bounded drain second");
    expect(water.quantity()==0,"drained empty");
    water.receive(0,31U*q+17U,q);water.receive(1,17U*q+91U,q);
    const auto conserved=water.quantity();
    for (std::uint64_t tick=0;tick<12000;++tick) {
        const double angle=std::sin(static_cast<double>(tick)*.013)*2.7;
        water.relax(std::sin(angle),std::cos(angle),q,tick);
        expect(water.quantity()==conserved,"tilted relaxation conservation");
        expect(water.valid(q),"tilted bounded occupancy");
        const auto p=water.mass_properties(q,.02);
        expect(std::isfinite(p.mass)&&std::isfinite(p.inertia)&&p.inertia>=0,"finite mass properties");
        expect(std::abs(p.x)<=14&&std::abs(p.y)<=3,"mass inside hull");
    }
    for (std::uint64_t tick=12000;tick<12600;++tick) water.relax(.95,.312,q,tick);
    expect(water.mass_properties(q,.02).x>0,"tilted free-surface shift");
    const auto unchanged=water.cells;
    water.relax(std::numeric_limits<double>::quiet_NaN(),1,q,12600);
    expect(water.cells==unchanged,"invalid gravity no mutation");
    Compartments tank;
    std::uint64_t external=1000000,added=0,removed=0;
    for (std::uint32_t tick=0;tick<10000;++tick) {
        const auto c=static_cast<std::size_t>(tick&1U);
        const std::uint32_t requested=(tick*73U)%900U;
        const auto amount=tank.receive(c,requested,q);
        external-=amount;added+=amount;
        if (tick%3U==0) {const auto discharge=tank.drain(c,(tick*41U)%1200U);external+=discharge;removed+=discharge;}
        tank.relax(std::sin(tick*.019),std::cos(tick*.019),q,tick);
        expect(external+tank.quantity()==1000000,"external internal conservation");
        expect(added-removed==tank.quantity(),"transfer ledger exact");
        expect(tank.valid(q),"transfer cycle occupancy bounded");
    }
    expect(tank.receive(0,100,0)==0,"zero quantum rejected");
    expect(tank.mass_properties(q,std::numeric_limits<double>::infinity()).mass==0,"invalid density rejected");
    equivalence_witnesses();
    manifold_witnesses();
    marine_witnesses();
    trim_pump_witnesses();
    std::cout<<"{\"suite\":\"pixelboat_compartments\",\"checks\":"<<checks
        <<",\"relaxation_ticks\":12600,\"transfer_cycles\":10000,\"failures\":"<<failures<<"}\n";
    return failures?1:0;
}
