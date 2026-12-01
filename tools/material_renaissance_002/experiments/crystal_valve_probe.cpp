// Isolated composition diagnostic; the native material laws are unchanged.
#include "cybersand/world.hpp"
#include "cybersand/material_rules.hpp"
#include <algorithm>
#include <chrono>
#include <cstdint>
#include <filesystem>
#include <fstream>
#include <iostream>
#include <stdexcept>
#include <string>
#include <vector>
namespace {
using namespace cybersand;
void require(bool ok, const char* msg) { if (!ok) throw std::runtime_error(msg); }
void rect(World& w, int x, int y, int sx, int sy, Material m) {
    for (int yy=y; yy<y+sy; ++yy) for (int xx=x; xx<x+sx; ++xx) w.set(xx,yy,m);
}
std::uint64_t count(const World& w, Material m, int x,int y,int sx,int sy) {
    std::uint64_t n=0;
    for(int yy=y;yy<y+sy;++yy) for(int xx=x;xx<x+sx;++xx) n+=w.stored_material(xx,yy)==m;
    return n;
}
bool open_neck(const World& w,int nx,int width) {
    // Conservative eight-neighbour geometry; not a liquid-move guarantee.
    std::vector<unsigned char> seen(static_cast<std::size_t>(width*124),0);
    std::vector<int> queue;
    const auto passable=[&](int x,int y) {
        const auto m=w.stored_material(nx+x,162+y);
        return m==Material::Empty || m==Material::CrystalSolution;
    };
    for(int x=0;x<width;++x) if(passable(x,0)) {seen[x]=1;queue.push_back(x);}
    for(std::size_t i=0;i<queue.size();++i) {
        const int x=queue[i]%width,y=queue[i]/width;
        if(y==123) return true;
        for(int dy=-1;dy<=1;++dy) for(int dx=-1;dx<=1;++dx) {
            if(dx==0 && dy==0) continue;
            const int tx=x+dx,ty=y+dy;
            if(tx<0||tx>=width||ty<0||ty>=124) continue;
            const auto idx=static_cast<std::size_t>(ty*width+tx);
            if(!seen[idx] && passable(tx,ty)) {seen[idx]=1;queue.push_back(static_cast<int>(idx));}
        }
    }
    return false;
}
void frame(const World& w,const std::filesystem::path& out,int tick) {
    const auto name="tick-"+std::to_string(tick);
    std::ofstream ppm(out/(name+".ppm"),std::ios::binary);
    std::ofstream ids(out/(name+".material-u8"),std::ios::binary);
    ppm<<"P6\n512 512\n255\n";
    for(int y=0;y<512;++y) for(int x=0;x<512;++x) {
        const auto m=w.stored_material(x,y);
        const auto rgba=MaterialRules::descriptor(m).rgba;
        ids.put(static_cast<char>(static_cast<std::uint8_t>(m)));
        for(unsigned c=0;c<3;++c) ppm.put(static_cast<char>(rgba[c]));
    }
    require(static_cast<bool>(ppm)&&static_cast<bool>(ids),"frame write failed");
}
}
int main(int argc,char** argv) {
    try {
        require(argc==3,"usage: crystal_valve_probe ARM OUTPUT");
        const std::string arm=argv[1];
        const bool narrow=arm=="narrow-unseeded"||arm=="narrow-seeded"||arm=="narrow-presealed";
        const bool wide=arm=="wide-unseeded"||arm=="wide-seeded";
        require(narrow||wide,"unknown fixed arm");
        const bool seeded=arm=="narrow-seeded"||arm=="wide-seeded";
        const bool presealed=arm=="narrow-presealed";
        const int width=narrow?3:9,nx=256-width/2;
        const std::filesystem::path out=argv[2];
        std::filesystem::create_directories(out);
        WorldConfig cfg;
        cfg.worker_threads=1;cfg.parallel_job_threshold=1;
        cfg.maximum_chunk_count=128;cfg.active_chunk_capacity=128;cfg.active_core_capacity=512;
        World w(cfg);w.reserve_region({0,0,512,512});w.set_simulation_region(RectI64{0,0,512,512});
        rect(w,0,0,512,1,Material::Wall);rect(w,0,511,512,1,Material::Wall);
        rect(w,0,0,1,512,Material::Wall);rect(w,511,0,1,512,Material::Wall);
        rect(w,208,40,96,2,Material::Wall);rect(w,208,482,96,2,Material::Wall);
        rect(w,208,40,2,444,Material::Wall);rect(w,302,40,2,444,Material::Wall);
        rect(w,210,162,92,124,Material::Wall);
        rect(w,nx,162,width,124,Material::CrystalSolution);
        rect(w,212,58,88,104,Material::CrystalSolution);
        if(seeded) w.set(nx-1,238,Material::QuartzCrystal);
        if(presealed) rect(w,nx,238,width,1,Material::QuartzCrystal);
        const auto initial=w.quantity_ledger();
        const auto initial_total=initial.material_cells[161]+initial.material_cells[122];
        std::uint64_t native_ns=0,visits=0;unsigned observed=0;
        const auto sample=[&](int tick) {
            const auto ledger=w.quantity_ledger();
            require(ledger.material_cells[161]+ledger.material_cells[122]==initial_total,"closed fixture lost or created feedstock");
            std::cout<<"{\"arm\":\""<<arm<<"\",\"tick\":"<<tick
                <<",\"solution\":"<<ledger.material_cells[161]<<",\"quartz\":"<<ledger.material_cells[122]
                <<",\"receiver_solution\":"<<count(w,Material::CrystalSolution,210,286,92,196)
                <<",\"receiver_quartz\":"<<count(w,Material::QuartzCrystal,210,286,92,196)
                <<",\"reservoir_solution\":"<<count(w,Material::CrystalSolution,210,42,92,120)
                <<",\"neck_solution\":"<<count(w,Material::CrystalSolution,nx,162,width,124)
                <<",\"neck_quartz\":"<<count(w,Material::QuartzCrystal,nx,162,width,124)
                <<",\"neck_open\":"<<(open_neck(w,nx,width)?"true":"false")
                <<",\"physical_hash\":\""<<w.physical_state_hash()<<"\",\"native_tick_ns\":"<<native_ns
                <<",\"visited_cells\":"<<visits<<",\"observed_workers\":"<<observed<<"}\n";
            if(tick==0||tick==16||tick==32||tick==64||tick==128||tick==256||tick==512||tick==768||tick==1024)
                frame(w,out,tick);
        };
        sample(0);
        for(int tick=1;tick<=1024;++tick) {
            const auto before=std::chrono::steady_clock::now();
            const auto stats=w.tick();
            native_ns+=static_cast<std::uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(std::chrono::steady_clock::now()-before).count());
            visits+=stats.visited_cells;observed=std::max(observed,stats.worker_threads_observed);
            if(tick%16==0) sample(tick);
        }
        return 0;
    } catch(const std::exception& error) {
        std::cerr<<"CRYSTAL_VALVE_DIAGNOSTIC_FAILURE: "<<error.what()<<'\n';return 1;
    }
}
