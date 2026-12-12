#pragma once
#include "cybersand/granular_contact_response.hpp"
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>

namespace cybersand::hydro::geometry {
using gcr::Vec;
// A convex rectangle clipped by an axis-aligned tile needs at most eight
// vertices. Fixed storage bounds work and avoids tick-time allocation.
struct Polygon {
    std::array<Vec,12> vertices{};
    std::size_t size=0;
};
inline Polygon clip_half(const Polygon& input,int axis,double boundary,bool greater) {
    Polygon out;
    if (!input.size) return out;
    auto coordinate=[axis](Vec p) { return axis?p.y:p.x; };
    auto inside=[&](Vec p) { return greater?coordinate(p)>=boundary:coordinate(p)<=boundary; };
    Vec previous=input.vertices[input.size-1];
    bool previous_in=inside(previous);
    for (std::size_t i=0;i<input.size;++i) {
        const Vec current=input.vertices[i];
        const bool current_in=inside(current);
        if (current_in!=previous_in) {
            const double t=(boundary-coordinate(previous))/(coordinate(current)-coordinate(previous));
            if (out.size>=out.vertices.size()) return {};
            out.vertices[out.size++]=previous+(current-previous)*t;
        }
        if (current_in) {
            if (out.size>=out.vertices.size()) return {};
            out.vertices[out.size++]=current;
        }
        previous=current;
        previous_in=current_in;
    }
    return out;
}
inline Polygon clip(const Polygon& input,int axis,double low,double high) {
    return clip_half(clip_half(input,axis,low,true),axis,high,false);
}
inline double power(double x,unsigned n) {
    double value=1.;
    for (unsigned i=0;i<n;++i) value*=x;
    return value;
}
inline double moment(const Polygon& polygon,unsigned p,unsigned q) {
    constexpr std::array<double,6> factorial{1.,1.,2.,6.,24.,120.};
    constexpr unsigned choose[3][3]={{1,0,0},{1,1,0},{1,2,1}};
    if (polygon.size<3 || p>2 || q>2 || p+q>3) return 0.;
    double value=0.;
    for (std::size_t edge=0;edge<polygon.size;++edge) {
        const auto a=polygon.vertices[edge],b=polygon.vertices[(edge+1)%polygon.size];
        double integral=0.;
        for (unsigned i=0;i<=p;++i) for (unsigned j=0;j<=q;++j) {
            integral+=choose[p][i]*choose[q][j]*power(a.x,i)*power(b.x,p-i)*
                power(a.y,j)*power(b.y,q-j)*factorial[i+j]*factorial[p+q-i-j]/factorial[p+q+2];
        }
        value+=gcr::cross(a,b)*integral;
    }
    return value;
}
struct Moments {
    double area=0.,x=0.,y=0.,xy=0.,x2=0.,y2=0.,x2y=0.,xy2=0.;
};
inline Moments moments(const Polygon& polygon) {
    const double area=moment(polygon,0,0);
    const double sign=area<0.?-1.:1.;
    return {area*sign,moment(polygon,1,0)*sign,moment(polygon,0,1)*sign,
        moment(polygon,1,1)*sign,moment(polygon,2,0)*sign,moment(polygon,0,2)*sign,
        moment(polygon,2,1)*sign,moment(polygon,1,2)*sign};
}
struct Bilinear { double constant=0.,x=0.,y=0.,xy=0.; };
struct Volume {
    double area=0.,wet_area=0.;
    Vec wet_center{};
};
inline Volume volume(const Polygon& polygon,Bilinear wet) {
    const auto m=moments(polygon);
    if (!(m.area>1e-12)) return {};
    const double displaced=std::clamp(wet.constant*m.area+wet.x*m.x+wet.y*m.y+wet.xy*m.xy,0.,m.area);
    Volume result{m.area,displaced,{}};
    if (displaced>1e-12) {
        result.wet_center.x=(wet.constant*m.x+wet.x*m.x2+wet.y*m.xy+wet.xy*m.x2y)/displaced;
        result.wet_center.y=(wet.constant*m.y+wet.x*m.xy+wet.y*m.y2+wet.xy*m.xy2)/displaced;
    }
    return result;
}
} // namespace cybersand::hydro::geometry

