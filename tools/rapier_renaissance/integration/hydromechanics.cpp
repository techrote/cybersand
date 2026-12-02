// Pure-kernel research: actual pinned hydro::Accumulator, controlled water
// observations, and a standalone vertical integrator. No Rapier, cellular
// World, or Workbench admission protocol executes in this apparatus.
#include "cybersand/hydromechanics.hpp"
#include <cstdint>
#include <deque>
#include <iomanip>
#include <iostream>
#include <map>
#include <stdexcept>
#include <string>
#include <vector>
namespace h = cybersand::hydro;
using h::Vec;
struct Rectangle { Vec center, size; };
struct Hull {
    // Exact authored rectangles from pixelboat_profile.gd at 59913b22.
    std::vector<Rectangle> rectangles{{{-21,0},{6,8}},{{-14,0},{8,12}},
        {{0,0},{20,12}},{{13,-1},{6,10}},{{18.5,-2.5},{5,7}},{{23,-4},{4,4}}};
    double area=0, mass=3.5, inertia=0;
    Vec centroid{};
    Hull() {
        for(auto r:rectangles) {const double a=r.size.x*r.size.y;area+=a;centroid=centroid+r.center*a;}
        centroid=centroid*(1./area);
        for(auto& r:rectangles) {
            r.center=r.center-centroid;
            inertia+=mass*r.size.x*r.size.y/area*(h::dot(r.size,r.size)/12.+h::dot(r.center,r.center));
        }
    }
};
Vec rotate(Vec p,double angle) {
    const double c=std::cos(angle),s=std::sin(angle);
    return {c*p.x-s*p.y,s*p.x+c*p.y};
}
bool inside(const Hull& hull,Vec local) {
    for(auto r:hull.rectangles) {
        auto d=local-r.center;
        if(std::abs(d.x)<r.size.x*.5-1e-5 && std::abs(d.y)<r.size.y*.5-1e-5) return true;
    }
    return false;
}
h::Result sample(const Hull& hull,h::Body body,double angle,Vec flow,bool flat_surface,
                 h::Config config={true,.02,1,1}) {
    h::Accumulator a(config,body);
    auto transform=[&](Vec local) {return body.com+rotate(local,angle);};
    // Controlled field: one-cell linear waterline at y=0. No native masks,
    // gauges, flux, pressure, or moving fluid boundary is reconstructed here.
    auto wet=[&](Vec point) {return flat_surface?std::clamp(point.y+.5,0.,1.):1.;};
    for(auto r:hull.rectangles) {
        const int columns=std::max(1,int(std::ceil(r.size.x/2.)));
        const int rows=std::max(1,int(std::ceil(r.size.y/2.)));
        const double dx=r.size.x/columns,dy=r.size.y/rows;
        for(int y=0;y<rows;++y) for(int x=0;x<columns;++x) {
            Vec p=transform(r.center+Vec{-r.size.x*.5+(x+.5)*dx,-r.size.y*.5+(y+.5)*dy});
            a.volume(p,dx*dy,wet(p));
        }
        for(int face=0;face<4;++face) {
            const bool vertical=face%2==1;
            const double extent=vertical?r.size.y:r.size.x;
            const int count=std::max(1,int(std::ceil(extent/2.)));
            const double stride=extent/count;
            const Vec normal=face==0?Vec{0,-1}:face==1?Vec{1,0}:face==2?Vec{0,1}:Vec{-1,0};
            for(int i=0;i<count;++i) {
                const double along=-extent*.5+(i+.5)*stride;
                const Vec local=r.center+(vertical?Vec{normal.x*r.size.x*.5,along}:Vec{along,normal.y*r.size.y*.5});
                if(inside(hull,local+normal*.05)) continue;
                const auto p=transform(local),n=rotate(normal,angle);
                a.surface(p,n,stride,wet(p+n*.5),flow);
            }
        }
    }
    return a.finish();
}
double energy(double mass,double inertia,Vec velocity,double omega) {
    return .5*mass*h::dot(velocity,velocity)+.5*inertia*omega*omega;
}
void emit(const std::string& kind,unsigned id,const std::map<std::string,double>& values) {
    std::cout<<"{\"kind\":\""<<kind<<"\",\"id\":"<<id;
    for(const auto& [key,value]:values) {
        if(!std::isfinite(value)) throw std::runtime_error("nonfinite observation");
        std::cout<<",\""<<key<<"\":"<<std::setprecision(17)<<value;
    }
    std::cout<<"}\n";
}
std::uint32_t rng=0x93471027U;
double unit() {rng^=rng<<13;rng^=rng>>17;rng^=rng<<5;return rng/double(UINT32_MAX);}
int main() try {
    const Hull hull;
    emit("authored_hull",0,{{"area",hull.area},{"mass",hull.mass},{"inertia",hull.inertia},
        {"original_com_x",hull.centroid.x},{"original_com_y",hull.centroid.y}});
    unsigned id=0;
    for(double rate:{30.,60.,120.,240.}) for(double angle:{0.,.5,1.2}) {
        h::Body b{{}, {}, 0,hull.mass,hull.inertia,156,1./rate};
        const auto r=sample(hull,b,angle,{},false);
        const double expected=-.02*hull.area*156*b.dt;
        emit("full_displacement",id++,{{"rate",rate},{"dt",b.dt},{"angle",angle},
            {"impulse_y",r.buoyancy.y},{"expected_impulse_y",expected},
            {"torque",r.buoyancy_torque},{"capacity_scale",r.capacity_scale},
            {"wet_area",r.wet_area},{"volume_samples",double(r.volume_samples)}});
        if(std::abs(r.buoyancy.y-expected)>1e-9 || std::abs(r.buoyancy_torque)>1e-8)
            throw std::runtime_error("full-displacement identity mismatch");
    }
    unsigned violations=0;
    for(unsigned i=0;i<2000;++i) {
        const double mass=std::pow(10.,-2.+5.*unit());
        const double inertia=mass*std::pow(10.,-1.+4.*unit());
        const double speed=std::pow(10.,-2.+5.*unit());
        const Vec flow{40.*unit()-20.,40.*unit()-20.};
        h::Body b{{},flow+Vec{speed*(2.*unit()-1.),speed*(2.*unit()-1.)},
            20.*unit()-10.,mass,inertia,0.,1./(30.+210.*unit())};
        const auto r=sample(hull,b,6.28*unit(),flow,false);
        const auto before=b.velocity-flow;
        const auto after=before+r.resistance*(1./mass);
        const double e0=energy(mass,inertia,before,b.omega);
        const double e1=energy(mass,inertia,after,b.omega+r.resistance_torque/inertia);
        const bool violation=e1>e0+1e-9*(1.+e0);
        violations+=violation;
        emit("uniform_flow_passivity",i,{{"mass",mass},{"inertia",inertia},{"dt",b.dt},
            {"sample_vx",b.velocity.x},{"sample_vy",b.velocity.y},{"sample_omega",b.omega},
            {"flow_x",flow.x},{"flow_y",flow.y},{"energy_before",e0},{"energy_after",e1},
            {"impulse_x",r.resistance.x},{"impulse_y",r.resistance.y},{"torque",r.resistance_torque},
            {"resistance_scale",r.resistance_scale},{"capacity_scale",r.capacity_scale},
            {"violation",double(violation)}});
    }
    // External impulse can change velocity with negligible pose change. This
    // isolates delayed-wrench energy, without proving the application's full
    // transaction can reach this schedule.
    h::Body old{{},{10.,0.},0,hull.mass,hull.inertia,0.,1./60.};
    const auto delayed=sample(hull,old,0,{},false);
    id=0;
    for(double now:{-10.,0.,10.}) for(double age_scale:{1.,.8}) {
        const Vec current{now,0.},j=delayed.resistance*age_scale;
        const double torque=delayed.resistance_torque*age_scale;
        const double e0=energy(old.mass,old.inertia,current,0.);
        const double e1=energy(old.mass,old.inertia,current+j*(1./old.mass),torque/old.inertia);
        emit("delayed_application_counterexample",id++,{{"sample_vx",old.velocity.x},
            {"application_vx",now},{"age_scale",age_scale},{"pose_displacement",0.},
            {"impulse_x",j.x},{"torque",torque},{"energy_before",e0},{"energy_after",e1}});
    }
    id=0;
    for(double rate:{30.,60.,120.,240.}) {
        h::Body light{{},{},0,.01,1.,156.,1./rate};
        const auto r=sample(hull,light,0,{},false);
        emit("capacity_dt_dependence",id++,{{"rate",rate},{"dt",light.dt},{"mass",light.mass},
            {"impulse_y",r.impulse.y},{"mean_force_y",r.impulse.y/light.dt},
            {"capacity_scale",r.capacity_scale},{"velocity_delta_y",r.impulse.y/light.mass}});
    }
    // Rotation is constrained; cellular momentum, terrain, propulsor and
    // Rapier contacts are absent. This tests a controlled kernel response.
    id=0;
    for(double rate:{30.,60.,120.,240.}) for(unsigned lag:{0U,1U,2U}) for(double start_y:{-7.,0.,4.}) {
        h::Body b{{0.,start_y},{},0,hull.mass,hull.inertia,156.,1./rate};
        std::deque<h::Result> pending(lag,sample(hull,b,0,{},true));
        double velocity2=0,low=1e9,high=-1e9,wet=0;
        unsigned tail=0,capacity=0,limited=0;
        const unsigned steps=unsigned(12.*rate);
        for(unsigned step=0;step<steps;++step) {
            pending.push_back(sample(hull,b,0,{},true));
            const auto r=pending.front();pending.pop_front();
            b.velocity.y+=b.gravity*b.dt+r.impulse.y/b.mass;
            b.com.y+=b.velocity.y*b.dt;
            capacity+=r.capacity_scale<1.;limited+=r.resistance_scale<1.;
            if(step>=steps*3/4) {
                ++tail;velocity2+=b.velocity.y*b.velocity.y;wet+=r.wet_area;
                low=std::min(low,b.com.y);high=std::max(high,b.com.y);
            }
        }
        emit("vertical_kernel_trajectory",id++,{{"rate",rate},{"dt",b.dt},{"lag_steps",double(lag)},
            {"initial_com_y",start_y},{"final_com_y",b.com.y},{"final_vy",b.velocity.y},
            {"tail_rms_vy",std::sqrt(velocity2/tail)},{"tail_min_y",low},{"tail_max_y",high},
            {"tail_mean_wet_area",wet/tail},{"steps",double(steps)},
            {"capacity_events",double(capacity)},{"resistance_limiter_events",double(limited)}});
    }
    emit("completion",0,{{"uniform_flow_samples",2000},{"passivity_violations",double(violations)}});
    return violations?1:0;
} catch(const std::exception& e) {std::cerr<<"apparatus failure: "<<e.what()<<'\n';return 2;}
