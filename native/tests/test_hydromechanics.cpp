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

// A resolved rectangular perimeter: longitudinal extent and immersion are
// geometric inputs, and every force is sampled at its actual body point.
Result maritime_trial(Vec velocity,double omega,double angle,double fraction,
        double hull_length=48.,Vec current={},double shear=0.,double dt=1./60.,
        double slam=1.,double planing=1.) {
    const double c=std::cos(angle),s=std::sin(angle),depth=12.;
    const Vec forward{c,s},down{-s,c};
    Accumulator sample({true,.02,1.,slam,planing,2},
        {{},velocity,omega,3.5,700.,156.,dt,angle,hull_length,depth});
    sample.volume(down*3.,hull_length*depth,fraction);
    for (int i=0;i<24;++i) {
        const double x=hull_length*((i+.5)/24.-.5);
        const Vec bottom=forward*x+down*6.;
        sample.surface(bottom,down,hull_length/24.,fraction,current+Vec{shear*x,0});
        if (fraction==1.) {
            const Vec top=forward*x-down*6.;
            sample.surface(top,down*-1.,hull_length/24.,1.,current+Vec{shear*x,0});
        }
    }
    for (int side:{-1,1}) {
        const Vec point=forward*(side*hull_length*.5);
        sample.surface(point,forward*side,depth,fraction,current+Vec{shear*side*hull_length*.5,0});
    }
    return sample.finish();
}

void maritime_witnesses() {
    double maximum_speed_error=0.;
    unsigned speed_population=0;
    for (double x:{0.,1e-300,1e-100,1.,12.,72.,1e6,1e300})
        for (double y:{0.,1e-300,1e-100,1.,12.,72.,1e6,1e300})
            for (double cap:{1.,120.,2048.}) {
                const double expected=std::min(std::hypot(x,y),cap);
                const double actual=bounded_planing_speed(x,y,cap);
                const double error=std::abs(actual-expected)/std::max(expected,1e-300);
                check(std::isfinite(actual) && actual>=0. && actual<=cap && error<5e-15,
                    "portable bounded speed matches hypot across zero, tiny and extreme finite inputs");
                maximum_speed_error=std::max(maximum_speed_error,error);
                ++speed_population;
            }
    std::cout<<"MARITIME_V2_PORTABLE_SPEED: cases="<<speed_population<<" maximum_relative_error="<<maximum_speed_error<<'\n';
    check(valid({true,.02,1.,1.,1.,2}) && !valid({true,.02,1.,1.,1.,3}),
        "only explicitly versioned hydro models are admitted");
    const auto dry=maritime_trial({90.,42.},1.2,-.2,0.);
    check(length(dry.impulse)==0. && dry.torque==0. && dry.water_work==0.,
        "maritime dry hull has no force, torque or inferred liquid work");
    const auto short_hull=maritime_trial({30.,0.},0.,-.2,.5,24.);
    const auto long_hull=maritime_trial({30.,0.},0.,-.2,.5,96.);
    check(short_hull.froude_number>long_hull.froude_number &&
        length(short_hull.planing_impulse)>0. && length(long_hull.planing_impulse)==0.,
        "actual hull length changes planing onset at the same physical speed");
    const auto light_entry=maritime_trial({18.,12.},0.,0.,.5);
    const auto hard_entry=maritime_trial({18.,36.},0.,0.,.5);
    check(hard_entry.entry_impulse.y<light_entry.entry_impulse.y*3. &&
        hard_entry.resistance.y<light_entry.resistance.y,
        "partly immersed high-speed entry adds stronger dissipative impact response");
    const auto deep=maritime_trial({60.,24.},.2,-.2,1.);
    const auto deep_no_slam=maritime_trial({60.,24.},.2,-.2,1.,48.,{},0.,1./60.,0.);
    check(length(deep.planing_impulse)==0. && length(deep.entry_impulse)==0. &&
        length(deep.wave_impulse)==0. && length(deep.resistance)>0. &&
        length(deep.resistance-deep_no_slam.resistance)<1e-10,
        "fully submerged motion keeps form drag without recurring free-surface impact or planing");
    const auto flowing=maritime_trial({25.,-11.},0.,-.2,.6,48.,{25.,-11.});
    check(length(flowing.resistance)<1e-12 && std::abs(flowing.resistance_torque)<1e-12,
        "maritime co-moving hull has no world-frame drag or lift");
    const auto upside_down=maritime_trial({},0.,3.141592653589793,.5);
    check(std::abs(upside_down.torque)<1e-10 && length(upside_down.planing_impulse)==0.,
        "symmetric fully capsized stationary hull receives no automatic righting moment");
    Accumulator offset({true,.02,1.,1.,0.,2},{{100.,200.},{},0.,3.5,700.,156.,1./60.,0.,48.,12.});
    offset.volume({94.,202.},40.,1.);offset.volume({106.,202.},40.,.25);
    const auto centre=offset.finish();
    check(length(centre.center_of_buoyancy-Vec{96.4,202.})<1e-10 &&
        near(centre.buoyancy_torque,cross(centre.center_of_buoyancy-Vec{100.,200.},centre.buoyancy)),
        "reported buoyancy centre reconstructs the actual displaced-water moment about loaded COM");
    const auto fine=maritime_trial({24.,2.},.05,-.12,.55,48.,{},0.,1./120.);
    const auto coarse=maritime_trial({24.,2.},.05,-.12,.55,48.,{},0.,1./30.);
    check(fine.capacity_scale==1. && coarse.capacity_scale==1. &&
        fine.resistance_scale==1. && coarse.resistance_scale==1. &&
        length(fine.impulse*4.-coarse.impulse)<1e-9 && near(fine.torque*4.,coarse.torque,1e-8),
        "unlimited maritime force and moment are timestep consistent across 30 and 120 Hz");
    const auto surface_supported=[](double fraction,double mass) {
        const double angle=-.12;
        Accumulator sample({true,.02,0.,0.,1.,2},
            {{},{120.,0.},0.,mass,700.*mass/2.8,156.,1./60.,angle,48.,12.});
        sample.volume({0.,3.},200.,fraction);
        sample.surface({0.,3.},{-std::sin(angle),std::cos(angle)},24.,1.,{});
        return sample.finish();
    };
    const auto shallow=surface_supported(.05,2.8),half=surface_supported(.5,2.8),heavy=surface_supported(.05,7.);
    check(length(shallow.planing_impulse-half.planing_impulse)<1e-10,
        "actually wet keel retains dynamic support as displacement falls to shallow planing draft");
    check(shallow.capacity_scale==1. && shallow.resistance_scale==1. &&
        length(shallow.planing_impulse-heavy.planing_impulse)<1e-10,
        "unlimited dynamic pressure depends on wet geometry and flow rather than dry hull mass");
    check(-shallow.planing_impulse.y>2.8*156./60.,
        "sampled pressure can support carried load beyond bare-hull weight without an arbitrary lift ceiling");

    double minimum_dissipation=1e30,maximum_frame_error=0.;
    unsigned population=0;
    for (double angle:{-3.141592653589793,-1.3,-.4,-.12,0.,.3,1.3,3.141592653589793})
        for (double speed:{-160.,-40.,0.,20.,45.,80.,240.})
            for (double omega:{-3.,-.25,0.,.25,3.})
                for (double shear:{-.8,0.,.8}) {
                    const Vec velocity{speed,9.},current{11.,-3.},boost{137.,-82.};
                    const auto q=maritime_trial(velocity,omega,angle,.55,48.,current,shear);
                    const auto shifted=maritime_trial(velocity+boost,omega,angle,.55,48.,current+boost,shear);
                    const double change=energy(velocity+q.resistance*(1./3.5),omega+q.resistance_torque/700.,3.5,700.)-
                        energy(velocity,omega,3.5,700.);
                    check(change<=q.water_work+1e-7 && q.dissipated_energy>=-1e-7,
                        "actual finite resistance energy change is paid by sampled currents and dissipation");
                    check(near(change,q.resistance_energy_change,1e-7),
                        "reported resistance work matches independent before/after kinetic energy");
                    const double frame_error=length(shifted.resistance-q.resistance)+
                        std::abs(shifted.resistance_torque-q.resistance_torque);
                    check(frame_error<1e-8 && near(shifted.dissipated_energy,q.dissipated_energy,1e-7),
                        "nonuniform-flow wrench and dissipation are invariant under a uniform frame boost");
                    minimum_dissipation=std::min(minimum_dissipation,q.dissipated_energy);
                    maximum_frame_error=std::max(maximum_frame_error,frame_error);
                    ++population;
                }
    std::cout<<"MARITIME_V2_WORK: cases="<<population<<" minimum_dissipation="<<minimum_dissipation
        <<" maximum_frame_error="<<maximum_frame_error<<'\n';
    for (double speed:{0.,10.,20.,40.,60.,90.,120.}) {
        const auto q=maritime_trial({speed,0.},0.,-.12,.5);
        check(q.resistance.x<=1e-10 && q.planing_impulse.y<=1e-10 && q.dissipated_energy>=-1e-8,
            "sampled force curve has resistance and no unpaid propulsion");
        std::cout<<"MARITIME_V2_CURVE: speed="<<speed<<" froude="<<q.froude_number
            <<" drag="<<-q.resistance.x*60.<<" dynamic_lift="<<-q.planing_impulse.y*60.
            <<" entry="<<-q.entry_impulse.y*60.<<" wave_drag="<<-q.wave_impulse.x*60.<<'\n';
    }
}
int main() {
    geometry_witnesses();
    planing_witnesses();
    wet_flow_witnesses();
    maritime_witnesses();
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
