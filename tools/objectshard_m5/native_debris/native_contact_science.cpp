// Independent mechanics qualification: enumerate every contiguous active-set
// partition for small chains. This is deliberately not a second PAVA solver.
#include "cybersand/object_shard_native_contact.hpp"
#include <array>
#include <cmath>
#include <iostream>
#include <limits>
#include <stdexcept>
#include <vector>

namespace nc=cybersand::object_shard::native_contact;
using nc::Vec;
using cybersand::object_shard::MassProperties;
namespace {
std::uint64_t checks{},cases{};
void check(bool value,const char* reason){++checks;if(!value)throw std::runtime_error(reason);}
long double roundoff(long double scale){return 256*std::numeric_limits<double>::epsilon()*(1+std::abs(scale));}
void equal(double observed,long double expected,long double scale,const char* reason){
    check(std::isfinite(observed)&&std::abs(static_cast<long double>(observed)-expected)<=roundoff(scale),reason);
}
std::vector<long double> active_set_oracle(const std::vector<long double>& original,
        const std::vector<long double>& mass){
    check(original.size()==mass.size()&&original.size()>=2&&original.size()<=5,"bounded independent oracle domain");
    const auto count=original.size();std::vector<long double> best;
    long double objective=std::numeric_limits<long double>::infinity();
    for(unsigned boundaries=0;boundaries<(1U<<(count-1));++boundaries){
        std::vector<long double> value(count);std::size_t first=0;
        for(std::size_t last=0;last<count;++last){
            if(last+1<count&&!(boundaries&(1U<<last)))continue;
            long double weight=0,momentum=0;
            for(auto i=first;i<=last;++i){weight+=mass[i];momentum+=mass[i]*original[i];}
            for(auto i=first;i<=last;++i)value[i]=momentum/weight;
            first=last+1;
        }
        bool feasible=true;long double distance=0;
        for(std::size_t i=0;i<count;++i){
            if(i&&value[i-1]>value[i]){feasible=false;break;}
            distance+=mass[i]*(value[i]-original[i])*(value[i]-original[i]);
        }
        if(feasible&&distance<objective){objective=distance;best=value;}
    }
    check(best.size()==count,"at least one independently feasible active set");return best;
}
template<class Response> double native_normal(const Response& response,std::size_t index){
    if constexpr(requires {response.native_normal_velocities[index];})return response.native_normal_velocities[index];
    else return response.common_normal_velocity; // historical counterexample control
}
void verify(MassProperties mass,nc::Velocity body,Vec center,Vec normal,std::span<const Vec> native){
    const long double length=std::hypotl(normal.x,normal.y),nx=normal.x/length,ny=normal.y/length;
    const long double cross=center.x*ny-center.y*nx;
    const long double effective=1/(1/static_cast<long double>(mass.mass)+cross*cross/mass.inertia);
    const long double initial_contact=body.x*nx+body.y*ny+body.angular*cross;
    std::vector<long double> input{initial_contact},weights{effective};long double scale=std::abs(initial_contact);
    for(const auto velocity:native){input.push_back(velocity.x*nx+velocity.y*ny);weights.push_back(1);scale+=std::abs(input.back());}
    const auto wanted=active_set_oracle(input,weights);
    const auto response=nc::chain_response(mass,body,{},center,normal,native);
    check(response.valid,"finite unilateral contact response");++cases;
    const long double impulse=effective*(initial_contact-wanted[0]);
    equal(response.impulse,impulse,scale,"body impulse agrees with independent active set");
    equal(response.rigid.x,body.x-impulse*nx/mass.mass,scale,"body x momentum response");
    equal(response.rigid.y,body.y-impulse*ny/mass.mass,scale,"body y momentum response");
    equal(response.rigid.angular,body.angular-impulse*cross/mass.inertia,scale,"body rotational effective mass response");
    long double suffix=0;
    for(std::size_t cursor=native.size();cursor>0;--cursor){
        const auto i=cursor-1;const double actual=native_normal(response,i);
        equal(actual,wanted[i+1],scale,"particle velocity agrees with independent active set");
        suffix+=actual-input[i+1];
        check(suffix>=-roundoff(scale),"every internal contact impulse is compressive");
        const long double previous=i?native_normal(response,i-1):
            response.rigid.x*nx+response.rigid.y*ny+response.rigid.angular*cross;
        const long double gap=actual-previous;
        check(gap>=-roundoff(scale),"outward normal velocities cannot interpenetrate");
        check(std::abs(gap*suffix)<=roundoff(scale*scale),"inactive/open contact cannot transmit a tensile impulse");
    }
    equal(response.impulse,suffix,scale,"native and rigid impulse close");
    check(response.energy_after<=response.energy_before+roundoff(response.energy_before),"unilateral projection does not add kinetic energy");
}
void explicit_tension_control(){
    const std::array<Vec,2> native{{{-10,0},{10,0}}};
    const auto response=nc::chain_response({1,0,0,1},{1,0,0},{},{},{1,0},native);
    std::cout<<"{\"case\":\"independent-separating-chain\",\"body_after\":"<<response.rigid.x
        <<",\"native_after\":["<<native_normal(response,0)<<','<<native_normal(response,1)<<"]}\n";
    equal(response.rigid.x,-4.5,11,"separating front particle must not be pulled backward");
    equal(native_normal(response,0),-4.5,11,"first pair plastic response");
    equal(native_normal(response,1),10,11,"separating front particle retains its velocity");
    const double historical_common=1.0/3.0;
    check(historical_common-10<0,"historical shared-average response independently requires tensile contact");
}
void enumerate_controls(){
    for(double mass:{1.,2.,7.,64.})for(double arm:{0.,.5,2.})for(double angular:{-2.,0.,2.})
        for(Vec normal:std::array<Vec,3>{{{1,0},{0,1},{.6,.8}}})for(double velocity:{-10.,0.,1.,10.})
            for(unsigned count:{1U,2U,3U,4U}){
                unsigned combinations=1;for(unsigned i=0;i<count;++i)combinations*=3;
                for(unsigned code=0;code<combinations;++code){
                    auto digits=code;std::array<Vec,4> native{};
                    for(unsigned i=0;i<count;++i){
                        const double v=(static_cast<int>(digits%3)-1)*10.;digits/=3;
                        const double tangent=(static_cast<double>(i)-1)*.25;
                        native[i]={v*normal.x-tangent*normal.y,v*normal.y+tangent*normal.x};
                    }
                    verify({mass,0,0,mass*13.0/12.0},{velocity*normal.x-1.25*normal.y,
                        velocity*normal.y+1.25*normal.x,angular},{-arm*normal.y,arm*normal.x},normal,
                        std::span(native.data(),count));
                }
            }
}
void maximum_chain_controls(){
    std::array<Vec,64> native{};
    for(std::size_t i=0;i<native.size();++i)native[i]={static_cast<double>(i),0};
    auto response=nc::chain_response({1,0,0,1},{-1,0,0},{},{},{1,0},native);
    check(response.valid&&response.impulse==0&&response.rigid.x==-1,"64 separating claims need no rigid impulse");
    for(std::size_t i=0;i<native.size();++i)check(native_normal(response,i)==double(i),"64 separated velocities retained");
    for(std::size_t i=0;i<native.size();++i)native[i]={64.-double(i),0};
    response=nc::chain_response({1,0,0,1},{65,0,0},{},{},{1,0},native);
    equal(response.rigid.x,33,2145,"65 equal masses compress to analytical mean");
    for(std::size_t i=0;i<native.size();++i)equal(native_normal(response,i),33,2145,"64 compressive particles analytical mean");
}
void energy_and_invalid_controls(){
    const MassProperties mass{1,0,0,1};const std::array<Vec,1> zero{{{0,0}}},one{{{1,0}}};
    check(nc::energy_check(mass,{2,0,0},{1,0,0},{1,0,0},zero,one).admissible,"positive plastic energy control");
    check(!nc::energy_check(mass,{0,0,0},{0,0,0},{1000,0,0},zero,zero).admissible,"arbitrary actual velocity cannot masquerade as backend rounding");
    check(!nc::energy_check(mass,{1,0,0},{1,0,0},{1+0x1p-40,0,0},zero,zero).admissible,"non-binary32 actual velocity is not a selected-backend scalar");
    check(!nc::energy_check(mass,{0,0,0},{1,0,0},{1,0,0},zero,zero).admissible,"actual unrounded energy addition rejected");
    const auto nan=std::numeric_limits<double>::quiet_NaN(),inf=std::numeric_limits<double>::infinity();
    for(double bad:{0.,-1.,nan,inf}){
        auto altered=mass;altered.mass=bad;check(!nc::chain_response(altered,{1,0,0},{},{},{1,0},zero).valid,"invalid rigid mass rejected");
        altered=mass;altered.inertia=bad;check(!nc::chain_response(altered,{1,0,0},{},{},{1,0},zero).valid,"invalid inertia rejected");
    }
    check(!nc::chain_response(mass,{nan,0,0},{},{},{1,0},zero).valid,"invalid body velocity rejected");
    check(!nc::chain_response(mass,{1,0,0},{},{nan,0},{1,0},zero).valid,"invalid contact point rejected");
    check(!nc::chain_response(mass,{1,0,0},{},{},{0,0},zero).valid,"undefined normal rejected");
    std::array<Vec,65> oversized{};check(!nc::chain_response(mass,{1,0,0},{},{},{1,0},oversized).valid,"contact capacity unchanged");
}
}
int main(){
    try{
        explicit_tension_control();enumerate_controls();maximum_chain_controls();energy_and_invalid_controls();
        std::cout<<"{\"case\":\"definitive004-independent-unilateral-contact-science-v1\",\"status\":\"PASS\","
            <<"\"oracle\":\"exhaustive_contiguous_active_sets_not_PAVA\",\"cases\":"<<cases<<",\"checks\":"<<checks<<"}\n";
    }catch(const std::exception& e){std::cerr<<"INDEPENDENT_CONTACT_FAILURE: "<<e.what()<<" cases="<<cases<<" checks="<<checks<<'\n';return 1;}
}
