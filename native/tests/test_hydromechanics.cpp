// Reused Pixelboats pure-model witnesses, source13b63bd868f63c13fa109b9868dae105249ae80e.
// Added PixelTanks fixed-fluid-gravity loading and progressive immersion checks.
#include "cybersand/hydromechanics.hpp"
#include <cmath>
#include <iostream>

using namespace cybersand::hydro;
namespace {
int checks=0, failures=0;
void check(bool value,const char* message) {
    ++checks;
    if (!value) { ++failures; std::cerr<<"hydromechanics: "<<message<<'\n'; }
}
bool near(double a,double b,double tolerance=1e-9) { return std::abs(a-b)<=tolerance; }
Accumulator response(Vec velocity={},double omega=0) {
    return {{true,.02,1.,1.},{{0,0},velocity,omega,3.5,700.,156.,1./60.}};
}
double energy(Vec v,double w,double mass,double inertia) { return .5*(dot(v,v)*mass+w*w*inertia); }
}
int main() {
    auto calm=response();
    calm.volume({-4,2},40,.5); calm.volume({4,2},40,.5);
    auto q=calm.finish();
    check(near(q.wet_area,40.) && near(q.buoyancy.y,-.02*40.*156./60.),"Archimedean area/density/gravity scaling");
    check(near(q.torque,0.),"symmetric immersion has no artificial pitch torque");
    auto asymmetric=response();
    asymmetric.volume({-4,2},40,1.); asymmetric.volume({4,2},40,0.);
    q=asymmetric.finish();
    check(q.torque>0. && q.impulse.y<0.,"buoyancy centre migrates to immersed geometry");
    auto dry=response({80,40},2);
    dry.volume({0,0},200,0); dry.surface({5,0},{1,0},10,0,{});
    q=dry.finish();
    check(q.impulse.x==0 && q.impulse.y==0 && q.torque==0,"dry bodies receive no hydro force or stabilizer");
    auto coasting=response({30,0});
    coasting.surface({5,0},{1,0},10,1,{});
    q=coasting.finish();
    check(q.impulse.x<0. && q.impulse.y==0,"coasting resistance opposes motion");
    auto drifting=response({30,0});
    drifting.surface({5,0},{1,0},10,1,{30,0});
    q=drifting.finish();
    check(near(q.impulse.x,0.),"equal body/water velocity has no spurious world-frame drag");
    auto current=response({0,0});
    current.surface({-5,0},{-1,0},10,1,{30,0});
    q=current.finish();
    check(q.impulse.x>0.,"current transfers a positive body impulse through relative resistance");
    auto spinning=response({},3);
    spinning.config.slam=0.;
    spinning.surface({8,0},{0,1},10,1,{});
    spinning.surface({-8,0},{0,-1},10,1,{});
    q=spinning.finish();
    check(q.torque<0. && std::abs(q.impulse.y)<1e-9,"distributed resistance damps rotation without target attitude");
    auto gentle=response({0,10}); gentle.surface({8,3},{0,1},12,1,{});
    auto hard=response({0,30}); hard.surface({8,3},{0,1},12,1,{});
    const auto a=gentle.finish(),b=hard.finish();
    check(-b.impulse.y>-a.impulse.y*3.,"hard entry is stronger than linear gentle resistance");
    check(b.torque<0.,"off-centre water entry produces angular response");
    auto extreme=response({400,-250},18);
    for (int i=-12;i<=12;++i) {
        extreme.surface({static_cast<double>(i),3},{1,0},5,1,{});
        extreme.surface({static_cast<double>(i),-3},{0,-1},5,1,{});
    }
    q=extreme.finish();
    const auto v=extreme.body.velocity+q.impulse*(1./extreme.body.mass);
    const double w=extreme.body.omega+q.torque/extreme.body.inertia;
    check(energy(v,w,3.5,700)<=energy({400,-250},18,3.5,700)+1e-7,"extreme still-water resistance cannot add kinetic energy");
    check(q.capacity_scale<=1. && q.resistance_scale<=1. && std::isfinite(q.torque),"bounded capacity reports finite explicit scales");
    check(valid({true,.02,1,1}) && !valid({true,.0,1,1}) && !valid({true,.02,5,1}),"profile bounds fail closed");
    auto equilibrium=response();
    equilibrium.volume({0,0},175.,1.);
    const auto balanced=equilibrium.finish();
    const double weight=3.5*156./60.;
    check(near(balanced.buoyancy.y+weight,0.),"normal body loading balances displaced model water mass");
    check(balanced.buoyancy.y+2.*weight>0.,"Pump increases body loading without increasing fluid gravity");
    check(balanced.buoyancy.y+.2*weight<0.,"Unweight reduces body loading against unchanged buoyancy");
    double previous=0.;
    for (int step=0;step<=100;++step) {
        auto immersion=response();
        immersion.volume({-4,2},100.,step/100.);
        immersion.volume({4,2},100.,step/100.);
        const auto value=immersion.finish();
        check(std::isfinite(value.impulse.y) && -value.buoyancy.y+1e-10>=previous,"progressive immersion is finite and monotonic");
        previous=-value.buoyancy.y;
    }
    std::cout<<"HYDROMECHANICS: "<<checks<<" checks, "<<failures<<" failures\n";
    return failures?1:0;
}
