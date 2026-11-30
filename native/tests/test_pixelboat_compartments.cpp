#include "cybersand/pixelboat_compartments.hpp"
#include <cmath>
#include <cstdint>
#include <iostream>
#include <limits>

namespace {
std::uint64_t checks=0,failures=0;
void expect(bool condition,const char* name) {
    ++checks;
    if (!condition) {++failures; if (failures<20) std::cerr<<"FAIL "<<name<<'\n';}
}
bool near(double a,double b,double tolerance=1e-8) {return std::abs(a-b)<=tolerance;}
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
    std::cout<<"{\"suite\":\"pixelboat_compartments\",\"checks\":"<<checks
        <<",\"relaxation_ticks\":12600,\"transfer_cycles\":10000,\"failures\":"<<failures<<"}\n";
    return failures?1:0;
}
