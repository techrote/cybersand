#include "cybersand/strata_district_plan.hpp"
#include <array>
#include <chrono>
#include <iostream>
#include <set>
#include <string>
#include <type_traits>
#include <utility>
#include <vector>

using namespace cybersand::generation::strata_district;
static_assert(std::is_same_v<decltype(std::declval<const Plan&>().settings()), const Settings&>);
static_assert(noexcept(std::declval<const Plan&>().sample(0, 0)));
namespace {
unsigned checks=0;
void require(bool ok,const char* label) { ++checks; if(!ok) throw std::runtime_error(label); }
std::uint64_t raster(const Plan& p,bool reversed=false) {
    const auto& s=p.settings();
    std::vector<Role> rows(static_cast<std::size_t>(s.width*s.height));
    for(int q=0;q<s.height;++q) {
        const int y=reversed?s.height-1-q:q;
        for(int k=0;k<s.width;++k) {
            const int x=reversed?s.width-1-k:k;
            rows[static_cast<std::size_t>(y*s.width+x)]=p.sample(x,y);
        }
    }
    auto hash=UINT64_C(14695981039346656037);
    std::size_t occupied=0;
    for(const auto r:rows){hash^=static_cast<std::uint8_t>(r);hash*=UINT64_C(1099511628211);occupied+=r!=Role::empty?1U:0U;}
    require(occupied>rows.size()/25 && occupied<rows.size()*9/10,"distinct geometry has useful voids and material");
    return hash;
}
void rejects(Settings s){bool rejected=false;try{Plan p(s);(void)p;}catch(const std::invalid_argument&){rejected=true;}require(rejected,"invalid finite plan refused");}
}
int main(){try{
    std::set<std::uint64_t> signatures;
    for(unsigned f=0;f<6;++f){
        Settings s{512,512,64,64,3,2,static_cast<Family>(f),42001,true};
        const Plan p(s), repeat(s);
        require(p.nodes()==64,"finite lot preparation count");
        const auto a=raster(p);
        require(a==raster(repeat,true),"repeat and reversed traversal exact");
        require(signatures.insert(a).second,"six distinct structural programmes");
        auto alt=s;alt.seed+=17;
        require(a!=raster(Plan(alt)),"seed changes geometry");
        auto fixed=s;fixed.variation=false; auto fixed_alt=fixed;fixed_alt.seed+=17;
        require(raster(Plan(fixed))==raster(Plan(fixed_alt)),"variation off means seed-independent programme");
        require(p.sample(-1,0)==Role::empty && p.sample(0,-1)==Role::empty && p.sample(512,0)==Role::empty && p.sample(0,512)==Role::empty,"strict protected region");
        // Independently inspect the shared native geometric datum, never infer
        // structural physics or traversability from this solid contact row.
        const int datum=f==2?64:f==5?0:511;
        for(int x=0;x<512;++x) require(p.sample(x,datum)!=Role::empty,"continuous family carrier/foundation datum");
        std::cout<<"family="<<f<<" raster_fnv64="<<std::hex<<a<<std::dec<<" nodes="<<p.nodes()<<'\n';
        for(auto dims: {std::array<int,2>{8192,1024},std::array<int,2>{4096,2048}}){
            auto big=s;big.width=dims[0];big.height=dims[1];const Plan large(big);
            require(large.nodes()==static_cast<std::size_t>(big.width/64*big.height/64),"large detached plan bounded");
            const auto t=std::chrono::steady_clock::now();const auto hash=raster(large);
            std::cout<<"detached="<<big.width<<'x'<<big.height<<" family="<<f<<" raster_fnv64="<<std::hex<<hash<<std::dec<<" ms="<<std::chrono::duration_cast<std::chrono::milliseconds>(std::chrono::steady_clock::now()-t).count()<<'\n';
        }
        auto bad=s;bad.width=8193;rejects(bad);bad=s;bad.bay=0;rejects(bad);bad=s;bad.height=513;rejects(bad);bad=s;bad.density=4;rejects(bad);
    }
    std::cout<<"STRATA_DISTRICT_PLAN PASS checks="<<checks<<'\n';return 0;
}catch(const std::exception& e){std::cerr<<"STRATA_DISTRICT_PLAN FAIL "<<e.what()<<'\n';return 1;}}
