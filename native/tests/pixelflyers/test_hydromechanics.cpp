// Reviewed companion baseline from 59913b22bfd2bd653718c95fc203d3cb18967d03,
// extended here for PixelFlyers force bounds and changing material geometry.
#include "cybersand/hydromechanics.hpp"
#include <cmath>
#include <iostream>
#include <limits>
#include <random>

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
    // Ballast changes acceleration, not the density of the surrounding Water.
    auto light=response(), heavy=response();
    heavy.body.mass*=2.; heavy.body.inertia*=2.;
    light.volume({3,4},100,.7); heavy.volume({3,4},100,.7);
    const auto light_result=light.finish(), heavy_result=heavy.finish();
    check(near(light_result.buoyancy.y,heavy_result.buoyancy.y),"ballast never doubles buoyancy");
    check(near(light_result.buoyancy.y/light.body.mass,2.*heavy_result.buoyancy.y/heavy.body.mass),"ballast changes actual vertical acceleration");
    auto intact=response(), damaged=response();
    intact.volume({-8,4},80,1); intact.volume({8,4},80,1);
    damaged.volume({-8,4},80,1); damaged.volume({8,4},20,1);
    const auto whole=intact.finish(), cut=damaged.finish();
    check(cut.wet_area==100 && whole.wet_area==160 && cut.buoyancy.y>whole.buoyancy.y,"float material removal reduces displaced volume, without HP penalties");
    check(cut.buoyancy_torque>0 && near(whole.buoyancy_torque,0),"asymmetric actual float loss changes hydro torque");
    auto half_step=response(), full_step=response();
    half_step.body.dt=.5*full_step.body.dt;
    half_step.volume({2,4},100,.5); full_step.volume({2,4},100,.5);
    check(near(half_step.finish().buoyancy.y*2,full_step.finish().buoyancy.y),"hydrostatic impulse is proportional to actual dt");
    check(!valid({true,std::numeric_limits<double>::quiet_NaN(),1,1}) &&
        !valid({true,.02,std::numeric_limits<double>::infinity(),1}),"nonfinite authored parameters fail closed");
    // Check generalized energy, so a stabilizing force cannot hide bad torque.
    std::mt19937 random(0xA3E0123u);
    std::uniform_real_distribution<double> speed(-2000.,2000.), spin(-30.,30.),
        position(-30.,30.), unit(0.,1.), mass(.1,40.), factor(0.,4.);
    for(int trial=0;trial<2000;++trial) {
        auto value=response({speed(random),speed(random)},spin(random));
        value.config.drag=factor(random); value.config.slam=factor(random);
        value.body.mass=mass(random); value.body.inertia=value.body.mass*(1.+unit(random)*400.);
        value.body.dt=1./(20.+unit(random)*580.);
        for(int surface=0;surface<16;++surface) {
            const double angle=unit(random)*6.283185307179586;
            value.surface({position(random),position(random)},{std::cos(angle),std::sin(angle)},
                1.+unit(random)*10.,unit(random),{});
        }
        const auto force=value.finish();
        const Vec next=value.body.velocity+force.resistance*(1./value.body.mass);
        const double next_spin=value.body.omega+force.resistance_torque/value.body.inertia;
        const double before=energy(value.body.velocity,value.body.omega,value.body.mass,value.body.inertia);
        check(energy(next,next_spin,value.body.mass,value.body.inertia)<=before+std::max(1e-7,before*1e-12),"random distributed still-water resistance never creates kinetic energy");
        const double radius=std::sqrt(std::max(1.,value.body.inertia/value.body.mass));
        check(length(force.impulse)<=value.body.mass*32.+1e-7 &&
            std::abs(force.torque)<=value.body.mass*32.*radius+1e-7,"extreme force and torque both respect visible numerical capacity");
        check(std::isfinite(force.torque) && force.capacity_scale>=0 && force.capacity_scale<=1 &&
            force.resistance_scale>=0 && force.resistance_scale<=1,"random bounds and observability remain finite");
    }
    std::cout<<"HYDROMECHANICS: "<<checks<<" checks, "<<failures<<" failures\n";
    std::cout << "PIXELFLYERS_NATIVE_HYDROMECHANICS_REPORT={\"suite\":\"pixelflyers_native_hydromechanics\",\"checks\":" << checks << ",\"failures\":" << failures << ",\"passed\":" << (failures ? "false" : "true") << "}\n";
    return failures?1:0;
}
