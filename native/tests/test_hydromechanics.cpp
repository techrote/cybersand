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
void geometry_witnesses() {
    namespace geo=cybersand::hydro::geometry;
    const auto rectangle=[](double x0,double y0,double x1,double y1,double angle=0.) {
        geo::Polygon out;out.size=4;
        const double c=std::cos(angle),s=std::sin(angle);
        const std::array<Vec,4> local{{{x0,y0},{x1,y0},{x1,y1},{x0,y1}}};
        for (std::size_t i=0;i<4;++i)
            out.vertices[i]={c*local[i].x-s*local[i].y,s*local[i].x+c*local[i].y};
        return out;
    };
    const auto m=geo::moments(rectangle(-2.,-1.,2.,1.));
    check(near(m.area,8.) && near(m.x,0.) && near(m.y,0.) &&
        near(m.x2,32./3.) && near(m.y2,8./3.),"exact rectangle polygon moments");
    geo::Polygon triangle;triangle.size=3;
    triangle.vertices[0]={0,0};triangle.vertices[1]={2,0};triangle.vertices[2]={0,3};
    const auto t=geo::moments(triangle);
    check(near(t.area,3.) && near(t.x,2.) && near(t.y,3.) &&
        near(t.x2y,1.2) && near(t.xy2,1.8),"exact triangular third-order moments");
    const auto bilinear=geo::volume(rectangle(-2,-1,2,1),{.5,.1,.2,.03});
    check(near(bilinear.wet_area,4.) && near(bilinear.wet_center.x,4./15.) &&
        near(bilinear.wet_center.y,2./15.),"bilinear wet area and first moments");
    const auto plane=[](const geo::Polygon& polygon,double level) {
        geo::Volume out;
        const std::array<geo::Polygon,3> pieces{{geo::clip(polygon,1,-256.,level-1.),
            geo::clip(polygon,1,level-1.,level),geo::clip(polygon,1,level,256.)}};
        const std::array<geo::Bilinear,3> fields{{{0,0,0,0},{1.-level,0,1,0},{1,0,0,0}}};
        for (std::size_t i=0;i<3;++i) {
            const auto value=geo::volume(pieces[i],fields[i]);
            out.area+=value.area;out.wet_area+=value.wet_area;
            out.wet_center=out.wet_center+value.wet_center*value.wet_area;
        }
        if (out.wet_area>0.) out.wet_center=out.wet_center*(1./out.wet_area);
        return out;
    };
    const auto flat=plane(rectangle(-12,-6,12,6),0.);
    check(near(flat.wet_area,156.) && near(flat.wet_center.x,0.),"flat half-cell immersion has analytic area 156");
    for (double angle:std::array<double,7>{-.7,-.3,-.01,0.,.01,.3,.7}) {
        for (double level:std::array<double,5>{-3.,-.5,0.,.5,3.}) {
            const auto whole=plane(rectangle(-12,-6,12,6,angle),level);
            for (unsigned cover=0;cover<3;++cover) {
                geo::Volume sum;
                const unsigned count=cover==0?2:cover==1?3:4;
                for (unsigned i=0;i<count;++i) {
                    geo::Polygon part;
                    if (cover==0) part=rectangle(-12.,i?1.7:-6.,12.,i?6.:1.7,angle);
                    else if (cover==1) {
                        constexpr std::array<double,4> cuts{-6.,-2.3,1.7,6.};
                        part=rectangle(-12.,cuts[i],12.,cuts[i+1],angle);
                    } else part=rectangle(-12.+6.*i,-6.,-6.+6.*i,6.,angle);
                    const auto value=plane(part,level);
                    sum.area+=value.area;sum.wet_area+=value.wet_area;
                    sum.wet_center=sum.wet_center+value.wet_center*value.wet_area;
                }
                check(near(sum.area,whole.area,1e-8) && near(sum.wet_area,whole.wet_area,1e-8) &&
                    length(sum.wet_center-whole.wet_center*whole.wet_area)<1e-7,
                    "equivalent rectangular covers preserve rotated plane volume and first moment");
            }
        }
    }
}
void wet_flow_witnesses() {
    const Vec current{30.,-12.};
    const auto partial=blend_water_velocity(current,1.,{},0.,.75);
    check(length(partial-current)<1e-9,"dry endpoint does not dilute partially wet current");
    check(length(blend_water_velocity({},0.,current,.2,.25)-current)<1e-9,
        "partially filled Water endpoint retains its velocity");
    check(length(blend_water_velocity({9.,7.},0.,{-8.,-2.},0.,.5))==0.,
        "two dry endpoints have no inferred Water velocity");
    check(length(blend_water_velocity({10.,-2.},.25,{30.,6.},.75,.5)-Vec{25.,4.})<1e-9,
        "unequal liquid occupancy weights both velocity components");
    check(length(blend_water_velocity({10.,-2.},1.,{30.,6.},1.,.5)-Vec{20.,2.})<1e-9,
        "fully wet interpolation retains the previous linear field");
    check(length(blend_water_velocity(current,1.,{},0.,0.)-current)<1e-9 &&
        length(blend_water_velocity(current,1.,{},0.,1.))==0.,
        "interpolation endpoints distinguish wet and dry");
    const Vec boost{-120.,44.};
    const Vec mixed=blend_water_velocity({10.,-2.},.25,{30.,6.},.75,.5);
    check(length(blend_water_velocity(Vec{10.,-2.}+boost,.25,Vec{30.,6.}+boost,.75,.5)-mixed-boost)<1e-9,
        "wet velocity interpolation is frame covariant");
    check(length(blend_water_velocity(current,1e-300,{},0.,.5)-current)<1e-9,
        "near-dry finite positive occupancy retains a finite velocity");
    auto drifting=response(current);
    drifting.surface({5,0},{1,0},10,.25,partial);
    const auto result=drifting.finish();
    check(length(result.resistance)<1e-9 && std::abs(result.resistance_torque)<1e-9,
        "partially immersed hull moving with Water receives no spurious drag");
    auto resting=response();
    resting.surface({-5,0},{-1,0},10,.25,partial);
    check(resting.finish().resistance.x>0.,"partially immersed surface still receives current momentum");
}
void planing_witnesses() {
    const auto trial=[](double gain, double angle, double speed, double fraction, Vec water={}, double omega=0.) {
        auto a=response({speed+water.x,water.y},omega);
        a.config.planing=gain;
        a.body.rotation=angle;
        // Reconstruct the accumulator after setting immutable orientation/config.
        Accumulator sample(a.config,a.body);
        sample.volume({0,0},200.,fraction);
        const Vec down{-std::sin(angle),std::cos(angle)};
        sample.surface({8.,4.},down,20.,fraction,water);
        return sample.finish();
    };
    const auto control=trial(0.,-.2,60.,.5), active=trial(1.,-.2,60.,.5);
    check(length(control.planing_impulse)==0. && control.planing_torque==0.,"legacy default has no dynamic planing correction");
    check(active.planing_impulse.y<0. && active.planing_impulse.x<0.,"wet inclined keel adds lift and forward resistance");
    check(active.buoyancy.x==control.buoyancy.x && active.buoyancy.y==control.buoyancy.y,"hydrostatic displacement unchanged by planing");
    check(active.planing_torque<0.,"off-centre keel pressure supplies real moment");
    check(length(trial(1.,-.2,60.,0.).planing_impulse)==0.,"dry keel has no planing");
    check(length(trial(1.,-.2,60.,1.).planing_impulse)==0.,"fully submerged keel has no free-surface correction");
    check(length(trial(1.,-.2,12.,.5).planing_impulse)==0.,"low forward speed has no planing");
    check(length(trial(1.,-.2,-60.,.5).planing_impulse)==0.,"reverse motion has no forward planing");
    check(length(trial(1.,.2,60.,.5).planing_impulse)==0.,"separating keel has no planing");
    check(length(trial(1.,3.0,-60.,.5).planing_impulse)==0.,"inverted keel has no upright assistance");
    check(length(trial(1.,-.2,0.,.5,{60.,0.}).planing_impulse)==0.,"co-moving water has no planing");
    check(length(trial(1.,-.2,60.,.5,{31.,-12.}).planing_impulse-active.planing_impulse)<1e-9,"planing is frame covariant");
    const auto extreme=trial(1.,-.6,2000.,.5);
    check(std::isfinite(extreme.planing_torque) && length(extreme.planing_impulse)<=.45*3.5*156./60.+1e-9,"dynamic impulse is bounded by sampled hull weight");
    for (double angle:std::array<double,5>{-.6,-.3,-.1,0.,.3})
        for (double speed:std::array<double,5>{20.,40.,60.,120.,300.}) {
            const auto q=trial(1.,angle,speed,.5,{},.3);
            const auto v=Vec{speed,0}+q.resistance*(1./3.5);
            const double w=.3+q.resistance_torque/700.;
            check(energy(v,w,3.5,700.)<=energy({speed,0},.3,3.5,700.)+1e-8,"still-water combined resistance remains dissipative");
        }
    Config invalid{true,.02,1.,1.,1.01};
    check(!valid(invalid),"planing coefficient above one refused");
    invalid.planing=NAN;
    check(!valid(invalid),"nonfinite planing coefficient refused");
}
int main() {
    geometry_witnesses();
    planing_witnesses();
    wet_flow_witnesses();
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
    std::cout<<"HYDROMECHANICS: "<<checks<<" checks, "<<failures<<" failures\n";
    return failures?1:0;
}

