#include "cybersand/object_shard_contact.hpp"
#include <array>
#include <cmath>
#include <cstdio>
#include <limits>
using cybersand::object_shard::contact::magnitude;
int main() {
    unsigned checks=0,failures=0,pairs=0; double maximum_error=0;
    const auto check=[&](bool value){++checks;if(!value)++failures;};
    constexpr double threshold=0.05;
    const auto tiny=std::numeric_limits<double>::denorm_min();
    const auto compare=[&](double x,double y,bool same_boundary){
        ++pairs;
        const double original=std::hypot(x,y),current=magnitude(x,y);
        const double error=std::abs(original-current);
        maximum_error=std::max(maximum_error,error);
        check(std::isfinite(current) && current>=0);
        check(error<=3*std::numeric_limits<double>::epsilon()*original+2*tiny);
        if(same_boundary)check((original>threshold)==(current>threshold));
    };
    const std::array<double,7> near{0.,tiny,-tiny,std::nextafter(threshold,0.),threshold,
        std::nextafter(threshold,1.),-std::nextafter(threshold,1.)};
    for(double x:near){compare(x,0,true);compare(0,x,true);}
    check(magnitude(std::nextafter(threshold,0.),0)<=threshold);
    check(magnitude(threshold,0)==threshold);
    check(magnitude(std::nextafter(threshold,1.),0)>threshold);
    for(double sx:{-1.,1.})for(double sy:{-1.,1.})for(double delta:{-1e-12,0.,1e-12})
        compare(sx*0.03,sy*(0.04+delta),true);
    // Actual retirement projects every occupied unit-square corner. Exercise
    // bounded offsets, both angle signs, and near-zero edge angles against
    // the original independent norm, keeping the unchanged 0.005 radian cap.
    for(double angle:{-0.005,-0.004999,0.,0.004999,0.005})
        for(double offset:{-0.050000000001,-0.05,-0.049999999999,0.,0.049999999999,0.05,0.050000000001})
            for(double lx:{0.,1.,15.,63.,255.,65535.})for(double ly:{0.,1.,15.,63.,255.,65535.})
                for(double dx:{0.,1.})for(double dy:{0.,1.}) {
                    const double x=offset+std::cos(angle)*(lx+dx)-std::sin(angle)*(ly+dy)-(lx+dx);
                    const double y=std::sin(angle)*(lx+dx)+std::cos(angle)*(ly+dy)-(ly+dy);
                    compare(x,y,true);
                }
    std::printf("{\"status\":\"%s\",\"checks\":%u,\"failures\":%u,\"finite_pairs\":%u,\"residual_threshold\":0.05,\"angle_threshold\":0.005,\"maximum_absolute_error\":%.17g}\n",failures?"FAIL":"PASS",checks,failures,pairs,maximum_error);
    return failures?1:0;
}
